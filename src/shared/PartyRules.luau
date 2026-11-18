--!strict
-- Lobby parties on the queue pads (QueueService), pure logic. A player standing on a pad may create a party or
-- join an open one there; the leader (who created it, or the next member if they leave) sets its size and (on a
-- Survival pad) its stage, its kind (Casual or Competitive, on a map pad; a Challenge's is
-- always Competitive), makes it friends only, kicks members (who can't rejoin it for Config.PARTY.kickBan seconds), cancels it or starts the
-- match. Leaving the pad leaves the party. The server mirrors each pad's parties in the pad attribute
-- ATTR.Parties and each player's pad (its ATTR.PadId, 0 for none) in the player attribute ATTR.Pad.
-- The VIP pad (Mode "Vip", Config.VIP_PAD) holds every mode: its VIP leader picks one of `VIP_PICKS` ("Pick"), and
-- may invite anyone in the lobby ("Invite"; the invite waits in the player attribute ATTR.Invite until taken with
-- RequestAcceptInvite, which moves them onto the pad into the party).
local Config = require(script.Parent.Config)
local MapRules = require(script.Parent.MapRules)
local MatchRules = require(script.Parent.MatchRules)

export type Party = {
	-- Members' UserIds, the leader first.
	members: { number },
	size: number,
	friendsOnly: boolean,
	-- UserIds kicked and still kept out.
	kicked: { number },
	-- The stage its Survival match plays (Config.STAGES).
	stage: number,
	-- A Competitive run (MatchRules.kindOf); false is Casual, the default.
	competitive: boolean,
	-- On the VIP pad: the mode picked, an index into VIP_PICKS (0 off it).
	pick: number,
}

-- A VIP pad pick: a Survival map (`map`), or a Challenge (mode "Daily" or "Weekly", Types.ChallengeKind).
export type VipPick = { mode: "Survival" | "Daily" | "Weekly", map: string? }

export type Problem = "Full" | "Kicked" | "NotFriend" | "InParty"

-- Tutorial: the tutorial match alone, from the tutorial map's pad (Config.TUTORIAL_MATCH.map), out of a party.
export type Action =
	"Create"
	| "Join"
	| "Leave"
	| "Size"
	| "Friends"
	| "Kick"
	| "Start"
	| "Cancel"
	| "Stage"
	| "Tutorial"
	-- The leader's Casual (0) / Competitive (1) switch.
	| "Kind"
	-- The VIP pad's leader: the mode (an index into VIP_PICKS).
	| "Pick"
	-- The VIP pad's leader: invite a lobby player (their UserId).
	| "Invite"

local PartyRules = {}

PartyRules.ATTR = table.freeze({
	-- Pad: the pad's number, set by the server.
	PadId = "PadId",
	-- Pad: its parties (PartyRules.encode).
	Parties = "Parties",
	-- Player: the PadId of the pad they stand on and may queue from (0 for none).
	Pad = "PartyPad",
	-- Player: a VIP party invite waiting for them, "leaderUserId,expires" (server time; nil for none).
	Invite = "PartyInvite",
})

PartyRules.ACTIONS = table.freeze({
	"Create",
	"Join",
	"Leave",
	"Size",
	"Friends",
	"Kick",
	"Start",
	"Cancel",
	"Stage",
	"Tutorial",
	"Kind",
	"Pick",
	"Invite",
} :: { string })
PartyRules.MIN_SIZE = 1
PartyRules.MAX_SIZE = Config.SURVIVAL_MAX_PLAYERS

-- The VIP pad's modes in its picker's order: the campaign's maps, the test maps, the Daily and Weekly Challenges.
local picks: { VipPick } = {}
for _, info in MapRules.campaign() do
	table.insert(picks, { mode = "Survival", map = info.id })
end
for _, info in Config.SURVIVAL_MAPS do
	if info.test then
		table.insert(picks, { mode = "Survival", map = info.id })
	end
end
table.insert(picks, { mode = "Daily" })
table.insert(picks, { mode = "Weekly" })
PartyRules.VIP_PICKS = table.freeze(picks)

-- VIP pick `index`, or nil when it isn't one.
function PartyRules.vipPick(index: unknown): VipPick?
	return if type(index) == "number" then PartyRules.VIP_PICKS[index] else nil
end

function PartyRules.new(leader: number): Party
	return {
		members = { leader },
		size = PartyRules.MAX_SIZE,
		friendsOnly = false,
		kicked = {},
		stage = Config.DEFAULT_STAGE,
		competitive = false,
		pick = 0,
	}
end

-- A pad's mode as players read it: "TESTING RANGE" for mode "Range", its map's title for "Survival" (the pad's Map
-- attribute, MapRules), else the mode in capitals.
function PartyRules.modeTitle(mode: unknown, map: unknown): string
	local info = MapRules.get(map)
	return if mode == "Range"
		then "TESTING RANGE"
		elseif mode == "Daily" then "DAILY CHALLENGE"
		elseif mode == "Weekly" then "WEEKLY CHALLENGE"
		elseif mode == "Vip" then "VIP PARTY"
		elseif mode == "Survival" and info then info.title
		else string.upper(tostring(mode))
end

function PartyRules.leader(party: Party): number
	return party.members[1]
end

-- A Roblox game invite's launch data from party member `userId` (PartyCard), and the inviter's UserId read back
-- from a joining player's launch data (QueueService; nil when it isn't one).
function PartyRules.inviteData(userId: number): string
	return `party:{userId}`
end

function PartyRules.inviterOf(launchData: unknown): number?
	if type(launchData) ~= "string" then
		return nil
	end
	local id = tonumber(string.match(launchData, "^party:(%d+)$"))
	return if id and id > 0 then id else nil
end

-- Why `userId` can't join `party` (nil: they can). `isFriend` says whether they are the leader's friend.
function PartyRules.problem(party: Party, userId: number, isFriend: boolean): Problem?
	if table.find(party.members, userId) then
		return "InParty"
	elseif table.find(party.kicked, userId) then
		return "Kicked"
	elseif #party.members >= party.size then
		return "Full"
	elseif party.friendsOnly and not isFriend then
		return "NotFriend"
	end
	return nil
end

-- The size `wanted` clamped to what the party allows now (never under its members).
function PartyRules.clampSize(party: Party, wanted: number): number
	return math.clamp(math.floor(wanted), math.max(PartyRules.MIN_SIZE, #party.members), PartyRules.MAX_SIZE)
end

local function ids(list: { number }): string
	local parts = table.create(#list)
	for index, id in list do
		parts[index] = tostring(id)
	end
	return table.concat(parts, ".")
end

local function decodeIds(text: string): { number }
	local list = {}
	for _, part in string.split(text, ".") do
		local id = tonumber(part)
		if id and id == math.floor(id) and not table.find(list, id) then
			table.insert(list, id)
		end
	end
	return list
end

-- The ATTR.Parties value: "size:friends:members:kicked:stage:competitive:pick" per party, joined by ";" (ids by
-- ".").
function PartyRules.encode(parties: { Party }): string
	local parts = table.create(#parties)
	for index, party in parties do
		local friends = if party.friendsOnly then 1 else 0
		local competitive = if party.competitive then 1 else 0
		parts[index] =
			`{party.size}:{friends}:{ids(party.members)}:{ids(party.kicked)}:{party.stage}:{competitive}:{party.pick}`
	end
	return table.concat(parts, ";")
end

-- The parties in an ATTR.Parties value; malformed ones are dropped.
function PartyRules.decode(value: unknown): { Party }
	local parties = {}
	if type(value) ~= "string" or value == "" then
		return parties
	end
	for _, text in string.split(value, ";") do
		local fields = string.split(text, ":")
		local size = tonumber(fields[1])
		local members = decodeIds(fields[3] or "")
		local stage = tonumber(fields[5])
		local pick = tonumber(fields[7])
		if #fields == 7 and size and #members > 0 then
			table.insert(parties, {
				members = members,
				size = math.clamp(math.floor(size), PartyRules.MIN_SIZE, PartyRules.MAX_SIZE),
				friendsOnly = fields[2] == "1",
				kicked = decodeIds(fields[4]),
				stage = if MatchRules.isStage(stage) then stage :: number else Config.DEFAULT_STAGE,
				competitive = fields[6] == "1",
				pick = if PartyRules.vipPick(pick) then pick :: number else 0,
			})
		end
	end
	return parties
end

-- The party `userId` is in, and its index, or nil.
function PartyRules.find(parties: { Party }, userId: number): (Party?, number?)
	for index, party in parties do
		if table.find(party.members, userId) then
			return party, index
		end
	end
	return nil, nil
end

return PartyRules
