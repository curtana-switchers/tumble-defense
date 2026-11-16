--!strict
-- The lobby tiles' red badges (LobbyHud), pure logic: Track counts levels reached since the reward track was last
-- opened, Achievements the ones earned since that menu was last opened, Daily shows "!" for a day's goals not yet
-- seen, Stats "!" for a run not yet seen, Loadout counts the locked forms the player can afford now (BadgeRules.affordable). What a player
-- last saw is saved in the profile (`seen`, Common.Seen) and mirrored in the player attribute ATTR.Seen; their
-- run count in ATTR.Runs. The same map keeps the lobby guide's GUIDE keys (LobbyGuide, no tile): Emblem, the
-- tutorial emblem level last shown off (its camera shot), and Map, the open campaign maps when the player last
-- reached the next map's pad. LoadoutButton is 1 once the player first opened the loadout in a match (its trap bar
-- tile pulses until then, BuildController).
local UnlockRules = require(script.Parent.UnlockRules)

export type Tile = "Track" | "Achievements" | "Daily" | "Stats"
export type Key = Tile | "Emblem" | "Map" | "LoadoutButton"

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
	-- The tutorial emblem's level (EmblemRules.TUTORIAL) and the open campaign maps (EmblemRules.nextMap), for the
	-- GUIDE keys.
	keep: number?,
	open: number?,
}

local BadgeRules = {}

BadgeRules.ATTR = table.freeze({
	-- "Key=n,Key=n": the State value each tile showed when last opened (and each GUIDE key's).
	Seen = "Seen",
	Runs = "Runs",
})

BadgeRules.TILES = table.freeze({ "Track", "Achievements", "Daily", "Stats" } :: { string })
BadgeRules.GUIDE = table.freeze({ "Emblem", "Map", "LoadoutButton" } :: { string })
-- Every key RequestMarkSeen takes.
BadgeRules.KEYS =
	table.freeze({ "Track", "Achievements", "Daily", "Stats", "Emblem", "Map", "LoadoutButton" } :: { string })

-- The State value `key` remembers once opened (or, for a GUIDE key, once its cue is done).
function BadgeRules.value(key: Key, state: State): number
	if key == "Track" then
		return state.level
	elseif key == "Achievements" then
		return state.earned
	elseif key == "Daily" then
		return state.day
	elseif key == "Emblem" then
		return state.keep or 0
	elseif key == "Map" then
		return state.open or 0
	elseif key == "LoadoutButton" then
		return 1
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

-- How many locked forms a player with `unlocks` (`bought` of them with Cogs, `kept` not), `cogs` and today's `deals`
-- can afford now.
function BadgeRules.affordable(
	unlocks: { string },
	cogs: number,
	bought: number,
	deals: { string }?,
	kept: { string }?
): number
	local count = 0
	for _, id in UnlockRules.LOCKED do
		if UnlockRules.problem(id, unlocks, cogs, bought, deals, kept) == nil then
			count += 1
		end
	end
	return count
end

function BadgeRules.encode(seen: { [string]: number }): string
	local parts = {}
	for _, key in BadgeRules.KEYS do
		local value = seen[key]
		if value and value > 0 then
			table.insert(parts, `{key}={math.floor(value)}`)
		end
	end
	return table.concat(parts, ",")
end

-- The known keys in an ATTR.Seen value (anything else reads as none).
function BadgeRules.decode(value: unknown): { [string]: number }
	local seen = {}
	if type(value) == "string" then
		for key, count in string.gmatch(value, "(%a+)=(%d+)") do
			if table.find(BadgeRules.KEYS, key) then
				seen[key] = tonumber(count) :: number
			end
		end
	end
	return seen
end

return BadgeRules
