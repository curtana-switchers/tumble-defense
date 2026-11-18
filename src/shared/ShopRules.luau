--!strict
-- Pure shop rules plus the attribute names ShopService sets for clients. Testable through MCP.
-- The shop rents traps (DESIGN: Loadout and shop, user 2026-11-11): an offer is a trap form (any but the `always`
-- ones) the player doesn't own and doesn't have in a slot; renting it puts it in a loadout slot of their choice for
-- this run for its rent (`rentCost`, LoadoutService.rent). No weapons. Each build phase a player gets
-- Config.SHOP_OFFERS offers (all different, `roll`) and may reroll them for coins, the price rising each time
-- (rerollCost; no Robux rerolls, 2026-11-04 review). Any offer may be a good instead (Config.GOODS, user
-- 2026-11-11): a potion or kit bought into the player's tray (goodProblem) and used from it any time in the run
-- (useProblem), or the team's Core Patch, used on buying (patchCost, patchProblem; once a build phase). The tray
-- also takes goods from the saved stock (StockRules), marked per slot (trayStockAttr); `stockOnly` goods (Auto
-- Repair) are never offered.
local Config = require(script.Parent.Config)
local LoadoutRules = require(script.Parent.LoadoutRules)
local Types = require(script.Parent.Types)
local UnlockRules = require(script.Parent.UnlockRules)

export type RentProblem = "Sold" | "InLoadout" | "Closed" | "TooPoor"
export type PatchProblem = "Patched" | "FullHp" | "TooPoor"
export type GoodProblem = "Sold" | "TrayFull" | PatchProblem
export type UseProblem = "Empty" | "FullHp" | "NothingToRepair" | "BuffActive" | "AlreadyOn"

local ShopRules = {}

-- Player: ShopOffer1 to ShopOffer<SHOP_OFFERS> (a defense or good id, nil = bought), ShopRerolls (rerolls used
-- this build phase), Tray1 to Tray<TRAY_SLOTS> (a good id, nil = empty), TrayStock1 to TrayStock<TRAY_SLOTS> (true
-- when that slot's good came from the stock). Match state folder: CorePatches (Core Patches bought this run),
-- CorePatchWave (the wave whose build phase last had one).
ShopRules.ATTR = table.freeze({
	Rerolls = "ShopRerolls",
	Patches = "CorePatches",
	PatchWave = "CorePatchWave",
	-- Player: true when this match sells permanent trap unlocks (not the range or the tutorial).
	SellsUnlocks = "ShopSellsUnlocks",
	-- Player: Barricades they may still place for nothing (a Barricade Bundle), nil for none.
	FreeBarricades = "FreeBarricades",
	-- State folder: true in the test range (playtest 2026-11-12): the shop offers goods only, in order, each free
	-- and never sold out, and a reroll is free and shows the next ones (`freeOffers`).
	Free = "ShopFree",
	-- Player: true while their Auto Repair is on for the run (Config.AUTO_REPAIR).
	AutoRepair = "AutoRepair",
})

function ShopRules.offerAttr(index: number): string
	return `ShopOffer{index}`
end

function ShopRules.trayAttr(slot: number): string
	return `Tray{slot}`
end

function ShopRules.trayStockAttr(slot: number): string
	return `TrayStock{slot}`
end

-- Every trap form the shop can offer, in menu order.
local pool: { Types.DefenseId } = {}
for id, stats in Config.DEFENSES do
	if not stats.always then
		table.insert(pool, id)
	end
end
table.sort(pool, function(a, b)
	return Config.DEFENSES[a].order < Config.DEFENSES[b].order
end)
ShopRules.POOL = table.freeze(pool)

-- Every good, in menu order.
local goods: { string } = {}
for id in Config.GOODS do
	table.insert(goods, id)
end
table.sort(goods, function(a, b)
	return Config.GOODS[a].order < Config.GOODS[b].order
end)
ShopRules.GOODS = table.freeze(goods)

-- The forms a player may buy for good with Cogs at a stall (RequestBuyUnlock): every locked trap and weapon
-- (weapons too since 0.7.10.2, user 2026-11-14; only traps are rented).
local unlockable: { string } = {}
for _, id in UnlockRules.LOCKED do
	if Config.DEFENSES[id] or Config.WEAPONS[id] then
		table.insert(unlockable, id)
	end
end
ShopRules.UNLOCKABLE = table.freeze(unlockable)

-- True when `id` is a shop good (Config.GOODS).
function ShopRules.isGood(id: string): boolean
	return Config.GOODS[id] ~= nil
end

-- A trap form's, weapon's or good's name.
function ShopRules.displayName(id: string): string
	local good = Config.GOODS[id]
	local weapon = Config.WEAPONS[id]
	return if good then good.displayName elseif weapon then weapon.displayName else Config.DEFENSES[id].displayName
end

-- Coins the next Core Patch costs after `patches` this run.
function ShopRules.patchCost(patches: number): number
	return Config.CORE_PATCH.cost + Config.CORE_PATCH.step * patches
end

-- Coins offer `id` costs: a trap's rent, a good's price, the Core Patch's after `patches` this run (nothing when
-- the shop is `free`).
function ShopRules.price(id: string, patches: number, free: boolean?): number
	if free then
		return 0
	elseif id == "CorePatch" then
		return ShopRules.patchCost(patches)
	end
	local good = Config.GOODS[id]
	return if good then good.cost else ShopRules.rentCost(id)
end

-- `count` offers, at random: each a good with Config.SHOP_GOOD_CHANCE (the Core Patch only when `coreHurt`, none
-- in `bought`: the run-long ones the player already bought), else a
-- trap form not in `unlocks` and not in `slots`; all different, falling back on the other kind when one runs out.
-- Offers in `avoid` (the ones being rerolled) only fill in when there aren't enough others. Fewer when there
-- aren't enough of either. `goodsOnly` (a Challenge: no rentals) offers no traps.
function ShopRules.roll(
	avoid: { string },
	unlocks: { string },
	slots: { [number]: Types.DefenseId },
	count: number,
	random: Random,
	coreHurt: boolean,
	bought: { string },
	goodsOnly: boolean?
): { string }
	local function lists(candidates: { string }, allowed: (string) -> boolean): { { string } }
		local fresh, avoided = {}, {}
		for _, id in candidates do
			if allowed(id) then
				table.insert(if table.find(avoid, id) then avoided else fresh, id)
			end
		end
		return { fresh, avoided }
	end
	local traps = lists(pool, function(id)
		return not goodsOnly and not UnlockRules.has(unlocks, id) and not LoadoutRules.slotOf(slots, id)
	end)
	local wares = lists(goods, function(id)
		return (id ~= "CorePatch" or coreHurt) and not Config.GOODS[id].stockOnly and not table.find(bought, id)
	end)
	local function draw(from: { { string } }): string?
		for _, list in from do
			if #list > 0 then
				return table.remove(list, random:NextInteger(1, #list))
			end
		end
		return nil
	end
	local offers: { string } = {}
	while #offers < count do
		local id = if random:NextNumber() < Config.SHOP_GOOD_CHANCE
			then draw(wares) or draw(traps)
			else draw(traps) or draw(wares)
		if not id then
			break
		end
		table.insert(offers, id)
	end
	return offers
end

-- Why `offer` (nil = already rented) can't be rented into slot `slot` of `slots` (`open` of them open) with
-- `coins`, or nil when it can.
-- Coins renting trap `id` costs: what placing one costs, at least Config.SHOP_RENT_COST (0.6.16.0), so a stronger
-- trap costs more to rent.
function ShopRules.rentCost(id: string): number
	local stats = Config.DEFENSES[id]
	return math.max(Config.SHOP_RENT_COST, if stats then stats.cost else 0)
end

function ShopRules.rentProblem(
	offer: Types.DefenseId?,
	slots: { [number]: Types.DefenseId },
	slot: number,
	open: number,
	coins: number
): RentProblem?
	if offer == nil or not Config.DEFENSES[offer] then
		return "Sold" :: RentProblem
	elseif LoadoutRules.slotOf(slots, offer) then
		return "InLoadout" :: RentProblem
	elseif slot < 1 or slot > math.min(open, Config.LOADOUT_SLOTS) then
		return "Closed" :: RentProblem
	elseif coins < ShopRules.rentCost(offer) then
		return "TooPoor" :: RentProblem
	end
	return nil
end

-- Coins the next reroll costs after `rerolls` this build phase: SHOP_REROLL_COST, plus SHOP_REROLL_STEP for each
-- one already used.
-- Nothing when the shop is `free`.
function ShopRules.rerollCost(rerolls: number, free: boolean?): number
	if free then
		return 0
	end
	return Config.SHOP_REROLL_COST + Config.SHOP_REROLL_STEP * rerolls
end

-- A free shop's offers after `rerolls` (ATTR.Free): `count` goods in menu order, the next ones each reroll,
-- round and round. No Core Patch (the range's Core never falls).
function ShopRules.freeOffers(rerolls: number, count: number): { [number]: string }
	local kept: { string } = {}
	for _, id in ShopRules.GOODS do
		if id ~= "CorePatch" and not Config.GOODS[id].stockOnly then
			table.insert(kept, id)
		end
	end
	local offers: { [number]: string } = {}
	for index = 1, math.min(count, #kept) do
		offers[index] = kept[(rerolls * count + index - 1) % #kept + 1]
	end
	return offers
end

-- Why the team can't buy a Core Patch in wave `wave`'s round (its build phase and combat: `patchWave`, the wave of the last one, `hp` of
-- `maxHp` the Core's), paying with `coins` after `patches` this run, or nil when it can.
function ShopRules.patchProblem(
	wave: number,
	patchWave: number?,
	hp: number,
	maxHp: number,
	coins: number,
	patches: number
): PatchProblem?
	if patchWave == wave then
		return "Patched" :: PatchProblem
	elseif hp >= maxHp then
		return "FullHp" :: PatchProblem
	elseif coins < ShopRules.patchCost(patches) then
		return "TooPoor" :: PatchProblem
	end
	return nil
end

-- The first empty tray slot, or nil when it's full.
function ShopRules.freeTraySlot(tray: { [number]: string }): number?
	for slot = 1, Config.TRAY_SLOTS do
		if not tray[slot] then
			return slot
		end
	end
	return nil
end

-- Why good offer `offer` (nil = already bought) can't be bought into `tray` with `coins`, or nil when it can. The
-- Core Patch asks patchProblem with the rest (`wave`, `patchWave`, `hp`, `maxHp`, `patches`).
function ShopRules.goodProblem(
	offer: string?,
	tray: { [number]: string },
	coins: number,
	wave: number,
	patchWave: number?,
	hp: number,
	maxHp: number,
	patches: number
): GoodProblem?
	if offer == nil or not Config.GOODS[offer] then
		return "Sold" :: GoodProblem
	elseif offer == "CorePatch" then
		return ShopRules.patchProblem(wave, patchWave, hp, maxHp, coins, patches)
	elseif ShopRules.freeTraySlot(tray) == nil then
		return "TrayFull" :: GoodProblem
	elseif coins < Config.GOODS[offer].cost then
		return "TooPoor" :: GoodProblem
	end
	return nil
end

-- Why `good` (nil = an empty slot) can't be used now by a player at `hp` of `maxHp`, with `repairable` defenses
-- its repair would fix (theirs, or the team's for a Team kit) and `strongest` their strongest active potion buff
-- of its kind in its group (ModifierRules.strongest and groupOf: round-long or Enduring; neutral for none), or nil
-- when it can. One round-long and one Enduring potion of a kind stack, with other buffs too; a potion isn't drunk
-- while one of its own group at least as strong is active (itself included). Auto Repair isn't used while
-- `autoRepairOn`, nor a helper good (Speed Boots, Regen Tonic) while `helperOn` (on already this run). Second Chance
-- is never used from the tray.
function ShopRules.useProblem(
	good: string?,
	hp: number,
	maxHp: number,
	repairable: number,
	strongest: number,
	autoRepairOn: boolean?,
	helperOn: boolean?
): UseProblem?
	local stats = if good then Config.GOODS[good] else nil
	if not stats or stats.kind == "Patch" or stats.secondChance then
		return "Empty" :: UseProblem
	elseif (stats.autoRepair and autoRepairOn) or (stats.helper and helperOn) then
		return "AlreadyOn" :: UseProblem
	elseif stats.heal and hp >= maxHp then
		return "FullHp" :: UseProblem
	elseif stats.repair and repairable <= 0 then
		return "NothingToRepair" :: UseProblem
	elseif stats.buff and strongest >= stats.buff.value then
		return "BuffActive" :: UseProblem
	end
	return nil
end

-- The offers in a player's attributes: offer index -> defense or good id, bought or missing ones left out.
function ShopRules.readOffers(attributes: { [string]: unknown }): { [number]: string }
	local offers = {}
	for index = 1, Config.SHOP_OFFERS do
		local id = attributes[ShopRules.offerAttr(index)]
		if typeof(id) ~= "string" then
			continue
		end
		local stats = Config.DEFENSES[id]
		if (stats and not stats.always) or Config.GOODS[id] then
			offers[index] = id
		end
	end
	return offers
end

-- The tray's stocked slots in a player's attributes: slot -> good id (from the saved stock).
function ShopRules.readTrayStock(attributes: { [string]: unknown }): { [number]: string }
	local tray = ShopRules.readTray(attributes)
	for slot in table.clone(tray) do
		if attributes[ShopRules.trayStockAttr(slot)] ~= true then
			tray[slot] = nil
		end
	end
	return tray
end

-- The tray in a player's attributes: slot -> good id, empty slots left out.
function ShopRules.readTray(attributes: { [string]: unknown }): { [number]: string }
	local tray = {}
	for slot = 1, Config.TRAY_SLOTS do
		local id = attributes[ShopRules.trayAttr(slot)]
		if typeof(id) == "string" and Config.GOODS[id] and Config.GOODS[id].kind ~= "Patch" then
			tray[slot] = id
		end
	end
	return tray
end

return ShopRules
