--!strict
-- Clones arena maps from ServerStorage.Maps into Workspace.Arenas and reads their tagged markers.
-- Map tags are listed in ROBLOX.md under Maps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local maps = ServerStorage:WaitForChild("Maps")

local REQUIRED_TAGS = { "EnemySpawn", "PathWaypoint", "Core", "TumblePit", "PlayerSpawn", "GridSurface" }

local MapService = {}

local arenas = Instance.new("Folder")
arenas.Name = "Arenas"
arenas.Parent = workspace

-- Every BasePart under `map` that has `tag`.
function MapService.getTagged(map: Instance, tag: string): { BasePart }
	local result = {}
	for _, descendant in map:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:HasTag(tag) then
			table.insert(result, descendant)
		end
	end
	return result
end

-- The enemy path as world positions, sorted by each PathWaypoint's Order attribute.
function MapService.getPath(map: Instance): { Vector3 }
	local waypoints = MapService.getTagged(map, "PathWaypoint")
	table.sort(waypoints, function(a, b)
		return (a:GetAttribute("Order") :: number) < (b:GetAttribute("Order") :: number)
	end)
	local path = {}
	for i, waypoint in waypoints do
		path[i] = waypoint.Position
	end
	return path
end

-- Lists everything wrong with an arena's markers. Empty means valid.
function MapService.validate(map: Instance): { string }
	local problems = {}
	for _, tag in REQUIRED_TAGS do
		if #MapService.getTagged(map, tag) == 0 then
			table.insert(problems, `no {tag}`)
		end
	end
	if #MapService.getTagged(map, "Core") > 1 then
		table.insert(problems, "more than one Core")
	end

	local orders: { [number]: boolean } = {}
	for _, waypoint in MapService.getTagged(map, "PathWaypoint") do
		local order = waypoint:GetAttribute("Order")
		if typeof(order) ~= "number" then
			table.insert(problems, `{waypoint.Name} has no numeric Order`)
		elseif orders[order] then
			table.insert(problems, `duplicate waypoint Order {order}`)
		else
			orders[order] = true
		end
	end

	local cell = Config.GRID_CELL_SIZE
	for _, surface in MapService.getTagged(map, "GridSurface") do
		if surface.Size.X % cell ~= 0 or surface.Size.Z % cell ~= 0 then
			table.insert(problems, `{surface.Name} size is not a multiple of {cell}`)
		end
	end
	return problems
end

-- Clones the named map, moved by `origin` from where it was authored, into Workspace.Arenas.
function MapService.loadArena(name: string, origin: CFrame): Model
	local template = maps:FindFirstChild(name)
	assert(template and template:IsA("Model"), `[MapService] no map named {name}`)
	local arena = template:Clone()
	arena:PivotTo(origin * template:GetPivot())
	arena.Parent = arenas
	return arena
end

function MapService.start()
	for _, map in maps:GetChildren() do
		for _, problem in MapService.validate(map) do
			warn(`[MapService] {map.Name}: {problem}`)
		end
	end
	-- Shown at startup until MatchService (0.1.3) loads arenas per match.
	MapService.loadArena(Config.SURVIVAL_MAP, Config.ARENA_ORIGIN)
end

return MapService
