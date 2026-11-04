--!strict
-- Level picks (Config.LEVEL_PICKS, DESIGN: Account level): reaching account level n (2 to ACCOUNT_LEVEL.earlyLevels)
-- offers a pick of 1 of 2 forms, which joins the player's unlocks for good. Picks are taken in level order; a
-- player who already owns one of a pair gets the other, and one who owns both gets nothing. Pure logic, testable
-- through MCP. The server (Common.LevelPicks) mirrors the pick waiting in the player attribute ATTR.Pick.
local Config = require(script.Parent.Config)
local UnlockRules = require(script.Parent.UnlockRules)

local PickRules = {}

PickRules.ATTR = table.freeze({
	-- "Level,Form,Form": the pick waiting (nil for none).
	Pick = "LevelPick",
})

-- Every form a level pick offers.
local forms: { string } = {}
for level = 2, Config.ACCOUNT_LEVEL.earlyLevels do
	local pair = Config.LEVEL_PICKS[level]
	assert(pair and #pair == 2, `Config.LEVEL_PICKS[{level}] needs 2 forms`)
	for _, id in pair do
		assert(UnlockRules.isLockable(id), `Config.LEVEL_PICKS[{level}]: {id} is not a locked form`)
		assert(not table.find(forms, id), `Config.LEVEL_PICKS: {id} is offered twice`)
		table.insert(forms, id)
	end
end
PickRules.FORMS = table.freeze(forms)

-- The next level whose pick a player at `level` who last took level `picked`'s is owed, or nil.
function PickRules.nextLevel(level: number, picked: number): number?
	local next = picked + 1
	return if next <= level and Config.LEVEL_PICKS[next] then next else nil
end

-- The forms of level `level`'s pick that `unlocks` doesn't own yet, in order.
function PickRules.free(level: number, unlocks: { string }): { string }
	local free = {}
	local pair: { string } = Config.LEVEL_PICKS[level] or {}
	for _, id in pair do
		if not UnlockRules.has(unlocks, id) then
			table.insert(free, id)
		end
	end
	return free
end

function PickRules.encode(level: number, choices: { string }): string
	return `{level},{table.concat(choices, ",")}`
end

-- The level and its two choices in an ATTR.Pick value, or nil for none (or anything else).
function PickRules.decode(value: unknown): (number?, { string })
	if typeof(value) ~= "string" then
		return nil, {}
	end
	local parts = string.split(value, ",")
	local level = tonumber(parts[1])
	local pair = level and Config.LEVEL_PICKS[level]
	if not level or not pair or #parts ~= 3 then
		return nil, {}
	end
	for index = 2, 3 do
		if not table.find(pair, parts[index]) then
			return nil, {}
		end
	end
	return level, { parts[2], parts[3] }
end

return PickRules
