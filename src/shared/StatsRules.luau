--!strict
-- The match stats' records: StatsService keeps them, StatsView and the end screen show them. Each player has one
-- record per form they used (their weapons and trap forms, by WeaponId or DefenseId) inside a player record with
-- their coins and the damage they took; the team has its own. Form and player records hold only numbers and
-- tables of numbers, so `add` folds one into another: ProgressService adds each run's to the player's lifetime
-- record in their profile (Common.LifetimeStats), which also keeps their best run and their last run (Run).
local Config = require(script.Parent.Config)

-- Counters on a form record. coreSaved: the Core damage its kills' enemies would have dealt.
export type FormStat =
	"kills"
	| "eliteKills"
	| "bossKills"
	| "statuses"
	| "cc"
	| "combos"
	| "knocks"
	| "slams"
	| "juggles"
	| "pitKills"
	| "assists"
	| "coreSaved"
	| "placed"
	| "sold"

export type FormRecord = {
	-- Shield, armor and HP taken off enemies (no overkill), by element.
	damage: { [string]: number },
	kills: number,
	eliteKills: number,
	bossKills: number,
	statuses: number,
	cc: number,
	combos: number,
	knocks: number,
	slams: number,
	juggles: number,
	pitKills: number,
	-- Enemies it damaged, knocked or statused that another form (anyone's) then killed.
	assists: number,
	coreSaved: number,
	placed: number,
	sold: number,
}

export type PlayerStat = "coinsEarned" | "coinsSpent" | "damageTaken" | "downs"

export type PlayerRecord = {
	forms: { [string]: FormRecord },
	coinsEarned: number,
	coinsSpent: number,
	damageTaken: number,
	downs: number,
}

-- Core damage taken, waves cleared, and the server times the first combat began and the match ended (0 = not yet).
export type Team = { coreDamage: number, waves: number, startedAt: number, endedAt: number }

export type PlayerEntry = { userId: number, name: string, record: PlayerRecord }

-- What the server sends a client (RequestStats).
export type Snapshot = { players: { PlayerEntry }, team: Team }

-- A saved run (the profile's `lastRun`): its stats, the team's score, how far it got and how it ended ("Won",
-- "Lost", or "Left" for a player who left it before the end; "" for none yet). `kind`: a Survival run's kind
-- (Types.RunKind; nil for the tutorial).
export type Run = { snapshot: Snapshot, score: number, wave: number, waves: number, result: string, kind: string? }

-- A player's best single run: its score, waves cleared, and their own kills and damage.
export type Best = { score: number, waves: number, kills: number, damage: number }

-- One end screen highlight: what it is (and its icon: Damage, Skull, Trap), who and how much.
export type Highlight = { title: string, icon: string, name: string, value: number }

local StatsRules = {}

-- The attributes a placed defense carries its own stats in (the defense card).
StatsRules.ATTR = table.freeze({
	Damage = "StatDamage",
	Kills = "StatKills",
})

-- Seconds between a client's snapshot requests while the stats show.
StatsRules.REFRESH = 1

function StatsRules.newForm(): FormRecord
	return {
		damage = {},
		kills = 0,
		eliteKills = 0,
		bossKills = 0,
		statuses = 0,
		cc = 0,
		combos = 0,
		knocks = 0,
		slams = 0,
		juggles = 0,
		pitKills = 0,
		assists = 0,
		coreSaved = 0,
		placed = 0,
		sold = 0,
	}
end

function StatsRules.newPlayer(): PlayerRecord
	return { forms = {}, coinsEarned = 0, coinsSpent = 0, damageTaken = 0, downs = 0 }
end

function StatsRules.newTeam(): Team
	return { coreDamage = 0, waves = 0, startedAt = 0, endedAt = 0 }
end

function StatsRules.newRun(): Run
	return { snapshot = { players = {}, team = StatsRules.newTeam() }, score = 0, wave = 0, waves = 0, result = "" }
end

function StatsRules.newBest(): Best
	return { score = 0, waves = 0, kills = 0, damage = 0 }
end

-- Adds every number in `from`, times `scale` (1 when nil), to the same field of `into`, through nested tables
-- (made in `into` as needed). For form and player records.
function StatsRules.add(into: { [string]: any }, from: { [string]: any }, scale: number?)
	for key, value in from do
		if type(value) == "number" then
			into[key] = (into[key] or 0) + value * (scale or 1)
		elseif type(value) == "table" then
			local nested = into[key] or {}
			into[key] = nested
			StatsRules.add(nested, value, scale)
		end
	end
end

-- A copy of player record `record`.
function StatsRules.copy(record: PlayerRecord): PlayerRecord
	local copy = StatsRules.newPlayer()
	StatsRules.add(copy :: any, record :: any)
	return copy
end

-- What player record `now` gained since `before` (an earlier copy of it).
function StatsRules.diff(now: PlayerRecord, before: PlayerRecord): PlayerRecord
	local gained = StatsRules.copy(now)
	StatsRules.add(gained :: any, before :: any, -1)
	return gained
end

-- `best` raised to `run`'s numbers where they beat it: the team's `score` and `waves`, and `record`'s kills and
-- damage.
function StatsRules.raiseBest(best: Best, score: number, waves: number, record: PlayerRecord)
	local total = StatsRules.total(record)
	best.score = math.max(best.score, math.floor(score))
	best.waves = math.max(best.waves, waves)
	best.kills = math.max(best.kills, total.kills)
	best.damage = math.max(best.damage, math.floor(StatsRules.damage(total)))
end

-- Total damage of a form record, every element together.
function StatsRules.damage(record: FormRecord): number
	local total = 0
	for _, amount in record.damage do
		total += amount
	end
	return total
end

-- A player's forms added into one record.
function StatsRules.total(record: PlayerRecord): FormRecord
	local total = StatsRules.newForm()
	for _, form in record.forms do
		StatsRules.add(total :: any, form :: any)
	end
	return total
end

-- A player's forms, most damage first (then by name), as { form, record }.
function StatsRules.formsInOrder(record: PlayerRecord): { { form: string, record: FormRecord } }
	local list = {}
	for form, formRecord in record.forms do
		table.insert(list, { form = form, record = formRecord, damage = StatsRules.damage(formRecord) })
	end
	table.sort(list, function(a, b)
		if a.damage ~= b.damage then
			return a.damage > b.damage
		end
		return a.form < b.form
	end)
	local result = {}
	for i, entry in list do
		result[i] = { form = entry.form, record = entry.record }
	end
	return result
end

-- A form's display name: a trap's or a weapon's.
function StatsRules.formName(form: string): string
	local defense = Config.DEFENSES[form]
	if defense then
		return defense.displayName
	end
	local weapon = Config.WEAPONS[form]
	return if weapon then weapon.displayName else form
end

-- Seconds of the run so far (to `endedAt` once it ended), at server time `now`.
function StatsRules.elapsed(team: Team, now: number): number
	if team.startedAt <= 0 then
		return 0
	end
	return math.max(0, (if team.endedAt > 0 then team.endedAt else now) - team.startedAt)
end

-- `n` rounded for a stats cell: 950, 1.2k, 34k, 1.5M.
function StatsRules.short(n: number): string
	local value = math.round(n)
	if math.abs(value) < 1000 then
		return tostring(value)
	elseif math.abs(value) < 10000 then
		return (string.format("%.1fk", value / 1000):gsub("%.0k", "k"))
	elseif math.abs(value) < 1000000 then
		return `{math.round(value / 1000)}k`
	end
	return (string.format("%.1fM", value / 1000000):gsub("%.0M", "M"))
end

-- Minutes and seconds: 7:05.
function StatsRules.clock(seconds: number): string
	local whole = math.floor(seconds)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- The end screen's highlights, each only when someone scored in it: top damage and most kills (players), and the
-- best defense (the trap form, of any player, with the most damage).
function StatsRules.highlights(snapshot: Snapshot): { Highlight }
	local topDamage: Highlight? = nil
	local topKills: Highlight? = nil
	local bestDefense: Highlight? = nil
	for _, entry in snapshot.players do
		local total = StatsRules.total(entry.record)
		local damage = StatsRules.damage(total)
		if damage > 0 and (not topDamage or damage > topDamage.value) then
			topDamage = { title = "Top damage", icon = "Damage", name = entry.name, value = damage }
		end
		if total.kills > 0 and (not topKills or total.kills > topKills.value) then
			topKills = { title = "Most kills", icon = "Skull", name = entry.name, value = total.kills }
		end
		for form, record in entry.record.forms do
			local formDamage = StatsRules.damage(record)
			if Config.DEFENSES[form] and formDamage > 0 and (not bestDefense or formDamage > bestDefense.value) then
				bestDefense = {
					title = "Best defense",
					icon = "Trap",
					name = `{StatsRules.formName(form)} ({entry.name})`,
					value = formDamage,
				}
			end
		end
	end
	local list = {}
	if topDamage then
		table.insert(list, topDamage)
	end
	if topKills then
		table.insert(list, topKills)
	end
	if bestDefense then
		table.insert(list, bestDefense)
	end
	return list
end

return StatsRules
