--!strict
-- Daily goals and the login streak (Config.DAILY, Config.DAILY_GOALS, DESIGN: Saved progression). Days are UTC
-- days (`day`). Each day each player gets their own `Config.DAILY.goals` goals (`deal`): all but one from the pool,
-- only ones their forms can do (`canDo`), and one form goal, "win with" a form they own that can kill (`formGoal`,
-- id "WinWith<form>"), kept for the day in the profile; each counts
-- one run counter (AchievementRules.RUN_STATS; a form goal its own, `wonWith`) over that day's runs and pays Cogs and
-- account XP once, when reached. Teammates in the match when a player reaches one get Config.DAILY.helper, up to
-- `perDay` times a day.
-- The streak is how many days in a row the player played; each new day of it pays Config.DAILY.streak, by the
-- streak's day in the cycle. Pure logic, testable through MCP. The server (Common.DailyGoals) mirrors a player's
-- day and progress in ATTR.Goals and their streak in ATTR.Streak.
local AchievementRules = require(script.Parent.AchievementRules)
local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local UnlockRules = require(script.Parent.UnlockRules)
local WeaponRules = require(script.Parent.WeaponRules)

export type Goal = {
	id: string,
	text: string,
	stat: string,
	goal: number,
	cogs: number,
	xp: number,
	needs: { { { string } } }?,
	climb: boolean?,
}

export type Reward = { cogs: number, xp: number }

local DailyRules = {}

DailyRules.ATTR = table.freeze({
	-- "day:Id=n,Id=n": the UTC day the goals are for, then each of its goals' progress, in order.
	Goals = "DailyGoals",
	-- The login streak in days.
	Streak = "LoginStreak",
	-- The streak day this server just paid (set when it pays, for the toast).
	StreakPaid = "LoginStreakPaid",
	-- "day:count:Name": helper bonuses paid that day, and the teammate the last one was for.
	Helped = "DailyHelped",
})

DailyRules.DAY = 86400

local byId: { [string]: Goal } = {}
for _, goal in Config.DAILY_GOALS do
	assert(table.find(AchievementRules.RUN_STATS, goal.stat), `Daily goal {goal.id} counts unknown stat {goal.stat}`)
	byId[goal.id] = goal
	local needs: { { { string } } } = goal.needs or {}
	for _, way in needs do
		for _, forms in way do
			for _, id in forms do
				assert(Config.WEAPONS[id] or Config.DEFENSES[id], `Daily goal {goal.id} needs unknown form {id}`)
			end
		end
	end
end
local anyone = 0
for _, goal in Config.DAILY_GOALS do
	anyone += if goal.needs or goal.climb then 0 else 1
end
assert(anyone >= Config.DAILY.goals - 1, "Fewer daily goals anyone can do than a day picks")

-- Forms a form goal may name, weapons first, each in menu order: every weapon, and every trap that deals damage.
local killers: { string } = table.clone(WeaponRules.IDS) :: { string }
for _, id in BuildRules.IDS do
	local stats = Config.DEFENSES[id]
	if not stats.always and (stats.damage or 0) > 0 then
		table.insert(killers, id)
	end
end
DailyRules.KILLERS = table.freeze(killers)

local FORM_PREFIX = "WinWith"

-- The run counter a form goal for `form` counts (ProgressService): 1 for a won run in which `form` got a kill.
function DailyRules.wonWith(form: string): string
	return `wonWith:{form}`
end

-- The form goal for `form` (a DailyRules.KILLERS id), or nil for any other.
local formGoals: { [string]: Goal } = {}
function DailyRules.formGoal(form: string): Goal?
	if not table.find(killers, form) then
		return nil
	end
	local goal = formGoals[form]
	if not goal then
		local stats = (Config.WEAPONS :: any)[form] or (Config.DEFENSES :: any)[form]
		local reward = Config.DAILY.formGoal
		goal = table.freeze({
			id = `{FORM_PREFIX}{form}`,
			text = `Win a run with a kill by {stats.displayName}`,
			stat = DailyRules.wonWith(form),
			goal = 1,
			cogs = reward.cogs,
			xp = reward.xp,
		}) :: Goal
		formGoals[form] = goal
	end
	return goal
end

-- The form a form goal's `id` names, or nil when it is none.
function DailyRules.formOf(id: string): string?
	local form = string.match(id, `^{FORM_PREFIX}(%w+)$`)
	return if form and DailyRules.formGoal(form) then form else nil
end

function DailyRules.get(id: string): Goal?
	local form = DailyRules.formOf(id)
	return byId[id] or if form then DailyRules.formGoal(form) else nil
end

-- The UTC day of unix time `time`.
function DailyRules.day(time: number): number
	return time // DailyRules.DAY
end

-- Seconds from unix time `time` until the next day starts.
function DailyRules.secondsLeft(time: number): number
	return DailyRules.DAY - time % DailyRules.DAY
end

-- True when the player with `unlocks` (UnlockRules: starter forms count) owns forms that can do `goal` (a daily or
-- weekly goal) and, for a `climb` goal, has the new stages it asks for among the `stagesLeft` to clear
-- (EmblemRules.stagesLeft).
function DailyRules.canDo(
	goal: { needs: { { { string } } }?, climb: boolean?, goal: number },
	unlocks: { string },
	stagesLeft: number?
): boolean
	if goal.climb and (stagesLeft or 0) < goal.goal then
		return false
	end
	if not goal.needs then
		return true
	end
	for _, way in goal.needs do
		local met = true
		for _, forms in way do
			local any = false
			for _, id in forms do
				any = any or UnlockRules.has(unlocks, id)
			end
			met = met and any
		end
		if met then
			return true
		end
	end
	return false
end

-- The ids of `day`'s goals for the player with `userId` who owns `unlocks` (`stagesLeft`: DailyRules.canDo): a
-- shuffle of the pool goals they can do, one short of a day's, in pool order, then a form goal for one of their own
-- KILLERS.
function DailyRules.deal(day: number, userId: number, unlocks: { string }, stagesLeft: number?): { string }
	local indices = {}
	for index, goal in Config.DAILY_GOALS do
		if DailyRules.canDo(goal, unlocks, stagesLeft) then
			table.insert(indices, index)
		end
	end
	local random = Random.new(day * 1000003 + userId)
	for i = #indices, 2, -1 do
		local j = random:NextInteger(1, i)
		indices[i], indices[j] = indices[j], indices[i]
	end
	local picked = table.move(indices, 1, math.min(Config.DAILY.goals - 1, #indices), 1, {})
	table.sort(picked)
	local ids = {}
	for _, index in picked do
		table.insert(ids, Config.DAILY_GOALS[index].id)
	end
	local owned = {}
	for _, form in killers do
		if UnlockRules.has(unlocks, form) then
			table.insert(owned, form)
		end
	end
	if #owned > 0 then
		table.insert(ids, (DailyRules.formGoal(owned[random:NextInteger(1, #owned)]) :: Goal).id)
	end
	return ids
end

-- The goals with `ids`, in order (unknown ids left out).
function DailyRules.byIds(ids: { string }): { Goal }
	local goals = {}
	for _, id in ids do
		local goal = DailyRules.get(id)
		if goal then
			table.insert(goals, goal)
		end
	end
	return goals
end

-- The streak after playing on `today` when the last day played was `lastDay` (0 for never), and whether `today`
-- is a new streak day (to pay).
function DailyRules.advance(streak: number, lastDay: number, today: number): (number, boolean)
	if lastDay == today then
		return math.max(streak, 1), false
	elseif lastDay == today - 1 then
		return streak + 1, true
	end
	return 1, true
end

-- What streak day `streak` pays.
function DailyRules.streakReward(streak: number): Reward
	local cycle = Config.DAILY.streak
	return cycle[(math.max(streak, 1) - 1) % #cycle + 1]
end

-- `reward` as icon tags (Icons.TagRow): Cog "+40", Xp "+75".
function DailyRules.tags(reward: Reward): { { icon: string, text: string } }
	return { { icon = "Cog", text = `+{reward.cogs}` }, { icon = "Xp", text = `+{reward.xp}` } }
end

-- `reward` in words: "+40 Cogs · +75 XP".
function DailyRules.describe(reward: Reward): string
	return `+{reward.cogs} Cogs · +{reward.xp} XP`
end

-- An ATTR.Goals value for `day`, the goals with `ids` and their progress.
function DailyRules.encode(day: number, ids: { string }, progress: { [string]: number }): string
	local parts = {}
	for _, goal in DailyRules.byIds(ids) do
		table.insert(parts, `{goal.id}={math.floor(math.min(progress[goal.id] or 0, goal.goal))}`)
	end
	return `{day}:{table.concat(parts, ",")}`
end

-- The day, progress and goals (in order) in an ATTR.Goals value (known goals only; anything else reads as day 0,
-- none).
function DailyRules.decode(value: unknown): (number, { [string]: number }, { Goal })
	local progress, goals = {}, {}
	if type(value) ~= "string" then
		return 0, progress, goals
	end
	local day, rest = string.match(value, "^(%d+):(.*)$")
	if not day or not rest then
		return 0, progress, goals
	end
	for id, count in string.gmatch(rest, "(%w+)=(%d+)") do
		local goal = DailyRules.get(id)
		if goal then
			progress[id] = tonumber(count) :: number
			table.insert(goals, goal)
		end
	end
	return tonumber(day) :: number, progress, goals
end

-- An ATTR.Helped value.
function DailyRules.encodeHelped(day: number, count: number, name: string): string
	return `{day}:{count}:{name}`
end

-- The day, count and name in an ATTR.Helped value (anything else reads as day 0, 0, "").
function DailyRules.decodeHelped(value: unknown): (number, number, string)
	if type(value) == "string" then
		local day, count, name = string.match(value, "^(%d+):(%d+):(.*)$")
		if day and count and name then
			return tonumber(day) :: number, tonumber(count) :: number, name
		end
	end
	return 0, 0, ""
end

return DailyRules
