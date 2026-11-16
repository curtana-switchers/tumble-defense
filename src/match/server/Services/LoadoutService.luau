--!strict
-- Each match player's loadout: a weapon (held by WeaponService) and Config.LOADOUT_SLOTS trap slots, set as player
-- attributes (LoadoutRules.slotAttr) for the build menu. Only traps in a player's slots can be placed
-- (DefenseService.place); defenses already placed stay put when a slot changes. In the build phase the shop's
-- Loadout tab (at a stall, MatchService's `canSwap`) swaps the weapon (RequestEquipWeapon) or a trap in any open
-- slot (RequestSetTrap) for LoadoutRules.swapCost coins: free until wave 1 starts. In the Studio sandbox any weapon
-- or trap goes in any slot for free (LoadoutRules.pool); the Practice Yard's swaps are free and saved. A trap
-- rented at the shop (`rent`, ShopService) takes a slot for the rest of the run (LoadoutRules.ATTR.Rented): no swap
-- changes that slot (discarding it at the stall, `discard`, gives the slot back), and saves keep what the slot held
-- before.
-- Picks come from the player's pool: the starter forms plus their unlocks (Common.Unlocks); `checkUnlocks` swaps out locked
-- picks noted in the match's setup (checked here again) once their profile loads. The tutorial closes slots and
-- hands traps out (`give`). Swaps are saved (Common.SavedLoadout) unless `start`'s `keep` is off (the sandbox, the
-- tutorial); a newly owned trap fills the first empty open slot (Unlocks.onGranted), never replacing one; a trap bought for good at a stall (`equipBought`) goes in the slot the player picked
-- (a shop offer), else replaces the last open slot if none is empty, for free (the confirm box names it). A Challenge run (`preset`) plays
-- the week's loadout in every slot, with no swaps or saves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local EconomyService = require(script.Parent.EconomyService)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local SavedLoadout = require(ServerScriptService.Common.SavedLoadout)
local TestRules = require(ReplicatedStorage.Shared.TestRules)
local Types = require(ReplicatedStorage.Shared.Types)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Unlocks = require(ServerScriptService.Common.Unlocks)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)
local WeaponService = require(ServerScriptService.Common.WeaponService)

local LoadoutService = {}

local slots: { [Player]: { [number]: Types.DefenseId } } = {}
-- Player -> rented slot -> what that slot held before the first rental there ("": empty).
local rentals: { [Player]: { [number]: Types.DefenseId } } = {}
local sandboxMode = false
-- A Challenge run (`start`'s `preset`): everyone plays its loadout, every slot open.
local presetMode = false
-- Players whose picks (the match's setup) wait for `checkUnlocks`: only starter forms place.
local unchecked: { [Player]: boolean } = {}
-- Players who changed their loadout with cheat mode's open slots or every-form pool on this match: their slots may
-- hold locked forms, so no more saves.
local cheated: { [Player]: boolean } = {}
-- Saves a player's loadout, when this match keeps swaps (set by `start`).
local saveLoadout: (player: Player) -> () = function(_player) end

local function setSlots(player: Player, own: { [number]: Types.DefenseId })
	slots[player] = own
	for index = 1, Config.LOADOUT_SLOTS do
		player:SetAttribute(LoadoutRules.slotAttr(index), own[index])
	end
	local rented: { [number]: Types.DefenseId } = rentals[player] or {}
	for slot in rented do
		-- A rented form unlocked since, or replaced: an ordinary slot again.
		local id = own[slot]
		if not id or UnlockRules.has(Unlocks.of(player) or {}, id) then
			rented[slot] = nil
		end
	end
	player:SetAttribute(LoadoutRules.ATTR.Rented, LoadoutRules.encodeRented(rented))
end

-- `own` as it's saved: each rented slot back to what it held before (unless that form is in another slot now).
function LoadoutService.toSave(
	own: { [number]: Types.DefenseId },
	rented: { [number]: Types.DefenseId }
): { [number]: Types.DefenseId }
	local saved = table.clone(own)
	for slot, before in rented do
		saved[slot] = nil
		if before ~= "" and not LoadoutRules.slotOf(saved, before) then
			saved[slot] = before
		end
	end
	return saved
end

-- Gives `player` `weapon` and `traps` in their slots (slot index -> defense id), the rest empty; `rented` are the
-- rentals among them (a rejoin: `rentalsOf`).
function LoadoutService.add(
	player: Player,
	weapon: Types.WeaponId,
	traps: { [number]: Types.DefenseId },
	rented: { [number]: Types.DefenseId }?
)
	if slots[player] then
		return
	end
	local own = {}
	for index = 1, Config.LOADOUT_SLOTS do
		own[index] = traps[index]
	end
	rentals[player] = if rented then table.clone(rented) else {}
	setSlots(player, own)
	WeaponService.add(player, weapon)
end

-- The Practice Yard: once `player`'s profile loads, their loadout becomes their saved one (Common.SavedLoadout, as
-- the lobby left it), keeping only forms they own.
function LoadoutService.useSaved(player: Player)
	Unlocks.whenLoaded(player, function(unlocks)
		local saved = SavedLoadout.get(player)
		if not slots[player] or not saved then
			return
		end
		local own = {}
		for index, id in saved.traps do
			if index <= Config.LOADOUT_SLOTS and Config.DEFENSES[id] and UnlockRules.has(unlocks, id) then
				own[index] = id
			end
		end
		setSlots(player, own)
		local weapon = WeaponRules.toWeapon(saved.weapon)
		if weapon and UnlockRules.has(unlocks, weapon) then
			WeaponService.equip(player, weapon)
		end
	end)
end

function LoadoutService.remove(player: Player)
	slots[player] = nil
	rentals[player] = nil
	unchecked[player] = nil
	cheated[player] = nil
	WeaponService.remove(player)
end

-- True when `id` is in one of `player`'s slots.
function LoadoutService.hasTrap(player: Player, id: Types.DefenseId): boolean
	local own = slots[player]
	if unchecked[player] then
		local _, starters = LoadoutRules.pool(false, nil)
		if not table.find(starters, id) then
			return false
		end
	end
	return own ~= nil and LoadoutRules.slotOf(own, id) ~= nil
end

-- A copy of `player`'s slots (slot index -> defense id), or nil when they have no loadout.
function LoadoutService.slotsOf(player: Player): { [number]: Types.DefenseId }?
	local own = slots[player]
	return own and table.clone(own)
end

-- A copy of `player`'s rentals (rented slot -> what it held before, "": empty), or nil.
function LoadoutService.rentalsOf(player: Player): { [number]: Types.DefenseId }?
	local rented = rentals[player]
	return rented and table.clone(rented)
end

-- Puts trap `id` in `player`'s slot `slot` for the rest of the run (paid for by ShopService:
-- ShopRules.rentProblem checked); true when it went in.
function LoadoutService.rent(player: Player, slot: number, id: Types.DefenseId): boolean
	local own, rented = slots[player], rentals[player]
	if not own or not rented or slot > LoadoutService.openSlots(player) or LoadoutRules.slotOf(own, id) then
		return false
	end
	if rented[slot] == nil then
		rented[slot] = own[slot] or ""
	end
	local new = table.clone(own)
	new[slot] = id
	setSlots(player, new)
	return true
end

-- Ends the rental in `player`'s slot `slot` (RequestDiscardRental, user 2026-11-15): the slot goes back to what it
-- held before the rental (unless that form is in another slot now), else empty. Its placed traps stay; the rent
-- isn't paid back. True when it ended.
function LoadoutService.discard(player: Player, slot: number): boolean
	local own, rented = slots[player], rentals[player]
	local before = rented and rented[slot]
	if not own or not rented or before == nil then
		return false
	end
	rented[slot] = nil
	local new = table.clone(own)
	new[slot] = nil
	if before ~= "" and not LoadoutRules.slotOf(new, before) then
		new[slot] = before
	end
	setSlots(player, new)
	saveLoadout(player)
	return true
end

-- How many of `player`'s slots (from 1) are open (LoadoutRules.openSlots; all in the sandbox and the Weekly
-- Challenge).
function LoadoutService.openSlots(player: Player): number
	return LoadoutRules.openSlots(player:GetAttributes(), sandboxMode or presetMode or TestRules.cheat(player, "Slots"))
end

-- Once `player`'s profile loads, replaces the starting weapon and starter traps they joined with (still where they
-- were) that they haven't unlocked: the weapon with Config.DEFAULT_WEAPON, a trap with the first default or starter
-- trap not in their slots. Call right after `add` for a player
-- joining with lobby picks (not a rejoin or sandbox). `quiet`: no warning for each (a solo Studio match's test picks).
function LoadoutService.checkUnlocks(player: Player, quiet: boolean?)
	local own = slots[player]
	local weapon = WeaponService.weaponOf(player)
	if not own or not weapon then
		return
	end
	local picks = table.clone(own)
	unchecked[player] = true
	Unlocks.whenLoaded(player, function(unlocks)
		local current = slots[player]
		if not current then
			return
		end
		unchecked[player] = nil
		if WeaponService.weaponOf(player) == weapon and not UnlockRules.has(unlocks, weapon) then
			if not quiet then
				warn(`[LoadoutService] {player.Name} joined with locked weapon {weapon}`)
			end
			WeaponService.equip(player, Config.DEFAULT_WEAPON)
		end
		local new = table.clone(current)
		local changed = false
		for index = 1, Config.LOADOUT_SLOTS do
			local id = picks[index]
			local rented = rentals[player] and rentals[player][index] ~= nil
			if id and not rented and new[index] == id and not UnlockRules.has(unlocks, id) then
				if not quiet then
					warn(`[LoadoutService] {player.Name} joined with locked trap {id}`)
				end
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
		if changed then
			setSlots(player, new)
		end
	end)
end

-- The tutorial hands `player` trap `id` (TutorialActions Give): it goes into the first empty slot, which opens
-- (LoadoutRules.ATTR.OpenSlots). Not saved.
function LoadoutService.give(player: Player, id: Types.DefenseId)
	local own = slots[player]
	if not own or LoadoutRules.slotOf(own, id) then
		return
	end
	for index = 1, Config.LOADOUT_SLOTS do
		if not own[index] then
			local new = table.clone(own)
			new[index] = id
			player:SetAttribute(LoadoutRules.ATTR.OpenSlots, math.max(LoadoutService.openSlots(player), index))
			setSlots(player, new)
			return
		end
	end
end

-- Puts form `id`, just bought for good at a stall, in `player`'s loadout, free: a weapon in hand; a trap in open
-- slot `chosen` if given (a shop offer: the player picked it, user 2026-11-15), else where Unlocks.onGranted put it
-- (an empty open slot) if there was one, otherwise over the last open slot (LoadoutRules.replacedSlot).
function LoadoutService.equipBought(player: Player, id: string, chosen: number?)
	local own = slots[player]
	if not own then
		return
	elseif Config.WEAPONS[id] then
		WeaponService.equip(player, id :: Types.WeaponId)
		saveLoadout(player)
		return
	end
	local at = LoadoutRules.slotOf(own, id :: Types.DefenseId)
	if chosen and chosen <= LoadoutService.openSlots(player) and at ~= chosen then
		-- Out of the slot onGranted gave it (left empty again), over what the chosen slot held.
		local new = table.clone(own)
		if at then
			new[at] = nil
		end
		new[chosen] = id :: Types.DefenseId
		setSlots(player, new)
		saveLoadout(player)
		return
	elseif at then
		-- Its rental (if it was one) ends: it's theirs now, saved where it is.
		setSlots(player, own)
		saveLoadout(player)
		return
	end
	local slot = LoadoutRules.replacedSlot(own, LoadoutService.openSlots(player))
	if slot then
		local new = table.clone(own)
		new[slot] = id :: Types.DefenseId
		setSlots(player, new)
		saveLoadout(player)
	end
end

-- `canSwap` says whether a player may change their loadout right now; `getWave` is the match's wave number
-- (MatchRules.ATTR.Wave); `sandbox` is MatchRules.ATTR.Sandbox; `free` makes every swap free; `keep` saves swaps;
-- `preset` opens every slot for a Challenge's loadout (the caller keeps `canSwap` off there). Call once.
function LoadoutService.start(
	canSwap: (player: Player) -> boolean,
	getWave: () -> number,
	sandbox: boolean,
	free: boolean,
	keep: boolean,
	preset: boolean?
)
	Unlocks.start(false)
	sandboxMode = sandbox
	presetMode = preset == true
	local function save(player: Player)
		local weapon, own = WeaponService.weaponOf(player), slots[player]
		if TestRules.cheat(player, "Slots") or TestRules.cheat(player, "Pool") then
			cheated[player] = true
		end
		if keep and weapon and own and not cheated[player] then
			SavedLoadout.save(player, weapon, LoadoutService.toSave(own, rentals[player] or {}))
		end
	end
	saveLoadout = save
	Unlocks.onGranted(function(player, id, open)
		local own = slots[player]
		local new = own
			and LoadoutRules.equipNew(own, id :: Types.DefenseId, if sandbox then Config.LOADOUT_SLOTS else open)
		if new then
			setSlots(player, new)
		end
	end)
	-- Whether `id` is in `player`'s starter pool right now (none of their unlocks until their profile loads).
	local function inPool(player: Player, id: string): boolean
		return sandbox or TestRules.cheat(player, "Pool") or UnlockRules.has(Unlocks.of(player) or {}, id)
	end

	-- Pays this swap's cost; false when the player can't.
	local function pay(player: Player, id: string): boolean
		local cost = if free or TestRules.cheat(player, "Swaps") then 0 else LoadoutRules.swapCost(getWave())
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
				save(player)
			end
		end
	)
	RemoteService.listen(
		"RequestSetTrap",
		{ Validate.integer(1, Config.LOADOUT_SLOTS), Validate.oneOf(LoadoutRules.SANDBOX_TRAPS) },
		function(player, index, id)
			local own = slots[player]
			if not own or not canSwap(player) then
				return
			end
			local every = sandbox or TestRules.cheat(player, "Pool")
			local unlocks = if every then nil else Unlocks.of(player)
			local open = LoadoutService.openSlots(player)
			local new, changed = LoadoutRules.setTrap(own, index :: number, id :: Types.DefenseId, every, unlocks, open)
			if new and (not changed or pay(player, id :: string)) then
				-- A swap over a rented slot (the sandbox's and cheat mode's every-form pool) ends that rental.
				local rented = rentals[player]
				for slot = 1, Config.LOADOUT_SLOTS do
					if rented and new[slot] ~= own[slot] then
						rented[slot] = nil
					end
				end
				setSlots(player, new)
				save(player)
			end
		end
	)
end

return LoadoutService
