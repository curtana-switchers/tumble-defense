--!strict
-- Lobby parties on the queue pads (QueueService), pure logic. A player standing on a pad may create a party or
-- join an open one there; the leader (who created it, or the next member if they leave) sets its size and (on a
-- Survival pad) its difficulty, makes it friends only, kicks members (who can't rejoin it for Config.PARTY.kickBan seconds), cancels it or starts the
-- match. Leaving the pad leaves the party. The server mirrors each pad's parties in the pad attribute
-- ATTR.Parties and each player's pad (its ATTR.PadId, 0 for none) in the player attribute ATTR.Pad.
local Config = require(script.Parent.Config)
local MapRules = require(script.Parent.MapRules)
local Types = require(script.Parent.Types)

export type Party = {
	-- Members' UserIds, the leader first.
	members: { number },
	size: number,
	friendsOnly: boolean,
	-- UserIds kicked and still kept out.
	kicked: { number },
	-- The difficulty its Survival match plays (Config.DIFFICULTIES).
	difficulty: Types.Difficulty,
}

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
	| "Difficulty"
	| "Tutorial"

local PartyRules = {}

PartyRules.ATTR = table.freeze({
	-- Pad: the pad's number, set by the server.
	PadId = "PadId",
	-- Pad: its parties (PartyRules.encode).
	Parties = "Parties",
	-- Player: the PadId of the pad they stand on and may queue from (0 for none).
	Pad = "PartyPad",
})

PartyRules.ACTIONS = table.freeze(
	{ "Create", "Join", "Leave", "Size", "Friends", "Kick", "Start", "Cancel", "Difficulty", "Tutorial" } :: { string }
)
PartyRules.MIN_SIZE = 1
PartyRules.MAX_SIZE = Config.SURVIVAL_MAX_PLAYERS

function PartyRules.new(leader: number): Party
	return {
		members = { leader },
		size = PartyRules.MAX_SIZE,
		friendsOnly = false,
		kicked = {},
		difficulty = Config.DEFAULT_DIFFICULTY :: Types.Difficulty,
	}
end

-- The difficulty at `index` of Config.DIFFICULTIES (the "Difficulty" action's value), or nil.
function PartyRules.difficultyAt(index: unknown): Types.Difficulty?
	local info = if type(index) == "number" then Config.DIFFICULTIES[index] else nil
	return if info then info.id else nil
end

-- Where difficulty `id` stands in Config.DIFFICULTIES (0 when it isn't one).
function PartyRules.difficultyIndex(id: unknown): number
	for index, info in Config.DIFFICULTIES do
		if info.id == id then
			return index
		end
	end
	return 0
end

-- A pad's mode as players read it: "TESTING RANGE" for mode "Range", its map's title for "Survival" (the pad's Map
-- attribute, MapRules), else the mode in capitals.
function PartyRules.modeTitle(mode: unknown, map: unknown): string
	local info = MapRules.get(map)
	return if mode == "Range"
		then "TESTING RANGE"
		elseif mode == "Survival" and info then info.title
		else string.upper(tostring(mode))
end

function PartyRules.leader(party: Party): number
	return party.members[1]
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

-- The ATTR.Parties value: "size:friends:members:kicked:difficulty" per party (difficulty by its
-- Config.DIFFICULTIES index), joined by ";" (ids by ".").
function PartyRules.encode(parties: { Party }): string
	local parts = table.create(#parties)
	for index, party in parties do
		local friends = if party.friendsOnly then 1 else 0
		local difficulty = PartyRules.difficultyIndex(party.difficulty)
		parts[index] = `{party.size}:{friends}:{ids(party.members)}:{ids(party.kicked)}:{difficulty}`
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
		if #fields == 5 and size and #members > 0 then
			table.insert(parties, {
				members = members,
				size = math.clamp(math.floor(size), PartyRules.MIN_SIZE, PartyRules.MAX_SIZE),
				friendsOnly = fields[2] == "1",
				kicked = decodeIds(fields[4]),
				difficulty = (
						PartyRules.difficultyAt(tonumber(fields[5])) or Config.DEFAULT_DIFFICULTY
					) :: Types.Difficulty,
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
