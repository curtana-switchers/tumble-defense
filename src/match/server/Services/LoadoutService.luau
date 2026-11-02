--!strict
-- Each match player's loadout: a weapon (held by WeaponService) and Config.LOADOUT_SLOTS trap slots, set as player
-- attributes (LoadoutRules.slotAttr) for the build menu. Only traps in a player's slots can be placed
-- (DefenseService.place); defenses already placed stay put when a slot changes. In the build phase the loadout
-- menu (B) swaps the weapon (RequestEquipWeapon) or a starter trap (RequestSetStarterTrap) for
-- LoadoutRules.swapCost coins: free until wave 1 starts. The shop (ShopService) fills or replaces slots (`setTrap`).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local EconomyService = require(script.Parent.EconomyService)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)
local WeaponService = require(script.Parent.WeaponService)

local LoadoutService = {}

local slots: { [Player]: { [number]: Types.DefenseId } } = {}

local function setSlots(player: Player, own: { [number]: Types.DefenseId })
	slots[player] = own
	for index = 1, Config.LOADOUT_SLOTS do
		player:SetAttribute(LoadoutRules.slotAttr(index), own[index])
	end
end

-- Gives `player` `weapon` and `traps` in their slots (slot index -> defense id), the rest empty.
function LoadoutService.add(player: Player, weapon: Types.WeaponId, traps: { [number]: Types.DefenseId })
	if slots[player] then
		return
	end
	local own = {}
	for index = 1, Config.LOADOUT_SLOTS do
		own[index] = traps[index]
	end
	setSlots(player, own)
	WeaponService.add(player, weapon)
end

function LoadoutService.remove(player: Player)
	slots[player] = nil
	WeaponService.remove(player)
end

-- True when `id` is in one of `player`'s slots.
function LoadoutService.hasTrap(player: Player, id: Types.DefenseId): boolean
	local own = slots[player]
	return own ~= nil and LoadoutRules.slotOf(own, id) ~= nil
end

-- A copy of `player`'s slots (slot index -> defense id), or nil when they have no loadout.
function LoadoutService.slotsOf(player: Player): { [number]: Types.DefenseId }?
	local own = slots[player]
	return own and table.clone(own)
end

-- Puts `id` in `player`'s slot `index`, replacing what was there. The caller checks it is allowed.
function LoadoutService.setTrap(player: Player, index: number, id: Types.DefenseId)
	local own = slots[player]
	if own then
		local new = table.clone(own)
		new[index] = id
		setSlots(player, new)
	end
end

-- `canSwap` says whether a player may change their loadout right now; `getWave` is the match's wave number
-- (MatchRules.ATTR.Wave). Call once.
function LoadoutService.start(canSwap: (player: Player) -> boolean, getWave: () -> number)
	-- Pays this swap's cost; false when the player can't.
	local function pay(player: Player, id: string): boolean
		local cost = LoadoutRules.swapCost(getWave())
		return cost == 0
			or EconomyService.spend(player, cost, Enum.AnalyticsEconomyTransactionType.Gameplay, `Swap:{id}`)
	end

	RemoteService.listen(
		"RequestEquipWeapon",
		{ Validate.oneOf(LoadoutRules.STARTER_WEAPONS) },
		function(player, weapon)
			local id = WeaponRules.toWeapon(weapon)
			if not id or not slots[player] or not canSwap(player) or WeaponService.weaponOf(player) == id then
				return
			end
			if pay(player, id) then
				WeaponService.equip(player, id)
			end
		end
	)
	RemoteService.listen(
		"RequestSetStarterTrap",
		{ Validate.integer(1, Config.STARTER_TRAPS), Validate.oneOf(LoadoutRules.STARTER_TRAPS) },
		function(player, index, id)
			local own = slots[player]
			if not own or not canSwap(player) then
				return
			end
			local new, changed = LoadoutRules.setStarterTrap(own, index :: number, id :: Types.DefenseId)
			if new and (not changed or pay(player, id :: string)) then
				setSlots(player, new)
			end
		end
	)
end

return LoadoutService
