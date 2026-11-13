--!strict
-- The season pass (Config.SEASON, Config.SEASONS, Config.WEEKLY_GOALS, DESIGN: Season pass). Seasons run back to back
-- from Config.SEASON.start (`current`); season XP fills tiers (`tier`), each paying its free track's reward and, to
-- owners of the season's pass, its paid track's (`reward`); past the last tier the free track pays bonus Cogs. Each
-- UTC week (Monday to Monday, `week`) deals a player weekly goals (`deal`) that count run counters like daily goals
-- and pay season XP. Pure logic, testable through MCP. The server (Common.SeasonPass) mirrors a player's season and
-- XP in ATTR.Season and their week's goals in ATTR.Weekly.
local AchievementRules = require(script.Parent.AchievementRules)
local Config = require(script.Parent.Config)
local DailyRules = require(script.Parent.DailyRules)
local Types = require(script.Parent.Types)

export type Season =
	{ name: string, theme: string, pass: string, free: { Types.SeasonTier }, paid: { Types.SeasonTier } }
export type Track = "free" | "paid"
-- One tier's pay on one track.
export type Reward = { tier: number, track: Track, cogs: number, title: string?, cosmetics: { string } }

local SEASON = Config.SEASON
local DAY = DailyRules.DAY

local SeasonRules = {}

SeasonRules.ATTR = table.freeze({
	-- "n:xp": the season running (0 for none) and the player's season XP in it.
	Season = "Season",
	-- "week:Id=n,Id=n": the week the weekly goals are for, then each one's progress, in order.
	Weekly = "SeasonWeekly",
})

SeasonRules.WEEK = 7 * DAY
SeasonRules.LENGTH = SEASON.weeks * SeasonRules.WEEK
SeasonRules.TRACKS = table.freeze({ "free", "paid" } :: { Track })

-- Unix time 0 was a Thursday: weeks start 3 days later, on Mondays.
local MONDAY = 3 * DAY
assert((SEASON.start + MONDAY) % SeasonRules.WEEK == 0, "Config.SEASON.start is not a Monday 00:00 UTC")

local weeklyById: { [string]: Types.WeeklyGoal } = {}
do
	local anyone = 0
	for _, goal in Config.WEEKLY_GOALS do
		assert(
			table.find(AchievementRules.RUN_STATS, goal.stat),
			`Weekly goal {goal.id} counts unknown stat {goal.stat}`
		)
		assert(not weeklyById[goal.id], `Weekly goal {goal.id} twice`)
		weeklyById[goal.id] = goal
		anyone += if goal.needs or goal.climb then 0 else 1
		local needs: { { { string } } } = goal.needs or {}
		for _, way in needs do
			for _, forms in way do
				for _, id in forms do
					assert(Config.WEAPONS[id] or Config.DEFENSES[id], `Weekly goal {goal.id} needs unknown form {id}`)
				end
			end
		end
	end
	assert(anyone >= SEASON.weeklyGoals, "Fewer weekly goals anyone can do than a week picks")
	for n, season in Config.SEASONS do
		assert(Config.PASSES[season.pass], `Season {n}: unknown pass {season.pass}`)
		assert(Config.COSMETIC_THEMES[season.theme], `Season {n}: unknown theme {season.theme}`)
		assert(#season.free == #season.paid, `Season {n}: tracks of different lengths`)
		for _, track in { season.free, season.paid } do
			for tier, entry in track do
				assert(not entry.title or Config.TITLES[entry.title], `Season {n} tier {tier}: unknown title`)
				for _, id in entry.cosmetics do
					local cosmetic = Config.COSMETICS[id]
					assert(cosmetic and cosmetic.season == n, `Season {n} tier {tier}: {id} isn't this season's`)
				end
			end
		end
	end
end

-- The season running at unix time `time`: its number (0 before the first) and entry (nil past Config.SEASONS).
function SeasonRules.current(time: number): (number, Season?)
	if time < SEASON.start then
		return 0, nil
	end
	local n = (time - SEASON.start) // SeasonRules.LENGTH + 1
	return n, Config.SEASONS[n]
end

-- Season `n`'s start and end (unix time).
function SeasonRules.span(n: number): (number, number)
	local start = SEASON.start + (n - 1) * SeasonRules.LENGTH
	return start, start + SeasonRules.LENGTH
end

-- The UTC week (from Monday) of unix time `time`, and seconds until the next one starts.
function SeasonRules.week(time: number): (number, number)
	local shifted = time + MONDAY
	return shifted // SeasonRules.WEEK, SeasonRules.WEEK - shifted % SeasonRules.WEEK
end

-- The tier `xp` season XP reaches (0 for none; past the last tier it keeps counting), the XP into the next and its cost.
function SeasonRules.tier(xp: number): (number, number, number)
	xp = math.max(0, xp)
	return xp // SEASON.tierXp, xp % SEASON.tierXp, SEASON.tierXp
end

-- What tier `tier` of `season` pays on `track`: past the last tier, the free track's bonus Cogs and nothing paid.
function SeasonRules.reward(season: Season, track: Track, tier: number): Reward
	local entry = (if track == "paid" then season.paid else season.free)[tier]
	if not entry then
		return { tier = tier, track = track, cogs = if track == "free" then SEASON.bonusCogs else 0, cosmetics = {} }
	end
	return { tier = tier, track = track, cogs = entry.cogs, title = entry.title, cosmetics = entry.cosmetics }
end

-- What tiers `from` + 1 to `to` of `season` pay on `track`, in order.
function SeasonRules.rewards(season: Season, track: Track, from: number, to: number): { Reward }
	local rewards = {}
	for tier = from + 1, to do
		table.insert(rewards, SeasonRules.reward(season, track, tier))
	end
	return rewards
end

-- `reward` in words: "Hush Core · +25 Cogs" (an empty string for nothing).
function SeasonRules.describe(reward: Reward): string
	local words = {}
	for _, id in reward.cosmetics do
		local cosmetic = Config.COSMETICS[id]
		table.insert(words, if cosmetic then cosmetic.name else id)
	end
	if reward.title then
		table.insert(words, `{Config.TITLES[reward.title]} title`)
	end
	if reward.cogs > 0 then
		table.insert(words, `+{reward.cogs} Cogs`)
	end
	return table.concat(words, " · ")
end

-- The season whose pass is Config.PASSES key `key` (nil for any other pass).
function SeasonRules.seasonOfPass(key: string): number?
	for n, season in Config.SEASONS do
		if season.pass == key then
			return n
		end
	end
	return nil
end

-- An ATTR.Season value.
function SeasonRules.encode(n: number, xp: number): string
	return `{n}:{math.floor(math.max(0, xp))}`
end

-- The season and XP in an ATTR.Season value (anything else reads as 0, 0).
function SeasonRules.decode(value: unknown): (number, number)
	if type(value) == "string" then
		local n, xp = string.match(value, "^(%d+):(%d+)$")
		if n and xp then
			return tonumber(n) :: number, tonumber(xp) :: number
		end
	end
	return 0, 0
end

function SeasonRules.weekly(id: string): Types.WeeklyGoal?
	return weeklyById[id]
end

-- The weekly goals with `ids`, in order (unknown ids left out).
function SeasonRules.byIds(ids: { string }): { Types.WeeklyGoal }
	local goals = {}
	for _, id in ids do
		if weeklyById[id] then
			table.insert(goals, weeklyById[id])
		end
	end
	return goals
end

-- The ids of `week`'s goals for the player with `userId` who owns `unlocks`, in pool order: a shuffle of the ones
-- their forms can do (DailyRules.canDo, with `stagesLeft`).
function SeasonRules.deal(week: number, userId: number, unlocks: { string }, stagesLeft: number?): { string }
	local indices = {}
	for index, goal in Config.WEEKLY_GOALS do
		if DailyRules.canDo(goal, unlocks, stagesLeft) then
			table.insert(indices, index)
		end
	end
	local random = Random.new(week * 999983 + userId)
	for i = #indices, 2, -1 do
		local j = random:NextInteger(1, i)
		indices[i], indices[j] = indices[j], indices[i]
	end
	local picked = table.move(indices, 1, math.min(SEASON.weeklyGoals, #indices), 1, {})
	table.sort(picked)
	local ids = {}
	for _, index in picked do
		table.insert(ids, Config.WEEKLY_GOALS[index].id)
	end
	return ids
end

-- An ATTR.Weekly value for `week`, the goals with `ids` and their progress.
function SeasonRules.encodeWeekly(week: number, ids: { string }, progress: { [string]: number }): string
	local parts = {}
	for _, goal in SeasonRules.byIds(ids) do
		table.insert(parts, `{goal.id}={math.floor(math.min(progress[goal.id] or 0, goal.goal))}`)
	end
	return `{week}:{table.concat(parts, ",")}`
end

-- The week, progress and goals (in order) in an ATTR.Weekly value (known goals only; anything else reads as week 0,
-- none).
function SeasonRules.decodeWeekly(value: unknown): (number, { [string]: number }, { Types.WeeklyGoal })
	local progress, goals = {}, {}
	if type(value) ~= "string" then
		return 0, progress, goals
	end
	local week, rest = string.match(value, "^(%d+):(.*)$")
	if not week or not rest then
		return 0, progress, goals
	end
	for id, count in string.gmatch(rest, "(%w+)=(%d+)") do
		if weeklyById[id] then
			progress[id] = tonumber(count) :: number
			table.insert(goals, weeklyById[id])
		end
	end
	return tonumber(week) :: number, progress, goals
end

return SeasonRules
