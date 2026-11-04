--!strict
-- Pure shop rules plus the attribute names ShopService sets for clients. Testable through MCP.
-- The shop sells every trap and weapon (both pools; a form the player hasn't unlocked is a preview for that run,
-- UnlockRules, at most one an offer roll). Each build phase a player gets Config.SHOP_OFFERS random
-- items they don't have and may reroll them for coins, the price rising each time (rerollCost; no Robux rerolls,
-- 2026-11-04 review). A bought trap goes into an empty slot, or with every slot full replaces the one the player
-- picks; a bought weapon replaces theirs.
-- Defense and weapon ids never clash, so an offer is just the id.
local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)
local UnlockRules = require(script.Parent.UnlockRules)
local WeaponRules = require(script.Parent.WeaponRules)

export type BuyProblem = "Sold" | "Owned" | "BadSlot" | "TooPoor"

local ShopRules = {}

-- Player: ShopOffer1 to ShopOffer<SHOP_OFFERS> (a DefenseId or WeaponId, nil = bought or none), ShopRerolls
-- (rerolls used this build phase).
ShopRules.ATTR = table.freeze({
	Rerolls = "ShopRerolls",
})

function ShopRules.offerAttr(index: number): string
	return `ShopOffer{index}`
end

-- Every item, traps first, in menu order (not the ones always in the loadout).
local pool: { string } = {}
for _, id in BuildRules.IDS do
	if not Config.DEFENSES[id].always then
		table.insert(pool, id)
	end
end
for _, id in WeaponRules.IDS do
	assert(Config.DEFENSES[id] == nil, `Weapon id {id} is also a defense id`)
	table.insert(pool, id)
end
ShopRules.POOL = table.freeze(pool)

function ShopRules.isWeapon(id: string): boolean
	return Config.WEAPONS[id] ~= nil
end

function ShopRules.price(id: string): number
	local stats = Config.DEFENSES[id] or Config.WEAPONS[id]
	return stats.price
end

function ShopRules.displayName(id: string): string
	local stats = Config.DEFENSES[id] or Config.WEAPONS[id]
	return stats.displayName
end

-- What the player owns: their slots' traps and their weapon.
function ShopRules.owned(slots: { [number]: Types.DefenseId }, weapon: Types.WeaponId?): { string }
	local owned = {}
	for index = 1, Config.LOADOUT_SLOTS do
		if slots[index] then
			table.insert(owned, slots[index])
		end
	end
	if weapon then
		table.insert(owned, weapon)
	end
	return owned
end

-- The items a roll can pick from: not owned, split into fresh ones and ones in `avoid`. Of the previews (forms
-- not in `unlocks`) at most one joins, picked at random from the fresh ones, else from the avoided ones; the
-- rest stay out (user 2026-11-03: at most one preview a roll).
local function candidates(
	owned: { string },
	avoid: { string },
	unlocks: { string },
	random: Random
): ({ string }, { string })
	local fresh, avoided, freshPreviews, avoidedPreviews = {}, {}, {}, {}
	for _, id in pool do
		if not table.find(owned, id) then
			local previewing = not UnlockRules.has(unlocks, id)
			local list = if table.find(avoid, id)
				then (if previewing then avoidedPreviews else avoided)
				else (if previewing then freshPreviews else fresh)
			table.insert(list, id)
		end
	end
	local function pick(previews: { string }): string
		return previews[random:NextInteger(1, #previews)]
	end
	if #freshPreviews > 0 then
		table.insert(fresh, pick(freshPreviews))
	elseif #avoidedPreviews > 0 then
		table.insert(avoided, pick(avoidedPreviews))
	end
	return fresh, avoided
end

-- Up to `count` different items from the pool that aren't in `owned`, in random order, with at most one preview
-- (a form not in `unlocks`). Items in `avoid` (the offers being rerolled) only fill in when there aren't enough
-- others.
function ShopRules.roll(
	owned: { string },
	avoid: { string },
	unlocks: { string },
	count: number,
	random: Random
): { string }
	local fresh, avoided = candidates(owned, avoid, unlocks, random)
	random:Shuffle(fresh)
	random:Shuffle(avoided)
	local offers = {}
	for _, list in { fresh, avoided } do
		for _, id in list do
			if #offers >= count then
				return offers
			end
			table.insert(offers, id)
		end
	end
	return offers
end

-- The first empty slot of the `open` ones (LoadoutRules.openSlots, default all), or nil when all are full.
function ShopRules.emptySlot(slots: { [number]: Types.DefenseId }, open: number?): number?
	for index = 1, open or Config.LOADOUT_SLOTS do
		if not slots[index] then
			return index
		end
	end
	return nil
end

-- Why `id` (nil = already bought) can't be bought into slot `slot` (ignored for weapons), or nil when it can.
-- A trap must go into one of the `open` slots (LoadoutRules.openSlots, default all), an empty one while there is one.
function ShopRules.buyProblem(
	id: string?,
	slots: { [number]: Types.DefenseId },
	weapon: Types.WeaponId?,
	slot: number,
	coins: number,
	open: number?
): BuyProblem?
	if id == nil then
		return "Sold"
	end
	if ShopRules.isWeapon(id) then
		if weapon == id then
			return "Owned"
		end
	else
		for index = 1, Config.LOADOUT_SLOTS do
			if slots[index] == id then
				return "Owned"
			end
		end
		local empty = ShopRules.emptySlot(slots, open)
		if slot < 1 or slot > (open or Config.LOADOUT_SLOTS) or slot % 1 ~= 0 or (empty and slots[slot]) then
			return "BadSlot"
		end
	end
	if coins < ShopRules.price(id) then
		return "TooPoor"
	end
	return nil
end

-- Coins the next reroll costs after `rerolls` this build phase: SHOP_REROLL_COST, plus SHOP_REROLL_STEP for each
-- one already used.
function ShopRules.rerollCost(rerolls: number): number
	return Config.SHOP_REROLL_COST + Config.SHOP_REROLL_STEP * rerolls
end

-- The offers in a player's attributes: offer index -> id, bought or missing ones left out.
function ShopRules.readOffers(attributes: { [string]: unknown }): { [number]: string }
	local offers = {}
	for index = 1, Config.SHOP_OFFERS do
		local id = attributes[ShopRules.offerAttr(index)]
		if typeof(id) == "string" and (Config.DEFENSES[id] or Config.WEAPONS[id]) then
			offers[index] = id
		end
	end
	return offers
end

return ShopRules
