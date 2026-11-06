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

-- The maps whose pads stand in lobby spoke `spoke`, in list order.
function MapRules.inSpoke(spoke: string): { Types.MapInfo }
	local found = {}
	for _, info in Config.SURVIVAL_MAPS do
		if info.spoke == spoke then
			table.insert(found, info)
		end
	end
	return found
end

-- Every problem with the map list (empty: none): a missing or repeated id, a spoke taken twice.
function MapRules.problems(): { string }
	local problems, ids, spokes = {}, {}, {}
	if #Config.SURVIVAL_MAPS == 0 then
		table.insert(problems, "no Survival maps")
	end
	for _, info in Config.SURVIVAL_MAPS do
		if ids[info.id] then
			table.insert(problems, `map {info.id} listed twice`)
		end
		if spokes[info.spoke] then
			table.insert(problems, `spoke {info.spoke} holds {spokes[info.spoke]} and {info.id}`)
		end
		ids[info.id], spokes[info.spoke] = true, info.id
	end
	if not MapRules.get(Config.SURVIVAL_MAP) then
		table.insert(problems, `Config.SURVIVAL_MAP {Config.SURVIVAL_MAP} is not a Survival map`)
	end
	return problems
end

return MapRules
