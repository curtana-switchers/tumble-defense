--!strict
-- Clones arena maps from ServerStorage.Maps into Workspace.Arenas and reads their tagged markers.
-- Map tags are listed in ROBLOX.md under Maps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local PathGraph = require(ReplicatedStorage.Shared.PathGraph)
local Types = require(ReplicatedStorage.Shared.Types)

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

local function ground(marker: BasePart): Vector3
	return marker.Position - Vector3.new(0, marker.Size.Y / 2, 0)
end

-- The PathWaypoint markers as a PathGraph (Id and Next attributes, ground positions), and its problems.
local function readGraph(map: Instance): (PathGraph.Graph, { string })
	local nodes = {}
	for _, waypoint in MapService.getTagged(map, "PathWaypoint") do
		local id = waypoint:GetAttribute("Id")
		if typeof(id) == "string" and id ~= "" then
			table.insert(
				nodes,
				{ id = id, position = ground(waypoint), next = PathGraph.parseNext(waypoint:GetAttribute("Next")) }
			)
		end
	end
	return PathGraph.build(nodes)
end

-- Every enemy route as ground positions (the EnemySpawn, then the route's waypoints), and a function that
-- picks the next enemy's route index (PathGraph.chooser). Only for a valid map.
function MapService.getRoutes(map: Instance): ({ { Vector3 } }, () -> number)
	local graph = readGraph(map)
	local spawn = ground(MapService.getTagged(map, "EnemySpawn")[1])
	local routes = {}
	for _, route in PathGraph.routes(graph) do
		local points = { spawn }
		for _, point in PathGraph.points(graph, route) do
			if (point - points[#points]).Magnitude > 0.01 then
				table.insert(points, point)
			end
		end
		table.insert(routes, points)
	end
	return routes, PathGraph.chooser(graph)
end

-- The floor's X/Z extent: the box around every upward-facing GridSurface.
function MapService.getBounds(map: Instance): (Vector3, Vector3)
	local min, max = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, surface in MapService.getTagged(map, "GridSurface") do
		if surface.CFrame.UpVector.Y > 0.9 then
			local half = surface.Size / 2
			for _, corner in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, 1) } do
				local point = surface.CFrame:PointToWorldSpace(half * corner)
				min, max = min:Min(point), max:Max(point)
			end
		end
	end
	return min, max
end

-- Every upward-facing GridSurface, as the floors surfaces sit on.
function MapService.getFloors(map: Instance): { Types.Floor }
	local floors = {}
	for _, surface in MapService.getTagged(map, "GridSurface") do
		if surface.CFrame.UpVector.Y > 0.9 then
			table.insert(floors, { cframe = surface.CFrame, size = surface.Size })
		end
	end
	return floors
end

-- Every GridSurface (floor, wall and ceiling), as the grids defenses snap to.
function MapService.getGrids(map: Instance): { Types.Grid }
	local grids = {}
	for _, surface in MapService.getTagged(map, "GridSurface") do
		table.insert(grids, BuildRules.newGrid(surface.CFrame, surface.Size))
	end
	return grids
end

-- Every TumblePit volume.
function MapService.getPits(map: Instance): { Types.Pit }
	local pits = {}
	for _, part in MapService.getTagged(map, "TumblePit") do
		table.insert(pits, { cframe = part.CFrame, size = part.Size })
	end
	return pits
end

-- Every NoBuild marker's box: grid cells inside one can't be built on (BuildRules.block).
function MapService.getNoBuild(map: Instance): { Types.Box }
	local boxes = {}
	for _, marker in MapService.getTagged(map, "NoBuild") do
		table.insert(boxes, { cframe = marker.CFrame, size = marker.Size })
	end
	return boxes
end

-- The middle of every ShopStall marker.
function MapService.getShops(map: Instance): { Vector3 }
	local shops = {}
	for _, marker in MapService.getTagged(map, "ShopStall") do
		table.insert(shops, marker.Position)
	end
	return shops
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

	for _, waypoint in MapService.getTagged(map, "PathWaypoint") do
		local id = waypoint:GetAttribute("Id")
		if typeof(id) ~= "string" or id == "" then
			table.insert(problems, `{waypoint.Name} has no Id`)
		end
	end
	local _, graphProblems = readGraph(map)
	for _, problem in graphProblems do
		table.insert(problems, problem)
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
end

return MapService
