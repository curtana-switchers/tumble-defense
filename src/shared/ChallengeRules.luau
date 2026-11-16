--!strict
-- The Daily and Weekly Challenges (DESIGN: Challenges; Config.CHALLENGE). Pure logic. Each kind's run is the same
-- for everyone over its period: the UTC day for the Daily, the UTC week from Monday for the Weekly (`period`), made
-- from the period's number alone (`roll`) so every server agrees without saving it. The Daily is rolled: the campaign
-- maps in turn, then from a Random seeded by the day a stage, a weapon, the traps and the Dares (lists sorted before
-- drawing, never table order). The Weekly is the next curated run of Config.WEEKLY_CHALLENGES. Adding a map or form
-- changes the Dailies after it lands, and the current one too. Each kind's boards rank a run's score per period,
-- solo and team apart (`boardKey`).
local Config = require(script.Parent.Config)
local LoadoutRules = require(script.Parent.LoadoutRules)
local MapRules = require(script.Parent.MapRules)
local Types = require(script.Parent.Types)
local WeaponRules = require(script.Parent.WeaponRules)

local CHALLENGE = Config.CHALLENGE

local ChallengeRules = {}

-- The kinds, in the order players see them (pads, boards).
local KINDS: { Types.ChallengeKind } = { "Daily", "Weekly" }
table.freeze(KINDS)
ChallengeRules.KINDS = KINDS

-- MatchState attributes: the kind of challenge a run plays and its period (both nil off one).
ChallengeRules.ATTR = "Challenge"
ChallengeRules.PERIOD_ATTR = "ChallengePeriod"

-- The player attribute holding the last period of `kind` whose bonus they were paid (lobby and match, from the
-- profile).
function ChallengeRules.claimedAttr(kind: Types.ChallengeKind): string
	return if kind == "Daily" then "DailyClaimed" else "ChallengeClaimed"
end

local SURFACES: { Types.GridSurface } = { "Floor", "Wall", "Ceiling" }

-- Every Dare, by name.
local dareIds: { Types.PerkId } = {}
for id, stats in Config.PERKS do
	if stats.kind == "Dare" then
		table.insert(dareIds, id)
	end
end
table.sort(dareIds)

-- Weapons a Daily may hand out: all but the starting one (DEFAULT_WEAPON), in picker order.
local weaponIds: { Types.WeaponId } = {}
for _, id in WeaponRules.IDS do
	if id ~= Config.DEFAULT_WEAPON then
		table.insert(weaponIds, id)
	end
end

assert(CHALLENGE.stages.from >= 1 and CHALLENGE.stages.to <= #Config.STAGES, "Config.CHALLENGE.stages out of range")
assert(CHALLENGE.stages.from <= CHALLENGE.stages.to, "Config.CHALLENGE.stages runs backwards")
assert(CHALLENGE.traps >= 4 and CHALLENGE.traps <= Config.LOADOUT_SLOTS, "Config.CHALLENGE.traps: 4 to the slots")
assert(CHALLENGE.dares <= #dareIds, "Config.CHALLENGE.dares: more than there are Dares")
assert(#weaponIds > 0, "No weapon for the Daily Challenge")
for _, kind in ChallengeRules.KINDS do
	assert(CHALLENGE.bonus[kind], `Config.CHALLENGE.bonus: no {kind}`)
end

-- Whether `traps` has a Tower and a trap for each surface.
local function buildsEverywhere(traps: { Types.DefenseId }): boolean
	local tower = false
	local surfaces: { [string]: boolean } = {}
	for _, id in traps do
		local stats = Config.DEFENSES[id]
		tower = tower or stats.kind == "Tower"
		for _, surface in stats.surfaces do
			surfaces[surface] = true
		end
	end
	return tower and surfaces.Floor == true and surfaces.Wall == true and surfaces.Ceiling == true
end

assert(#Config.WEEKLY_CHALLENGES > 0, "Config.WEEKLY_CHALLENGES is empty")
for index, entry in Config.WEEKLY_CHALLENGES do
	local name = `Config.WEEKLY_CHALLENGES[{index}] ({entry.title})`
	local map = MapRules.get(entry.map)
	assert(map and not map.test, `{name}: {entry.map} is not a campaign map`)
	assert(Config.STAGES[entry.stage], `{name}: no stage {entry.stage}`)
	assert(
		Config.WEAPONS[entry.weapon] and entry.weapon ~= Config.DEFAULT_WEAPON,
		`{name}: weapon {entry.weapon} can't be handed out`
	)
	assert(#entry.traps >= 4 and #entry.traps <= Config.LOADOUT_SLOTS, `{name}: 4 traps to the slots`)
	for i, id in entry.traps do
		assert(table.find(LoadoutRules.SANDBOX_TRAPS, id), `{name}: trap {id} can't go in a slot`)
		assert(table.find(entry.traps, id) == i, `{name}: trap {id} twice`)
	end
	assert(buildsEverywhere(entry.traps), `{name}: needs a Tower and a Floor, Wall and Ceiling trap`)
	for _, id in entry.dares do
		assert(table.find(dareIds, id), `{name}: {id} is not a Dare`)
	end
end

local DAY = 86400
local WEEK = 7 * DAY
-- Unix time 0 was a Thursday: weeks start 3 days later, on Mondays.
local MONDAY = 3 * DAY

-- The UTC week (from Monday) of unix time `time`, and seconds until the next starts.
function ChallengeRules.week(time: number): (number, number)
	local shifted = time + MONDAY
	return shifted // WEEK, WEEK - shifted % WEEK
end

-- The UTC day of unix time `time`, and seconds until the next starts.
function ChallengeRules.day(time: number): (number, number)
	return time // DAY, DAY - time % DAY
end

-- `kind`'s period (its UTC day or week) at unix time `time`, and seconds until the next starts.
function ChallengeRules.period(kind: Types.ChallengeKind, time: number): (number, number)
	if kind == "Daily" then
		return ChallengeRules.day(time)
	end
	return ChallengeRules.week(time)
end

-- The week whose wave order a challenge's run plays (SurvivalWaves.order): the Weekly's own, the Daily's day's.
function ChallengeRules.waveWeek(ref: Types.ChallengeRef): number
	return if ref.kind == "Daily" then (ChallengeRules.week(ref.period * DAY)) else ref.period
end

-- Whether `value` names a kind (a remote's argument, a teleport note).
function ChallengeRules.isKind(value: unknown): boolean
	return type(value) == "string" and table.find(ChallengeRules.KINDS, value :: any) ~= nil
end

-- "Daily Challenge", "Weekly Challenge".
function ChallengeRules.title(kind: Types.ChallengeKind): string
	return `{kind} Challenge`
end

-- A random entry of `list` that `allowed` takes and `taken` doesn't hold, or nil.
local function draw<T>(list: { T }, random: Random, taken: { T }, allowed: ((T) -> boolean)?): T?
	local free = {}
	for _, item in list do
		if not table.find(taken, item) and (allowed == nil or allowed(item)) then
			table.insert(free, item)
		end
	end
	return if #free > 0 then free[random:NextInteger(1, #free)] else nil
end

local function byOrder(traps: { Types.DefenseId })
	table.sort(traps, function(a, b)
		return Config.DEFENSES[a].order < Config.DEFENSES[b].order
	end)
end

-- Day `day`'s Daily run.
local function rollDaily(day: number): Types.ChallengeRun
	local maps = MapRules.campaign()
	assert(#maps > 0, "No campaign map for the Daily Challenge")
	local random = Random.new(day * 7919 + 211)
	local map = maps[day % #maps + 1].id
	local stage = random:NextInteger(CHALLENGE.stages.from, CHALLENGE.stages.to)
	local weapon = weaponIds[random:NextInteger(1, #weaponIds)]
	local pool = LoadoutRules.SANDBOX_TRAPS
	local traps: { Types.DefenseId } = {}
	local function add(allowed: ((Types.DefenseId) -> boolean)?)
		local id = draw(pool, random, traps, allowed)
		if id then
			table.insert(traps, id)
		end
	end
	-- A Tower, then a trap for each surface, so every day can build on floors, walls and ceilings.
	add(function(id)
		return Config.DEFENSES[id].kind == "Tower"
	end)
	for _, surface in SURFACES do
		add(function(id)
			return table.find(Config.DEFENSES[id].surfaces, surface) ~= nil
		end)
	end
	while #traps < CHALLENGE.traps and #traps < #pool do
		add()
	end
	byOrder(traps)
	local dares: { Types.PerkId } = {}
	while #dares < CHALLENGE.dares do
		table.insert(dares, draw(dareIds, random, dares) :: Types.PerkId)
	end
	return {
		kind = "Daily",
		period = day,
		map = map,
		stage = stage,
		weapon = weapon,
		traps = traps,
		dares = dares,
	}
end

-- The Weekly Challenge entry week `week` plays.
function ChallengeRules.weeklyEntry(week: number): Types.ChallengeEntry
	return Config.WEEKLY_CHALLENGES[week % #Config.WEEKLY_CHALLENGES + 1]
end

-- `kind`'s run in period `period` (ChallengeRules.period). Its traps are in build menu order.
function ChallengeRules.roll(kind: Types.ChallengeKind, period: number): Types.ChallengeRun
	if kind == "Daily" then
		return rollDaily(period)
	end
	local entry = ChallengeRules.weeklyEntry(period)
	local traps = table.clone(entry.traps)
	byOrder(traps)
	return {
		kind = "Weekly",
		period = period,
		title = entry.title,
		map = entry.map,
		stage = entry.stage,
		weapon = entry.weapon,
		traps = traps,
		dares = table.clone(entry.dares),
	}
end

-- The stage's own Dares, then the challenge's.
function ChallengeRules.allDares(info: Types.ChallengeRun): { Types.PerkId }
	local stageDares = Config.STAGES[info.stage].dares
	local all = table.clone(stageDares) :: { Types.PerkId }
	table.move(info.dares, 1, #info.dares, #all + 1, all)
	return all
end

-- Dares as players read them, each once with its stacks: "Ironclad ×2, Shieldwall, Glowing".
function ChallengeRules.dareText(dares: { Types.PerkId }): string
	local order: { Types.PerkId } = {}
	local counts: { [string]: number } = {}
	for _, perk in dares do
		if not counts[perk] then
			table.insert(order, perk)
		end
		counts[perk] = (counts[perk] or 0) + 1
	end
	local parts = {}
	for _, perk in order do
		local name = Config.PERKS[perk].displayName
		table.insert(parts, if counts[perk] > 1 then `{name} ×{counts[perk]}` else name)
	end
	return table.concat(parts, ", ")
end

-- The key of `kind`'s board in period `period` (`team`: parties of 2 or more, else solo): its attribute on the
-- lobby's LeaderboardRules.FOLDER, and its store's name after the stores' prefix. "Challenge_D20408_Solo",
-- "Challenge_W2915_Team".
function ChallengeRules.boardKey(kind: Types.ChallengeKind, period: number, team: boolean): string
	return `Challenge_{if kind == "Daily" then "D" else "W"}{period}_{if team then "Team" else "Solo"}`
end

-- A board key's kind and period (ChallengeRules.boardKey), or nil for any other key.
function ChallengeRules.parseKey(key: string): (Types.ChallengeKind?, number?)
	local letter, digits = string.match(key, "^Challenge_([DW])(%d+)_")
	if not letter or not digits then
		return nil, nil
	end
	local kind: Types.ChallengeKind = if letter == "D" then "Daily" else "Weekly"
	return kind, tonumber(digits)
end

-- Time left as players read it: "3d 4h", "5h 12m", "9m".
function ChallengeRules.timeLeft(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local days, hours, minutes = seconds // 86400, seconds % 86400 // 3600, seconds % 3600 // 60
	if days > 0 then
		return `{days}d {hours}h`
	elseif hours > 0 then
		return `{hours}h {minutes}m`
	end
	return `{math.max(minutes, 1)}m`
end

-- Whether a player whose bonus of a kind was last paid in period `claimed` is paid it for a win in period `period`.
function ChallengeRules.bonusDue(claimed: number?, period: number): boolean
	return (claimed or 0) ~= period
end

return ChallengeRules
