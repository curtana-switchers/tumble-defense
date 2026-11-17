--!strict
-- Clones arena maps from ServerStorage.Maps into Workspace.Arenas and reads their tagged markers.
-- Map tags are listed in ROBLOX.md under Maps.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local FlowField = require(ReplicatedStorage.Shared.FlowField)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local PortalRules = require(ReplicatedStorage.Shared.PortalRules)
local SeasonLook = require(ReplicatedStorage.Shared.SeasonLook)
local Types = require(ReplicatedStorage.Shared.Types)
local VariantRules = require(ReplicatedStorage.Shared.VariantRules)

local maps = ServerStorage:WaitForChild("Maps")

local REQUIRED_TAGS = { "EnemySpawn", "Core", "TumblePit", "PlayerSpawn", "GridSurface" }
-- Marker tags whose parts enemies walk through (they mark places, they aren't solid).
local MARKER_TAGS = { "EnemySpawn", "PlayerSpawn", "TumblePit", "NoBuild", "RouteGoal", "Checkpoint" }

-- Decoration thinner than this never blocks a build cell: cords, and doors, windows and banners, which hug a wall but
-- reach along the floor or ceiling beside it.
local MIN_DECOR = 0.6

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

-- Every EnemySpawn marker, by name so their order holds.
function MapService.getSpawnMarkers(map: Instance): { BasePart }
	local markers = MapService.getTagged(map, "EnemySpawn")
	table.sort(markers, function(a, b)
		return a.Name < b.Name
	end)
	return markers
end

-- The ground point of every EnemySpawn, by name so their order holds.
function MapService.getSpawns(map: Instance): { Vector3 }
	local spawns = {}
	for _, marker in MapService.getSpawnMarkers(map) do
		table.insert(spawns, ground(marker))
	end
	return spawns
end

-- How far from `from` along `way` (a unit vector) the first visible part of `map` is, up to `limit`.
local function reach(map: Instance, from: Vector3, way: Vector3, limit: number): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { map }
	local origin = from
	for _ = 1, 20 do
		local left = limit - (origin - from).Magnitude
		if left <= 0 then
			break
		end
		local hit = workspace:Raycast(origin, way * left, params)
		if not hit then
			break
		end
		if hit.Instance.Transparency < 1 then
			return (hit.Position - from).Magnitude
		end
		origin = hit.Position + way * 0.05
	end
	return limit
end

local AXES = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }
-- How many cells past which a portal counts as backed onto a wall, and how many open cells it needs in front.
local WALL_CELLS = 2
local FRONT_CELLS = 2
-- Studs along a route its heading is taken at: routes cut corners, so the first point can lie off the lane's way.
local HEADING_AT = 12

-- Open walk cells in a row from `from`'s cell along `way` (a unit axis), up to 40.
local function openRun(grid: FlowField.Grid, from: Vector3, way: Vector3): number
	local count = 0
	for k = 1, 40 do
		local i = FlowField.cellAt(grid, from + way * grid.cell * k)
		if not (i and grid.open[i]) then
			break
		end
		count += 1
	end
	return count
end

-- The flat point `distance` studs along `points`.
local function pointAlong(points: { Vector3 }, distance: number): Vector3
	local left = distance
	for k = 2, #points do
		local flat = Vector3.new(points[k].X - points[k - 1].X, 0, points[k].Z - points[k - 1].Z)
		if flat.Magnitude >= left then
			return Vector3.new(points[k - 1].X, 0, points[k - 1].Z) + flat.Unit * left
		end
		left -= flat.Magnitude
	end
	local last = points[#points]
	return Vector3.new(last.X, 0, last.Z)
end

-- The axis portal `index` at ground point `at` faces (user 2026-11-16: some faced a wall). With a wall close behind it
-- on some axis (open lane ahead), only such axes count; of those, the one nearest the way its routes head.
local function portalWay(grid: FlowField.Grid, routes: { FlowField.Route }, index: number, at: Vector3): Vector3?
	local heading = Vector3.zero
	for _, route in routes do
		if route.spawn == index then
			local offset = pointAlong(route.points, HEADING_AT) - Vector3.new(at.X, 0, at.Z)
			if offset.Magnitude > 0 then
				heading += offset.Unit
			end
		end
	end
	if heading.Magnitude == 0 then
		return nil
	end
	local from = at + Vector3.new(0, 1, 0)
	local function backed(way: Vector3): boolean
		return openRun(grid, from, -way) <= WALL_CELLS and openRun(grid, from, way) >= FRONT_CELLS
	end
	local walled = false
	for _, way in AXES do
		walled = walled or backed(way)
	end
	local best: Vector3?, bestScore = nil, -math.huge
	for _, way in AXES do
		if (not walled or backed(way)) and heading:Dot(way) > bestScore then
			best, bestScore = way, heading:Dot(way)
		end
	end
	return best
end

-- An EnemyPortal marker (PortalRules) for every EnemySpawn but the Practice Yard's still dummies (Still) and any marked
-- NoPortal: PortalRules.BACK behind its ground point, facing along a map axis (portalWay: backed onto the nearest wall,
-- toward where `routes` head; FlowField, `grid` the walk grid), as tall and wide as the space there allows. Clients draw
-- it (Components.EnemyPortal).
function MapService.addPortals(map: Instance, routes: { FlowField.Route }, grid: FlowField.Grid)
	for index, marker in MapService.getSpawnMarkers(map) do
		if marker:GetAttribute("Still") or marker:GetAttribute("NoPortal") then
			continue
		end
		local at = ground(marker)
		local way = portalWay(grid, routes, index, at)
		if not way then
			continue
		end
		local base = at - way * PortalRules.BACK
		local up = reach(map, base + Vector3.new(0, 1, 0), Vector3.yAxis, PortalRules.HEIGHT) + 1
		local side = way:Cross(Vector3.yAxis)
		local middle = base + Vector3.new(0, 4, 0)
		local wide = math.min(
			reach(map, middle, side, PortalRules.HALF_WIDTH + PortalRules.SIDE_GAP),
			reach(map, middle, -side, PortalRules.HALF_WIDTH + PortalRules.SIDE_GAP)
		)
		local portal = Instance.new("Part")
		portal.Name = `EnemyPortal{index}`
		portal.Anchored = true
		portal.CanCollide = false
		portal.CanQuery = false
		portal.CanTouch = false
		portal.Transparency = 1
		portal.Size = Vector3.one
		portal.CFrame = CFrame.lookAt(base, base + way)
		portal:SetAttribute(PortalRules.ATTR.Spawn, index)
		portal:SetAttribute(
			PortalRules.ATTR.Height,
			math.clamp(up - PortalRules.TOP_GAP, PortalRules.MIN_HEIGHT, PortalRules.HEIGHT)
		)
		portal:SetAttribute(
			PortalRules.ATTR.HalfWidth,
			math.clamp(wide - PortalRules.SIDE_GAP, PortalRules.MIN_HALF_WIDTH, PortalRules.HALF_WIDTH)
		)
		portal:AddTag(PortalRules.TAG)
		portal.Parent = map
	end
end

-- The Core marker's position.
function MapService.getCore(map: Instance): Vector3
	return MapService.getTagged(map, "Core")[1].Position
end

-- Every solid part's box that enemies must walk around: collidable parts that aren't floors or markers, and
-- every ShopStall (built by clients).
function MapService.getSolids(map: Instance): { Types.Box }
	local boxes = {}
	for _, part in map:GetDescendants() do
		if not part:IsA("BasePart") then
			continue
		end
		local solid = part.CanCollide
		if
			part:HasTag("GridSurface") and part.CFrame.UpVector.Y > 0.9
			or part:HasTag("Ramp")
			or part:HasTag("RampFill")
		then
			solid = false
		end
		for _, tag in MARKER_TAGS do
			if part:HasTag(tag) then
				solid = false
			end
		end
		if solid or part:HasTag("ShopStall") then
			table.insert(boxes, { cframe = part.CFrame, size = part.Size })
		end
	end
	return boxes
end

-- The arena's walk grid, spawns and goal cells (FlowField): beside the Core, or beside each RouteGoal marker
-- when the map has any (the test range: each lane ends at its own).
function MapService.getWalk(map: Instance): (FlowField.Grid, { Vector3 }, { number })
	local floors = MapService.getFloors(map)
	for _, ramp in MapService.getTagged(map, "Ramp") do
		table.insert(floors, { cframe = ramp.CFrame, size = ramp.Size })
	end
	local grid = FlowField.newGrid(floors, MapService.getSolids(map), nil, MapService.getPits(map))
	local markers = MapService.getTagged(map, "RouteGoal")
	if #markers == 0 then
		return grid, MapService.getSpawns(map), FlowField.goals(grid, MapService.getCore(map))
	end
	local goals, seen = {}, {}
	for _, marker in markers do
		for _, i in FlowField.goals(grid, ground(marker)) do
			if not seen[i] then
				seen[i] = true
				table.insert(goals, i)
			end
		end
	end
	table.sort(goals)
	return grid, MapService.getSpawns(map), goals
end

-- The floor's X/Z extent: the box around every upward-facing GridSurface, stretched over every Tumble Pit's
-- footprint (a pit past an island's edge: knocks carry enemies into it, like the walk grid, getWalk).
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
	for _, pit in MapService.getPits(map) do
		local half = pit.size / 2
		for _, corner in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, 1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, -1) } do
			local point = pit.cframe:PointToWorldSpace(half * corner)
			min = Vector3.new(math.min(min.X, point.X), min.Y, math.min(min.Z, point.Z))
			max = Vector3.new(math.max(max.X, point.X), max.Y, math.max(max.Z, point.Z))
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

-- Every piece of see-only decoration's box (BuildRules.blockDecor): visible, not solid, not hair-thin.
function MapService.getDecor(map: Instance): { Types.Box }
	local boxes = {}
	for _, part in map:GetDescendants() do
		if
			part:IsA("BasePart")
			and not part.CanCollide
			and part.Transparency < 1
			and math.min(part.Size.X, part.Size.Y, part.Size.Z) >= MIN_DECOR
		then
			table.insert(boxes, { cframe = part.CFrame, size = part.Size })
		end
	end
	return boxes
end

-- What a mount can't stand in (BuildRules.hitsMap), each tagged for clients: every colliding part but markers (floors
-- and ramps too: mountRoom leaves out the floor under it) and every ShopStall (built by clients), tagged
-- BuildRules.MAP_SOLID_TAG; every visible non-colliding part, tagged BuildRules.MAP_DRESSING_TAG.
function MapService.getMountBlockers(map: Instance): { BasePart }
	local parts = {}
	for _, part in map:GetDescendants() do
		if part:IsA("BasePart") and not part:HasTag("GridSurface") then
			local marker = false
			for _, tag in MARKER_TAGS do
				marker = marker or part:HasTag(tag)
			end
			local tag = if part:HasTag("ShopStall") or part.CanCollide and not marker
				then BuildRules.MAP_SOLID_TAG
				elseif not marker and part.Transparency < 1 then BuildRules.MAP_DRESSING_TAG
				else nil
			if tag then
				part:AddTag(tag)
				table.insert(parts, part)
			end
		end
	end
	return parts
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

	if #problems == 0 then
		local grid, spawns, goals = MapService.getWalk(map)
		if not FlowField.routes(grid, spawns, goals, nil) then
			table.insert(problems, "an EnemySpawn has no way to the Core")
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

-- Clones the named map, moved by `origin` from where it was authored, into Workspace.Arenas. The map's
-- `Lighting<Property>` attributes set those Lighting properties for the match (Night Market's night).
function MapService.loadArena(name: string, origin: CFrame): Model
	local template = maps:FindFirstChild(name)
	assert(template and template:IsA("Model"), `[MapService] no map named {name}`)
	for key, value in template:GetAttributes() do
		local property = string.match(key, "^Lighting(%w+)$")
		if property then
			local ok, problem = pcall(function()
				(Lighting :: any)[property] = value
			end)
			if not ok then
				warn(`[MapService] {name}: {key}: {problem}`)
			end
		end
	end
	local arena = template:Clone()
	arena:PivotTo(origin * template:GetPivot())
	arena.Parent = arenas
	return arena
end

local function set(target: Instance?, properties: { [string]: any }?)
	if not (target and properties) then
		return
	end
	for property, value in properties do
		local ok, problem = pcall(function()
			(target :: any)[property] = value
		end)
		if not ok then
			warn(`[MapService] variant: {property}: {problem}`)
		end
	end
end

-- Gives the match `variant`'s look (VariantRules): its time, season and weather over Lighting (after the map's own
-- attributes, loadArena), the season's colours on `arena`, and Workspace's variant attributes for clients (weather,
-- ambience, scenery colours).
function MapService.applyVariant(arena: Model, variant: Types.MapVariant)
	local map = MapRules.get(arena.Name)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	local correction = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	for _, look in VariantRules.looks(variant, map) do
		set(Lighting, look.lighting)
		set(atmosphere, look.atmosphere)
		set(correction, look.correction)
		if look.brightness then
			Lighting.Brightness *= look.brightness
		end
	end
	SeasonLook.apply(arena, variant.season)
	VariantRules.write(workspace, variant)
end

-- Warns about every problem with the maps: the map list's (MapRules), a listed map without a model, and each model's
-- markers.
function MapService.start()
	for _, problem in MapRules.problems() do
		warn(`[MapService] {problem}`)
	end
	for _, info in Config.SURVIVAL_MAPS do
		if not maps:FindFirstChild(info.id) then
			warn(`[MapService] {info.id}: no model in ServerStorage.Maps`)
		end
	end
	for _, map in maps:GetChildren() do
		for _, problem in MapService.validate(map) do
			warn(`[MapService] {map.Name}: {problem}`)
		end
	end
end

return MapService
