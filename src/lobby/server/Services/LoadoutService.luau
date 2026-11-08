--!strict
-- The loadout each lobby player picks at a loadout stall (LoadoutMenu): a weapon (WeaponRules.ATTR.Weapon) and
-- traps in the slots their account level opens (LoadoutRules.slotAttr, LoadoutRules.openSlots; Config.DEFAULT_TRAPS
-- to begin with), all from their pool: the starter forms plus their unlocks (Common.Unlocks; none until their
-- profile loads). Changes are free. QueueService sends both to the match. Loadout Presets pass owners save the
-- current loadout as a preset and load one back (RequestPreset, PresetRules; saved in the profile, mirrored in
-- PresetRules.ATTR). The loadout is saved (Common.SavedLoadout): loaded with the profile, saved on every change; a
-- newly owned trap fills the first empty open slot (Unlocks.onGranted), never replacing one.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local Marketplace = require(ServerScriptService.Common.Marketplace)
local PresetRules = require(ReplicatedStorage.Shared.PresetRules)
local Profiles = require(ServerScriptService.Common.Profiles)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local SavedLoadout = require(ServerScriptService.Common.SavedLoadout)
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

-- Sets `player`'s slots (and saves the loadout).
local function setTraps(player: Player, traps: { [number]: Types.DefenseId })
	for slot = 1, Config.LOADOUT_SLOTS do
		player:SetAttribute(LoadoutRules.slotAttr(slot), traps[slot])
	end
	SavedLoadout.save(player, LoadoutService.getWeapon(player), traps)
end

local function setWeapon(player: Player, weapon: string)
	player:SetAttribute(WeaponRules.ATTR.Weapon, weapon)
	SavedLoadout.save(player, weapon, LoadoutRules.readSlots(player:GetAttributes()))
end

-- Loads `player`'s saved loadout: only forms they own, in the slots their level opens.
local function load(player: Player)
	local saved = SavedLoadout.get(player)
	local data = Profiles.get(player)
	if not saved or not data then
		return
	end
	local weapons, pool = LoadoutRules.pool(false, unlocksOf(player))
	local weapon, traps = PresetRules.apply(saved, function(id)
		return table.find(weapons, id :: any) ~= nil or table.find(pool, id :: any) ~= nil
	end, SavedLoadout.openSlots(data))
	player:SetAttribute(WeaponRules.ATTR.Weapon, weapon or Config.DEFAULT_WEAPON)
	setTraps(player, traps)
end

-- Saves `player`'s current loadout as preset `index`, or loads that preset into it.
local function preset(player: Player, action: string, index: number)
	local data = Profiles.get(player)
	if not data or not Marketplace.ownsPass(player, "LoadoutPresets") then
		return
	end
	local key = PresetRules.key(index)
	if action == "Save" then
		data.presets[key] = { weapon = LoadoutService.getWeapon(player), traps = LoadoutService.getTraps(player) }
		player:SetAttribute(PresetRules.ATTR, PresetRules.encode(data.presets))
		return
	end
	local saved = data.presets[key]
	if not saved then
		return
	end
	local weapons, pool = LoadoutRules.pool(false, unlocksOf(player))
	local weapon, traps = PresetRules.apply(saved, function(id)
		return table.find(weapons, id :: any) ~= nil or table.find(pool, id :: any) ~= nil
	end, LoadoutRules.openSlots(player:GetAttributes()))
	if weapon then
		player:SetAttribute(WeaponRules.ATTR.Weapon, weapon)
	end
	setTraps(player, traps)
end

function LoadoutService.start()
	Profiles.onLoaded(function(player, data)
		player:SetAttribute(PresetRules.ATTR, PresetRules.encode(data.presets))
		load(player)
	end)
	Unlocks.onGranted(function(player, id, open)
		local new = LoadoutRules.equipNew(LoadoutRules.readSlots(player:GetAttributes()), id :: Types.DefenseId, open)
		if new then
			setTraps(player, new)
		end
	end)
	RemoteService.listen(
		"RequestPreset",
		{ Validate.oneOf({ "Save", "Load" }), Validate.integer(1, Config.LOADOUT_PRESETS) },
		function(player, action, index)
			preset(player, action :: string, index :: number)
		end
	)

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
				setWeapon(player, weapon :: string)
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
				setTraps(player, new)
			end
		end
	)
end

return LoadoutService
