--!strict
-- The weapon each lobby player picks (WeaponRules.ATTR.Weapon). QueueService sends it to the match.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local LoadoutService = {}

function LoadoutService.getWeapon(player: Player): Types.WeaponId
	return WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon)) or Config.DEFAULT_WEAPON
end

function LoadoutService.start()
	local function onPlayerAdded(player: Player)
		player:SetAttribute(WeaponRules.ATTR.Weapon, Config.DEFAULT_WEAPON)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end

	RemoteService.listen("RequestEquipWeapon", { Validate.oneOf(WeaponRules.IDS) }, function(player, weapon)
		player:SetAttribute(WeaponRules.ATTR.Weapon, weapon)
	end)
end

return LoadoutService
