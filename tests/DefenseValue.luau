--!strict
-- Strength for the price (M9 balance pass, part 1): every damaging defense at tier 0 and fully upgraded (tier III),
-- its kill-rate DPS against a reference mix (TtkRules: Goblin, Orc, Orc Full, Ogre, each weighted the same), per 100
-- coins spent, beside the stats that multiply it in a real lane (targets a strike hits, its zone). Kill-rate DPS =
-- toughness / (time to kill + one cooldown, or a weapon's first attack interval): a one-hit kill still waits that
-- long for the next enemy. Then every weapon's DPS against the same mix, beside its Cog unlock price. The Gnome
-- Hut's row is only its own pulse (TtkRules can't see gnomes): use tests/TtkLive.luau for it. Paste into MCP execute_luau (Server, during a
-- playtest: Edit mode can serve a stale module). Returns markdown.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)
local TtkRules = require(game:GetService("ServerScriptService").TtkRules)

local MIX: { { kind: Types.EnemyKind, pieces: { Types.ArmorId } } } = {
	{ kind = "Goblin", pieces = {} },
	{ kind = "Orc", pieces = {} },
	{ kind = "Orc", pieces = { "Shield", "Helmet", "Chestplate" } },
	{ kind = "Ogre", pieces = {} },
}

local function rate(result: TtkRules.Result, gap: number): number
	if result.ttk then
		return result.toughness / (result.ttk + gap)
	end
	return result.damage / TtkRules.LIMIT
end

local function mixDps(compute: (kind: Types.EnemyKind, pieces: { Types.ArmorId }) -> TtkRules.Result, gap: number)
	local cells, total = {}, 0
	for _, entry in MIX do
		local dps = rate(compute(entry.kind, entry.pieces), gap)
		table.insert(cells, string.format("%.1f", dps))
		total += dps
	end
	return total / #MIX, cells
end

local function targets(stats: Types.DefenseStats): string
	local notes = {}
	if stats.volley then
		table.insert(notes, `volley {stats.volley}`)
	end
	if stats.pierce then
		table.insert(notes, `pierce {stats.pierce}`)
	end
	if stats.chain then
		table.insert(notes, `chain {stats.chain}`)
	end
	if stats.bounces then
		table.insert(notes, `bounces {stats.bounces}`)
	end
	if stats.splash then
		table.insert(notes, `splash {stats.splash}`)
	end
	if stats.leaves then
		table.insert(notes, `{stats.leaves} r{stats.leavesRadius or "?"}`)
	end
	if stats.kind == "Trap" and not (stats.volley or stats.chain) then
		table.insert(notes, "zone")
	end
	if stats.contact then
		table.insert(notes, "contact")
	end
	return table.concat(notes, ", ")
end

local out = {
	"Defenses: kill-rate DPS vs the mix (Goblin, Orc, Orc Full, Ogre), tier 0 and tier III, per 100 coins.",
	"",
	"| Defense | Kind | Surfaces | Cost | T0 DPS | T0 /100c | Full cost | T3 DPS | T3 /100c | T3 per kind | Reach | Targets |",
	"| --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | --- | ---: | --- |",
}
for _, id in TtkRules.DEFENSES do
	local base = Config.DEFENSES[id]
	local full = base.cost
	for _, tier in base.upgrades do
		full += tier.cost
	end
	local top = #base.upgrades
	local t0 = mixDps(function(kind, pieces)
		return TtkRules.defense(id, kind, pieces, 0)
	end, base.cooldown)
	local topStats = UpgradeRules.stats(id, top) :: Types.DefenseStats
	local t3, cells = mixDps(function(kind, pieces)
		return TtkRules.defense(id, kind, pieces, top)
	end, topStats.cooldown)
	table.insert(
		out,
		string.format(
			"| %s | %s | %s | %d | %.1f | %.2f | %d | %.1f | %.2f | %s | %s | %s |",
			base.displayName,
			base.kind,
			table.concat(base.surfaces, "/"),
			base.cost,
			t0,
			t0 / base.cost * 100,
			full,
			t3,
			t3 / full * 100,
			table.concat(cells, " / "),
			tostring(topStats.reach),
			targets(topStats)
		)
	)
end

table.insert(out, "")
table.insert(out, "Weapons: kill-rate DPS vs the same mix (no perks, back to back), beside the Cog unlock base price.")
table.insert(out, "")
table.insert(out, "| Weapon | Price | DPS | per kind | Range |")
table.insert(out, "| --- | ---: | ---: | --- | ---: |")
for _, id in TtkRules.WEAPONS do
	local stats = Config.WEAPONS[id]
	local dps, cells = mixDps(function(kind, pieces)
		return TtkRules.weapon(id, kind, pieces)
	end, WeaponRules.link(stats, 1).interval)
	table.insert(
		out,
		string.format(
			"| %s | %s | %.1f | %s | %s |",
			stats.displayName,
			tostring((stats :: any).price),
			dps,
			table.concat(cells, " / "),
			tostring((stats :: any).range)
		)
	)
end
return table.concat(out, "\n")
