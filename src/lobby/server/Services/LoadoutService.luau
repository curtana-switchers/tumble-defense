--!strict
-- The loadout each lobby player picks at a loadout stall (LoadoutMenu): a weapon (WeaponRules.ATTR.Weapon) and
-- traps in the slots their account level opens (LoadoutRules.slotAttr, LoadoutRules.openSlots; Config.DEFAULT_TRAPS
-- to begin with), all from their pool: the starter forms plus their unlocks (Common.Unlocks; none until their
-- profile loads). Changes are free. QueueService sends both to the match.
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

-- The traps in `player`'s open slots, in slot order.
function LoadoutService.getTraps(player: Player): { Types.DefenseId }
	local attributes = player:GetAttributes()
	local slots = LoadoutRules.readSlots(attributes)
	local _, pool = LoadoutRules.pool(false, unlocksOf(player))
	local traps = {}
	for index = 1, LoadoutRules.openSlots(attributes) do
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
		for index = 1, Config.LOADOUT_SLOTS do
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
		"RequestSetTrap",
		{ Validate.integer(1, Config.LOADOUT_SLOTS), Validate.oneOf(LoadoutRules.SANDBOX_TRAPS) },
		function(player, index, id)
			local attributes = player:GetAttributes()
			local new = LoadoutRules.setTrap(
				LoadoutRules.readSlots(attributes),
				index :: number,
				id :: Types.DefenseId,
				false,
				unlocksOf(player),
				LoadoutRules.openSlots(attributes)
			)
			if new then
				for slot = 1, Config.LOADOUT_SLOTS do
					player:SetAttribute(LoadoutRules.slotAttr(slot), new[slot])
				end
			end
		end
	)
end

return LoadoutService
