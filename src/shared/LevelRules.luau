--!strict
-- Form levels (Config.FORM_LEVEL): the XP a run's stats earn each form, the level a form's saved XP reaches and
-- the damage that level adds. Pure logic, testable through MCP. A player's levels reach clients as one attribute
-- (ATTR.Levels, `encode`); the end screen gets each form's banked XP (FormXp).
local Config = require(script.Parent.Config)
local StatsRules = require(script.Parent.StatsRules)

local LEVEL = Config.FORM_LEVEL

-- One form's XP banked at the end of a run: its saved XP after, and how much of it this bank added.
export type Gain = { form: string, xp: number, gained: number }

local LevelRules = {}

LevelRules.ATTR = table.freeze({
	-- "Form=level,Form=level", forms past level 0 only.
	Levels = "FormLevels",
})

-- The XP `record`'s kills are worth.
function LevelRules.xp(record: StatsRules.FormRecord): number
	return record.kills * LEVEL.kill + record.eliteKills * LEVEL.eliteKill + record.bossKills * LEVEL.bossKill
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

-- The damage multiplier of a form at `level`.
function LevelRules.damage(level: number): number
	return 1 + LEVEL.damage * math.clamp(level, 0, LEVEL.cap)
end

function LevelRules.encode(levels: { [string]: number }): string
	local parts = {}
	for form, level in levels do
		if level > 0 then
			table.insert(parts, `{form}={level}`)
		end
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

-- The levels in an ATTR.Levels value (anything else reads as none).
function LevelRules.decode(value: unknown): { [string]: number }
	local levels = {}
	if type(value) == "string" then
		for form, level in string.gmatch(value, "(%w+)=(%d+)") do
			levels[form] = math.clamp(tonumber(level) :: number, 0, LEVEL.cap)
		end
	end
	return levels
end

return LevelRules
