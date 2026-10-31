--!strict
-- The loadout each lobby player picks at a loadout stall (LoadoutMenu): a starter weapon (WeaponRules.ATTR.Weapon)
-- and starter traps in the first Config.STARTER_TRAPS slots (LoadoutRules.slotAttr; Config.DEFAULT_TRAPS to begin
-- with). Changes are free. QueueService sends both to the match.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local LoadoutService = {}

function LoadoutService.getWeapon(player: Player): Types.WeaponId
	return WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon)) or Config.DEFAULT_WEAPON
end

-- The starter traps in `player`'s slots, in slot order.
function LoadoutService.getTraps(player: Player): { Types.DefenseId }
	local slots = LoadoutRules.readSlots(player:GetAttributes())
	local traps = {}
	for index = 1, Config.STARTER_TRAPS do
		local id = slots[index]
		if id and table.find(LoadoutRules.STARTER_TRAPS, id) and not table.find(traps, id) then
			table.insert(traps, id)
		end
	end
	return traps
end

function LoadoutService.start()
	local function onPlayerAdded(player: Player)
		player:SetAttribute(WeaponRules.ATTR.Weapon, Config.DEFAULT_WEAPON)
		for index = 1, Config.STARTER_TRAPS do
			player:SetAttribute(LoadoutRules.slotAttr(index), Config.DEFAULT_TRAPS[index])
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end

	RemoteService.listen(
		"RequestEquipWeapon",
		{ Validate.oneOf(LoadoutRules.STARTER_WEAPONS) },
		function(player, weapon)
			player:SetAttribute(WeaponRules.ATTR.Weapon, weapon)
		end
	)
	RemoteService.listen(
		"RequestSetStarterTrap",
		{ Validate.integer(1, Config.STARTER_TRAPS), Validate.oneOf(LoadoutRules.STARTER_TRAPS) },
		function(player, index, id)
			local slots = LoadoutRules.readSlots(player:GetAttributes())
			local new = LoadoutRules.setStarterTrap(slots, index :: number, id :: Types.DefenseId)
			if new then
				for slot = 1, Config.STARTER_TRAPS do
					player:SetAttribute(LoadoutRules.slotAttr(slot), new[slot])
				end
			end
		end
	)
end

return LoadoutService
