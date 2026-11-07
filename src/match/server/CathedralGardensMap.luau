--!strict
-- Cathedral Gardens (DESIGN: Maps), built in code when the match server starts: a walled garden in the west and a
-- cathedral's nave in the east, split by the cathedral's west wall, with the Core in the choir loft on the 2nd
-- floor (F2 high, against the north wall). Four spawns: two garden gates (south, west) and two cathedral doors
-- (south, east). The outdoor path crosses the open garden past the pond, climbs the terrace ramp along the west
-- wall onto the balcony and walks it east through the cathedral wall into the loft; the indoor path crosses the
-- nave past the crypt pit, climbs the grand stair onto the gallery and walks it west into the loft. The two never
-- meet before the Core: the cathedral wall parts them below (only players pass its archway, whose floor is no
-- walk floor), the loft above. Under the balcony and the gallery are an arcade and an aisle for players only
-- (FlowField: a cell walks its highest floor).
-- Interior x -72..72, z -64..64; ground floors' tops at 0, the 2nd floor's at F2.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local MapKit = require(script.Parent.MapKit)

local ID = "CathedralGardens"
local F2 = 12 -- the 2nd floor's top
local ROOF = 30 -- the cathedral's ceiling underside
local TALL = 32 -- the cathedral's walls
local GARDEN = 16 -- the garden's south and west walls
local HIGH = 28 -- the west wall beside the ramp and the balcony
local RAIL = 3 -- railings and ramp parapets above their floor

local look = MapKit.look
local GRASS = look("5E7A44", Enum.Material.Grass)
local PATH = look("A39A86", Enum.Material.Pebble)
local STONE = look("B8B2A6", Enum.Material.Limestone)
local NAVE = look("8C8478", Enum.Material.Slate)
local MARBLE = look("D8D2C8", Enum.Material.Marble)
local WALLS = look("A8A092", Enum.Material.Brick)
local CHURCH = look("C2BBAE", Enum.Material.Limestone)
local TRIM = look("7C766C", Enum.Material.Slate)
local ROOFS = look("5A4636", Enum.Material.WoodPlanks)
local HEDGE = look("3E6A34", Enum.Material.Grass)
local BARK = look("6B4A30", Enum.Material.Wood)
local LEAVES = look("4F8A3C", Enum.Material.Grass)
local WATER = look("4A8CC8", Enum.Material.Glass)
local PIT = look("1A141F", Enum.Material.Slate)
local DOOR = look("1A141F", Enum.Material.SmoothPlastic)
local IRON = look("3A3A40", Enum.Material.Metal)
local GOLD = look("E2B84A", Enum.Material.Metal)
local CANDLE = look("FFD27A", Enum.Material.Neon)
local CORE = look("5AD8FF", Enum.Material.Neon)
local PORTAL = look("A659E6", Enum.Material.Neon)
local GLASS = {
	look("6A4FC8", Enum.Material.Glass),
	look("C84A4A", Enum.Material.Glass),
	look("3C8AD0", Enum.Material.Glass),
	look("E0B040", Enum.Material.Glass),
}
local FLOWERS = { look("E86A8A", Enum.Material.Grass), look("F2D25A", Enum.Material.Grass) }

local part, ghost, box, folder = MapKit.part, MapKit.ghost, MapKit.box, MapKit.folder

local CathedralGardensMap = {}

-- A wall a walk cell thick along `along` from u0 to u1, its faces at v0 and v1 (v0 < v1), both GridSurfaces,
-- from y0 to y1, with each of `doors` { u0, u1, top } open from y0 up to its top.
local function wall(
	parent: Instance,
	name: string,
	along: string,
	u0: number,
	u1: number,
	v0: number,
	v1: number,
	y0: number,
	y1: number,
	style: MapKit.Look,
	doors: { { number } }?
)
	local cuts = table.clone(doors or {})
	table.sort(cuts, function(a: { number }, b: { number }): boolean
		return a[1] < b[1]
	end)
	local from = u0
	local function run(to: number, low: number, piece: string)
		if to > from then
			MapKit.slab(parent, `{name}{piece}A`, along, from, to, v0, -1, low, y1, style)
			MapKit.slab(parent, `{name}{piece}B`, along, from, to, v1, 1, low, y1, style)
		end
		from = to
	end
	for i, door in cuts do
		run(door[1], y0, tostring(i))
		run(door[2], door[3], `Lintel{i}`)
	end
	run(u1, y0, tostring(#cuts + 1))
end

-- A Tumble Pit: a hole (x0, z0)..(x1, z1) in a floor whose top is at 0, over a deep shaft.
local function pit(parent: Instance, name: string, x0: number, z0: number, x1: number, z1: number)
	local f = folder(parent, name)
	box(f, "PitBottom", x0, -42, z0, x1, -40, z1, PIT)
	box(f, "PitWallWest", x0 - 2, -40, z0, x0, -2, z1, PIT)
	box(f, "PitWallEast", x1, -40, z0, x1 + 2, -2, z1, PIT)
	box(f, "PitWallSouth", x0 - 2, -40, z0 - 2, x1 + 2, -2, z0, PIT)
	box(f, "PitWallNorth", x0 - 2, -40, z1, x1 + 2, -2, z1 + 2, PIT)
	local tumble = ghost(box(f, "TumblePit", x0, -40, z0, x1, -4, z1, MapKit.MARKER))
	tumble.Transparency, tumble.CastShadow = 1, false
	tumble:AddTag("TumblePit")
end

-- An enemy gate: a barred doorway on a wall's inner face and the spawn before it. `along` is the wall's run,
-- `face` its inner face's v, `inward` +1/-1 the way into the map, the doorway from u0 to u1.
local function gate(
	parent: Instance,
	name: string,
	along: string,
	u0: number,
	u1: number,
	face: number,
	inward: number,
	spawnU: number
)
	local f = folder(parent, `{name}Gate`)
	local function slabAt(piece: string, a: number, b: number, depth0: number, depth1: number, top: number, style)
		local v0, v1 = face + inward * depth0, face + inward * depth1
		local p0 = MapKit.at(along, a, 0, math.min(v0, v1))
		local p1 = MapKit.at(along, b, top, math.max(v0, v1))
		return ghost(box(f, piece, p0.X, p0.Y, p0.Z, p1.X, p1.Y, p1.Z, style))
	end
	slabAt("Doorway", u0, u1, 0, 0.4, 12, DOOR)
	local bars = math.floor((u1 - u0) / 2.2)
	for i = 0, bars - 1 do
		local u = u0 + 1 + i * 2.2
		slabAt("Bar", u - 0.2, u + 0.2, 0.4, 0.8, 12, IRON)
	end
	for _, y in { 4, 8 } do
		local v0, v1 = face + inward * 0.45, face + inward * 0.7
		local p0 = MapKit.at(along, u0, y - 0.2, math.min(v0, v1))
		local p1 = MapKit.at(along, u1, y + 0.2, math.max(v0, v1))
		ghost(box(f, "Rail", p0.X, p0.Y, p0.Z, p1.X, p1.Y, p1.Z, IRON))
	end
	local spot = MapKit.at(along, spawnU, 0, face + inward * 6)
	ghost(part(f, "SpawnPortal", spot + Vector3.new(0, 0.1, 0), Vector3.new(7.8, 0.2, 7.8), nil, PORTAL)).CastShadow =
		false
	MapKit.marker(parent, `EnemySpawn{name}`, spot + Vector3.new(0, 0.5, 0), Vector3.new(8, 1, 8), { "EnemySpawn" })
end

-- A tall stained-glass window on a wall face at x = `x`, its middle at z, `out` +1/-1 the way off the wall.
local function window(parent: Instance, x: number, z: number, out: number, style: MapKit.Look)
	local x0, x1 = x + out * 0.1, x + out * 0.3
	local pane = ghost(box(parent, "Window", math.min(x0, x1), 15, z - 3, math.max(x0, x1), 26, z + 3, style))
	pane.Transparency = 0.15
	local f0, f1 = x + out * 0.3, x + out * 0.5
	ghost(box(parent, "WindowSill", math.min(f0, f1), 14.4, z - 3.6, math.max(f0, f1), 15, z + 3.6, TRIM))
	ghost(box(parent, "WindowArch", math.min(f0, f1), 26, z - 3.6, math.max(f0, f1), 26.6, z + 3.6, TRIM))
end

-- A hanging chandelier with a warm light.
local function chandelier(parent: Instance, x: number, z: number, y: number)
	ghost(box(parent, "ChandelierChain", x - 0.15, y + 1, z - 0.15, x + 0.15, ROOF, z + 0.15, IRON))
	ghost(box(parent, "ChandelierRing", x - 2.5, y, z - 2.5, x + 2.5, y + 0.5, z + 2.5, GOLD))
	local candle = ghost(box(parent, "ChandelierCandles", x - 1.5, y + 0.5, z - 1.5, x + 1.5, y + 1, z + 1.5, CANDLE))
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color = 40, 1.4, Color3.fromRGB(255, 214, 160)
	light.Parent = candle
end

local function build(model: Model)
	local floors = folder(model, "Floor")
	local walls = folder(model, "Walls")
	local garden = folder(model, "Garden")
	local nave = folder(model, "Nave")
	local upper = folder(model, "Upper")

	-- Ground floors: the garden and the nave (each round its pit), and plain floors players walk where enemies
	-- never do (the arcade under the balcony, the aisle under the gallery, the cathedral wall's footing).
	MapKit.floorAround(floors, "Garden", -72, -64, -4, 44, 0, GRASS, { -48, -28, -40, -12 })
	MapKit.floorAround(floors, "Nave", 0, -64, 72, 44, 0, NAVE, { 32, -36, 40, -20 })
	box(floors, "Arcade", -72, -2, 44, -4, 0, 64, PATH)
	box(floors, "Aisle", 0, -2, 44, 72, 0, 64, NAVE)
	box(floors, "Footing", -4, -2, -64, 0, 0, 64, TRIM)
	pit(garden, "Pond", -48, -28, -40, -12)
	pit(nave, "Crypt", 32, -36, 40, -20)

	-- The 2nd floor: the balcony (outdoor), the loft and the gallery, and the ramps up to it.
	MapKit.floor(floors, "Balcony", -72, 44, -4, 64, F2, STONE)
	MapKit.floor(floors, "Loft", -4, 44, 24, 64, F2, MARBLE)
	MapKit.floor(floors, "Gallery", 24, 44, 72, 64, F2, MARBLE)
	MapKit.ramp(floors, "TerraceRamp", -72, 12, -56, 44, 0, F2, "N", PATH)
	MapKit.ramp(floors, "GrandStair", 44, 12, 60, 44, 0, F2, "N", MARBLE)
	-- Parapets beside the ramps, RAIL over their slope.
	MapKit.slope(garden, "TerraceParapet", -56, 12, -54, 44, 0, RAIL, F2 + RAIL, "N", WALLS)
	MapKit.slope(nave, "StairParapetWest", 42, 12, 44, 44, 0, RAIL, F2 + RAIL, "N", CHURCH)
	MapKit.slope(nave, "StairParapetEast", 60, 12, 62, 44, 0, RAIL, F2 + RAIL, "N", CHURCH)
	-- Railings along the 2nd floor's south edge (the ramps' tops left open).
	box(upper, "BalconyRail", -56, F2, 44, -4, F2 + RAIL, 44.6, TRIM)
	box(upper, "LoftRail", 0, F2, 44, 24, F2 + RAIL, 44.6, TRIM)
	box(upper, "GalleryRailWest", 28, F2, 44, 42, F2 + RAIL, 44.6, TRIM)
	box(upper, "GalleryRailEast", 62, F2, 44, 72, F2 + RAIL, 44.6, TRIM)
	for _, x in { -64, -48, -32, -16 } do
		box(garden, "ArcadeColumn", x - 1, 0, 45, x + 1, F2 - 2, 47, STONE)
	end
	for _, x in { 8, 20, 36, 68 } do
		box(nave, "AisleColumn", x - 1, 0, 45, x + 1, F2 - 2, 47, CHURCH)
	end

	-- Outer walls (inward GridSurfaces) and corner posts.
	MapKit.slab(walls, "GardenSouth", "X", -72, -4, -64, 1, 0, GARDEN, WALLS)
	MapKit.slab(walls, "NaveSouth", "X", 0, 72, -64, 1, 0, TALL, CHURCH)
	MapKit.slab(walls, "GardenWest", "Z", -64, 12, -72, 1, 0, GARDEN, WALLS)
	MapKit.slab(walls, "TerraceWest", "Z", 12, 64, -72, 1, 0, HIGH, WALLS)
	MapKit.slab(walls, "NaveEast", "Z", -64, 64, 72, -1, 0, TALL, CHURCH)
	MapKit.slab(walls, "GardenNorth", "X", -72, -4, 64, -1, 0, HIGH, WALLS)
	MapKit.slab(walls, "NaveNorth", "X", -4, 72, 64, -1, 0, TALL, CHURCH)
	box(walls, "CornerSouthWest", -74, 0, -66, -72, GARDEN, -64, WALLS)
	box(walls, "CornerNorthWest", -74, 0, 64, -72, HIGH, 66, WALLS)
	box(walls, "CornerSouthEast", 72, 0, -66, 74, TALL, -64, CHURCH)
	box(walls, "CornerNorthEast", 72, 0, 64, 74, TALL, 66, CHURCH)
	box(walls, "CornerWestWall", -4, 0, -66, 0, TALL, -64, CHURCH)
	-- Copings over the garden's walls.
	box(walls, "GardenSouthCoping", -74.2, GARDEN - 0.25, -66.2, -3.8, GARDEN + 1.2, -63.8, TRIM)
	box(walls, "GardenWestCoping", -74.2, GARDEN - 0.25, -63.8, -71.8, GARDEN + 1.2, 12, TRIM)
	box(walls, "TerraceWestCoping", -74.2, HIGH - 0.25, 11.8, -71.8, HIGH + 1.2, 66.2, TRIM)
	box(walls, "GardenNorthCoping", -71.8, HIGH - 0.25, 63.8, -4, HIGH + 1.2, 66.2, TRIM)

	-- The cathedral's west wall: full height beside the ground floors, with the players' archway between garden
	-- and nave; under the loft, then above it round the balcony's doorway into the loft.
	wall(walls, "CathedralWest", "Z", -64, 44, -4, 0, 0, TALL, CHURCH, { { -28, -20, F2 } })
	box(walls, "CathedralWestFooting", -4, 0, 44, 0, F2 - 2, 64, CHURCH)
	wall(walls, "CathedralWestUpper", "Z", 44, 64, -4, 0, F2, TALL, CHURCH, { { 48, 60, F2 + 12 } })
	-- The loft's east wall, round the gallery's doorway.
	wall(walls, "LoftEast", "Z", 44, 64, 24, 28, F2, ROOF - 2, CHURCH, { { 48, 60, F2 + 12 } })
	box(walls, "LoftEastTop", 24, ROOF - 2, 44, 28, ROOF, 64, TRIM)
	-- The cathedral's roof: a ceiling grid.
	part(model, "Roof", Vector3.new(36, ROOF + 1, 0), Vector3.new(72, 2, 128), MapKit.DOWN, ROOFS, { "GridSurface" })

	-- Gates and doors: the garden's south and west gates, the cathedral's south and east doors.
	gate(garden, "OutdoorSouth", "X", -46, -34, -64, 1, -40)
	gate(garden, "OutdoorWest", "Z", -46, -34, -72, 1, -40)
	gate(nave, "IndoorSouth", "X", 18, 30, -64, 1, 24)
	gate(nave, "IndoorEast", "Z", -42, -30, 72, -1, -36)

	-- The garden: a fountain, hedges, trees and flower beds, leaving it open.
	local fountain = folder(garden, "Fountain")
	box(fountain, "RimSouth", -28, 0, -8, -16, 1.6, -7, STONE)
	box(fountain, "RimNorth", -28, 0, 3, -16, 1.6, 4, STONE)
	box(fountain, "RimWest", -28, 0, -7, -27, 1.6, 3, STONE)
	box(fountain, "RimEast", -17, 0, -7, -16, 1.6, 3, STONE)
	ghost(box(fountain, "Water", -27, 0, -7, -17, 1.2, 3, WATER)).Transparency = 0.3
	box(fountain, "Column", -23, 0, -3, -21, 5, -1, STONE)
	box(fountain, "Bowl", -24.5, 5, -4.5, -19.5, 5.6, 0.5, STONE)
	box(garden, "HedgeSouth", -24, 0, -44, -8, 4, -40, HEDGE)
	box(garden, "HedgeNorth", -36, 0, 24, -28, 4, 28, HEDGE)
	for _, spot in { Vector2.new(-12, -56), Vector2.new(-28, 34) } do
		box(garden, "TreeTrunk", spot.X - 1, 0, spot.Y - 1, spot.X + 1, 8, spot.Y + 1, BARK)
		local crown = ghost(part(garden, "TreeCrown", Vector3.new(spot.X, 10, spot.Y), Vector3.one * 9, nil, LEAVES))
		local crownPart = crown :: Part
		crownPart.Shape = Enum.PartType.Ball
	end
	for i, bed in { { -64, -60, -56, -52 }, { -20, 12, -12, 20 }, { -60, -4, -56, 4 } } do
		ghost(box(garden, "FlowerBed", bed[1], 0, bed[2], bed[3], 0.4, bed[4], FLOWERS[(i - 1) % 2 + 1]))
	end

	-- The nave: two rows of pillars, stained glass, chandeliers.
	for _, x in { 16, 56 } do
		for _, z in { -48, -32, -16, 0 } do
			box(nave, "Pillar", x, 0, z - 2, x + 4, ROOF, z + 2, CHURCH)
		end
	end
	for i, z in { -48, -12, 24 } do
		window(nave, -4, z, -1, GLASS[i])
		window(nave, 0, z, 1, GLASS[i + 1])
		window(nave, 72, z, -1, GLASS[(i + 1) % 4 + 1])
	end
	for _, z in { -40, -8, 22 } do
		chandelier(nave, 36, z, 22)
	end
	chandelier(upper, 12, 54, 24)
	chandelier(upper, 48, 54, 24)

	-- The loft: the Core on its dais before the rose window; players start here. The shop at the gallery's end.
	box(upper, "Dais", 6, F2, 56, 14, F2 + 2, 62, TRIM)
	local rose = ghost(
		part(
			upper,
			"RoseWindow",
			Vector3.new(10, 23, 63.7),
			Vector3.new(0.2, 13, 13),
			CFrame.Angles(0, math.pi / 2, 0),
			GLASS[1]
		)
	)
	local rosePart = rose :: Part
	rosePart.Shape = Enum.PartType.Cylinder
	rose.Transparency = 0.1
	local roseHeart = ghost(
		part(
			upper,
			"RoseHeart",
			Vector3.new(10, 23, 63.45),
			Vector3.new(0.2, 5, 5),
			CFrame.Angles(0, math.pi / 2, 0),
			GLASS[4]
		)
	)
	local roseHeartPart = roseHeart :: Part
	roseHeartPart.Shape = Enum.PartType.Cylinder
	part(model, "Core", Vector3.new(10, F2 + 6, 59), Vector3.new(6, 6, 6), nil, CORE, { "Core" }).CanCollide = false
	MapKit.marker(model, "PlayerSpawn", Vector3.new(12, F2 + 0.5, 50), Vector3.new(8, 1, 8), { "PlayerSpawn" })
	local front = CFrame.Angles(0, math.pi / 2, 0) -- its front (-Z) toward -X, along the gallery
	MapKit.marker(
		model,
		"ShopStall",
		Vector3.new(67, F2 + 5.5, 56),
		Vector3.new(9, 11, 7),
		{ "ShopStall", "NoBuild" },
		front
	)
	MapKit.marker(model, "ShopStallNoBuild", Vector3.new(68, F2 + 5.5, 56), Vector3.new(12, 11, 12), { "NoBuild" })
end

function CathedralGardensMap.build(): Model
	local model = Instance.new("Model")
	model.Name = ID
	build(model)
	model.WorldPivot = Config.ARENA_ORIGIN
	return model
end

CathedralGardensMap.ID = ID

return CathedralGardensMap
