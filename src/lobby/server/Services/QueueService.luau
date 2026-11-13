--!strict
-- Match parties on the lobby pads (PartyRules): a Survival pad per map (its Map attribute, MapRules), and Range (the
-- Testing Range). A Range
-- party with an owner of its pass in it (Products.modePass; free in private servers, test builds and Studio) gets the
-- Sandbox (every form, the spawner); one without goes as mode "Training" (the same map with only their own forms);
-- RequestBuyPass prompts that pass. A player on a pad gets the pad's PadId in the
-- player attribute PartyRules.ATTR.Pad; RequestParty creates, joins, leaves and (leader only) sizes, opens to
-- friends, kicks, starts or cancels a party there. Players off the pad leave their party (a leader hands it to the
-- next member) and, on a Survival pad, picks its stage. Starting hands the party to Teleport.toMatch. Handed-off players are skipped until they step off
-- every pad, so a teleport that does not happen (always, in Studio) cannot requeue them in a loop. While a live
-- teleport is underway they stay skipped even off the pads; one that fails for good lets them queue again.
-- On a Survival pad the leader's map progress (Common.MapProgress, EmblemRules) gates the party: a player can only
-- create one on a map they opened, which starts on their newest open stage; its stage stays at or under the
-- leader's highest open one (clamped when the lead passes on), and Start needs the leader to have it open. Anyone may join.
-- The tutorial match goes solo (`sendTutorial`): automatically once a player who never played it (TutorialFlag)
-- loads in, and from the tutorial map's pad (RequestParty "Tutorial").
-- The Weekly Challenge pad (Mode "Challenge", no Map) is a Survival queue whose matches play the week that's on when
-- the leader starts (setup.challenge, ChallengeRules): no stage to pick, open to anyone whose profile has loaded.
-- The Endless pad (Mode "Endless", no Map) is a Survival queue whose matches start a new Endless run on its first
-- leg's map (setup.endless, EndlessRules): no stage to pick, and Start needs the leader to have every map open.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local EndlessRules = require(ReplicatedStorage.Shared.EndlessRules)
local LoadoutService = require(script.Parent.LoadoutService)
local MapProgress = require(ServerScriptService.Common.MapProgress)
local Marketplace = require(ServerScriptService.Common.Marketplace)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PartyRules = require(ReplicatedStorage.Shared.PartyRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Profiles = require(ServerScriptService.Common.Profiles)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Teleport = require(ServerScriptService.Common.Teleport)
local TutorialFlag = require(ServerScriptService.Common.TutorialFlag)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

local ATTR = PartyRules.ATTR
local MAX_USER_ID = 2 ^ 53

type Entry = {
	party: PartyRules.Party,
	-- When each kicked UserId was kicked (os.clock()).
	kickedAt: { [number]: number },
}

type Queue = {
	mode: Types.MatchMode,
	-- The Weekly Challenge pad (mode Survival, map "": the week's at Start).
	challenge: boolean,
	-- The Endless pad (mode Survival, map "": the run's first leg's at Start).
	endless: boolean,
	-- The map its matches are on (a Range pad's Training parties too).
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

-- Whether `queue`'s full mode is open to `members` (UserIds): it needs no pass, or one of them owns it.
local function hasPass(queue: Queue, members: { number }): boolean
	local pass = Products.modePass(queue.mode)
	if not pass then
		return true
	end
	for _, userId in members do
		local member = Players:GetPlayerByUserId(userId)
		if member and Marketplace.ownsPass(member, pass) then
			return true
		end
	end
	return false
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
	challenge: number?,
	endless: Types.EndlessRun?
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
		endless = endless,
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

-- Finds who stands on which pad, drops party members who left theirs, ends kick bans, and shows the parties.
-- The highest stage player `userId` may lead a party to on `queue`'s map: 0 when it's closed to them or their
-- profile isn't loaded; every one off Survival. The Weekly Challenge is open to every loaded profile.
local function maxStage(queue: Queue, userId: number?): number
	if queue.mode ~= "Survival" then
		return #Config.STAGES
	end
	local leader = userId and Players:GetPlayerByUserId(userId)
	local progress = leader and MapProgress.of(leader)
	if queue.endless then
		return if progress and EndlessRules.isOpen(progress) then #Config.STAGES else 0
	end
	if queue.challenge then
		return if progress then #Config.STAGES else 0
	end
	return if progress then EmblemRules.maxStage(progress, queue.map) else 0
end

-- Lowers `party`'s stage to what its leader may pick on `queue` (never under the first).
local function clampStage(queue: Queue, party: PartyRules.Party)
	party.stage = math.min(party.stage, math.max(1, maxStage(queue, PartyRules.leader(party))))
end

-- A party is led by someone its map is open to. When the lead falls to a member it's closed to (they may join, not
-- lead: Start would do nothing), it passes to the first member who can lead; false when nobody can.
local function fixLeader(queue: Queue, party: PartyRules.Party): boolean
	for at, userId in party.members do
		if maxStage(queue, userId) > 0 then
			if at > 1 then
				table.remove(party.members, at)
				table.insert(party.members, 1, userId)
			end
			return true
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
		local top = maxStage(queue, player.UserId)
		if not entry and top > 0 then
			local party = PartyRules.new(player.UserId)
			if queue.mode == "Survival" and not queue.challenge and not queue.endless then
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
		and not queue.challenge
		and not queue.endless
		and MatchRules.isStage(userId)
		and (userId :: number) <= maxStage(queue, player.UserId)
	then
		entry.party.stage = userId :: number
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
		if maxStage(queue, player.UserId) == 0 then
			return
		end
		local mode: Types.MatchMode = if queue.mode == "Range" and not hasPass(queue, entry.party.members)
			then "Training"
			else queue.mode
		table.remove(queue.parties, index :: number)
		local party = {}
		for _, member in entry.party.members do
			local memberPlayer = Players:GetPlayerByUserId(member)
			if memberPlayer and onPad[memberPlayer] == queue then
				table.insert(party, memberPlayer)
			end
		end
		if queue.endless then
			local run = EndlessRules.new(Random.new():NextInteger(0, 2 ^ 31 - 1))
			local leg = EndlessRules.leg(run.seed, run.leg)
			handOff(party, mode, leg.map, leg.stage, nil, run)
		elseif queue.challenge then
			local week = ChallengeRules.week(os.time())
			local info = ChallengeRules.roll(week)
			handOff(party, mode, info.map, info.stage, week)
		else
			handOff(party, mode, queue.map, if mode == "Survival" then entry.party.stage else nil)
		end
	elseif action == "Cancel" then
		table.remove(queue.parties, index :: number)
	end
	show(queue)
end

function QueueService.start()
	local lobby = workspace:WaitForChild("Lobby")
	workspace:SetAttribute(Products.PRIVATE_ATTR, game.PrivateServerOwnerId ~= 0)
	for _, tagged in CollectionService:GetTagged("QueuePad") do
		local mode = tagged:GetAttribute("Mode")
		if not tagged:IsA("BasePart") or not tagged:IsDescendantOf(lobby) then
			continue
		end
		local challenge = mode == "Challenge"
		local endless = mode == "Endless"
		local map = if mode == "Range"
			then Config.RANGE_MAP
			elseif challenge or endless then ""
			else tagged:GetAttribute("Map")
		if mode == "Range" or challenge or endless or (mode == "Survival" and MapRules.isSurvival(map)) then
			local id = #queues + 1
			tagged:SetAttribute(ATTR.PadId, id)
			tagged:SetAttribute(ATTR.Parties, "")
			table.insert(queues, {
				mode = (if challenge or endless then "Survival" else mode) :: Types.MatchMode,
				challenge = mode == "Challenge",
				endless = mode == "Endless",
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
		{ Validate.oneOf({ "Sandbox", "Vip", "LoadoutPresets", "DoubleXp" }) },
		function(player, pass)
			Marketplace.promptPass(player, pass :: string)
		end
	)
	-- A player who never played the tutorial (TutorialFlag) goes straight to it; Studio only logs the teleport.
	Profiles.onLoaded(function(player)
		task.wait(Config.TUTORIAL_MATCH.sendDelay)
		if TutorialFlag.of(player) == TutorialFlag.NEW then
			print(`[QueueService] {player.Name} hasn't played the tutorial; sending them to it`)
			QueueService.sendTutorial(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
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
