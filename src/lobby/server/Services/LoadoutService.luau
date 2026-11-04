--!strict
-- The loadout each lobby player picks at a loadout stall (LoadoutMenu): a starter weapon (WeaponRules.ATTR.Weapon)
-- and starter traps in the first Config.STARTER_TRAPS slots (LoadoutRules.slotAttr; Config.DEFAULT_TRAPS to begin
-- with), only the ones their account level opens (LoadoutRules.openSlots). Changes are free. The starter pool includes the forms the player unlocked (Common.Unlocks; none until their
-- profile loads). QueueService sends both to the match.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Unlocks = require(ServerScriptService.Common.Unlocks)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local LoadoutService = {}

local function unlocksOf(player: Player): { string }
	return Unlocks.of(player) or {}
end

function LoadoutService.getWeapon(player: Player): Types.WeaponId
	local weapon = WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon))
	return if weapon and UnlockRules.has(unlocksOf(player), weapon) then weapon else Config.DEFAULT_WEAPON
end

-- The starter traps in `player`'s open slots, in slot order.
function LoadoutService.getTraps(player: Player): { Types.DefenseId }
	local attributes = player:GetAttributes()
	local slots = LoadoutRules.readSlots(attributes)
	local _, pool, limit = LoadoutRules.pool(false, unlocksOf(player))
	local traps = {}
	for index = 1, math.min(limit, LoadoutRules.openSlots(attributes)) do
		local id = slots[index]
		if id and table.find(pool, id) and not table.find(traps, id) then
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
		{ Validate.oneOf(LoadoutRules.SANDBOX_WEAPONS) },
		function(player, weapon)
			if UnlockRules.has(unlocksOf(player), weapon :: string) then
				player:SetAttribute(WeaponRules.ATTR.Weapon, weapon)
			end
		end
	)
	RemoteService.listen(
		"RequestSetStarterTrap",
		{ Validate.integer(1, Config.STARTER_TRAPS), Validate.oneOf(LoadoutRules.SANDBOX_TRAPS) },
		function(player, index, id)
			local attributes = player:GetAttributes()
			local new = LoadoutRules.setStarterTrap(
				LoadoutRules.readSlots(attributes),
				index :: number,
				id :: Types.DefenseId,
				false,
				unlocksOf(player),
				LoadoutRules.openSlots(attributes)
			)
			if new then
				for slot = 1, Config.STARTER_TRAPS do
					player:SetAttribute(LoadoutRules.slotAttr(slot), new[slot])
				end
			end
		end
	)
end

return LoadoutService
