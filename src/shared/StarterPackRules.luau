--!strict
-- The Starter Pack (Config.STARTER_PACK, Common.StarterPack): once per player, 1 locked weapon and 1 locked trap they
-- pick, Cogs, a title and confetti. Pure logic. The server mirrors whether it's bought in the player attribute
-- ATTR.Bought.
local Config = require(script.Parent.Config)
local UnlockRules = require(script.Parent.UnlockRules)

local StarterPackRules = {}

StarterPackRules.ATTR = table.freeze({
	-- true once the player bought the Starter Pack.
	Bought = "StarterPackBought",
})

export type Kind = "Weapons" | "Traps"

local function statsOf(id: string): { price: number, displayName: string }
	return Config.WEAPONS[id] or Config.DEFENSES[id]
end

-- The forms of `kind` a player owning `unlocks` may pick: locked, not owned, base price STARTER_PACK.maxPrice at
-- most; cheapest first, then by name.
function StarterPackRules.choices(unlocks: { string }, kind: Kind): { string }
	local list = {}
	for _, id in UnlockRules.LOCKED do
		local weapon = Config.WEAPONS[id] ~= nil
		if
			weapon == (kind == "Weapons")
			and statsOf(id).price <= Config.STARTER_PACK.maxPrice
			and not table.find(unlocks, id)
		then
			table.insert(list, id)
		end
	end
	table.sort(list, function(a, b)
		local priceA, priceB = statsOf(a).price, statsOf(b).price
		if priceA ~= priceB then
			return priceA < priceB
		end
		return statsOf(a).displayName < statsOf(b).displayName
	end)
	return list
end

-- Whether a player owning `unlocks` may buy the pack with picks `weapon` and `trap`: each one of its kind's choices,
-- or "" when that kind has none left.
function StarterPackRules.valid(unlocks: { string }, weapon: string, trap: string): boolean
	local function fits(kind: Kind, id: string): boolean
		local choices = StarterPackRules.choices(unlocks, kind)
		return if #choices == 0 then id == "" else table.find(choices, id) ~= nil
	end
	return fits("Weapons", weapon) and fits("Traps", trap)
end

-- Whether the pack still gives a player owning `unlocks` something to pick (the banner and Passes row offer it).
function StarterPackRules.hasChoices(unlocks: { string }): boolean
	return #StarterPackRules.choices(unlocks, "Weapons") > 0 or #StarterPackRules.choices(unlocks, "Traps") > 0
end

return StarterPackRules
