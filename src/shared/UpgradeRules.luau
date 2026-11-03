--!strict
-- Pure upgrade rules: a defense is placed at tier 0 and upgrades through Config.DEFENSES[id].upgrades (MAX_TIER
-- of them). Each tier costs its `cost` and changes only the stats it lists; the rest carry over from the tier
-- below. Placed defenses carry their tier as BuildRules.ATTR.Tier. Testable through MCP.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local UpgradeRules = {}

UpgradeRules.MAX_TIER = 3

-- Why an upgrade fails (nil = it can go ahead).
export type UpgradeProblem = "MaxTier" | "TooPoor"

-- One line of what an upgrade or perk changes: the stat in plain words, its value before and after, and the
-- unit after each number ("s", "°", " studs" or "").
export type Change = { label: string, from: number, to: number, unit: string }

-- The stats a card lists, in order. Missing optional stats count as 0 (`base` added: Potent's stacks).
local SHOWN: { { label: string, unit: string, get: (stats: Types.DefenseStats) -> number } } = {
	{
		label = "Health",
		unit = "",
		get = function(s)
			return s.hp or 0
		end,
	},
	{
		label = "Damage per hit",
		unit = "",
		get = function(s)
			return s.damage
		end,
	},
	{
		label = "Hits every",
		unit = "s",
		get = function(s)
			return s.cooldown
		end,
	},
	{
		label = "Range",
		unit = " studs",
		get = function(s)
			return s.reach
		end,
	},
	{
		label = "Knockback",
		unit = "",
		get = function(s)
			return s.knockback
		end,
	},
	{
		label = "Launch height",
		unit = "",
		get = function(s)
			return s.lift
		end,
	},
	{
		label = "Blast size",
		unit = " studs",
		get = function(s)
			return s.splash or 0
		end,
	},
	{
		label = "Chain reach",
		unit = " studs",
		get = function(s)
			return s.chain or 0
		end,
	},
	{
		label = "Arrows per volley",
		unit = "",
		get = function(s)
			return s.volley or 0
		end,
	},
	{
		label = "Lightning damage",
		unit = "",
		get = function(s)
			return s.boltDamage or 0
		end,
	},
	{
		label = "Puddle size",
		unit = " studs",
		get = function(s)
			return s.leavesRadius or 0
		end,
	},
	{
		label = "Enemies per shot",
		unit = "",
		get = function(s)
			return 1 + (s.pierce or 0)
		end,
	},
	{
		label = "Status stacks per hit",
		unit = "",
		get = function(s)
			return 1 + (s.stacks or 0)
		end,
	},
}

local function apply(stats: Types.DefenseStats, tier: Types.DefenseTier)
	stats.damage = tier.damage or stats.damage
	stats.cooldown = tier.cooldown or stats.cooldown
	stats.reach = tier.reach or stats.reach
	stats.knockback = tier.knockback or stats.knockback
	stats.lift = tier.lift or stats.lift
	stats.splash = tier.splash or stats.splash
	stats.chain = tier.chain or stats.chain
	stats.volley = tier.volley or stats.volley
	stats.leavesRadius = tier.leavesRadius or stats.leavesRadius
	stats.boltDamage = tier.boltDamage or stats.boltDamage
	stats.hp = tier.hp or stats.hp
end

-- Built once per defense: its stats at each tier, 0 to MAX_TIER. One without its own `hp` gets Config.DEFENSE_HP,
-- raised by Config.DEFENSE_HP_TIER of it per tier.
local cache: { [Types.DefenseId]: { Types.DefenseStats } } = {}
for id, base in Config.DEFENSES do
	assert(
		#base.upgrades == UpgradeRules.MAX_TIER or #base.upgrades == 0,
		`{id} needs {UpgradeRules.MAX_TIER} upgrades or none`
	)
	local first = table.clone(base)
	first.hp = base.hp or Config.DEFENSE_HP
	local tiers = { table.freeze(first) }
	for index, tier in base.upgrades do
		local stats = table.clone(tiers[#tiers])
		apply(stats, tier)
		if not base.hp then
			stats.hp = math.floor(Config.DEFENSE_HP * (1 + Config.DEFENSE_HP_TIER * index) + 0.5)
		end
		table.insert(tiers, table.freeze(stats))
	end
	cache[id] = tiers
end

-- A tier attribute's value as a whole tier from 0 to MAX_TIER (anything else counts as 0).
function UpgradeRules.tier(value: unknown): number
	if typeof(value) ~= "number" or value ~= value then
		return 0
	end
	return math.clamp(math.floor(value), 0, UpgradeRules.MAX_TIER)
end

-- Defense `id`'s stats at `tier`, or nil for an unknown id. Frozen; shared by every caller.
function UpgradeRules.stats(id: Types.DefenseId, tier: number): Types.DefenseStats?
	local tiers = cache[id]
	return tiers and tiers[UpgradeRules.tier(tier) + 1]
end

-- The upgrade that takes defense `id` past `tier`, or nil at MAX_TIER (or for an unknown id).
function UpgradeRules.nextTier(id: Types.DefenseId, tier: number): Types.DefenseTier?
	local stats = Config.DEFENSES[id]
	return stats and stats.upgrades[tier + 1]
end

-- Why defense `id` at `tier` can't upgrade with `coins`, or nil when it can.
function UpgradeRules.problem(id: Types.DefenseId, tier: number, coins: number): UpgradeProblem?
	local nextTier = UpgradeRules.nextTier(id, tier)
	if not nextTier then
		return "MaxTier"
	end
	if coins < nextTier.cost then
		return "TooPoor"
	end
	return nil
end

-- What changes from `before` to `after`, in SHOWN order.
function UpgradeRules.diff(before: Types.DefenseStats, after: Types.DefenseStats): { Change }
	local list = {}
	for _, shown in SHOWN do
		local from, to = shown.get(before), shown.get(after)
		if from ~= to then
			table.insert(list, { label = shown.label, from = from, to = to, unit = shown.unit })
		end
	end
	return list
end

-- What upgrading defense `id` past `tier` changes, in SHOWN order. Empty at MAX_TIER.
function UpgradeRules.changes(id: Types.DefenseId, tier: number): { Change }
	local before, after =
		UpgradeRules.stats(id, tier), UpgradeRules.nextTier(id, tier) and UpgradeRules.stats(id, tier + 1)
	if not before or not after then
		return {}
	end
	return UpgradeRules.diff(before, after)
end

-- `number` for a card: whole, or to at most 2 decimals.
local function short(number: number): string
	return string.format("%g", math.floor(number * 100 + 0.5) / 100)
end

-- "Range 10 → 12 studs" (a unit without a space goes on both numbers: "Hits every 2s → 1.6s").
function UpgradeRules.describe(change: Change): string
	local unit = change.unit
	local first = if string.sub(unit, 1, 1) == " " then "" else unit
	return `{change.label} {short(change.from)}{first} → {short(change.to)}{unit}`
end

return UpgradeRules
