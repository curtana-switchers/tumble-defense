--!strict
-- Achievements (Config.ACHIEVEMENTS, DESIGN: Saved progression): each reaches a goal on one counter and pays Cogs
-- and maybe a title, once. They come in tracks (Config.ACHIEVEMENT_TRACKS), one counter each, whose tiers climb. Run counters (RUN_STATS) add up over every run in the profile's `counters`; the profile
-- counters (`level`, `unlocks`, `mastered`, `stars`, and the stage ones from map progress) are read from the rest of
-- the profile (`profileCounts`).
-- Pure logic, testable through MCP. The server (Common.Achievements) mirrors a player's earned achievements and
-- counters in the player attributes ATTR.Earned and ATTR.Counters.
local AccountRules = require(script.Parent.AccountRules)
local Config = require(script.Parent.Config)
local EmblemRules = require(script.Parent.EmblemRules)
local LevelRules = require(script.Parent.LevelRules)

export type Achievement = {
	id: string,
	name: string,
	text: string,
	stat: string,
	goal: number,
	cogs: number,
	title: string?,
	-- Its track (Config.ACHIEVEMENT_TRACKS id) and tier there (1 first).
	track: string,
	tier: number,
}

-- The parts of a saved profile the profile counters read.
export type ProfileView = { accountXp: number, bought: number, forms: { [string]: number }, maps: unknown }

local AchievementRules = {}

AchievementRules.ATTR = table.freeze({
	-- "Id,Id": the player's earned achievements, sorted.
	Earned = "Achievements",
	-- "stat=n,stat=n": every counter past 0 (run and profile counters).
	Counters = "AchievementCounters",
})

-- Counters a run adds to: the run's form stats (StatsRules.FormRecord) of these names, plus `waves` cleared while
-- in the match, `wins`, `flawless` (wins with no Core damage) and `newStages` (stages cleared for the first time,
-- EmblemRules.earn; for goals, as achievements read map progress itself).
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
	"newStages",
})
-- Counters read from the profile: account level, unlocked forms, forms at the level cap, mastery stars, and from map
-- progress (EmblemRules.totals) the highest stage cleared on any map, the highest cleared solo, and every map's
-- cleared stages added up.
AchievementRules.PROFILE_STATS =
	table.freeze({ "level", "unlocks", "mastered", "stars", "topStage", "topSolo", "stages" })

local byId: { [string]: Achievement } = {}
-- Each track's tiers in order, by track id.
local byTrack: { [string]: { Achievement } } = {}
for _, achievement in Config.ACHIEVEMENTS do
	assert(not byId[achievement.id], `Achievement {achievement.id} listed twice`)
	local tiers = byTrack[achievement.track] or {}
	local below = tiers[#tiers]
	assert(not below or below.goal < achievement.goal, `Achievement {achievement.id}: goal not above its last tier`)
	table.insert(tiers, achievement)
	byTrack[achievement.track] = tiers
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

-- `track`'s tiers in order (Config.ACHIEVEMENT_TRACKS id; empty for an unknown one).
function AchievementRules.tiers(track: string): { Achievement }
	return byTrack[track] or {}
end

-- The tier of `track` a menu shows to a player who earned `earned`: the first one not earned, or the last when all
-- are, and how many of its tiers are earned.
function AchievementRules.current(track: string, earned: { string }): (Achievement, number)
	local tiers = byTrack[track]
	local count, shown = 0, nil
	for _, achievement in tiers do
		if table.find(earned, achievement.id) then
			count += 1
		elseif not shown then
			shown = achievement
		end
	end
	return shown or tiers[#tiers], count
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
	local topStage, topSolo, stages = EmblemRules.totals(data.maps)
	return {
		level = (AccountRules.level(data.accountXp)),
		unlocks = data.bought,
		mastered = mastered,
		stars = stars,
		topStage = topStage,
		topSolo = topSolo,
		stages = stages,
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
