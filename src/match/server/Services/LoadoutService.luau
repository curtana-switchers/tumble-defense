--!strict
-- Each match player's loadout: a weapon (held by WeaponService) and Config.LOADOUT_SLOTS trap slots, set as player
-- attributes (LoadoutRules.slotAttr) for the build menu. Only traps in a player's slots can be placed
-- (DefenseService.place); defenses already placed stay put when a slot changes. In the build phase the shop's
-- Loadout tab (at a stall, MatchService's `canSwap`) swaps the weapon (RequestEquipWeapon) or a starter trap
-- (RequestSetStarterTrap) for LoadoutRules.swapCost coins: free until wave 1 starts. In the Studio sandbox any weapon or trap goes in any slot
-- for free (LoadoutRules.pool). The shop (ShopService) fills or replaces slots (`setTrap`). Starter picks come from
-- the player's starter pool: the starter forms plus their unlocks (Common.Unlocks); `checkUnlocks` swaps out locked
-- picks that arrived in teleport data (which passes through the client) once their profile loads, and empties the
-- slots their account level hasn't opened (LoadoutRules.openSlots; the shop can't fill those either).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local Config = require(ReplicatedStorage.Shared.Config)
local EconomyService = require(script.Parent.EconomyService)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local Profiles = require(ServerScriptService.Common.Profiles)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Unlocks = require(ServerScriptService.Common.Unlocks)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)
local WeaponService = require(script.Parent.WeaponService)

local LoadoutService = {}

local slots: { [Player]: { [number]: Types.DefenseId } } = {}
local sandboxMode = false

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

-- How many of `player`'s slots (from 1) are open (LoadoutRules.openSlots; all in the sandbox).
function LoadoutService.openSlots(player: Player): number
	return LoadoutRules.openSlots(player:GetAttributes(), sandboxMode)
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

-- Once `player`'s profile loads, replaces the starting weapon and starter traps they joined with (still where they
-- were) that they haven't unlocked: the weapon with Config.DEFAULT_WEAPON, a trap with the first default or starter
-- trap not in their slots; then empties the slots their level hasn't opened. Call right after `add` for a player
-- joining with lobby picks (not a rejoin or sandbox).
function LoadoutService.checkUnlocks(player: Player)
	local own = slots[player]
	local weapon = WeaponService.weaponOf(player)
	if not own or not weapon then
		return
	end
	local picks = table.clone(own)
	Unlocks.whenLoaded(player, function(unlocks)
		local current = slots[player]
		if not current then
			return
		end
		if WeaponService.weaponOf(player) == weapon and not UnlockRules.has(unlocks, weapon) then
			warn(`[LoadoutService] {player.Name} joined with locked weapon {weapon}`)
			WeaponService.equip(player, Config.DEFAULT_WEAPON)
		end
		local new = table.clone(current)
		local changed = false
		for index = 1, Config.STARTER_TRAPS do
			local id = picks[index]
			if id and new[index] == id and not UnlockRules.has(unlocks, id) then
				warn(`[LoadoutService] {player.Name} joined with locked trap {id}`)
				new[index] = nil
				for _, list in { Config.DEFAULT_TRAPS, LoadoutRules.STARTER_TRAPS } do
					for _, spare in list do
						if not new[index] and not LoadoutRules.slotOf(new, spare) then
							new[index] = spare
						end
					end
				end
				changed = true
			end
		end
		local data = Profiles.get(player)
		local open = math.clamp((AccountRules.level(if data then data.accountXp else 0)), 1, Config.LOADOUT_SLOTS)
		for index = open + 1, Config.LOADOUT_SLOTS do
			if new[index] then
				new[index] = nil
				changed = true
			end
		end
		if changed then
			setSlots(player, new)
		end
	end)
end

-- `canSwap` says whether a player may change their loadout right now; `getWave` is the match's wave number
-- (MatchRules.ATTR.Wave); `sandbox` is MatchRules.ATTR.Sandbox. Call once.
function LoadoutService.start(canSwap: (player: Player) -> boolean, getWave: () -> number, sandbox: boolean)
	Unlocks.start(false)
	sandboxMode = sandbox
	local _, _, limit = LoadoutRules.pool(sandbox)
	-- Whether `id` is in `player`'s starter pool right now (none of their unlocks until their profile loads).
	local function inPool(player: Player, id: string): boolean
		return sandbox or UnlockRules.has(Unlocks.of(player) or {}, id)
	end

	-- Pays this swap's cost; false when the player can't.
	local function pay(player: Player, id: string): boolean
		local cost = if sandbox then 0 else LoadoutRules.swapCost(getWave())
		return cost == 0
			or EconomyService.spend(player, cost, Enum.AnalyticsEconomyTransactionType.Gameplay, `Swap:{id}`)
	end

	RemoteService.listen(
		"RequestEquipWeapon",
		{ Validate.oneOf(LoadoutRules.SANDBOX_WEAPONS) },
		function(player, weapon)
			local id = WeaponRules.toWeapon(weapon)
			if
				not id
				or not inPool(player, id)
				or not slots[player]
				or not canSwap(player)
				or WeaponService.weaponOf(player) == id
			then
				return
			end
			if pay(player, id) then
				WeaponService.equip(player, id)
			end
		end
	)
	RemoteService.listen(
		"RequestSetStarterTrap",
		{ Validate.integer(1, limit), Validate.oneOf(LoadoutRules.SANDBOX_TRAPS) },
		function(player, index, id)
			local own = slots[player]
			if not own or not canSwap(player) then
				return
			end
			local unlocks = if sandbox then nil else Unlocks.of(player)
			local open = LoadoutService.openSlots(player)
			local new, changed =
				LoadoutRules.setStarterTrap(own, index :: number, id :: Types.DefenseId, sandbox, unlocks, open)
			if new and (not changed or pay(player, id :: string)) then
				setSlots(player, new)
			end
		end
	)
end

return LoadoutService
