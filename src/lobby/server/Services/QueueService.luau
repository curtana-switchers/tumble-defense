--!strict
-- Survival queue on the lobby pad. When the countdown ends, the party goes to Teleport.toMatch.
-- Handed-off players are skipped until they step off the pad, so a teleport that does not happen
-- (always, in Studio) cannot requeue them in a loop. While a live teleport is underway they stay skipped even
-- off the pad; one that fails for good lets them queue again.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local LoadoutService = require(script.Parent.LoadoutService)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Teleport = require(ServerScriptService.Common.Teleport)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = MatchRules.ATTR

local QueueService = {}

local pad: BasePart
-- Players on the pad, in the order they stepped on.
local queue: { Player } = {}
local queueEndsAt = 0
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

-- Players on the pad who may queue. Forgets hand-offs for players who stepped off.
local function eligibleOnPad(): { Player }
	local result = {}
	for _, player in Players:GetPlayers() do
		local root = getRoot(player)
		local onPad = root ~= nil and MatchRules.isOnPad(pad.CFrame, pad.Size, root.Position, Config.QUEUE_PAD_HEIGHT)
		if not onPad then
			if not teleporting[player] then
				handedOff[player] = nil
			end
		elseif not handedOff[player] then
			table.insert(result, player)
		end
	end
	return result
end

local function handOff(party: { Player })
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
	local setup: Types.MatchSetup =
		{ mode = "Survival", map = Config.SURVIVAL_MAP, party = userIds, weapons = weapons, traps = traps }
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
	queue = MatchRules.updateQueue(queue, eligibleOnPad())
	if #queue == 0 then
		queueEndsAt = 0
	elseif queueEndsAt == 0 then
		queueEndsAt = time + Config.QUEUE_COUNTDOWN
	elseif time >= queueEndsAt then
		queueEndsAt = 0
		local party = {}
		for index = 1, math.min(#queue, Config.SURVIVAL_MAX_PLAYERS) do
			party[index] = queue[index]
		end
		queue = { table.unpack(queue, #party + 1) }
		handOff(party)
	end
	pad:SetAttribute(ATTR.QueueCount, math.min(#queue, Config.SURVIVAL_MAX_PLAYERS))
	pad:SetAttribute(ATTR.QueueEndsAt, queueEndsAt)
end

function QueueService.start()
	local lobby = workspace:WaitForChild("Lobby")
	for _, tagged in CollectionService:GetTagged("QueuePad") do
		if tagged:IsA("BasePart") and tagged:IsDescendantOf(lobby) and tagged:GetAttribute("Mode") == "Survival" then
			pad = tagged
		end
	end
	assert(pad, "[QueueService] no QueuePad with Mode Survival in the lobby")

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
