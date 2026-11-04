--!strict
-- Daily goals and the login streak (Config.DAILY, Config.DAILY_GOALS, DESIGN: Saved progression). Days are UTC
-- days (`day`). Each day each player gets their own `Config.DAILY.goals` goals from the pool (`goals`); each counts
-- one run counter (AchievementRules.RUN_STATS) over that day's runs and pays Cogs and account XP once, when
-- reached. Teammates in the match when a player reaches one get Config.DAILY.helper, up to `perDay` times a day.
-- The streak is how many days in a row the player played; each new day of it pays Config.DAILY.streak, by the
-- streak's day in the cycle. Pure logic, testable through MCP. The server (Common.DailyGoals) mirrors a player's
-- day and progress in ATTR.Goals and their streak in ATTR.Streak.
local AchievementRules = require(script.Parent.AchievementRules)
local Config = require(script.Parent.Config)

export type Goal = {
	id: string,
	text: string,
	stat: string,
	goal: number,
	cogs: number,
	xp: number,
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
end
assert(#Config.DAILY_GOALS >= Config.DAILY.goals, "Fewer daily goals in the pool than a day picks")

function DailyRules.get(id: string): Goal?
	return byId[id]
end

-- The UTC day of unix time `time`.
function DailyRules.day(time: number): number
	return time // DailyRules.DAY
end

-- Seconds from unix time `time` until the next day starts.
function DailyRules.secondsLeft(time: number): number
	return DailyRules.DAY - time % DailyRules.DAY
end

-- `day`'s goals for the player with `userId`, in pool order.
function DailyRules.goals(day: number, userId: number): { Goal }
	local indices = {}
	for index in Config.DAILY_GOALS do
		table.insert(indices, index)
	end
	local random = Random.new(day * 1000003 + userId)
	for i = #indices, 2, -1 do
		local j = random:NextInteger(1, i)
		indices[i], indices[j] = indices[j], indices[i]
	end
	local picked = table.move(indices, 1, Config.DAILY.goals, 1, {})
	table.sort(picked)
	local goals = {}
	for _, index in picked do
		table.insert(goals, Config.DAILY_GOALS[index])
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

-- An ATTR.Goals value for `day`, the player with `userId`, and their goals' progress.
function DailyRules.encode(day: number, userId: number, progress: { [string]: number }): string
	local parts = {}
	for _, goal in DailyRules.goals(day, userId) do
		table.insert(parts, `{goal.id}={math.floor(math.min(progress[goal.id] or 0, goal.goal))}`)
	end
	return `{day}:{table.concat(parts, ",")}`
end

-- The day and progress in an ATTR.Goals value (known goals only; anything else reads as day 0, none).
function DailyRules.decode(value: unknown): (number, { [string]: number })
	local progress = {}
	if type(value) ~= "string" then
		return 0, progress
	end
	local day, rest = string.match(value, "^(%d+):(.*)$")
	if not day or not rest then
		return 0, progress
	end
	for id, count in string.gmatch(rest, "(%w+)=(%d+)") do
		if byId[id] then
			progress[id] = tonumber(count) :: number
		end
	end
	return tonumber(day) :: number, progress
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
