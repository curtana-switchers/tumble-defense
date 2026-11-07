--!strict
-- The Survival maps (Config.SURVIVAL_MAPS), pure lookups for both places: the lobby's pads and spokes, the match's
-- setup check.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local MapRules = {}

-- The Survival map with `id`, or nil.
function MapRules.get(id: unknown): Types.MapInfo?
	for _, info in Config.SURVIVAL_MAPS do
		if info.id == id then
			return info
		end
	end
	return nil
end

-- Whether a Survival match can be on `id`.
function MapRules.isSurvival(id: unknown): boolean
	return MapRules.get(id) ~= nil
end

-- The maps the map spokes hold, in list order: the unlock order (test maps left out).
function MapRules.campaign(): { Types.MapInfo }
	local found = {}
	for _, info in Config.SURVIVAL_MAPS do
		if not info.test then
			table.insert(found, info)
		end
	end
	return found
end

-- The maps whose pads stand in lobby spoke `spoke`, in slot order: a map spoke ("Map1" to "Map3") holds up to
-- MAP_PADS, filled in campaign order (its slots past the list's end are empty); "Range" holds the test maps.
function MapRules.inSpoke(spoke: string): { Types.MapInfo }
	local found = {}
	if spoke == "Range" then
		for _, info in Config.SURVIVAL_MAPS do
			if info.test then
				table.insert(found, info)
			end
		end
		return found
	end
	local index = table.find(Config.MAP_SPOKES, spoke)
	if not index then
		return found
	end
	local campaign = MapRules.campaign()
	for slot = 1, Config.MAP_PADS do
		local info = campaign[(index - 1) * Config.MAP_PADS + slot]
		if not info then
			break
		end
		table.insert(found, info)
	end
	return found
end

-- Every problem with the map list (empty: none): a missing or repeated id, more maps than the map spokes' pad
-- slots, more than one test map (the Test Levels spoke has one bay for them).
function MapRules.problems(): { string }
	local problems, ids, tests = {}, {}, 0
	if #Config.SURVIVAL_MAPS == 0 then
		table.insert(problems, "no Survival maps")
	end
	for _, info in Config.SURVIVAL_MAPS do
		if ids[info.id] then
			table.insert(problems, `map {info.id} listed twice`)
		end
		ids[info.id] = true
		tests += if info.test then 1 else 0
	end
	local slots = #Config.MAP_SPOKES * Config.MAP_PADS
	if #MapRules.campaign() > slots then
		table.insert(problems, `{#MapRules.campaign()} maps for {slots} pad slots`)
	end
	if tests > 1 then
		table.insert(problems, `{tests} test maps for one Test Levels bay`)
	end
	if not MapRules.get(Config.SURVIVAL_MAP) then
		table.insert(problems, `Config.SURVIVAL_MAP {Config.SURVIVAL_MAP} is not a Survival map`)
	end
	return problems
end

return MapRules
