--!strict
-- Match parties on the lobby pads (PartyRules): a Survival pad per map (its Map attribute, MapRules), and Range (the
-- Testing Range, whose pad LobbyMap builds only for development). RequestBuyPass prompts a pass. A player on a pad gets the pad's PadId in the
-- player attribute PartyRules.ATTR.Pad; RequestParty creates, joins, leaves and (leader only) sizes, opens to
-- friends, kicks, starts or cancels a party there. Players off the pad leave their party (a leader hands it to the
-- next member) and, on a Survival pad, picks its stage. Starting hands the party to Teleport.toMatch. Handed-off players are skipped until they step off
-- every pad, so a teleport that does not happen (always, in Studio) cannot requeue them in a loop. While a live
-- teleport is underway they stay skipped even off the pads; one that fails for good lets them queue again.
-- On a Survival pad the leader's map progress and bought maps (Common.MapProgress, EmblemRules) gate the party: a
-- player can only create one on a map they own, which starts on their newest open stage; its stage stays at or under the
-- leader's highest open one (clamped when the lead passes on), and Start needs the leader to have it open. Anyone may join.
-- The tutorial match goes solo (`sendTutorial`): automatically once a player who never played it (TutorialFlag)
-- loads in, and from the tutorial map's pad (RequestParty "Tutorial").
-- The Daily and Weekly Challenge pads (Mode "Daily" or "Weekly", no Map) are Survival queues whose matches play the
-- day's or week's run that's on when the leader starts (setup.challenge, ChallengeRules): no stage to pick, open to
-- anyone whose profile has loaded.
-- A map pad's leader picks the run's kind ("Kind": Casual, the default, or Competitive; MatchRules.kindOf),
-- noted in the setup (`competitive`); a Challenge is always Competitive.
-- The VIP pad (Mode "Vip", in the VIP lounge; Config.VIP_PAD) holds every mode: a party there plays its pick
-- (PartyRules.VIP_PICKS, "Pick"), gated like that mode's own pad, and only a VIP pass owner may lead one. Its leader
-- invites lobby players ("Invite"): the invite waits in their PartyRules.ATTR.Invite for Config.VIP_PAD.inviteFor
-- seconds, and RequestAcceptInvite moves them onto the pad into the party (counted on the pad for ARRIVE seconds
-- while their move lands).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local LoadoutService = require(script.Parent.LoadoutService)
local MapProgress = require(ServerScriptService.Common.MapProgress)
local Marketplace = require(ServerScriptService.Common.Marketplace)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PartyRules = require(ReplicatedStorage.Shared.PartyRules)
local Profiles = require(ServerScriptService.Common.Profiles)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Teleport = require(ServerScriptService.Common.Teleport)
local TutorialFlag = require(ServerScriptService.Common.TutorialFlag)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

local ATTR = PartyRules.ATTR
local MAX_USER_ID = 2 ^ 53
-- Seconds an invited player counts as on the VIP pad while the move onto it lands.
local ARRIVE = 3

type Entry = {
	party: PartyRules.Party,
	-- When each kicked UserId was kicked (os.clock()).
	kickedAt: { [number]: number },
}

type Queue = {
	mode: Types.MatchMode,
	-- A Challenge pad's kind (mode Survival, map "": the day's or week's at Start); nil on others.
	challenge: Types.ChallengeKind?,
	-- The VIP pad (mode Survival, map ""): each party plays its pick (PartyRules.VIP_PICKS).
	vip: boolean,
	-- The map its matches are on.
	map: string,
	pad: BasePart,
	id: number,
	parties: { Entry },
	-- The last ATTR.Parties written.
	shown: string,
}

local QueueService = {}

local queues: { Queue } = {}
-- The queue whose pad each player stood on at the last step (eligible players only).
local onPad: { [Player]: Queue } = {}
local handedOff: { [Player]: true } = {}
-- Each invited player's waiting VIP invite: who sent it, to which queue, until when (server time).
type Invite = { leader: Player, queue: Queue, expires: number }
local invites: { [Player]: Invite } = {}
-- When each leader last invited each UserId (os.clock()), for Config.VIP_PAD.reinvite.
local invitedAt: { [Player]: { [number]: number } } = {}
-- Players moved onto the VIP pad by an invite: the queue and when (os.clock()), counted on it for ARRIVE seconds.
local arriving: { [Player]: { queue: Queue, at: number } } = {}
-- Handed-off players whose live teleport started and has not failed: os.clock() when it started. One still here
-- after TELEPORT_STUCK failed without Roblox saying so, and may queue again once off the pad.
local teleporting: { [Player]: number } = {}
local TELEPORT_STUCK = 60
-- Player attribute (boolean) true while their match teleport is under way, for the client's "Joining match" notice.
QueueService.JOINING_ATTR = "JoiningMatch"

local function setTeleporting(player: Player, at: number?)
	if at then
		teleporting[player] = at
	else
		teleporting[player] = nil
	end
	if player.Parent then
		player:SetAttribute(QueueService.JOINING_ATTR, at ~= nil)
	end
end
-- Whether each player is friends with a UserId, asked once.
local friends: { [Player]: { [number]: boolean } } = {}

-- The root part of a living character, or nil.
local function getRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function isFriend(player: Player, userId: number): boolean
	local known = friends[player]
	if not known then
		known = {}
		friends[player] = known
	end
	local cached = known[userId]
	if cached == nil then
		local ok, result = pcall(player.IsFriendsWithAsync, player, userId)
		cached = ok and result == true
		if ok then
			-- A failed lookup isn't remembered: the next try asks again.
			known[userId] = cached
		end
	end
	return cached
end

-- The party entry `player` is in, with its queue and index there.
local function findEntry(player: Player): (Entry?, Queue?, number?)
	for _, queue in queues do
		for index, entry in queue.parties do
			if table.find(entry.party.members, player.UserId) then
				return entry, queue, index
			end
		end
	end
	return nil, nil, nil
end

local function show(queue: Queue)
	local parties = table.create(#queue.parties)
	for index, entry in queue.parties do
		parties[index] = entry.party
	end
	local value = PartyRules.encode(parties)
	if value ~= queue.shown then
		queue.shown = value
		queue.pad:SetAttribute(ATTR.Parties, value)
	end
end

local function handOff(
	party: { Player },
	mode: Types.MatchMode,
	map: string,
	stage: number?,
	challenge: Types.ChallengeRef?,
	competitive: boolean?
)
	local userIds = {}
	local weapons: { [string]: Types.WeaponId } = {}
	local traps: { [string]: { Types.DefenseId } } = {}
	for i, player in party do
		userIds[i] = player.UserId
		weapons[tostring(player.UserId)] = LoadoutService.getWeapon(player)
		traps[tostring(player.UserId)] = LoadoutService.getTraps(player)
		handedOff[player] = true
		setTeleporting(player, os.clock())
		onPad[player] = nil
		player:SetAttribute(ATTR.Pad, 0)
	end
	local setup: Types.MatchSetup = {
		mode = mode,
		map = map,
		party = userIds,
		weapons = weapons,
		traps = traps,
		stage = stage,
		challenge = challenge,
		competitive = if mode == "Survival" and (competitive or challenge ~= nil) then true else nil,
	}
	task.spawn(function()
		if not Teleport.toMatch(party, setup) then
			for _, player in party do
				setTeleporting(player, nil)
			end
		end
	end)
end

-- Sends `player` alone to the tutorial match (TutorialRules), unless a teleport of theirs is already under way.
function QueueService.sendTutorial(player: Player)
	if teleporting[player] or player.Parent == nil then
		return
	end
	handOff({ player }, "Tutorial", Config.TUTORIAL_MATCH.map, nil)
end

-- What a party on `queue` plays: the pad's own mode, or on the VIP pad the party's pick (`pick`, or the party's).
type Play = { challenge: Types.ChallengeKind?, map: string }
local function playOf(queue: Queue, party: PartyRules.Party?, pick: number?): Play
	if not queue.vip then
		return { challenge = queue.challenge, map = queue.map }
	end
	local chosen = PartyRules.vipPick(pick or (party and party.pick))
	return {
		challenge = if chosen and chosen.mode ~= "Survival" then chosen.mode :: Types.ChallengeKind else nil,
		map = if chosen and chosen.map then chosen.map else "",
	}
end

-- The highest stage player `userId` may lead `party` (nil: a new one) to on `queue` (with VIP pick `pick` in place
-- of the party's): 0 when it's closed to them or their profile isn't loaded; every one off Survival. A Challenge is
-- open to every loaded profile. Only a VIP leads on the VIP pad.
local function maxStage(queue: Queue, party: PartyRules.Party?, userId: number?, pick: number?): number
	if queue.mode ~= "Survival" then
		return #Config.STAGES
	end
	local leader = userId and Players:GetPlayerByUserId(userId)
	local progress = leader and MapProgress.of(leader)
	local owned = leader and MapProgress.owned(leader)
	local play = playOf(queue, party, pick)
	if not leader or not progress or not owned then
		return 0
	elseif
		queue.vip
		and (not Marketplace.ownsPass(leader, "Vip") or not PartyRules.vipPick(pick or (party and party.pick)))
	then
		return 0
	elseif play.challenge then
		return #Config.STAGES
	end
	return EmblemRules.maxStage(progress, owned, play.map)
end

-- Lowers `party`'s stage to what its leader may pick on `queue` (never under the first).
local function clampStage(queue: Queue, party: PartyRules.Party)
	party.stage = math.min(party.stage, math.max(1, maxStage(queue, party, PartyRules.leader(party))))
end

-- A party is led by someone its map is open to. When the lead falls to a member it's closed to (they may join, not
-- lead: Start would do nothing), it passes to the first member who can lead; false when nobody can. On the VIP pad,
-- when nobody can lead its mode, the first VIP member takes it with the first mode open to them (as on Create).
local function fixLeader(queue: Queue, party: PartyRules.Party): boolean
	local function lead(at: number, userId: number)
		if at > 1 then
			table.remove(party.members, at)
			table.insert(party.members, 1, userId)
		end
	end
	for at, userId in party.members do
		if maxStage(queue, party, userId) > 0 then
			lead(at, userId)
			return true
		end
	end
	if queue.vip then
		for at, userId in party.members do
			for pick in PartyRules.VIP_PICKS do
				if maxStage(queue, party, userId, pick) > 0 then
					party.pick = pick
					lead(at, userId)
					clampStage(queue, party)
					return true
				end
			end
		end
	end
	return false
end

local function step()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local root = getRoot(player)
		local on: Queue? = nil
		for _, queue in queues do
			local pad = queue.pad
			if root and MatchRules.isOnPad(pad.CFrame, pad.Size, root.Position, Config.QUEUE_PAD_HEIGHT) then
				on = queue
				break
			end
		end
		local arrival = arriving[player]
		if arrival and (on == arrival.queue or now - arrival.at >= ARRIVE) then
			arriving[player] = nil
		elseif arrival and not on then
			on = arrival.queue
		end
		local started = teleporting[player]
		if started and now - started >= TELEPORT_STUCK then
			setTeleporting(player, nil)
		end
		if not on and not teleporting[player] then
			handedOff[player] = nil
		end
		local eligible = if on and not handedOff[player] then on else nil
		if eligible then
			onPad[player] = eligible
		else
			onPad[player] = nil
		end
		local id = if eligible then eligible.id else 0
		if player:GetAttribute(ATTR.Pad) ~= id then
			player:SetAttribute(ATTR.Pad, id)
		end
	end
	for _, queue in queues do
		for index = #queue.parties, 1, -1 do
			local entry = queue.parties[index]
			local members = entry.party.members
			for at = #members, 1, -1 do
				local player = Players:GetPlayerByUserId(members[at])
				if not player or onPad[player] ~= queue then
					table.remove(members, at)
				end
			end
			for userId, kickedAt in entry.kickedAt do
				if now - kickedAt >= Config.PARTY.kickBan then
					entry.kickedAt[userId] = nil
					table.remove(entry.party.kicked, table.find(entry.party.kicked, userId) :: number)
				end
			end
			if #members == 0 or not fixLeader(queue, entry.party) then
				table.remove(queue.parties, index)
			else
				clampStage(queue, entry.party)
			end
		end
		show(queue)
	end
	-- Invites run out.
	local serverNow = workspace:GetServerTimeNow()
	for invited, waiting in invites do
		if serverNow >= waiting.expires or invited.Parent == nil then
			invites[invited] = nil
			if invited.Parent then
				invited:SetAttribute(ATTR.Invite, nil)
			end
		end
	end
end

-- `leader` (leading a party on the VIP pad `queue`) invites the lobby player `userId`, unless they're in a party,
-- on their way to a match, invited by this leader too recently, or the party is full.
local function invite(leader: Player, queue: Queue, entry: Entry, userId: number)
	local target = Players:GetPlayerByUserId(userId)
	local now = os.clock()
	local sent = invitedAt[leader]
	if not sent then
		sent = {}
		invitedAt[leader] = sent
	end
	if
		not target
		or target == leader
		or findEntry(target)
		or handedOff[target]
		or teleporting[target]
		or PartyRules.problem(entry.party, userId, true) ~= nil
		or now - (sent[userId] or -math.huge) < Config.VIP_PAD.reinvite
	then
		return
	end
	sent[userId] = now
	local expires = workspace:GetServerTimeNow() + Config.VIP_PAD.inviteFor
	invites[target] = { leader = leader, queue = queue, expires = expires }
	target:SetAttribute(ATTR.Invite, `{leader.UserId},{expires}`)
end

-- A friend who joined through a party member's Roblox invite (PartyCard: SocialService, launch data
-- PartyRules.inviteData) is invited into that member's party on arrival, as a VIP invite is. Returns true when the
-- invite was sent.
local function inviteArrival(player: Player): boolean
	local ok, joinData = pcall(player.GetJoinData, player)
	local inviterId = PartyRules.inviterOf(if ok and type(joinData) == "table" then joinData.LaunchData else nil)
	local inviter = inviterId and Players:GetPlayerByUserId(inviterId)
	-- (Not one `if` expression: it gives one value, which left `queue` nil.)
	local entry, queue = nil, nil
	if inviter then
		entry, queue = findEntry(inviter)
	end
	local leader = entry and Players:GetPlayerByUserId(PartyRules.leader(entry.party))
	if not entry or not queue or not leader then
		return false
	end
	invite(leader, queue, entry, player.UserId)
	return invites[player] ~= nil
end

-- `player` takes their waiting VIP invite: onto the pad and into the party, if it's still open to them.
local function accept(player: Player)
	local waiting = invites[player]
	invites[player] = nil
	player:SetAttribute(ATTR.Invite, nil)
	if not waiting or workspace:GetServerTimeNow() >= waiting.expires or findEntry(player) then
		return
	elseif handedOff[player] or teleporting[player] then
		return
	end
	local entry, queue = findEntry(waiting.leader)
	local root = getRoot(player)
	local character = player.Character
	if
		not entry
		or queue ~= waiting.queue
		or PartyRules.leader(entry.party) ~= waiting.leader.UserId
		or PartyRules.problem(entry.party, player.UserId, true) ~= nil
		or not root
		or not character
	then
		return
	end
	local pad = waiting.queue.pad
	local spread = math.max(pad.Size.X / 2 - 2, 0)
	local random = Random.new()
	local spot = pad.CFrame
		* CFrame.new(random:NextNumber(-spread, spread), pad.Size.Y / 2 + 3, random:NextNumber(-spread, spread))
	-- Off any seat first: a character welded to one would bring it along (or be pulled back to it).
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if humanoid and seat then
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		humanoid.Sit = false
	end
	character:PivotTo(CFrame.new(spot.Position) * root.CFrame.Rotation)
	arriving[player] = { queue = waiting.queue, at = os.clock() }
	onPad[player] = waiting.queue
	player:SetAttribute(ATTR.Pad, waiting.queue.id)
	table.insert(entry.party.members, player.UserId)
	show(waiting.queue)
end

local function request(player: Player, action: PartyRules.Action, userId: number?)
	local queue = onPad[player]
	if not queue then
		return
	end
	local entry, at, index = findEntry(player)
	if action == "Tutorial" then
		if not entry and queue.map == Config.TUTORIAL_MATCH.map then
			QueueService.sendTutorial(player)
		end
		return
	elseif action == "Create" then
		if entry then
			return
		end
		local party = PartyRules.new(player.UserId)
		if queue.vip then
			-- The first mode open to them.
			for pick in PartyRules.VIP_PICKS do
				if maxStage(queue, party, player.UserId, pick) > 0 then
					party.pick = pick
					break
				end
			end
		end
		local top = maxStage(queue, party, player.UserId)
		local play = playOf(queue, party)
		if top > 0 then
			if queue.mode == "Survival" and not play.challenge then
				party.stage = top
			end
			table.insert(queue.parties, { party = party, kickedAt = {} })
		end
	elseif action == "Join" then
		if entry or not userId then
			return
		end
		for _, other in queue.parties do
			local leader = PartyRules.leader(other.party)
			if leader == userId then
				local friend = other.party.friendsOnly and isFriend(player, leader)
				-- The friend check may yield: check the party again after it.
				if
					onPad[player] == queue
					and not findEntry(player)
					and table.find(queue.parties, other) ~= nil
					and PartyRules.leader(other.party) == userId
					and PartyRules.problem(other.party, player.UserId, friend) == nil
				then
					table.insert(other.party.members, player.UserId)
				end
				break
			end
		end
	elseif not entry or at ~= queue then
		return
	elseif action == "Leave" then
		table.remove(entry.party.members, table.find(entry.party.members, player.UserId) :: number)
		if #entry.party.members == 0 or not fixLeader(queue, entry.party) then
			table.remove(queue.parties, index :: number)
		end
	elseif PartyRules.leader(entry.party) ~= player.UserId then
		return
	elseif action == "Size" and userId then
		entry.party.size = PartyRules.clampSize(entry.party, userId)
	elseif
		action == "Stage"
		and queue.mode == "Survival"
		and not playOf(queue, entry.party).challenge
		and MatchRules.isStage(userId)
		and (userId :: number) <= maxStage(queue, entry.party, player.UserId)
	then
		entry.party.stage = userId :: number
	elseif action == "Kind" and userId and queue.mode == "Survival" and not playOf(queue, entry.party).challenge then
		entry.party.competitive = userId == 1
	elseif action == "Pick" and queue.vip and userId and PartyRules.vipPick(userId) then
		local top = maxStage(queue, entry.party, player.UserId, userId)
		if top > 0 and entry.party.pick ~= userId then
			entry.party.pick = userId
			local play = playOf(queue, entry.party)
			entry.party.stage = if play.challenge then Config.DEFAULT_STAGE else top
		end
	elseif action == "Invite" and queue.vip and userId then
		invite(player, queue, entry, userId)
	elseif action == "Friends" and userId then
		entry.party.friendsOnly = userId == 1
	elseif action == "Kick" and userId and userId ~= player.UserId then
		local member = table.find(entry.party.members, userId)
		if member then
			table.remove(entry.party.members, member)
			if not table.find(entry.party.kicked, userId) then
				table.insert(entry.party.kicked, userId)
			end
			entry.kickedAt[userId] = os.clock()
		end
	elseif action == "Start" then
		clampStage(queue, entry.party)
		if maxStage(queue, entry.party, player.UserId) == 0 then
			return
		end
		local play = playOf(queue, entry.party)
		local mode: Types.MatchMode = queue.mode
		table.remove(queue.parties, index :: number)
		local party = {}
		for _, member in entry.party.members do
			local memberPlayer = Players:GetPlayerByUserId(member)
			if memberPlayer and onPad[memberPlayer] == queue then
				table.insert(party, memberPlayer)
			end
		end
		if play.challenge then
			local period = ChallengeRules.period(play.challenge, os.time())
			local info = ChallengeRules.roll(play.challenge, period)
			handOff(party, mode, info.map, info.stage, { kind = play.challenge, period = period })
		else
			handOff(
				party,
				mode,
				play.map,
				if mode == "Survival" then entry.party.stage else nil,
				nil,
				mode == "Survival" and entry.party.competitive
			)
		end
	elseif action == "Cancel" then
		table.remove(queue.parties, index :: number)
	end
	show(queue)
end

function QueueService.start()
	local lobby = workspace:WaitForChild("Lobby")
	for _, tagged in CollectionService:GetTagged("QueuePad") do
		local mode = tagged:GetAttribute("Mode")
		if not tagged:IsA("BasePart") or not tagged:IsDescendantOf(lobby) then
			continue
		end
		local challenge = ChallengeRules.isKind(mode)
		local vip = mode == "Vip"
		local map = if mode == "Range"
			then Config.RANGE_MAP
			elseif challenge or vip then ""
			else tagged:GetAttribute("Map")
		if mode == "Range" or challenge or vip or (mode == "Survival" and MapRules.isSurvival(map)) then
			local id = #queues + 1
			tagged:SetAttribute(ATTR.PadId, id)
			tagged:SetAttribute(ATTR.Parties, "")
			table.insert(queues, {
				mode = (if challenge or vip then "Survival" else mode) :: Types.MatchMode,
				challenge = if challenge then mode :: Types.ChallengeKind else nil,
				vip = mode == "Vip",
				map = map :: string,
				pad = tagged,
				id = id,
				parties = {},
				shown = "",
			})
		else
			warn(`[QueueService] {tagged:GetFullName()}: no mode {mode} pad on map {map}`)
		end
	end
	local survival = false
	for _, queue in queues do
		survival = survival or queue.mode == "Survival"
	end
	assert(survival, "[QueueService] no QueuePad with Mode Survival in the lobby")

	RemoteService.listen(
		"RequestParty",
		{ Validate.oneOf(PartyRules.ACTIONS), Validate.optional(Validate.integer(0, MAX_USER_ID)) },
		function(player, action, userId)
			request(player, action :: PartyRules.Action, userId :: number?)
		end
	)
	-- From the Shop's Passes tab (ShopMenu), a mode's pad, the VIP lounge gate and the loadout menu.
	RemoteService.listen(
		"RequestBuyPass",
		{ Validate.oneOf({ "Vip", "LoadoutPresets", "AllWeapons", "AllTraps", "AllMaps" }) },
		function(player, pass)
			Marketplace.promptPass(player, pass :: string)
		end
	)
	-- A player who never played the tutorial (TutorialFlag) goes straight to it; Studio only logs the teleport.
	-- One who came through a friend's party invite is asked first: the tutorial waits until they answer, and is
	-- skipped this visit if they joined the party.
	Profiles.onLoaded(function(player)
		if inviteArrival(player) then
			while invites[player] and player.Parent do
				task.wait(1)
			end
			if findEntry(player) then
				return
			end
		end
		task.wait(Config.TUTORIAL_MATCH.sendDelay)
		if TutorialFlag.of(player) == TutorialFlag.NEW and not findEntry(player) then
			print(`[QueueService] {player.Name} hasn't played the tutorial; sending them to it`)
			QueueService.sendTutorial(player)
		end
	end)
	RemoteService.listen("RequestAcceptInvite", {}, accept)
	Players.PlayerRemoving:Connect(function(player)
		invites[player] = nil
		invitedAt[player] = nil
		arriving[player] = nil
		handedOff[player] = nil
		teleporting[player] = nil
		onPad[player] = nil
		friends[player] = nil
	end)
	Teleport.onFailed(function(player)
		handedOff[player] = nil
		setTeleporting(player, nil)
	end)

	task.spawn(function()
		while true do
			step()
			task.wait(Config.MATCH_TICK)
		end
	end)
end

return QueueService
