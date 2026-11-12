--!strict
-- Pure shop rules plus the attribute names ShopService sets for clients. Testable through MCP.
-- The shop rents traps (DESIGN: Loadout and shop, user 2026-11-11): an offer is a trap form (any but the `always`
-- ones) the player doesn't own and doesn't have in a slot; renting it puts it in a loadout slot of their choice for
-- this run for Config.SHOP_RENT_COST coins (LoadoutService.rent). No weapons. Each build phase a player gets
-- Config.SHOP_OFFERS offers (different forms, `roll`) and may reroll them for coins, the price rising each time
-- (rerollCost; no Robux rerolls, 2026-11-04 review). Goods: the team's Core Patch (patchCost, patchProblem), once a
-- build phase.
local Config = require(script.Parent.Config)
local LoadoutRules = require(script.Parent.LoadoutRules)
local Types = require(script.Parent.Types)
local UnlockRules = require(script.Parent.UnlockRules)

export type RentProblem = "Sold" | "InLoadout" | "Closed" | "TooPoor"
export type PatchProblem = "Patched" | "FullHp" | "TooPoor"

local ShopRules = {}

-- Player: ShopOffer1 to ShopOffer<SHOP_OFFERS> (a defense id, nil = rented), ShopRerolls (rerolls used this build
-- phase). Match state folder: CorePatches (Core Patches bought this run), CorePatchWave (the wave whose build phase
-- last had one).
ShopRules.ATTR = table.freeze({
	Rerolls = "ShopRerolls",
	Patches = "CorePatches",
	PatchWave = "CorePatchWave",
	-- Player: true when this match sells permanent trap unlocks (not the range, training or the tutorial).
	SellsUnlocks = "ShopSellsUnlocks",
})

function ShopRules.offerAttr(index: number): string
	return `ShopOffer{index}`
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

-- The traps a player may buy for good with Cogs at a stall (RequestBuyUnlock): the locked traps, no weapons.
local unlockable: { string } = {}
for _, id in UnlockRules.LOCKED do
	if Config.DEFENSES[id] then
		table.insert(unlockable, id)
	end
end
ShopRules.UNLOCKABLE = table.freeze(unlockable)

function ShopRules.displayName(id: Types.DefenseId): string
	return Config.DEFENSES[id].displayName
end

-- `count` offers of different forms, at random: forms not in `unlocks` and not in `slots`; forms in `avoid` (the
-- offers being rerolled) only fill in when there aren't enough others. Fewer when there aren't enough forms.
function ShopRules.roll(
	avoid: { string },
	unlocks: { string },
	slots: { [number]: Types.DefenseId },
	count: number,
	random: Random
): { Types.DefenseId }
	local fresh, avoided = {}, {}
	for _, id in pool do
		if not UnlockRules.has(unlocks, id) and not LoadoutRules.slotOf(slots, id) then
			table.insert(if table.find(avoid, id) then avoided else fresh, id)
		end
	end
	local offers: { Types.DefenseId } = {}
	for _, list in { fresh, avoided } do
		while #offers < count and #list > 0 do
			table.insert(offers, table.remove(list, random:NextInteger(1, #list)) :: string)
		end
	end
	return offers
end

-- Why `offer` (nil = already rented) can't be rented into slot `slot` of `slots` (`open` of them open) with
-- `coins`, or nil when it can.
function ShopRules.rentProblem(
	offer: Types.DefenseId?,
	slots: { [number]: Types.DefenseId },
	slot: number,
	open: number,
	coins: number
): RentProblem?
	if offer == nil then
		return "Sold" :: RentProblem
	elseif LoadoutRules.slotOf(slots, offer) then
		return "InLoadout" :: RentProblem
	elseif slot < 1 or slot > math.min(open, Config.LOADOUT_SLOTS) then
		return "Closed" :: RentProblem
	elseif coins < Config.SHOP_RENT_COST then
		return "TooPoor" :: RentProblem
	end
	return nil
end

-- Coins the next reroll costs after `rerolls` this build phase: SHOP_REROLL_COST, plus SHOP_REROLL_STEP for each
-- one already used.
function ShopRules.rerollCost(rerolls: number): number
	return Config.SHOP_REROLL_COST + Config.SHOP_REROLL_STEP * rerolls
end

-- Coins the next Core Patch costs after `patches` this run.
function ShopRules.patchCost(patches: number): number
	return Config.CORE_PATCH.cost + Config.CORE_PATCH.step * patches
end

-- Why the team can't buy a Core Patch in wave `wave`'s build phase (`patchWave`: the wave of the last one, `hp` of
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

-- The offers in a player's attributes: offer index -> defense id, rented or missing ones left out.
function ShopRules.readOffers(attributes: { [string]: unknown }): { [number]: Types.DefenseId }
	local offers = {}
	for index = 1, Config.SHOP_OFFERS do
		local id = attributes[ShopRules.offerAttr(index)]
		local stats = if typeof(id) == "string" then Config.DEFENSES[id] else nil
		if stats and not stats.always then
			offers[index] = id :: string
		end
	end
	return offers
end

return ShopRules
