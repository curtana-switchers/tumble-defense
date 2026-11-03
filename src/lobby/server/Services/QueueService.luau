--!strict
-- Match queues on the lobby pads, one per pad Mode: Survival, and Range (the test range), which only private
-- servers (and Studio) keep; elsewhere its pad is removed. When a pad's countdown ends, its party goes to
-- Teleport.toMatch. Handed-off players are skipped until they step off every pad, so a teleport that does not
-- happen (always, in Studio) cannot requeue them in a loop. While a live teleport is underway they stay skipped
-- even off the pads; one that fails for good lets them queue again.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local LoadoutService = require(script.Parent.LoadoutService)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Teleport = require(ServerScriptService.Common.Teleport)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = MatchRules.ATTR
local MAPS: { [Types.MatchMode]: string } = { Survival = Config.SURVIVAL_MAP, Range = Config.RANGE_MAP }

type Queue = {
	mode: Types.MatchMode,
	pad: BasePart,
	-- Players on the pad, in the order they stepped on.
	players: { Player },
	endsAt: number,
}

local QueueService = {}

local queues: { Queue } = {}
local handedOff: { [Player]: true } = {}
-- Handed-off players whose live teleport started and has not failed.
local teleporting: { [Player]: true } = {}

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

-- Players on each pad who may queue, by pad. Forgets hand-offs for players off every pad.
local function eligibleOnPads(): { [BasePart]: { Player } }
	local result: { [BasePart]: { Player } } = {}
	for _, queue in queues do
		result[queue.pad] = {}
	end
	for _, player in Players:GetPlayers() do
		local root = getRoot(player)
		local on: BasePart? = nil
		for _, queue in queues do
			local pad = queue.pad
			if root and MatchRules.isOnPad(pad.CFrame, pad.Size, root.Position, Config.QUEUE_PAD_HEIGHT) then
				on = pad
				break
			end
		end
		if not on then
			if not teleporting[player] then
				handedOff[player] = nil
			end
		elseif not handedOff[player] then
			table.insert(result[on], player)
		end
	end
	return result
end

local function handOff(party: { Player }, mode: Types.MatchMode)
	local userIds = {}
	local weapons: { [string]: Types.WeaponId } = {}
	local traps: { [string]: { Types.DefenseId } } = {}
	for i, player in party do
		userIds[i] = player.UserId
		weapons[tostring(player.UserId)] = LoadoutService.getWeapon(player)
		traps[tostring(player.UserId)] = LoadoutService.getTraps(player)
		handedOff[player] = true
		teleporting[player] = true
	end
	local setup: Types.MatchSetup = { mode = mode, map = MAPS[mode], party = userIds, weapons = weapons, traps = traps }
	task.spawn(function()
		if not Teleport.toMatch(party, setup) then
			for _, player in party do
				teleporting[player] = nil
			end
		end
	end)
end

local function step()
	local time = workspace:GetServerTimeNow()
	local eligible = eligibleOnPads()
	for _, queue in queues do
		queue.players = MatchRules.updateQueue(queue.players, eligible[queue.pad])
		if #queue.players == 0 then
			queue.endsAt = 0
		elseif queue.endsAt == 0 then
			queue.endsAt = time + Config.QUEUE_COUNTDOWN
		elseif time >= queue.endsAt then
			queue.endsAt = 0
			local party = {}
			for index = 1, math.min(#queue.players, Config.SURVIVAL_MAX_PLAYERS) do
				party[index] = queue.players[index]
			end
			queue.players = { table.unpack(queue.players, #party + 1) }
			handOff(party, queue.mode)
		end
		queue.pad:SetAttribute(ATTR.QueueCount, math.min(#queue.players, Config.SURVIVAL_MAX_PLAYERS))
		queue.pad:SetAttribute(ATTR.QueueEndsAt, queue.endsAt)
	end
end

function QueueService.start()
	local lobby = workspace:WaitForChild("Lobby")
	-- A private (VIP) server has an owner; reserved and public servers don't.
	local private = RunService:IsStudio() or game.PrivateServerOwnerId ~= 0
	for _, tagged in CollectionService:GetTagged("QueuePad") do
		local mode = tagged:GetAttribute("Mode")
		if not tagged:IsA("BasePart") or not tagged:IsDescendantOf(lobby) then
			continue
		elseif mode == "Range" and not private then
			tagged:Destroy()
		elseif mode == "Survival" or mode == "Range" then
			table.insert(queues, { mode = mode :: Types.MatchMode, pad = tagged, players = {}, endsAt = 0 })
		end
	end
	local survival = false
	for _, queue in queues do
		survival = survival or queue.mode == "Survival"
	end
	assert(survival, "[QueueService] no QueuePad with Mode Survival in the lobby")

	Players.PlayerRemoving:Connect(function(player)
		handedOff[player] = nil
		teleporting[player] = nil
	end)
	Teleport.onFailed(function(player)
		handedOff[player] = nil
		teleporting[player] = nil
	end)

	task.spawn(function()
		while true do
			step()
			task.wait(Config.MATCH_TICK)
		end
	end)
end

return QueueService
