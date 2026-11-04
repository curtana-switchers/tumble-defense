--!strict
-- The lobby tiles' red badges (LobbyHud), pure logic: Track counts levels reached since the reward track was last
-- opened, Achievements the ones earned since that menu was last opened, Daily shows "!" for a day's goals not yet
-- seen, Stats "!" for a run not yet seen, Unlocks counts the locked forms the player can afford now. What a player
-- last saw is saved in the profile (`seen`, Common.Seen) and mirrored in the player attribute ATTR.Seen; their
-- run count in ATTR.Runs.
local UnlockRules = require(script.Parent.UnlockRules)

export type Tile = "Track" | "Achievements" | "Daily" | "Stats"

-- What the badges count from.
export type State = {
	-- Account level.
	level: number,
	-- Achievements earned.
	earned: number,
	-- The UTC day the daily goals are for.
	day: number,
	-- Runs played.
	runs: number,
}

local BadgeRules = {}

BadgeRules.ATTR = table.freeze({
	-- "Tile=n,Tile=n": the State value each tile showed when last opened.
	Seen = "Seen",
	Runs = "Runs",
})

BadgeRules.TILES = table.freeze({ "Track", "Achievements", "Daily", "Stats" } :: { string })

-- The State value `tile` remembers once opened.
function BadgeRules.value(tile: Tile, state: State): number
	if tile == "Track" then
		return state.level
	elseif tile == "Achievements" then
		return state.earned
	elseif tile == "Daily" then
		return state.day
	end
	return state.runs
end

-- `tile`'s badge (a count, true for "!", 0 or false for none) given what was last seen (by tile).
function BadgeRules.badge(tile: Tile, state: State, seen: { [string]: number }): number | boolean
	local last = seen[tile] or 0
	if tile == "Track" or tile == "Achievements" then
		return math.max(0, BadgeRules.value(tile, state) - last)
	elseif tile == "Daily" then
		return state.day > 0 and state.day ~= last
	end
	return state.runs > last
end

-- How many locked forms a player with `unlocks` (`bought` of them with Cogs) and `cogs` can afford now.
function BadgeRules.affordable(unlocks: { string }, cogs: number, bought: number): number
	local count = 0
	for _, id in UnlockRules.LOCKED do
		if UnlockRules.problem(id, unlocks, cogs, bought) == nil then
			count += 1
		end
	end
	return count
end

function BadgeRules.encode(seen: { [string]: number }): string
	local parts = {}
	for _, tile in BadgeRules.TILES do
		local value = seen[tile]
		if value and value > 0 then
			table.insert(parts, `{tile}={math.floor(value)}`)
		end
	end
	return table.concat(parts, ",")
end

-- The known tiles in an ATTR.Seen value (anything else reads as none).
function BadgeRules.decode(value: unknown): { [string]: number }
	local seen = {}
	if type(value) == "string" then
		for tile, count in string.gmatch(value, "(%a+)=(%d+)") do
			if table.find(BadgeRules.TILES, tile) then
				seen[tile] = tonumber(count) :: number
			end
		end
	end
	return seen
end

return BadgeRules
