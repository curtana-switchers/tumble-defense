--!strict
-- Form levels (Config.FORM_LEVEL): the XP a run's stats earn each form, the level a form's saved XP reaches and
-- the damage that level adds, and the mastery stars its XP past the cap earns. Pure logic, testable through MCP. A
-- player's levels and stars reach clients as one attribute each (ATTR.Levels, ATTR.Stars, `encode`); the end
-- screen gets each form's banked XP (FormXp).
local Config = require(script.Parent.Config)
local StatsRules = require(script.Parent.StatsRules)

local LEVEL = Config.FORM_LEVEL

-- One form's XP banked at the end of a run: its saved XP after, and how much of it this bank added.
export type Gain = { form: string, xp: number, gained: number }

local LevelRules = {}

LevelRules.ATTR = table.freeze({
	-- "Form=level,Form=level", forms past level 0 only.
	Levels = "FormLevels",
	-- "Form=stars,Form=stars", forms with a star only.
	Stars = "FormStars",
	-- Match: the form XP the run earned so far over all forms, times the XP multiplier (set at each wave's end).
	RunXp = "RunFormXp",
})

-- The XP `record`'s kills and assists are worth.
function LevelRules.xp(record: StatsRules.FormRecord): number
	return record.kills * LEVEL.kill
		+ record.eliteKills * LEVEL.eliteKill
		+ record.bossKills * LEVEL.bossKill
		+ (record.assists or 0) * LEVEL.assist
end

-- XP to go from level `level` - 1 to `level`.
function LevelRules.cost(level: number): number
	return LEVEL.first + LEVEL.step * (level - 1)
end

-- The level `xp` reaches, the XP past it and the next level's cost (0 at the cap).
function LevelRules.level(xp: number): (number, number, number)
	local level = 0
	while level < LEVEL.cap and xp >= LevelRules.cost(level + 1) do
		xp -= LevelRules.cost(level + 1)
		level += 1
	end
	return level, xp, if level < LEVEL.cap then LevelRules.cost(level + 1) else 0
end

-- XP from 0 to the cap.
local function capXp(): number
	return LEVEL.cap * LEVEL.first + LEVEL.step * LEVEL.cap * (LEVEL.cap - 1) / 2
end

-- The mastery stars `xp` earns past the cap, the XP past them and the next star's cost (0 at the last star; the
-- whole cost and 0 XP into it below the cap).
function LevelRules.stars(xp: number): (number, number, number)
	local past = xp - capXp()
	if past < 0 then
		return 0, 0, LEVEL.starCost
	end
	local stars = math.min(LEVEL.stars, past // LEVEL.starCost)
	if stars == LEVEL.stars then
		return stars, 0, 0
	end
	return stars, past - stars * LEVEL.starCost, LEVEL.starCost
end

-- The damage multiplier of a form at `level`.
function LevelRules.damage(level: number): number
	return 1 + LEVEL.damage * math.clamp(level, 0, LEVEL.cap)
end

-- An ATTR.Levels or ATTR.Stars value from counts by form.
function LevelRules.encode(counts: { [string]: number }): string
	local parts = {}
	for form, level in counts do
		if level > 0 then
			table.insert(parts, `{form}={level}`)
		end
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

local function decode(value: unknown, max: number): { [string]: number }
	local counts = {}
	if type(value) == "string" then
		for form, count in string.gmatch(value, "(%w+)=(%d+)") do
			counts[form] = math.clamp(tonumber(count) :: number, 0, max)
		end
	end
	return counts
end

-- The levels in an ATTR.Levels value (anything else reads as none).
function LevelRules.decode(value: unknown): { [string]: number }
	return decode(value, LEVEL.cap)
end

-- The stars in an ATTR.Stars value (anything else reads as none).
function LevelRules.decodeStars(value: unknown): { [string]: number }
	return decode(value, LEVEL.stars)
end

return LevelRules
