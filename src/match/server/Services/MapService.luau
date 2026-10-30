--!strict
-- Clones arena maps from ServerStorage.Maps into Workspace.Arenas and reads their tagged markers.
-- Map tags are listed in ROBLOX.md under Maps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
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

-- The enemy path as ground positions (marker bottoms): the EnemySpawn, then each PathWaypoint by Order.
function MapService.getPath(map: Instance): { Vector3 }
	local function ground(marker: BasePart): Vector3
		return marker.Position - Vector3.new(0, marker.Size.Y / 2, 0)
	end
	local waypoints = MapService.getTagged(map, "PathWaypoint")
	table.sort(waypoints, function(a, b)
		return (a:GetAttribute("Order") :: number) < (b:GetAttribute("Order") :: number)
	end)
	local path = { ground(MapService.getTagged(map, "EnemySpawn")[1]) }
	for _, waypoint in waypoints do
		local point = ground(waypoint)
		if (point - path[#path]).Magnitude > 0.01 then
			table.insert(path, point)
		end
	end
	return path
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

-- Every TumblePit volume.
function MapService.getPits(map: Instance): { Types.Pit }
	local pits = {}
	for _, part in MapService.getTagged(map, "TumblePit") do
		table.insert(pits, { cframe = part.CFrame, size = part.Size })
	end
	return pits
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
end

return MapService
