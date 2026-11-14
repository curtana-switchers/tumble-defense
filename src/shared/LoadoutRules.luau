--!strict
-- Pure loadout rules plus the attribute names LoadoutService sets for clients. Testable through MCP.
-- A loadout is a weapon (WeaponRules.ATTR.Weapon) and Config.LOADOUT_SLOTS trap slots, which keys 1-6 place.
-- The weapon and every slot are picks from the player's pool: the starter forms plus the ones they unlocked
-- (UnlockRules). Only open slots (`openSlots`) hold anything. A trap rented at the shop
-- (ShopRules) sits in a slot for the rest of the run, even one the player doesn't own; it isn't saved.
local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)
local UnlockRules = require(script.Parent.UnlockRules)
local WeaponRules = require(script.Parent.WeaponRules)

local LoadoutRules = {}

-- Player: Slot1 to Slot<LOADOUT_SLOTS> (Types.DefenseId, nil = empty), set by the server in both places.
function LoadoutRules.slotAttr(index: number): string
	return `Slot{index}`
end

-- Player: the slots holding a rented trap ("2,5"; nil = none), set by the match server.
-- OpenSlots (number; server-set, the tutorial only: TutorialService) = how many slots (from 1) are open; every slot
-- when unset.
LoadoutRules.ATTR = table.freeze({ Rented = "RentedSlots", OpenSlots = "OpenSlots" })

-- The rented slots in a player's attributes: slot index -> true.
function LoadoutRules.readRented(attributes: { [string]: unknown }): { [number]: boolean }
	local rented = {}
	local value = attributes[LoadoutRules.ATTR.Rented]
	if typeof(value) == "string" then
		for _, text in string.split(value, ",") do
			local slot = tonumber(text)
			if slot then
				rented[slot] = true
			end
		end
	end
	return rented
end

-- The attribute value for rented slots `rented` (slot index -> anything), nil when there are none.
function LoadoutRules.encodeRented(rented: { [number]: any }): string?
	local list = {}
	for slot in rented do
		table.insert(list, slot)
	end
	table.sort(list)
	return if #list > 0 then table.concat(list, ",") else nil
end

-- The starter forms (the starter pool before unlocks), in menu order.
local starterTraps: { Types.DefenseId } = {}
for _, id in BuildRules.IDS do
	if Config.DEFENSES[id].starter then
		table.insert(starterTraps, id)
	end
end
local starterWeapons: { Types.WeaponId } = {}
for _, id in WeaponRules.IDS do
	if Config.WEAPONS[id].starter then
		table.insert(starterWeapons, id)
	end
end
LoadoutRules.STARTER_TRAPS = table.freeze(starterTraps)
LoadoutRules.STARTER_WEAPONS = table.freeze(starterWeapons)

-- The Studio sandbox (a test match in Studio, MatchRules.ATTR.Sandbox): every weapon, and every trap not always in
-- the loadout, for any slot, swaps free.
local sandboxTraps: { Types.DefenseId } = {}
for _, id in BuildRules.IDS do
	if not Config.DEFENSES[id].always then
		table.insert(sandboxTraps, id)
	end
end
LoadoutRules.SANDBOX_TRAPS = table.freeze(sandboxTraps)
LoadoutRules.SANDBOX_WEAPONS = WeaponRules.IDS

-- The weapons and traps in the pool of a player with `unlocks` (the starter forms when nil), in menu order.
function LoadoutRules.pool(sandbox: boolean?, unlocks: { string }?): ({ Types.WeaponId }, { Types.DefenseId })
	if sandbox then
		return LoadoutRules.SANDBOX_WEAPONS, LoadoutRules.SANDBOX_TRAPS
	end
	if not unlocks or #unlocks == 0 then
		return LoadoutRules.STARTER_WEAPONS, LoadoutRules.STARTER_TRAPS
	end
	local weapons, traps = {}, {}
	for _, id in LoadoutRules.SANDBOX_WEAPONS do
		if UnlockRules.has(unlocks, id) then
			table.insert(weapons, id)
		end
	end
	for _, id in LoadoutRules.SANDBOX_TRAPS do
		if UnlockRules.has(unlocks, id) then
			table.insert(traps, id)
		end
	end
	return weapons, traps
end

-- How many slots (from 1) are open for a player with `attributes`: every one (user 2026-11-13: the starting kit
-- fills them), unless the tutorial has closed some (ATTR.OpenSlots; never in the sandbox).
function LoadoutRules.openSlots(attributes: { [string]: unknown }, sandbox: boolean?): number
	local open = attributes[LoadoutRules.ATTR.OpenSlots]
	if sandbox or typeof(open) ~= "number" then
		return Config.LOADOUT_SLOTS
	end
	return math.clamp(open, 1, Config.LOADOUT_SLOTS)
end

-- What a closed slot `slot` says (the tutorial's).
function LoadoutRules.closedText(slot: number): string
	return `Slot {slot} opens later`
end

-- True when no id appears twice.
function LoadoutRules.isUnique(ids: { string }): boolean
	local seen = {}
	for _, id in ids do
		if seen[id] then
			return false
		end
		seen[id] = true
	end
	return true
end

assert(Config.WEAPONS[Config.DEFAULT_WEAPON].starter, "Config.DEFAULT_WEAPON is not a starter weapon")
assert(#Config.DEFAULT_TRAPS <= Config.LOADOUT_SLOTS, "Config.DEFAULT_TRAPS has too many traps")
assert(LoadoutRules.isUnique(Config.DEFAULT_TRAPS), "Config.DEFAULT_TRAPS repeats a trap")
for _, id in Config.DEFAULT_TRAPS do
	assert(table.find(starterTraps, id), `Config.DEFAULT_TRAPS: {id} is not a starter trap`)
end
assert(#Config.TEST_TRAPS <= Config.LOADOUT_SLOTS, "Config.TEST_TRAPS has too many traps")
assert(LoadoutRules.isUnique(Config.TEST_TRAPS), "Config.TEST_TRAPS repeats a trap")
for _, id in Config.TEST_TRAPS do
	assert(Config.DEFENSES[id], `Config.TEST_TRAPS: {id} is not a defense`)
end

-- The traps a player starts a match with, in slot order: TEST_TRAPS in a test match (no party), else the
-- picks they brought from the lobby, or DEFAULT_TRAPS without any.
function LoadoutRules.startingTraps(setup: Types.MatchSetup, userId: number): { Types.DefenseId }
	if setup.party == nil then
		return table.clone(Config.TEST_TRAPS)
	end
	local picks = setup.traps and setup.traps[tostring(userId)]
	return table.clone(picks or Config.DEFAULT_TRAPS)
end

-- The slots in a player's attributes: slot index -> defense id, empty slots missing.
function LoadoutRules.readSlots(attributes: { [string]: unknown }): { [number]: Types.DefenseId }
	local slots = {}
	for index = 1, Config.LOADOUT_SLOTS do
		local id = attributes[LoadoutRules.slotAttr(index)]
		if typeof(id) == "string" and Config.DEFENSES[id] then
			slots[index] = id
		end
	end
	return slots
end

-- The slot holding `id`, or nil.
function LoadoutRules.slotOf(slots: { [number]: Types.DefenseId }, id: Types.DefenseId): number?
	for index = 1, Config.LOADOUT_SLOTS do
		if slots[index] == id then
			return index
		end
	end
	return nil
end

-- `slots` with newly owned trap `id` in the first empty open slot (`open`, from 1), or nil when it's already in a
-- slot or no open slot is empty: a new trap never replaces one (user 2026-11-07).
function LoadoutRules.equipNew(
	slots: { [number]: Types.DefenseId },
	id: Types.DefenseId,
	open: number
): { [number]: Types.DefenseId }?
	if not Config.DEFENSES[id] or LoadoutRules.slotOf(slots, id) then
		return nil
	end
	for index = 1, math.min(open, Config.LOADOUT_SLOTS) do
		if not slots[index] then
			local new = table.clone(slots)
			new[index] = id
			return new
		end
	end
	return nil
end

-- The slot a trap bought mid-match replaces when `slots` has no empty open slot (`open`): the last open one; nil
-- when it fits in an empty one.
function LoadoutRules.replacedSlot(slots: { [number]: Types.DefenseId }, open: number): number?
	local last = math.clamp(open, 1, Config.LOADOUT_SLOTS)
	for index = 1, last do
		if not slots[index] then
			return nil
		end
	end
	return last
end

-- What changing the weapon or a trap costs in match wave `wave` (MatchRules.ATTR.Wave): free until
-- wave 1 starts (its build phase is wave 1), Config.LOADOUT_SWAP_COST after. The lobby passes nil (always free).
function LoadoutRules.swapCost(wave: number?): number
	return if wave == nil or wave <= 1 then 0 else Config.LOADOUT_SWAP_COST
end

-- `slots` with trap `id` (from the pool, LoadoutRules.pool) put in slot `index`, or nil when that's no change or
-- not allowed (a slot not open, `openSlots`, default all; a trap not in the pool; a slot holding a form not in the
-- pool). A trap already in another slot trades places with this slot's. `changed` is false
-- for such a trade (the same traps, so free).
function LoadoutRules.setTrap(
	slots: { [number]: Types.DefenseId },
	index: number,
	id: Types.DefenseId,
	sandbox: boolean?,
	unlocks: { string }?,
	open: number?
): ({ [number]: Types.DefenseId }?, boolean)
	local _, traps = LoadoutRules.pool(sandbox, unlocks)
	local limit = math.min(Config.LOADOUT_SLOTS, open or Config.LOADOUT_SLOTS)
	if index < 1 or index > limit or index % 1 ~= 0 or not table.find(traps, id) then
		return nil, false
	end
	local held = slots[index]
	if held and not table.find(traps, held) then
		return nil, false
	end
	local from = LoadoutRules.slotOf(slots, id)
	if from == index then
		return nil, false
	end
	local new = table.clone(slots)
	if from then
		new[from] = nil
		if held then
			new[from] = held
		end
	end
	new[index] = id
	return new, from == nil
end

return LoadoutRules
