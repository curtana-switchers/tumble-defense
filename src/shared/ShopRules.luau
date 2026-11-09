--!strict
-- Pure shop rules plus the attribute names ShopService sets for clients. Testable through MCP.
-- The shop sells one-time traps (DESIGN: Loadout and shop, 0.4.12.0): an offer is one placement of a trap form
-- (any but the `always` ones; a form the player hasn't unlocked is a Preview, and those come up
-- Config.SHOP_UNOWNED_WEIGHT times as often, user 2026-11-08) at an upgrade tier drawn from Config.SHOP_TIER_ODDS. A bought one waits in the player's tray (Config.SHOP_TRAY spots) until
-- placed. No weapons. Each build phase a player gets Config.SHOP_OFFERS offers (different forms where it can, `roll`) and may reroll
-- them for coins, the price rising each time (rerollCost; no Robux rerolls, 2026-11-04 review). Goods: the team's
-- Core Patch (patchCost, patchProblem), once a build phase.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)
local UnlockRules = require(script.Parent.UnlockRules)
local UpgradeRules = require(script.Parent.UpgradeRules)

export type BuyProblem = "Sold" | "TrayFull" | "TooPoor"
export type PatchProblem = "Patched" | "FullHp" | "TooPoor"
-- A trap form at an upgrade tier: a shop offer or a tray spot.
export type Item = { id: Types.DefenseId, tier: number }

local ShopRules = {}

-- Player: ShopOffer1 to ShopOffer<SHOP_OFFERS> and ShopTray1 to ShopTray<SHOP_TRAY> (`encode`d items, nil =
-- bought / empty), ShopRerolls (rerolls used this build phase). Match state folder: CorePatches (Core Patches
-- bought this run), CorePatchWave (the wave whose build phase last had one).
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

function ShopRules.trayAttr(index: number): string
	return `ShopTray{index}`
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

-- "id:tier".
function ShopRules.encode(item: Item): string
	return `{item.id}:{item.tier}`
end

-- An attribute's item, or nil when it isn't one.
function ShopRules.decode(value: unknown): Item?
	if typeof(value) ~= "string" then
		return nil
	end
	local id, tier = string.match(value, "^(%w+):(%d)$")
	local stats = id and Config.DEFENSES[id]
	local number = tonumber(tier)
	if not stats or stats.always or not number or number > #stats.upgrades then
		return nil
	end
	return { id = id :: string, tier = number }
end

-- Coins for one placement of `id` at `tier`: SHOP_MARKUP times its place cost and its upgrades up to `tier`,
-- rounded to SHOP_ROUND.
function ShopRules.price(id: Types.DefenseId, tier: number): number
	local stats = Config.DEFENSES[id]
	local total = stats.cost
	for index = 1, math.min(tier, #stats.upgrades) do
		total += stats.upgrades[index].cost
	end
	local round = Config.SHOP_ROUND
	return math.floor(total * Config.SHOP_MARKUP / round + 0.5) * round
end

function ShopRules.displayName(id: Types.DefenseId): string
	return Config.DEFENSES[id].displayName
end

-- The tier weights (tiers 0 up) for offers in wave `wave`'s build phase.
function ShopRules.tierWeights(wave: number): { number }
	local weights = Config.SHOP_TIER_ODDS[1].weights
	for _, row in Config.SHOP_TIER_ODDS do
		if wave >= row.wave then
			weights = row.weights
		end
	end
	return weights
end

-- A random tier for `id` in wave `wave` (weights past its last tier left out).
function ShopRules.rollTier(id: Types.DefenseId, wave: number, random: Random): number
	local weights = ShopRules.tierWeights(wave)
	local top = math.min(#weights - 1, #Config.DEFENSES[id].upgrades, UpgradeRules.MAX_TIER)
	local total = 0
	for tier = 0, top do
		total += weights[tier + 1]
	end
	local pick = random:NextNumber() * total
	for tier = 0, top do
		pick -= weights[tier + 1]
		if pick < 0 then
			return tier
		end
	end
	return top
end

-- Takes one form out of `list` at random, each owned one (in `unlocks`) weighing 1 and each other
-- Config.SHOP_UNOWNED_WEIGHT.
local function draw(list: { string }, unlocks: { string }, random: Random): string
	local total = 0
	for _, id in list do
		total += if UnlockRules.has(unlocks, id) then 1 else Config.SHOP_UNOWNED_WEIGHT
	end
	local pick = random:NextNumber() * total
	for index, id in list do
		pick -= if UnlockRules.has(unlocks, id) then 1 else Config.SHOP_UNOWNED_WEIGHT
		if pick < 0 then
			return table.remove(list, index) :: string
		end
	end
	return table.remove(list) :: string
end

-- `count` offers, each at a tier for `wave` (rollTier), forms the player doesn't own (not in `unlocks`) heavily
-- favoured (`draw`). Different forms first; forms in `avoid` (the offers being rerolled) only fill in when there
-- aren't enough others, and with too few forms unlocked ones repeat, each at its own tier.
function ShopRules.roll(avoid: { string }, unlocks: { string }, count: number, wave: number, random: Random): { Item }
	local fresh, avoided = {}, {}
	for _, id in pool do
		table.insert(if table.find(avoid, id) then avoided else fresh, id)
	end
	local offers: { Item } = {}
	for _, list in { fresh, avoided } do
		while #offers < count and #list > 0 do
			local id = draw(list, unlocks, random)
			table.insert(offers, { id = id, tier = ShopRules.rollTier(id, wave, random) })
		end
	end
	local unlocked = {}
	for _, id in pool do
		if UnlockRules.has(unlocks, id) then
			table.insert(unlocked, id)
		end
	end
	while #offers < count and #unlocked > 0 do
		local id = unlocked[random:NextInteger(1, #unlocked)]
		table.insert(offers, { id = id, tier = ShopRules.rollTier(id, wave, random) })
	end
	return offers
end

-- The first empty spot of `tray`, or nil when it is full.
function ShopRules.freeSpot(tray: { [number]: Item }): number?
	for index = 1, Config.SHOP_TRAY do
		if not tray[index] then
			return index
		end
	end
	return nil
end

-- Why `offer` (nil = already bought) can't be bought into `tray` with `coins`, or nil when it can.
function ShopRules.buyProblem(offer: Item?, tray: { [number]: Item }, coins: number): BuyProblem?
	if offer == nil then
		return "Sold"
	elseif not ShopRules.freeSpot(tray) then
		return "TrayFull"
	elseif coins < ShopRules.price(offer.id, offer.tier) then
		return "TooPoor"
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

-- Items in `attributes` under `name(index)` for index 1 to `count`: index -> item, empty ones left out.
local function readItems(attributes: { [string]: unknown }, name: (number) -> string, count: number): { [number]: Item }
	local items: { [number]: Item } = {}
	for index = 1, count do
		local item = ShopRules.decode(attributes[name(index)])
		if item then
			items[index] = item
		end
	end
	return items
end

-- The offers in a player's attributes: offer index -> item, bought or missing ones left out.
function ShopRules.readOffers(attributes: { [string]: unknown }): { [number]: Item }
	return readItems(attributes, ShopRules.offerAttr, Config.SHOP_OFFERS)
end

-- The tray in a player's attributes: spot -> item, empty ones left out.
function ShopRules.readTray(attributes: { [string]: unknown }): { [number]: Item }
	return readItems(attributes, ShopRules.trayAttr, Config.SHOP_TRAY)
end

return ShopRules
