--!strict
-- Survival queue on the lobby pad, then one match at a time: build and combat phases with timers and ready-up.
-- State reaches clients as attributes (MatchRules.ATTR); intents arrive through RemoteService.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MapService = require(script.Parent.MapService)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local RemoteService = require(script.Parent.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

local ATTR = MatchRules.ATTR

type Match = {
	arena: Model,
	players: { Player },
	phase: Types.MatchPhase,
	phaseEndsAt: number,
	wave: number,
	connections: { RBXScriptConnection },
}

local MatchService = {}

local state = Instance.new("Folder")
state.Name = MatchRules.STATE_FOLDER

local pad: BasePart
-- Players on the pad, in the order they stepped on.
local queue: { Player } = {}
local queueEndsAt = 0
local match: Match? = nil

local function now(): number
	return workspace:GetServerTimeNow()
end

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

local function playersOnPad(): { Player }
	local result = {}
	for _, player in Players:GetPlayers() do
		local root = getRoot(player)
		if
			root
			and player:GetAttribute(ATTR.InMatch) ~= true
			and MatchRules.isOnPad(pad.CFrame, pad.Size, root.Position, Config.QUEUE_PAD_HEIGHT)
		then
			table.insert(result, player)
		end
	end
	return result
end

-- Moves a match player's character onto the arena's PlayerSpawn markers, spread out in rows of 3.
local function placeInArena(current: Match, player: Player)
	local character = player.Character
	local index = table.find(current.players, player)
	if not character or not index then
		return
	end
	local spawns = MapService.getTagged(current.arena, "PlayerSpawn")
	local spawn = spawns[(index - 1) % #spawns + 1]
	local slot = index - 1
	character:PivotTo(spawn.CFrame * CFrame.new((slot % 3 - 1) * 4, 3, slot // 3 * 4))
end

local function refreshCounts()
	local current = match
	local ready = 0
	if current then
		for _, player in current.players do
			if player:GetAttribute(ATTR.Ready) == true then
				ready += 1
			end
		end
	end
	state:SetAttribute(ATTR.ReadyCount, ready)
	state:SetAttribute(ATTR.PlayerCount, if current then #current.players else 0)
end

local function setPhase(current: Match, phase: Types.MatchPhase, duration: number)
	current.phase = phase
	current.phaseEndsAt = now() + duration
	if phase == "Build" then
		current.wave += 1
		for _, player in current.players do
			player:SetAttribute(ATTR.Ready, false)
		end
	end
	state:SetAttribute(ATTR.Phase, phase)
	state:SetAttribute(ATTR.PhaseEndsAt, current.phaseEndsAt)
	state:SetAttribute(ATTR.Wave, current.wave)
	refreshCounts()
end

local function resetState()
	state:SetAttribute(ATTR.Phase, "Idle")
	state:SetAttribute(ATTR.PhaseEndsAt, 0)
	state:SetAttribute(ATTR.Wave, 0)
	state:SetAttribute(ATTR.WaitingCount, 0)
	refreshCounts()
end

local function startMatch(players: { Player })
	local current: Match = {
		arena = MapService.loadArena(Config.SURVIVAL_MAP, Config.ARENA_ORIGIN),
		players = players,
		phase = "Idle",
		phaseEndsAt = 0,
		wave = 0,
		connections = {},
	}
	match = current
	for _, player in players do
		player:SetAttribute(ATTR.InMatch, true)
		placeInArena(current, player)
		-- Respawns land back in the arena. Roblox moves a new character to a SpawnLocation after
		-- CharacterAdded, so wait until it is in the workspace and one frame more.
		table.insert(
			current.connections,
			player.CharacterAdded:Connect(function(character)
				character:WaitForChild("HumanoidRootPart")
				while not character:IsDescendantOf(workspace) do
					character.AncestryChanged:Wait()
				end
				task.wait()
				if match == current then
					placeInArena(current, player)
				end
			end)
		)
	end
	setPhase(current, "Build", Config.BUILD_PHASE_DURATION)
end

-- Ends the match and sends its players back to the lobby. Waves (0.1.5) call this on a win or loss.
function MatchService.endMatch()
	local current = match
	if not current then
		return
	end
	match = nil
	for _, connection in current.connections do
		connection:Disconnect()
	end
	current.arena:Destroy()
	for _, player in current.players do
		player:SetAttribute(ATTR.InMatch, nil)
		player:SetAttribute(ATTR.Ready, nil)
		if player.Parent then
			task.spawn(player.LoadCharacterAsync, player)
		end
	end
	resetState()
end

local function removePlayer(player: Player)
	local current = match
	local index = current and table.find(current.players, player)
	if not current or not index then
		return
	end
	table.remove(current.players, index)
	if #current.players == 0 then
		MatchService.endMatch()
	else
		refreshCounts()
	end
end

local function updateMatch(current: Match, time: number)
	state:SetAttribute(ATTR.WaitingCount, #queue)
	if current.phase == "Build" then
		local ready = state:GetAttribute(ATTR.ReadyCount) :: number
		if time >= current.phaseEndsAt or MatchRules.allReady(ready, #current.players) then
			setPhase(current, "Combat", Config.COMBAT_PHASE_PLACEHOLDER)
		end
	elseif current.phase == "Combat" and time >= current.phaseEndsAt then
		setPhase(current, "Build", Config.BUILD_PHASE_DURATION)
	end
end

local function updateQueue(time: number)
	if #queue == 0 then
		queueEndsAt = 0
	elseif queueEndsAt == 0 then
		queueEndsAt = time + Config.QUEUE_COUNTDOWN
	elseif time >= queueEndsAt then
		queueEndsAt = 0
		local players = {}
		for index = 1, math.min(#queue, Config.SURVIVAL_MAX_PLAYERS) do
			players[index] = queue[index]
		end
		queue = { table.unpack(queue, #players + 1) }
		startMatch(players)
	end
end

local function step()
	local time = now()
	queue = MatchRules.updateQueue(queue, playersOnPad())
	local current = match
	if current then
		updateMatch(current, time)
	else
		updateQueue(time)
	end
	pad:SetAttribute(ATTR.Busy, match ~= nil)
	pad:SetAttribute(ATTR.QueueCount, math.min(#queue, Config.SURVIVAL_MAX_PLAYERS))
	pad:SetAttribute(ATTR.QueueEndsAt, queueEndsAt)
end

function MatchService.start()
	local lobby = workspace:WaitForChild("Lobby")
	for _, tagged in CollectionService:GetTagged("QueuePad") do
		if tagged:IsA("BasePart") and tagged:IsDescendantOf(lobby) and tagged:GetAttribute("Mode") == "Survival" then
			pad = tagged
		end
	end
	assert(pad, "[MatchService] no QueuePad with Mode Survival in the lobby")

	resetState()
	state.Parent = ReplicatedStorage

	RemoteService.listen("RequestSetReady", { Validate.boolean() }, function(player, ready)
		local current = match
		if not current or current.phase ~= "Build" or not table.find(current.players, player) then
			return
		end
		player:SetAttribute(ATTR.Ready, ready :: boolean)
		refreshCounts()
	end)

	Players.PlayerRemoving:Connect(removePlayer)

	task.spawn(function()
		while true do
			step()
			task.wait(Config.MATCH_TICK)
		end
	end)
end

return MatchService
