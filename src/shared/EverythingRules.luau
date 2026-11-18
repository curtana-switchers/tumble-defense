--!strict
-- Unlock Everything (Config.UNLOCK_EVERYTHING, 0.10.21.0): what it covers and which of its three products a player is
-- offered. The saved profile flag `everything` (mirrored in ATTR) counts as owning the covered passes (Marketplace,
-- so their Products.passAttr attributes show and the shortcut packs' later items come with them); the launch
-- catalog's cosmetics (`cosmetics`) are granted into the profile (Common.Everything). The offer reads only player
-- attributes the server sets, so the Shop and the server pick the same tier. Pure logic.
local Config = require(script.Parent.Config)
local CosmeticRules = require(script.Parent.CosmeticRules)
local EmblemRules = require(script.Parent.EmblemRules)
local PackRules = require(script.Parent.PackRules)
local Products = require(script.Parent.Products)
local UnlockRules = require(script.Parent.UnlockRules)

local SETTINGS = Config.UNLOCK_EVERYTHING

local EverythingRules = {}

-- The player attribute that is true once they own Unlock Everything.
EverythingRules.ATTR = "Everything"
-- The passes it counts as owning, and its products (one per tier, highest price first).
EverythingRules.PASSES = SETTINGS.passes
EverythingRules.PRODUCTS = table.freeze((function()
	local keys = {}
	for _, tier in SETTINGS.tiers do
		table.insert(keys, tier.key)
	end
	return keys
end)())

-- The launch catalog's cosmetic products: every product of each launch theme, then each launch title effect.
local products: { string } = {}
for _, themeId in SETTINGS.themes do
	assert(table.find(CosmeticRules.THEMES, themeId), `UNLOCK_EVERYTHING: {themeId} is not a sold theme`)
	for _, part in Config.THEME_PRODUCTS do
		table.insert(products, themeId .. part.suffix)
	end
end
for _, id in SETTINGS.titles do
	local key = `Title{id}`
	assert(Config.PRODUCTS[key], `UNLOCK_EVERYTHING: {key} is not a product`)
	table.insert(products, key)
end
EverythingRules.COSMETIC_PRODUCTS = table.freeze(products)
for _, key in EverythingRules.PASSES do
	assert(Config.PASSES[key], `UNLOCK_EVERYTHING: {key} is not a pass`)
end

-- Whether Unlock Everything covers product or pass `key` (hidden from its owner).
function EverythingRules.covers(key: string): boolean
	return table.find(EverythingRules.PASSES, key) ~= nil or table.find(products, key) ~= nil
end

-- Whether it covers launch theme `themeId`.
function EverythingRules.coversTheme(themeId: string): boolean
	return table.find(SETTINGS.themes, themeId) ~= nil
end

-- The cosmetics it grants (every launch cosmetic product's, each once, in product order).
function EverythingRules.cosmetics(): { string }
	local ids = {}
	for _, key in products do
		for _, id in CosmeticRules.productItems(key) do
			if not table.find(ids, id) then
				table.insert(ids, id)
			end
		end
	end
	return ids
end

-- What the offer weighs: the passes owned, the forms (unlocked, packs included), the maps and the cosmetics owned.
export type Holdings = {
	passes: { [string]: boolean },
	unlocks: { string },
	maps: { string },
	cosmetics: { string },
}

-- `attributes`' holdings (a player's, as the server mirrors them).
function EverythingRules.holdings(attributes: { [string]: any }): Holdings
	local passes = {}
	for _, key in EverythingRules.PASSES do
		passes[key] = attributes[Products.passAttr(key)] == true
	end
	return {
		passes = passes,
		unlocks = UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks]),
		maps = EmblemRules.decodeOwned(attributes[EmblemRules.OWNED_ATTR]),
		cosmetics = CosmeticRules.decodeOwned(attributes[CosmeticRules.ATTR.Owned]),
	}
end

-- The part (0 to 1) of `items` found in `have` (1 for none).
local function part(items: { string }, have: { string }): number
	if #items == 0 then
		return 1
	end
	local found = 0
	for _, id in items do
		if table.find(have, id) then
			found += 1
		end
	end
	return found / #items
end

-- What everything covered is worth (Config.UNLOCK_EVERYTHING.worth) and how much of that `holdings` already has: a
-- pass whole; a shortcut pack by the part of its forms or maps owned; a theme by the part of its Bundle; a title effect
-- whole.
function EverythingRules.worth(holdings: Holdings): (number, number)
	local total, owned = 0, 0
	local function add(worth: number, share: number)
		total += worth
		owned += worth * share
	end
	for _, key in EverythingRules.PASSES do
		local share = if holdings.passes[key] then 1 else 0
		if share == 0 and table.find(PackRules.KEYS, key) then
			share = part(PackRules.items(key), if key == PackRules.MAPS then holdings.maps else holdings.unlocks)
		end
		add(SETTINGS.worth[key], share)
	end
	for _, themeId in SETTINGS.themes do
		add(SETTINGS.worth.theme, part(CosmeticRules.productItems(themeId .. "Bundle"), holdings.cosmetics))
	end
	for _, id in SETTINGS.titles do
		add(SETTINGS.worth[id], if table.find(holdings.cosmetics, `Title{id}`) then 1 else 0)
	end
	return total, owned
end

-- The product a player with `holdings` is offered (the first tier whose `below` their owned share is under), or nil
-- when nothing it covers is missing or the tier's price (`price` reads it; nil while unknown, which shows) isn't under
-- the worth they're missing.
function EverythingRules.offer(holdings: Holdings, price: (key: string) -> number?): string?
	local total, owned = EverythingRules.worth(holdings)
	local missing = total - owned
	if missing <= 0.5 then
		return nil
	end
	local share = owned / total
	for _, tier in SETTINGS.tiers do
		if share < tier.below then
			local robux = price(tier.key)
			return if robux == nil or robux < missing then tier.key else nil
		end
	end
	return nil
end

return EverythingRules
