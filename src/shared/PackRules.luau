--!strict
-- Shortcut packs (DESIGN: Monetization, 0.10.20.0): All Weapons, All Traps and All Maps, game passes (Config.PASSES)
-- that each count as owning every locked form or campaign map of its kind, later ones included. Nothing is written into
-- the profile: the server (Common.Unlocks, Common.MapProgress) adds a pack's items to what it mirrors in
-- UnlockRules.ATTR.Unlocks and EmblemRules.OWNED_ATTR while Marketplace.ownsPass says the player owns it (re-mirrored
-- when the pass attribute Products.passAttr changes), so every menu, deal, Keep It and Robux unlock reads them as owned.
-- The Shop's Passes tab (`shown`) offers the form packs only while one costs less than the player's missing forms
-- unlocked one by one with Robux, and All Maps only while a map is missing. Pure logic.
local EmblemRules = require(script.Parent.EmblemRules)
local MapRules = require(script.Parent.MapRules)
local Products = require(script.Parent.Products)
local UnlockRules = require(script.Parent.UnlockRules)

local PackRules = {}

PackRules.WEAPONS = "AllWeapons"
PackRules.TRAPS = "AllTraps"
PackRules.MAPS = "AllMaps"
-- The packs, in the Passes tab's order.
PackRules.KEYS = table.freeze({ PackRules.WEAPONS, PackRules.TRAPS, PackRules.MAPS })

-- Every campaign map that can be bought (not the free one, not a test map).
local function buyableMaps(): { string }
	local ids = {}
	for _, info in MapRules.campaign() do
		table.insert(ids, info.id)
	end
	return EmblemRules.cleanOwned(ids)
end

-- What pack `key` holds: the locked weapons, the locked traps or the buyable maps.
function PackRules.items(key: string): { string }
	if key == PackRules.WEAPONS then
		return table.clone(UnlockRules.LOCKED_WEAPONS)
	elseif key == PackRules.TRAPS then
		return table.clone(UnlockRules.LOCKED_TRAPS)
	end
	assert(key == PackRules.MAPS, `Unknown pack {key}`)
	return buyableMaps()
end

-- Whether the player with attributes `attributes` owns pack `key` (the pass attribute Marketplace sets).
function PackRules.owns(attributes: { [string]: any }, key: string): boolean
	return attributes[Products.passAttr(key)] == true
end

-- `list` plus every item of each pack in `keys` (a copy, each once).
local function withItems(list: { string }, keys: { string }): { string }
	local result = table.clone(list)
	for _, key in keys do
		for _, id in PackRules.items(key) do
			if not table.find(result, id) then
				table.insert(result, id)
			end
		end
	end
	return result
end

-- Unlocked forms `unlocks` plus every locked weapon when `weapons` (All Weapons owned), every locked trap when `traps`.
function PackRules.withForms(unlocks: { string }, weapons: boolean, traps: boolean): { string }
	local keys = {}
	if weapons then
		table.insert(keys, PackRules.WEAPONS)
	end
	if traps then
		table.insert(keys, PackRules.TRAPS)
	end
	return withItems(unlocks, keys)
end

-- Bought maps `owned` plus every buyable map when `maps` (All Maps owned), cleaned (EmblemRules.cleanOwned).
function PackRules.withMaps(owned: { string }, maps: boolean): { string }
	return EmblemRules.cleanOwned(if maps then withItems(owned, { PackRules.MAPS }) else owned)
end

-- Pack `key`'s items the player doesn't have: forms not in `unlocks`, or maps not in `ownedMaps`.
function PackRules.missing(key: string, unlocks: { string }, ownedMaps: { string }): { string }
	local have = if key == PackRules.MAPS then ownedMaps else unlocks
	local out = {}
	for _, id in PackRules.items(key) do
		if not table.find(have, id) then
			table.insert(out, id)
		end
	end
	return out
end

-- What unlocking forms `ids` one by one with Robux costs (UnlockRules.robuxProduct), nil while a price is unknown.
-- `price` reads a product's price (Products.price "Product" in the game).
function PackRules.oneByOne(ids: { string }, price: (key: string) -> number?): number?
	local total = 0
	for _, id in ids do
		local key = UnlockRules.robuxProduct(id)
		local each = key and price(key)
		if not each then
			return nil
		end
		total += each
	end
	return total
end

-- Whether the Passes tab offers pack `key` to a player who has `unlocks` and `ownedMaps` (both as mirrored: packs
-- owned included) and doesn't own it: All Maps while a map is missing; a form pack while a form is missing and it
-- costs less than those forms unlocked one by one (`packPrice` and `price` read Robux prices; an unknown price, such
-- as a placeholder pass in Studio, can't be compared, so the pack shows).
function PackRules.shown(
	key: string,
	unlocks: { string },
	ownedMaps: { string },
	packPrice: number?,
	price: (key: string) -> number?
): boolean
	local missing = PackRules.missing(key, unlocks, ownedMaps)
	if #missing == 0 then
		return false
	elseif key == PackRules.MAPS then
		return true
	end
	local separate = PackRules.oneByOne(missing, price)
	return packPrice == nil or separate == nil or packPrice < separate
end

return PackRules
