--!strict
-- Runs this server's one match for a party in an arena: build and combat phases with timers and ready-up,
-- the Core's HP, and the waves each combat phase sends (EnemyService). Clearing the last wave wins; the Core
-- falling loses. Either way the end screen shows, then everyone goes back to the lobby.
-- The match starts when the first party member arrives; others join as they arrive.
-- State reaches clients as attributes (MatchRules.ATTR); intents arrive through RemoteService.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local EnemyService = require(script.Parent.EnemyService)
local MapService = require(script.Parent.MapService)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Teleport = require(ServerScriptService.Common.Teleport)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WaveRules = require(ReplicatedStorage.Shared.WaveRules)

local ATTR = MatchRules.ATTR

type Match = {
	setup: Types.MatchSetup,
	arena: Model,
	players: { Player },
	phase: Types.MatchPhase,
	phaseEndsAt: number,
	waves: { Types.Wave },
	wave: number,
	coreHp: number,
	-- This combat phase's spawns, the next one to spawn, and when the phase started.
	spawns: { Types.WaveSpawn },
	nextSpawn: number,
	combatStartedAt: number,
	connections: { [Player]: RBXScriptConnection },
}

local MatchService = {}

local state = Instance.new("Folder")
state.Name = MatchRules.STATE_FOLDER

local match: Match

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Moves a match player's character onto the arena's PlayerSpawn markers, spread out in rows of 3.
local function placeInArena(player: Player)
	local character = player.Character
	local index = table.find(match.players, player)
	if not character or not index then
		return
	end
	local spawns = MapService.getTagged(match.arena, "PlayerSpawn")
	local spawn = spawns[(index - 1) % #spawns + 1]
	local slot = index - 1
	character:PivotTo(spawn.CFrame * CFrame.new((slot % 3 - 1) * 4, 3, slot // 3 * 4))
end

-- Roblox moves a new character to a SpawnLocation after CharacterAdded, so wait until it is in the
-- workspace and one frame more before placing it.
local function placeCharacter(player: Player, character: Model)
	character:WaitForChild("HumanoidRootPart")
	while not character:IsDescendantOf(workspace) do
		character.AncestryChanged:Wait()
	end
	task.wait()
	if player.Character == character then
		placeInArena(player)
	end
end

local function refreshCounts()
	local ready = 0
	for _, player in match.players do
		if player:GetAttribute(ATTR.Ready) == true then
			ready += 1
		end
	end
	state:SetAttribute(ATTR.ReadyCount, ready)
	state:SetAttribute(ATTR.PlayerCount, #match.players)
end

local function setPhase(phase: Types.MatchPhase, duration: number)
	match.phase = phase
	match.phaseEndsAt = if duration > 0 then now() + duration else 0
	if phase == "Build" then
		match.wave += 1
		for _, player in match.players do
			player:SetAttribute(ATTR.Ready, false)
		end
	elseif phase == "Combat" then
		match.spawns = WaveRules.schedule(match.waves[match.wave])
		match.nextSpawn = 1
		match.combatStartedAt = now()
		state:SetAttribute(ATTR.EnemiesLeft, #match.spawns)
	end
	state:SetAttribute(ATTR.Phase, phase)
	state:SetAttribute(ATTR.PhaseEndsAt, match.phaseEndsAt)
	state:SetAttribute(ATTR.Wave, match.wave)
	refreshCounts()
end

-- Ends the match. With a result, players see the end screen for Config.END_SCREEN_DURATION and then go
-- back to the lobby. `result` is nil when everyone left.
function MatchService.endMatch(result: Types.MatchResult?)
	if match.phase == "Ended" then
		return
	end
	print(`[MatchService] match ended: {result or "abandoned"} on wave {match.wave}`)
	state:SetAttribute(ATTR.Result, result)
	EnemyService.clear()
	for _, player in match.players do
		player:SetAttribute(ATTR.Ready, nil)
	end
	setPhase("Ended", if result then Config.END_SCREEN_DURATION else 0)
	if not result then
		return
	end
	task.delay(Config.END_SCREEN_DURATION, function()
		for _, connection in match.connections do
			connection:Disconnect()
		end
		table.clear(match.connections)
		for _, player in match.players do
			player:SetAttribute(ATTR.InMatch, nil)
		end
		if #match.players > 0 then
			Teleport.toLobby(match.players)
		end
	end)
end

local function addPlayer(player: Player)
	if match.phase == "Ended" or table.find(match.players, player) then
		return
	end
	if not MatchRules.isInParty(match.setup.party, player.UserId) then
		warn(`[MatchService] {player.Name} is not in this match's party`)
		return
	end
	table.insert(match.players, player)
	player:SetAttribute(ATTR.InMatch, true)
	match.connections[player] = player.CharacterAdded:Connect(function(character)
		placeCharacter(player, character)
	end)
	if player.Character then
		task.spawn(placeCharacter, player, player.Character)
	end
	if match.phase == "Idle" then
		setPhase("Build", Config.BUILD_PHASE_DURATION)
	else
		player:SetAttribute(ATTR.Ready, false)
		refreshCounts()
	end
end

local function removePlayer(player: Player)
	local index = table.find(match.players, player)
	if not index then
		return
	end
	table.remove(match.players, index)
	local connection = match.connections[player]
	if connection then
		connection:Disconnect()
		match.connections[player] = nil
	end
	if #match.players == 0 then
		MatchService.endMatch()
	else
		refreshCounts()
	end
end

local function onReachedCore(damage: number)
	if match.phase ~= "Combat" then
		return
	end
	match.coreHp = math.max(0, match.coreHp - damage)
	state:SetAttribute(ATTR.CoreHp, match.coreHp)
	if match.coreHp == 0 then
		MatchService.endMatch("Lost")
	end
end

local function step()
	local time = now()
	if match.phase == "Build" then
		local ready = state:GetAttribute(ATTR.ReadyCount) :: number
		if time >= match.phaseEndsAt or MatchRules.allReady(ready, #match.players) then
			setPhase("Combat", 0)
		end
	elseif match.phase == "Combat" then
		local spawns = match.spawns
		while match.nextSpawn <= #spawns and time >= match.combatStartedAt + spawns[match.nextSpawn].at do
			EnemyService.spawn(spawns[match.nextSpawn].kind)
			match.nextSpawn += 1
		end
		local left = #spawns - match.nextSpawn + 1 + EnemyService.count()
		state:SetAttribute(ATTR.EnemiesLeft, left)
		if left == 0 then
			if match.wave >= #match.waves then
				MatchService.endMatch("Won")
			else
				setPhase("Build", Config.BUILD_PHASE_DURATION)
			end
		end
	end
end

-- Loads the setup's arena and runs its match. Call once.
function MatchService.start(setup: Types.MatchSetup)
	local waves = Config.SURVIVAL_WAVES[setup.map]
	assert(waves and #waves > 0, `No Survival waves for map {setup.map}`)
	match = {
		setup = setup,
		arena = MapService.loadArena(setup.map, Config.ARENA_ORIGIN),
		players = {},
		phase = "Idle",
		phaseEndsAt = 0,
		waves = waves,
		wave = 0,
		coreHp = Config.CORE_MAX_HP,
		spawns = {},
		nextSpawn = 1,
		combatStartedAt = 0,
		connections = {},
	}
	setPhase("Idle", 0)
	state:SetAttribute(ATTR.CoreHp, match.coreHp)
	state:SetAttribute(ATTR.CoreMaxHp, Config.CORE_MAX_HP)
	state:SetAttribute(ATTR.WaveCount, #waves)
	state:SetAttribute(ATTR.EnemiesLeft, 0)
	local min, max = MapService.getBounds(match.arena)
	EnemyService.start(MapService.getPath(match.arena), MapService.getPits(match.arena), min, max, onReachedCore)
	state.Parent = ReplicatedStorage

	RemoteService.listen("RequestSetReady", { Validate.boolean() }, function(player, ready)
		if match.phase ~= "Build" or not table.find(match.players, player) then
			return
		end
		player:SetAttribute(ATTR.Ready, ready :: boolean)
		refreshCounts()
	end)

	Players.PlayerAdded:Connect(addPlayer)
	Players.PlayerRemoving:Connect(removePlayer)
	for _, player in Players:GetPlayers() do
		addPlayer(player)
	end

	task.spawn(function()
		while true do
			step()
			task.wait(Config.MATCH_TICK)
		end
	end)
end

return MatchService
