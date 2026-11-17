--!strict
-- Pure time-to-kill math for the 0.3.9 balance pass (DESIGN: Test range): one defense or weapon, alone and at
-- tier 0 with no perks, against one ordinary enemy kind wearing an armor set. It replays the real hit rules on a
-- simulated enemy (StatusRules statuses, combos and damage over time, ArmorRules soaking and Heavy, the crit
-- chance's expected value for weapons) in time order, so the numbers follow Config. Assumptions (`ASSUMPTIONS`):
-- the enemy stays in reach the whole time (no walking out, knocks don't move it away, no wall slams, pits or
-- Juggles), a defense strikes every cooldown from its first strike, a weapon attacks back to back and every strike
-- lands, a defense's `leaves` surface lies under the enemy from the first strike. Testable through MCP; the test
-- range's live run (tests/TtkLive.luau) prints it beside measured times.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArmorRules = require(ReplicatedStorage.Shared.ArmorRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local StatusRules = require(ReplicatedStorage.Shared.StatusRules)
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local TtkRules = {}

-- Simulated seconds before giving up (the result's `ttk` is then nil).
TtkRules.LIMIT = 120

TtkRules.ASSUMPTIONS = table.freeze({
	"tier 0, no perks, one source alone",
	"the enemy stays in reach the whole time: no walking out of a zone, knocks don't carry it away, no slams, pits or Juggles",
	"a defense strikes every cooldown from its first strike; a weapon attacks back to back, chains looping, every strike landing",
	"weapon crits as expected value (Config.CRIT, primed while Staggered or Exposed); defenses never crit",
	"a defense's leaves surface lies under the enemy from the first strike (its statuses every Config.SURFACE_TICK)",
	`time from the first damage to death, given up after {TtkRules.LIMIT} s`,
})

-- The armor sets the tables use, as the Sandbox menu's Dummies tab offers them.
TtkRules.ARMOR_SETS = table.freeze({
	{ name = "None", pieces = {} :: { Types.ArmorId } },
	{ name = "Helmet", pieces = { "Helmet" } :: { Types.ArmorId } },
	{ name = "Shield, Helmet", pieces = { "Shield", "Helmet" } :: { Types.ArmorId } },
	{ name = "Full", pieces = { "Shield", "Helmet", "Chestplate" } :: { Types.ArmorId } },
})

-- Ordinary (non-boss) enemy kinds, by max HP.
local kinds: { Types.EnemyKind } = {}
for kind, stats in Config.ENEMIES do
	if stats.boss then
		continue
	end
	-- Inserted in order (table.sort loses the kinds' type).
	local at = #kinds + 1
	for i, other in kinds do
		local otherHp = Config.ENEMIES[other :: Types.EnemyKind].maxHp
		if stats.maxHp < otherHp or (stats.maxHp == otherHp and kind < other) then
			at = i
			break
		end
	end
	table.insert(kinds, at, kind)
end
TtkRules.KINDS = table.freeze(kinds)

-- Defenses that deal damage, in build menu order.
local defenses: { Types.DefenseId } = {}
for id, stats in Config.DEFENSES do
	if stats.damage > 0 then
		table.insert(defenses, id)
	end
end
table.sort(defenses, function(a, b)
	return Config.DEFENSES[a].order < Config.DEFENSES[b].order
end)
TtkRules.DEFENSES = table.freeze(defenses)

local weapons: { Types.WeaponId } = {}
for id in Config.WEAPONS do
	table.insert(weapons, id)
end
table.sort(weapons, function(a, b)
	return Config.WEAPONS[a].order < Config.WEAPONS[b].order
end)
TtkRules.WEAPONS = table.freeze(weapons)

export type Result = {
	-- Seconds from the first damage to death; nil past LIMIT.
	ttk: number?,
	-- Strikes landed until death (or LIMIT).
	hits: number,
	-- Toughness taken off (shield, armor, HP), no overkill.
	damage: number,
	-- HP plus armor at the start.
	toughness: number,
}

type Enemy = {
	stats: Types.EnemyStats,
	hp: number,
	armor: Types.ArmorState,
	statuses: Types.StatusState,
	cc: Types.CcState,
	large: boolean,
	firstAt: number?,
	diedAt: number?,
	dealt: number,
}

local function newEnemy(kind: Types.EnemyKind, pieces: { Types.ArmorId }): Enemy
	local stats = Config.ENEMIES[kind]
	return {
		stats = stats,
		hp = stats.maxHp,
		armor = ArmorRules.new(pieces, stats.maxHp),
		statuses = {},
		cc = {},
		large = DefenseRules.isLarge(stats.size / 2),
		dealt = 0,
	}
end

local function toughness(enemy: Enemy): number
	local total = enemy.hp
	for _, piece in enemy.armor do
		total += piece.hp
	end
	return total
end

-- As EnemyService's addStatus.
local function addStatus(enemy: Enemy, status: Types.StatusId, time: number)
	if ArmorRules.allows(enemy.armor, status) then
		StatusRules.apply(enemy.statuses, enemy.cc, status, 1, time, enemy.stats.buildUp, nil, enemy.stats.ccResist)
	end
end

-- As EnemyService.damage (no Ward shield on a lone enemy).
local function damage(enemy: Enemy, amount: number, element: Types.Element, piercesArmor: boolean?, time: number)
	if enemy.diedAt or amount <= 0 then
		return
	end
	local before = toughness(enemy)
	if #enemy.armor > 0 and not piercesArmor then
		amount = ArmorRules.absorb(enemy.armor, amount, element, StatusRules.armorDamage(enemy.statuses))
	end
	enemy.hp = math.max(0, enemy.hp - amount)
	local dealt = before - toughness(enemy)
	if dealt > 0 then
		enemy.firstAt = enemy.firstAt or time
		enemy.dealt += dealt
	end
	if enemy.hp == 0 then
		enemy.diedAt = time
	end
end

-- As EnemyService.hit: statuses' damage multipliers, the first matching combo or else the element's status.
local function hit(enemy: Enemy, amount: number, element: Types.Element, piercesArmor: boolean?, time: number)
	if enemy.diedAt then
		return
	end
	local total = amount * StatusRules.damageTaken(enemy.statuses, element)
	local combo = StatusRules.combo(enemy.statuses, element)
	if combo then
		enemy.statuses[combo.status] = nil
		if combo.apply then
			addStatus(enemy, combo.apply, time)
		end
		if combo.knocksArmor then
			ArmorRules.knockOff(enemy.armor)
		end
		total += combo.damage
	else
		local status = Config.ELEMENT_STATUS[element]
		if status then
			addStatus(enemy, status, time)
		end
	end
	damage(enemy, total, element, piercesArmor, time)
end

-- Runs `strike` at the times `nextStrike` gives (each call returns the one after), with status ticks (expiry,
-- damage over time) and `surface` statuses every SURFACE_TICK from the first strike, until death or LIMIT.
local function run(
	enemy: Enemy,
	firstStrike: number,
	nextStrike: (time: number) -> number,
	strike: (time: number) -> (),
	surface: { Types.StatusId }?
): Result
	local start = toughness(enemy)
	local hits = 0
	local strikeAt = firstStrike
	local tickAt = Config.STATUS_TICK
	local surfaceAt = if surface then firstStrike else math.huge
	while not enemy.diedAt do
		local time = math.min(strikeAt, tickAt, surfaceAt)
		if time > TtkRules.LIMIT + firstStrike then
			break
		end
		if time == strikeAt then
			strike(time)
			hits += 1
			strikeAt = nextStrike(time)
		elseif time == surfaceAt then
			for _, status in surface :: { Types.StatusId } do
				addStatus(enemy, status, time)
			end
			surfaceAt += Config.SURFACE_TICK
		else
			StatusRules.expire(enemy.statuses, time)
			for element, perSecond in StatusRules.dot(enemy.statuses) do
				damage(enemy, perSecond * Config.STATUS_TICK, element :: Types.Element, false, time)
			end
			tickAt += Config.STATUS_TICK
		end
	end
	local died, first = enemy.diedAt, enemy.firstAt
	return {
		ttk = if died and first then died - first else nil,
		hits = hits,
		damage = enemy.dealt,
		toughness = start,
	}
end

-- Defense `id` at `tier` (0 when nil) striking a `kind` wearing `pieces` (DefenseService.strike).
function TtkRules.defense(id: Types.DefenseId, kind: Types.EnemyKind, pieces: { Types.ArmorId }, tier: number?): Result
	local stats = UpgradeRules.stats(id, tier or 0) :: Types.DefenseStats
	local enemy = newEnemy(kind, pieces)
	local multiplier = if enemy.large then 1 else stats.smallDamage or 1
	local statuses: { Types.StatusId } = table.clone(
		if enemy.large and stats.largeStatuses then stats.largeStatuses elseif stats.status then { stats.status } else {}
	)
	if stats.extraStatus then
		table.insert(statuses, stats.extraStatus)
	end
	local extra = stats.stacks or 0
	local elementStatus = Config.ELEMENT_STATUS[stats.element]
	local surface = if stats.leaves then Config.SURFACES[stats.leaves].statuses else nil
	local turn = 0
	-- `returns`: the way back lands its windup after the way out, the next throw a cooldown after that one.
	local out = true
	-- Hits so far, for `heat` (Hot Coals: the enemy stays on).
	local hits = 0
	return run(enemy, 0, function(time)
		if not stats.returns then
			return time + stats.cooldown
		end
		out = not out
		return time + if out then stats.cooldown - stats.windup else stats.windup
	end, function(time)
		hits += 1
		local heat = if stats.heat and stats.heatMax then math.min(1 + stats.heat * (hits - 1), stats.heatMax) else 1
		hit(enemy, stats.damage * multiplier * heat, stats.element, stats.piercesArmor, time)
		if enemy.diedAt then
			return
		end
		local cycle = stats.statusCycle
		if cycle then
			addStatus(enemy, cycle[turn % #cycle + 1], time)
			turn += 1
		end
		for _, status in statuses do
			addStatus(enemy, status, time)
		end
		for _ = 1, extra do
			for _, status in statuses do
				addStatus(enemy, status, time)
			end
			if elementStatus then
				addStatus(enemy, elementStatus, time)
			end
		end
	end, surface)
end

-- Weapon `id` attacking a `kind` wearing `pieces` back to back (WeaponService's attack, no perks).
function TtkRules.weapon(id: Types.WeaponId, kind: Types.EnemyKind, pieces: { Types.ArmorId }): Result
	local stats = Config.WEAPONS[id]
	local enemy = newEnemy(kind, pieces)
	-- Every strike to come, in time order: when, and the attack link's damage and the strike's status.
	local queue: { { at: number, damage: number, status: Types.StatusId?, element: Types.Element } } = {}
	-- Every strike lands, so a Momentum streak builds without a miss.
	local step, attackAt, landed = 0, 0, 0
	local function plan(upTo: number)
		while attackAt <= upTo do
			step += 1
			local link = WeaponRules.link(stats, step)
			for _, strike in link.strikes do
				table.insert(queue, {
					at = attackAt + strike.at,
					damage = link.damage
						* (if stats.fan then stats.fan.count else 1)
						* WeaponRules.streakBoost(stats, landed),
					status = strike.status,
					element = link.element,
				})
				landed += 1
			end
			attackAt += link.interval
		end
		table.sort(queue, function(a, b)
			return a.at < b.at
		end)
	end
	plan(0)
	local target = {
		hpShare = 1,
		has = function(status: Types.StatusId): boolean
			return enemy.statuses[status] ~= nil
		end,
		knocked = false,
		large = enemy.large,
	}
	return run(enemy, queue[1].at, function(time)
		plan(time + 1)
		-- An attack slower than the look-ahead (Arbalest, Volley Bow) still plans its next one.
		if not queue[1] then
			plan(attackAt)
		end
		return queue[1].at
	end, function(time)
		local strike =
			table.remove(queue, 1) :: { at: number, damage: number, status: Types.StatusId?, element: Types.Element }
		target.hpShare = enemy.hp / enemy.stats.maxHp
		local chance, critDamage, otherwise = PerkRules.crit({}, target)
		local expected = chance * critDamage + (1 - chance) * otherwise
		hit(enemy, strike.damage * expected, strike.element, nil, time)
		if strike.status and not enemy.diedAt then
			addStatus(enemy, strike.status, time)
		end
	end)
end

-- "4.2" seconds, "1 hit" for a kill on the first damage, or ">120" past LIMIT.
function TtkRules.format(result: Result): string
	local ttk = result.ttk
	return if ttk == 0 then "1 hit" elseif ttk then string.format("%.1f", ttk) else `>{TtkRules.LIMIT}`
end

-- A markdown table: one row per source (`names` in order), one column per kind and armor set, each cell the
-- time to kill from `compute`.
function TtkRules.table(
	names: { string },
	compute: (name: string, kind: Types.EnemyKind, pieces: { Types.ArmorId }) -> Result,
	label: (name: string) -> string
): string
	local header, rule = { "" }, { "---" }
	for _, kind in kinds do
		for _, set in TtkRules.ARMOR_SETS do
			table.insert(header, if set.name == "None" then kind else `{kind} {set.name}`)
			table.insert(rule, "---:")
		end
	end
	local lines = { `| {table.concat(header, " | ")} |`, `| {table.concat(rule, " | ")} |` }
	for _, name in names do
		local row = { label(name) }
		for _, kind in kinds do
			for _, set in TtkRules.ARMOR_SETS do
				table.insert(row, TtkRules.format(compute(name, kind :: Types.EnemyKind, set.pieces)))
			end
		end
		table.insert(lines, `| {table.concat(row, " | ")} |`)
	end
	return table.concat(lines, "\n")
end

return TtkRules
