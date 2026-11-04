--!strict
-- Achievements (Config.ACHIEVEMENTS, DESIGN: Saved progression): each reaches a goal on one counter and pays Cogs
-- and maybe a title, once. Run counters (RUN_STATS) add up over every run in the profile's `counters`; the profile
-- counters (`level`, `unlocks`, `mastered`, `stars`) are read from the rest of the profile (`profileCounts`).
-- Pure logic, testable through MCP. The server (Common.Achievements) mirrors a player's earned achievements and
-- counters in the player attributes ATTR.Earned and ATTR.Counters.
local AccountRules = require(script.Parent.AccountRules)
local Config = require(script.Parent.Config)
local LevelRules = require(script.Parent.LevelRules)

export type Achievement = {
	id: string,
	name: string,
	text: string,
	stat: string,
	goal: number,
	cogs: number,
	title: string?,
}

-- The parts of a saved profile the profile counters read.
export type ProfileView = { accountXp: number, unlocks: { string }, forms: { [string]: number } }

local AchievementRules = {}

AchievementRules.ATTR = table.freeze({
	-- "Id,Id": the player's earned achievements, sorted.
	Earned = "Achievements",
	-- "stat=n,stat=n": every counter past 0 (run and profile counters).
	Counters = "AchievementCounters",
})

-- Counters a run adds to: the run's form stats (StatsRules.FormRecord) of these names, plus `waves` cleared while
-- in the match, `wins`, and `flawless` (wins with no Core damage).
AchievementRules.FORM_STATS =
	table.freeze({ "kills", "eliteKills", "bossKills", "pitKills", "slams", "juggles", "combos" })
AchievementRules.RUN_STATS = table.freeze({
	"kills",
	"eliteKills",
	"bossKills",
	"pitKills",
	"slams",
	"juggles",
	"combos",
	"waves",
	"wins",
	"flawless",
})
-- Counters read from the profile: account level, unlocked forms, forms at the level cap, mastery stars.
AchievementRules.PROFILE_STATS = table.freeze({ "level", "unlocks", "mastered", "stars" })

local byId: { [string]: Achievement } = {}
for _, achievement in Config.ACHIEVEMENTS do
	assert(
		table.find(AchievementRules.RUN_STATS, achievement.stat)
			or table.find(AchievementRules.PROFILE_STATS, achievement.stat),
		`Achievement {achievement.id} counts unknown stat {achievement.stat}`
	)
	assert(not achievement.title or Config.TITLES[achievement.title], `Achievement {achievement.id}: unknown title`)
	byId[achievement.id] = achievement
end

function AchievementRules.get(id: string): Achievement?
	return byId[id]
end

-- The profile counters of `data`.
function AchievementRules.profileCounts(data: ProfileView): { [string]: number }
	local mastered, stars = 0, 0
	for _, xp in data.forms do
		if LevelRules.level(xp) >= Config.FORM_LEVEL.cap then
			mastered += 1
		end
		stars += (LevelRules.stars(xp))
	end
	return {
		level = (AccountRules.level(data.accountXp)),
		unlocks = #data.unlocks,
		mastered = mastered,
		stars = stars,
	}
end

-- `runCounters` (the profile's saved ones) with `data`'s profile counters added, as one table.
function AchievementRules.counts(runCounters: { [string]: number }, data: ProfileView): { [string]: number }
	local counts = table.clone(runCounters)
	for stat, value in AchievementRules.profileCounts(data) do
		counts[stat] = value
	end
	return counts
end

-- `achievement`'s progress in `counts`: how far toward the goal (capped at it) and the goal.
function AchievementRules.progress(achievement: Achievement, counts: { [string]: number }): (number, number)
	return math.min(counts[achievement.stat] or 0, achievement.goal), achievement.goal
end

-- The achievements `counts` reaches that aren't in `earned`, in menu order.
function AchievementRules.newlyEarned(earned: { string }, counts: { [string]: number }): { Achievement }
	local new = {}
	for _, achievement in Config.ACHIEVEMENTS do
		if not table.find(earned, achievement.id) and (counts[achievement.stat] or 0) >= achievement.goal then
			table.insert(new, achievement)
		end
	end
	return new
end

-- What `achievement` pays as icon tags (Icons.TagRow): Cog "+100", a Medal before its title's name.
function AchievementRules.tags(achievement: Achievement): { { icon: string, text: string } }
	local tags = { { icon = "Cog", text = `+{achievement.cogs}` } }
	if achievement.title then
		table.insert(tags, { icon = "Medal", text = Config.TITLES[achievement.title] })
	end
	return tags
end

-- What `achievement` pays, in words: "+100 Cogs · Title: Victor".
function AchievementRules.describe(achievement: Achievement): string
	local text = `+{achievement.cogs} Cogs`
	if achievement.title then
		text ..= ` · Title: {Config.TITLES[achievement.title]}`
	end
	return text
end

function AchievementRules.encode(earned: { string }): string
	local sorted = table.clone(earned)
	table.sort(sorted)
	return table.concat(sorted, ",")
end

-- The achievements in an ATTR.Earned value: known ids only, each once.
function AchievementRules.decode(value: unknown): { string }
	local earned = {}
	if typeof(value) ~= "string" then
		return earned
	end
	for _, id in string.split(value, ",") do
		if byId[id] and not table.find(earned, id) then
			table.insert(earned, id)
		end
	end
	return earned
end

-- An ATTR.Counters value from counters by name.
function AchievementRules.encodeCounts(counts: { [string]: number }): string
	local parts = {}
	for stat, value in counts do
		if value > 0 then
			table.insert(parts, `{stat}={math.floor(value)}`)
		end
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

-- The counters in an ATTR.Counters value (anything else reads as none).
function AchievementRules.decodeCounts(value: unknown): { [string]: number }
	local counts = {}
	if type(value) == "string" then
		for stat, count in string.gmatch(value, "(%w+)=(%d+)") do
			counts[stat] = tonumber(count) :: number
		end
	end
	return counts
end

return AchievementRules
