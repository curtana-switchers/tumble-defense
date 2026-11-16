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

-- One line of what an upgrade or perk changes: the stat's icon, a word or two telling apart two changes with one
-- icon (nil = none), its value before and after, and the unit after each number ("s", "°", " studs" or "").
export type Change = { stat: Types.StatId, note: string?, from: number, to: number, unit: string }

-- The stats a card lists, in order. Missing optional stats count as 0 (`base` added: Potent's stacks).
local SHOWN: { { stat: Types.StatId, note: string?, unit: string, get: (stats: Types.DefenseStats) -> number } } = {
	{
		stat = "Heart",
		unit = "",
		get = function(s)
			return s.hp or 0
		end,
	},
	{
		stat = "Damage",
		unit = "",
		get = function(s)
			return s.damage
		end,
	},
	{
		stat = "Clock",
		unit = "s",
		get = function(s)
			-- An aura's cooldown is only how often it pulses.
			return if s.kind == "Aura" or s.decoy then 0 else s.cooldown
		end,
	},
	{
		stat = "Range",
		unit = " studs",
		get = function(s)
			return s.reach
		end,
	},
	{
		stat = "Knockback",
		unit = "",
		get = function(s)
			return s.knockback
		end,
	},
	{
		stat = "Launch",
		unit = "",
		get = function(s)
			return s.lift
		end,
	},
	{
		stat = "Area",
		unit = " studs",
		get = function(s)
			return s.splash or 0
		end,
	},
	{
		stat = "Chain",
		unit = " studs",
		get = function(s)
			return s.chain or 0
		end,
	},
	{
		stat = "Volley",
		unit = "",
		get = function(s)
			-- No volley is one shot (Tower: `stats.volley or 1`).
			return s.volley or 1
		end,
	},
	{
		stat = "Bounces",
		unit = "",
		get = function(s)
			return s.bounces or 0
		end,
	},
	{
		stat = "Damage",
		note = "lightning",
		unit = "",
		get = function(s)
			return s.boltDamage or 0
		end,
	},
	{
		stat = "Area",
		note = "puddle",
		unit = " studs",
		get = function(s)
			return s.leavesRadius or 0
		end,
	},
	{
		stat = "Pierce",
		unit = "",
		get = function(s)
			return 1 + (s.pierce or 0)
		end,
	},
	{
		stat = "Stacks",
		unit = "",
		get = function(s)
			return 1 + (s.stacks or 0)
		end,
	},
	{
		stat = "Heart",
		note = "healed per second",
		unit = "",
		get = function(s)
			return s.heal or 0
		end,
	},
	{
		stat = "Speed",
		unit = "%",
		get = function(s)
			return math.floor((s.speedBuff or 1) * 100 - 100 + 0.5)
		end,
	},
	{
		stat = "Shield",
		unit = "%",
		get = function(s)
			return math.floor((s.resistBuff or 0) * 100 + 0.5)
		end,
	},
	{
		stat = "Clock",
		note = "cooldown cut",
		unit = "%",
		get = function(s)
			return math.floor((s.cooldownCut or 0) * 100 + 0.5)
		end,
	},
	{
		stat = "Skull",
		note = "per wave",
		unit = "",
		get = function(s)
			return s.bounties or 0
		end,
	},
	{
		stat = "Coin",
		note = "per bounty",
		unit = "",
		get = function(s)
			return s.bountyCoins or 0
		end,
	},
	{
		stat = "Heart",
		note = "gnome HP",
		unit = "",
		get = function(s)
			return s.gnomeHp or 0
		end,
	},
	{
		stat = "Clock",
		note = "gnome lifespan",
		unit = "s",
		get = function(s)
			return s.gnomeLife or 0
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
	stats.bounces = tier.bounces or stats.bounces
	stats.pierce = tier.pierce or stats.pierce
	stats.leavesRadius = tier.leavesRadius or stats.leavesRadius
	stats.boltDamage = tier.boltDamage or stats.boltDamage
	stats.hp = tier.hp or stats.hp
	stats.heal = tier.heal or stats.heal
	stats.speedBuff = tier.speedBuff or stats.speedBuff
	stats.resistBuff = tier.resistBuff or stats.resistBuff
	stats.cooldownCut = tier.cooldownCut or stats.cooldownCut
	stats.bounties = tier.bounties or stats.bounties
	stats.bountyCoins = tier.bountyCoins or stats.bountyCoins
	stats.gnomeHp = tier.gnomeHp or stats.gnomeHp
	stats.gnomeLife = tier.gnomeLife or stats.gnomeLife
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
			table.insert(list, { stat = shown.stat, note = shown.note, from = from, to = to, unit = shown.unit })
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

-- `stats`' own numbers in SHOWN order, as an icon (`stat`), a note and "12" / "1.5s" / "8 studs"; 0s left out,
-- Pierce and Stacks only past 1 (FormWords).
function UpgradeRules.listed(stats: Types.DefenseStats): { { stat: Types.StatId, note: string?, text: string } }
	local list = {}
	for _, shown in SHOWN do
		local value = shown.get(stats)
		local base = if shown.stat == "Pierce" or shown.stat == "Stacks" or shown.stat == "Volley" then 1 else 0
		if value > base then
			table.insert(
				list,
				{ stat = shown.stat, note = shown.note, text = `{UpgradeRules.short(value)}{shown.unit}` }
			)
		end
	end
	return list
end

-- `number` for a card: whole, or to at most 2 decimals.
function UpgradeRules.short(number: number): string
	return string.format("%g", math.floor(number * 100 + 0.5) / 100)
end

-- "20 → 26", "1.5s → 1.2s" or "12 → 15 studs", for the icon of `change.stat`.
function UpgradeRules.value(change: Change): string
	local unit = change.unit
	local first = if string.sub(unit, 1, 1) == " " then "" else unit
	return `{UpgradeRules.short(change.from)}{first} → {UpgradeRules.short(change.to)}{unit}`
end

-- True when `change` makes its owner stronger (a shorter wait, anything else bigger).
function UpgradeRules.helps(change: Change): boolean
	return if change.stat == "Clock" then change.to < change.from else change.to > change.from
end

return UpgradeRules
