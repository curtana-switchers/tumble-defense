--!strict
-- Millbrook Farm (DESIGN: Maps), the first easy map, built in code when the match server starts (layout drafted by
-- Claude, approved by the user 2026-11-12; reworked 2026-11-16, M9: roomier yard, Windmill and Lookout, lanes 4
-- wide for 2x2 footprints, road walls 3 cells high). One lane in an S across a sunny farm: in at the west gate, east
-- along the Orchard Road; south through the roofed Barn (the shorter way) or round it by the Barnyard path, so a
-- Barricade in the Barn sends the lane round; west over the Creek bridge, a pit on both sides; up the Hill ramp and
-- east to the Core beside the Windmill. Checkpoints at the Farm gate (where the two ways meet) and the Hill gate.
-- The Lookout, a terrace between the Creek road and the Hill road, is for players only: it overlooks both roads and
-- the Core yard, with steps up from the Creek road's east end and stairs from the Core yard.
-- Players spawn inside the Windmill. Redesign (user 2026-11-16): a wood five rows deep along the
-- Orchard Road where enemies come in; the creek is a wide stream of water (its pits are water: MapKit.pit's liquid)
-- out of a culvert under the Orchard Road, the pond merged in, under a 7-cell bridge and on into a pool at the
-- Lookout's foot; the palisade is a wall of tree trunks under a band of canopy.
-- x -72..72, z -68..68 (z +north). Layout: MapPlan, read the rows below as a top-down picture.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local MapKit = require(script.Parent.MapKit)
local MapPlan = require(script.Parent.MapPlan)

local ID = "MillbrookFarm"
local WEST, NORTH = -72, 68
local RAISE = 4 -- the Hill road's and the Core yard's floors
local LOOKOUT = 12 -- the Lookout's floor: 2 cells over the Hill road, 3 over the Creek road
-- The tree wall: over the Lookout by more than a jump (7.2), with its 1-stud leafy cap.
local PALISADE = 20
local WATER_LEVEL = -1.5 -- the creek's surface, a bank under the floors round it
-- 3 cells: a wall trap on its upper rows clears a floor trap at its foot (BuildRules.hitsBody).
local LOW_WALL = 12
local HOUSE = 18
local BARN_WALL = 14
local BARN_ROOF = 12 -- underside of the Barn's ceiling
local MILL = RAISE + 16
local CORE_X, CORE_Z = 20, -44

local look = MapKit.look
-- The tree wall's block: bark a shade darker than its trunks, so the creases between them read as one mass of trunks.
local TRUNK_CORE = look("523A27", Enum.Material.Wood)
local TRUNKS =
	{ look("6B4A2F", Enum.Material.Wood), look("5C3F28", Enum.Material.Wood), look("75553A", Enum.Material.Wood) }
local CANOPY =
	{ look("3F7A30", Enum.Material.Grass), look("4F8F38", Enum.Material.Grass), look("5A9A3E", Enum.Material.Grass) }
local CANOPY_CAP = look("3A6E2C", Enum.Material.Grass)
local STONE = look("A39E93", Enum.Material.Cobblestone)
local STONE_CAP = look("85807A", Enum.Material.Slate)
local FIELDSTONE = look("948C7E", Enum.Material.Cobblestone)
local GRASS = look("86BC58", Enum.Material.Grass)
local ROAD = look("B8925E", Enum.Material.Ground)
local STRAW = look("CDB06A", Enum.Material.Ground)
local PLANKS = look("8A6239", Enum.Material.WoodPlanks)
local BARN_FLOOR = look("A47C4C", Enum.Material.WoodPlanks)
local BARN_RED = look("A8382C", Enum.Material.WoodPlanks)
local BARN_TRIM = look("F1ECE0", Enum.Material.WoodPlanks)
local SLATE_ROOF = look("5A5450", Enum.Material.Slate)
local TILE_ROOF = look("B25A3C", Enum.Material.Slate)
local PLASTER = look("EDE4D2", Enum.Material.Plaster)
local BEAM = look("5A3A26", Enum.Material.Wood)
local WINDOW = look("3D5A73", Enum.Material.Glass)
local MILL_STONE = look("C2B8A4", Enum.Material.Cobblestone)
local MILL_WOOD = look("9C7448", Enum.Material.WoodPlanks)
local MILL_FLOOR = look("A08458", Enum.Material.WoodPlanks)
local SAIL = look("F4EFE4", Enum.Material.Fabric)
local LEAVES = look("4F8F38", Enum.Material.Grass)
local BARK = look("6B4A2F", Enum.Material.Wood)
local APPLE = look("D93A2E", Enum.Material.SmoothPlastic)
local SOIL = look("6B4A2F", Enum.Material.Ground)
local WATER = look("4A8FC4", Enum.Material.SmoothPlastic)
local DEEP_WATER = look("23557E", Enum.Material.SmoothPlastic)
local CREEK: MapKit.Liquid = { surface = WATER, deep = DEEP_WATER, level = WATER_LEVEL }
local CULVERT = look("1F2A2E", Enum.Material.SmoothPlastic)
local LILY = look("4E9A3A", Enum.Material.SmoothPlastic)
local REED = look("6E8F3A", Enum.Material.Grass)
local HAY = look("E0C068", Enum.Material.Fabric)
local SACK = look("D8C8A0", Enum.Material.Fabric)
local PETALS = look("F5C52A", Enum.Material.SmoothPlastic)
local SEEDS = look("5A3A1E", Enum.Material.SmoothPlastic)
local STEM = look("5E8A30", Enum.Material.SmoothPlastic)
local CLOTH = look("4F6FA8", Enum.Material.Fabric)
local DUCK = look("F7F3E8", Enum.Material.SmoothPlastic)
local BEAK = look("F0A030", Enum.Material.SmoothPlastic)
local LAMP = look("FFDDA6", Enum.Material.Neon)
local LIGHT = Color3.fromRGB(255, 210, 150)
local CORE = look("5AD8FF", Enum.Material.Neon)

local KEYS: { [string]: MapPlan.Key } = {
	-- The tree wall (dressTreeWall puts the trunks and crowns on it).
	["#"] = { kind = "Solid", top = PALISADE, look = TRUNK_CORE, cap = CANOPY_CAP },
	L = { kind = "Solid", top = LOW_WALL, look = STONE, cap = STONE_CAP },
	F = { kind = "Solid", top = HOUSE, look = PLASTER },
	B = { kind = "Solid", top = BARN_WALL, look = BARN_RED },
	M = { kind = "Solid", top = MILL, look = MILL_STONE },
	-- The sunflower field's soil: over a stud above the Hill road, so enemies keep off it.
	v = { kind = "Solid", top = RAISE + 1.2, look = SOIL },
	d = { kind = "Floor", top = 0, look = ROAD },
	b = { kind = "Floor", top = 0, look = BARN_FLOOR },
	y = { kind = "Floor", top = 0, look = STRAW },
	["="] = { kind = "Floor", top = 0, look = PLANKS },
	-- The Lookout: a floor (it takes traps and towers) enemies can't reach, its steps and stairs on Plain cells.
	P = { kind = "Floor", top = LOOKOUT, look = GRASS, cap = FIELDSTONE },
	H = { kind = "Floor", top = RAISE, look = ROAD, cap = FIELDSTONE },
	Y = { kind = "Floor", top = RAISE, look = GRASS, cap = FIELDSTONE },
	-- Plain: the Orchard Road's wood, the farm's yards, the Lookout's steps (q) and stairs (s), the Windmill (n).
	q = { kind = "Plain", top = 0, look = GRASS },
	s = { kind = "Plain", top = RAISE, look = FIELDSTONE },
	n = { kind = "Plain", top = RAISE, look = MILL_FLOOR },
	-- The creek: Tumble Pits of water.
	o = { kind = "Pit", top = 0, liquid = CREEK },
	r = { kind = "Ramp", top = 0, look = ROAD },
}

-- col 0         1         2         3
--     012345678901234567890123456789012345
local ROWS = {
	"####################################", -- 0
	"#qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq#", -- 1
	"#qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq#", -- 2
	"#qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq#", -- 3
	"#qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq#", -- 4
	"#qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq#", -- 5
	"#dddddddddddddddddddddddddddddddddd#", -- 6
	"#dddddddddddddddddddddddddddddddddd#", -- 7
	"#dddddddddddddddddddddddddddddddddd#", -- 8
	"#dddddddddddddddddddddddddddddddddd#", -- 9
	"#LLLLLLLLLLLLLLLLLLLLLLLLBbbbbByyyy#", -- 10
	"#qFFFFFFFqqoooooooooqqqqqBbbbbByyyy#", -- 11
	"#qFFFFFFFqqoooooooooooqqqBbbbbByyyy#", -- 12
	"#qFFFFFFFqqoooooooooooqqqBbbbbByyyy#", -- 13
	"#qFFFFFFFqqooooooooooqqqqBbbbbByyyy#", -- 14
	"#LLLLLLLLLLoooooooLLLLLLLBbbbbByyyy#", -- 15
	"#dddddddddd=======ddddddddddddddddd#", -- 16
	"#dddddddddd=======ddddddddddddddddd#", -- 17
	"#dddddddddd=======ddddddddddddddddd#", -- 18
	"#dddddddddd=======ddddddddddddddddd#", -- 19
	"#rrrrPPPPPPoooooooPPPPPPPPPPPPPPqqq#", -- 20
	"#rrrrPPPPoooooooooooPPPPPPPPPPPPqqq#", -- 21
	"#rrrrPPPPoooooooooooPPPPPssPPPPPqqq#", -- 22
	"#rrrrPPPPPPPPPPPPPPPPPPPPssPPPPPqqq#", -- 23
	"#rrrrPPPPPPPPPPPPPPPPPPPPssPPPPPPPP#", -- 24
	"#HHHHHHHHHHHHHHHHHYYYYYYYYYYYMMMMMM#", -- 25
	"#HHHHHHHHHHHHHHHHHYYYYYYYYYYYMnnnnM#", -- 26
	"#HHHHHHHHHHHHHHHHHYYYYYYYYYYYnnnnnM#", -- 27
	"#HHHHHHHHHHHHHHHHHYYYYYYYYYYYnnnnnM#", -- 28
	"#vvvvvvvvvvvvvvvvvYYYYYYYYYYYMnnnnM#", -- 29
	"#vvvvvvvvvvvvvvvvvYYYYYYYYYYYMMMMMM#", -- 30
	"#vvvvvvvvvvvvvvvvvYYYYYYYYYYYYYYYYY#", -- 31
	"#vvvvvvvvvvvvvvvvvYYYYYYYYYYYYYYYYY#", -- 32
	"####################################", -- 33
}

-- The Barn's ceiling: { c0, r0, c1, r1, underside }.
local ROOFS = {
	{ 26, 10, 29, 15, BARN_ROOF },
}

local MillbrookFarmMap = {}

local box, part, ghost, folder = MapKit.box, MapKit.part, MapKit.ghost, MapKit.folder

-- Cells c0..c1, r0..r1 as world x0, z0, x1, z1.
local function rect(c0: number, r0: number, c1: number, r1: number): (number, number, number, number)
	return WEST + c0 * 4, NORTH - (r1 + 1) * 4, WEST + (c1 + 1) * 4, NORTH - r0 * 4
end

-- The middle of cell (c, r).
local function middle(c: number, r: number): (number, number)
	local x0, z0, x1, z1 = rect(c, r, c, r)
	return (x0 + x1) / 2, (z0 + z1) / 2
end

-- See-only dressing (BuildRules.blockDecor: under 0.6 off a face it blocks no cell).
local function decor(
	parent: Instance,
	name: string,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	style: MapKit.Look
): BasePart
	return ghost(box(parent, name, x0, y0, z0, x1, y1, z1, style))
end

local function ball(parent: Instance, name: string, at: Vector3, size: Vector3, style: MapKit.Look): Part
	local p = ghost(part(parent, name, at, size, nil, style)) :: Part
	p.Shape = Enum.PartType.Ball
	return p
end

local function light(p: BasePart, range: number, brightness: number)
	p.CastShadow = false
	local glow = Instance.new("PointLight")
	glow.Range, glow.Brightness, glow.Color = range, brightness, LIGHT
	glow.Parent = p
end

-- A gabled roof over x0..x1, z0..z1 from y0, its ridge `rise` higher and running along "X" or "Z": two wedges
-- sloping down to the long sides.
local function gable(
	parent: Instance,
	name: string,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	y0: number,
	rise: number,
	ridge: string,
	style: MapKit.Look
)
	local y = y0 + rise / 2
	-- A wedge's full height is at its back (+Z): turn each half's back toward the ridge.
	if ridge == "Z" then
		local mid = (x0 + x1) / 2
		local size = Vector3.new(z1 - z0, rise, mid - x0)
		part(
			parent,
			name,
			Vector3.new((x0 + mid) / 2, y, (z0 + z1) / 2),
			size,
			CFrame.Angles(0, math.pi / 2, 0),
			style,
			nil,
			"WedgePart"
		)
		part(
			parent,
			name,
			Vector3.new((mid + x1) / 2, y, (z0 + z1) / 2),
			size,
			CFrame.Angles(0, -math.pi / 2, 0),
			style,
			nil,
			"WedgePart"
		)
	else
		local mid = (z0 + z1) / 2
		local size = Vector3.new(x1 - x0, rise, mid - z0)
		part(parent, name, Vector3.new((x0 + x1) / 2, y, (z0 + mid) / 2), size, nil, style, nil, "WedgePart")
		part(
			parent,
			name,
			Vector3.new((x0 + x1) / 2, y, (mid + z1) / 2),
			size,
			CFrame.Angles(0, math.pi, 0),
			style,
			nil,
			"WedgePart"
		)
	end
end

-- A plank stair over cells c0..c1, r0..r1 (running north-south) from `base` up `rise`, its high end south
-- (`highSouth`) or north, with cleats across it.
local function stair(
	parent: Instance,
	name: string,
	c0: number,
	r0: number,
	c1: number,
	r1: number,
	base: number,
	rise: number,
	highSouth: boolean
)
	local x0, z0, x1, z1 = rect(c0, r0, c1, r1)
	-- A wedge's high end is its back (+Z, north): turned half round for a south high end.
	part(
		parent,
		name,
		Vector3.new((x0 + x1) / 2, base + rise / 2, (z0 + z1) / 2),
		Vector3.new(x1 - x0, rise, z1 - z0),
		if highSouth then CFrame.Angles(0, math.pi, 0) else nil,
		PLANKS,
		nil,
		"WedgePart"
	)
	-- Cleats sunk a little into the slope.
	local tilt = math.atan2(rise, z1 - z0)
	for k = 1, 5 do
		local along = k / 6
		local cleat = ghost(part(parent, `{name}Cleat`, Vector3.zero, Vector3.new(x1 - x0 - 1, 0.25, 0.4), nil, BEAM))
		local z = if highSouth then z1 - (z1 - z0) * along else z0 + (z1 - z0) * along
		cleat.CFrame = CFrame.new((x0 + x1) / 2, base + rise * along, z)
			* CFrame.Angles(if highSouth then tilt else -tilt, 0, 0)
			* CFrame.new(0, 0.1, 0)
	end
end

-- An apple tree on cell (c, r) standing on `y`, `scale` times the usual size: a trunk that closes its cell (and
-- blocks building there), a leafy crown of three balls and apples on it.
local function tree(parent: Instance, c: number, r: number, y: number, seed: number, scale: number?)
	local s = scale or 1
	local x, z = middle(c, r)
	local f = folder(parent, "AppleTree")
	local w = 0.6 * s
	box(f, "Trunk", x - w, y, z - w, x + w, y + 6 * s, z + w, BARK)
	local crowns = { { 0, 8.2, 0, 6.6 }, { -1.7, 7.2, 1.1, 4.6 }, { 1.6, 7.4, -1.2, 4.8 } }
	-- Turned by its seed, so the trees along a row don't all lean the same way.
	local turn = seed * 2.1
	local cos, sin = math.cos(turn), math.sin(turn)
	for _, o in crowns do
		local ox, oz = (o[1] * cos - o[3] * sin) * s, (o[1] * sin + o[3] * cos) * s
		ball(f, "Leaves", Vector3.new(x + ox, y + o[2] * s, z + oz), Vector3.one * o[4] * s, LEAVES)
	end
	for k = 1, 5 do
		local angle = seed * 1.7 + k * 1.26
		local tilt = 0.35 + (k % 3) * 0.25
		local dir = Vector3.new(math.cos(angle) * math.cos(tilt), math.sin(tilt), math.sin(angle) * math.cos(tilt))
		ball(f, "Apple", Vector3.new(x, y + 8.2 * s, z) + dir * 3.25 * s, Vector3.one * 0.7, APPLE)
	end
end

-- A lantern on a post standing on (x, y, z), lit at night as well as by day.
local function lanternPost(parent: Instance, x: number, y: number, z: number, height: number?)
	local tall = height or 6
	local f = folder(parent, "LanternPost")
	box(f, "Post", x - 0.3, y, z - 0.3, x + 0.3, y + tall, z + 0.3, BEAM)
	decor(f, "LanternCap", x - 0.7, y + tall + 1.4, z - 0.7, x + 0.7, y + tall + 1.7, z + 0.7, MapKit.IRON)
	light(decor(f, "Lantern", x - 0.5, y + tall, z - 0.5, x + 0.5, y + tall + 1.4, z + 0.5, LAMP), 22, 0.8)
end

-- A lantern hanging from a ceiling at `y` over (x, z).
local function hangingLantern(parent: Instance, x: number, y: number, z: number)
	decor(parent, "LanternChain", x - 0.1, y - 2, z - 0.1, x + 0.1, y, z + 0.1, MapKit.IRON)
	decor(parent, "LanternCap", x - 0.7, y - 2.3, z - 0.7, x + 0.7, y - 2, z + 0.7, MapKit.IRON)
	light(decor(parent, "Lantern", x - 0.5, y - 3.7, z - 0.5, x + 0.5, y - 2.3, z + 0.5, LAMP), 24, 0.9)
end

-- A hay bale (collidable) from (x0, y, z0), 4 by 2.4 by 2.4 along `along`.
local function bale(parent: Instance, x: number, y: number, z: number, along: string)
	local sx, sz = if along == "X" then 4 else 2.4, if along == "X" then 2.4 else 4
	box(parent, "HayBale", x - sx / 2, y, z - sz / 2, x + sx / 2, y + 2.4, z + sz / 2, HAY)
end

-- The Orchard Road's wood (rows 1-5, where enemies come in): a line of tall old trees a cell off the tree wall,
-- apple trees between them nearer the road, each with room round its crown, bushes under them; a rail fence along
-- the road's edge; hay bales by the junction, apple trees in the corner by the Barn.
local function dressOrchard(parent: Instance)
	for i, c in { 4, 13, 22, 31 } do
		tree(parent, c, 2, 0, i, 1.4)
	end
	for i, c in { 8, 17, 26 } do
		tree(parent, c, 4, 0, i + 5)
	end
	for i, cell in { { 9, 1 }, { 18, 1 }, { 27, 1 }, { 2, 4 }, { 12, 5 }, { 21, 5 }, { 33, 3 } } do
		local x, z = middle(cell[1], cell[2])
		local size = 2.6 + i % 3 * 0.5
		-- Row 5's back off the fence.
		local back = if cell[2] == 5 then 1 else 0
		ball(parent, "Bush", Vector3.new(x, size * 0.3, z + back), Vector3.one * size, LEAVES)
	end
	-- The fence (0.9.53.0): the wood's cells are walls to knocked enemies, so the line they stop at shows. Solid like
	-- any fence (players hop it), on the wood's side, clear of the road's cells (FlowField, mounts).
	local fence = folder(parent, "VergeFence")
	local x0, edge, x1 = rect(1, 5, 34, 5)
	local postZ = edge + 0.8
	for x = x0 + 2, x1 - 2, 4 do
		box(fence, "FencePost", x - 0.25, 0, postZ - 0.25, x + 0.25, 2.8, postZ + 0.25, BEAM)
	end
	-- Rails on the road side of the posts, their ends in the tree wall.
	for _, y in { 1.1, 2.2 } do
		box(fence, "FenceRail", x0 - 0.5, y - 0.15, postZ - 0.45, x1 + 0.5, y + 0.15, postZ - 0.2, PLANKS)
	end
	for i, cell in { { 21, 11 }, { 23, 13 }, { 21, 14 } } do
		tree(parent, cell[1], cell[2], 0, i + 10)
	end
	local x, z = middle(28, 5)
	bale(parent, x, 0, z + 0.4, "X")
	-- A smaller one on top, inside the cell so it closes no other.
	box(parent, "HayBale", x - 1.5, 2.4, z - 0.6, x + 1.7, 4.6, z + 1.4, HAY)
	bale(parent, x + 4, 0, z + 0.4, "X")
	local lx, lz = middle(34, 5)
	lanternPost(parent, lx, 0, lz)
end

-- The farmhouse: white walls with dark beams, windows above the low walls, a tiled roof and a chimney; vegetable
-- rows in its garden.
local function dressFarmhouse(parent: Instance)
	local x0, z0, x1, z1 = rect(2, 11, 8, 14)
	local zm = (z0 + z1) / 2
	gable(parent, "HouseRoof", x0 - 1, z0 - 1, x1 + 1, z1 + 1, HOUSE, 7, "X", TILE_ROOF)
	decor(parent, "Chimney", x1 - 5, HOUSE + 2, z0 + 11, x1 - 3, HOUSE + 9, z0 + 13, STONE)
	for _, side in { -1, 1 } do
		local v = if side > 0 then z1 else z0
		local a, b = math.min(v, v + side * 0.2), math.max(v, v + side * 0.2)
		decor(parent, "Beam", x0, HOUSE - 0.8, a, x1, HOUSE, b, BEAM)
		decor(parent, "Beam", x0, LOW_WALL + 1.2, a, x1, LOW_WALL + 1.8, b, BEAM)
		for k = 0, 3 do
			local x = x0 + 3.5 + k * 7
			decor(
				parent,
				"Window",
				x - 1.2,
				LOW_WALL + 2.4,
				math.min(v, v + side * 0.1),
				x + 1.2,
				HOUSE - 1.6,
				math.max(v, v + side * 0.1),
				WINDOW
			)
			decor(parent, "WindowSill", x - 1.5, LOW_WALL + 2.1, a, x + 1.5, LOW_WALL + 2.4, b, BEAM)
		end
	end
	-- The east face, on the garden: a door between two windows, beams at the corners.
	decor(parent, "Door", x1, 0, zm - 2, x1 + 0.2, 7, zm + 2, BEAM)
	for _, z in { z0 + 2, z1 - 2 } do
		decor(parent, "Window", x1, 3.5, z - 1.2, x1 + 0.1, 6.5, z + 1.2, WINDOW)
	end
	for _, z in { z0, z1 - 0.8 } do
		decor(parent, "Beam", x1, 0, z, x1 + 0.2, HOUSE, z + 0.8, BEAM)
	end
	-- Vegetable rows in the garden by the creek.
	for k = 0, 2 do
		local x = x1 + 1 + k * 2.4
		decor(parent, "VegRow", x, 0, z0 + 1, x + 1.4, 0.3, z1 - 1, SOIL)
		for j = 0, 6 do
			local z = z0 + 2 + j * 2.2
			decor(parent, "Leafy", x + 0.2, 0.3, z - 0.5, x + 1.2, 1.1, z + 0.5, LEAVES)
		end
	end
end

-- A clump of reeds standing in the water round (x, z).
local function reeds(parent: Instance, x: number, z: number, seed: number)
	for k = 0, 4 do
		local angle = seed * 2.3 + k * 1.3
		local rx, rz = x + math.cos(angle) * (0.4 + k % 2 * 0.5), z + math.sin(angle) * (0.4 + k % 3 * 0.3)
		local tall = 1.6 + (seed + k) % 3 * 0.5
		decor(parent, "Reed", rx - 0.15, WATER_LEVEL - 0.5, rz - 0.15, rx + 0.15, tall, rz + 0.15, REED)
	end
end

-- The creek (its water is the pits' own, MapKit.pit): out of a culvert under the Orchard Road into the old pond's
-- basin, under the bridge and into a pool at the Lookout's foot. Lily pads, reeds and two ducks; lanterns either end
-- of the bridge.
local function dressCreek(parent: Instance)
	local surface = WATER_LEVEL + 0.1
	for k, cell in
		{
			{ 13, 12 },
			{ 15, 11 },
			{ 17, 13 },
			{ 19, 12 },
			{ 20, 13 },
			{ 14, 14 },
			{ 18, 14 },
			{ 12, 21 },
			{ 17, 22 },
			{ 10, 21 },
		}
	do
		local x, z = middle(cell[1], cell[2])
		local wide = 1.6 + k % 2 * 0.6
		local p = ghost(
			part(
				parent,
				"LilyPad",
				Vector3.new(x + (k % 3 - 1) * 0.8, surface + 0.06, z + (k % 2 - 0.5) * 1.2),
				Vector3.new(0.1, wide, wide),
				CFrame.Angles(0, 0, math.pi / 2),
				LILY
			)
		) :: Part
		p.Shape = Enum.PartType.Cylinder
	end
	-- Clumps along the banks, clear of the bridge.
	for k, cell in
		{ { 11, 11 }, { 11, 13 }, { 19, 11 }, { 21, 12 }, { 20, 14 }, { 16, 11 }, { 9, 22 }, { 19, 22 }, { 14, 22 } }
	do
		local x, z = middle(cell[1], cell[2])
		reeds(parent, x, z, k)
	end
	for _, d in { { 16, 12, 0.4 }, { 18, 13, -2.2 } } do
		local x, z = middle(d[1], d[2])
		local turn = CFrame.new(x, surface, z) * CFrame.Angles(0, d[3], 0)
		local body = ghost(part(parent, "Duck", Vector3.zero, Vector3.new(1.1, 0.8, 1.6), nil, DUCK))
		body.CFrame = turn * CFrame.new(0, 0.3, 0)
		local head = ghost(part(parent, "DuckHead", Vector3.zero, Vector3.new(0.6, 0.6, 0.6), nil, DUCK))
		head.CFrame = turn * CFrame.new(0, 0.95, -0.65)
		local beak = ghost(part(parent, "DuckBeak", Vector3.zero, Vector3.new(0.3, 0.16, 0.4), nil, BEAK))
		beak.CFrame = turn * CFrame.new(0, 0.9, -1.1)
	end
	-- The culvert the creek runs out of, in the low wall under the Orchard Road: a dark opening in a stone frame,
	-- flat on the wall (under 0.6 off it, so the wall's trap cells stay open).
	local cx = middle(15, 11)
	local _, face = rect(15, 10, 15, 10)
	decor(parent, "Culvert", cx - 5, WATER_LEVEL, face - 0.1, cx + 5, 2.4, face, CULVERT)
	decor(parent, "CulvertLintel", cx - 6, 2.4, face - 0.4, cx + 6, 3.4, face, STONE_CAP)
	for _, side in { -1, 1 } do
		local a, b = cx + side * 5, cx + side * 6
		decor(parent, "CulvertJamb", math.min(a, b), WATER_LEVEL, face - 0.4, math.max(a, b), 2.4, face, STONE_CAP)
	end
	-- On the low walls' caps north of the bridge and the Lookout's edge south of it.
	for _, c in { 10, 18 } do
		local x, z = middle(c, 15)
		lanternPost(parent, x, LOW_WALL + 1, z, 3)
		local sx, sz = middle(c, 20)
		lanternPost(parent, sx, LOOKOUT, sz + 1.2, 3)
	end
	-- The bridge: plank seams across it, a stringer along each edge and piles under them in the water.
	local x0, z0, x1, z1 = rect(11, 16, 17, 19)
	for x = x0 + 2, x1 - 2, 2 do
		decor(parent, "BridgePlank", x - 0.06, 0, z0, x + 0.06, 0.08, z1, BEAM)
	end
	for _, side in { -1, 1 } do
		local edge = if side > 0 then z1 else z0
		local a, b = edge + side * 0.02, edge + side * 0.42
		decor(parent, "Stringer", x0 - 0.4, -1.1, math.min(a, b), x1 + 0.4, 0.1, math.max(a, b), BEAM)
		for x = x0 + 2, x1 - 1, 8 do
			local pile = ghost(part(
				parent,
				"Pile",
				-- From inside the water's dark layer up to just under the stringer.
				Vector3.new(x, (WATER_LEVEL - 0.6 - 1.2) / 2, edge + side * 0.5),
				Vector3.new(-1.2 - (WATER_LEVEL - 0.6), 0.9, 0.9),
				CFrame.Angles(0, 0, math.pi / 2),
				BEAM
			)) :: Part
			pile.Shape = Enum.PartType.Cylinder
		end
	end
end

-- The Barn: open doors at both ends, a hayloft door and white trim, a slate roof, beams inside (no hanging lanterns
-- since the 2026-11-16 redesign).
local function dressBarn(parent: Instance)
	local x0, z0, x1, z1 = rect(25, 10, 30, 15)
	local xm = (x0 + x1) / 2
	-- Flush with the end walls, so the hayloft doors sit on the gables.
	gable(parent, "BarnRoof", x0 - 1, z0, x1 + 1, z1, BARN_WALL, 8, "Z", SLATE_ROOF)
	for _, side in { -1, 1 } do
		local v = if side > 0 then z1 else z0
		local function slab(
			name: string,
			a: number,
			b: number,
			y0: number,
			y1: number,
			off0: number,
			off1: number,
			style
		)
			local p, q = v + side * off0, v + side * off1
			decor(parent, name, a, y0, math.min(p, q), b, y1, math.max(p, q), style)
		end
		-- The door leaves swung back flat against the end walls, white X braces on them.
		for _, leaf in { { x0, x0 + 4 }, { x1 - 4, x1 } } do
			slab("DoorLeaf", leaf[1], leaf[2], 0, 10, 0, 0.3, BARN_RED)
			slab("DoorTrim", leaf[1], leaf[2], 9.4, 10, 0.3, 0.45, BARN_TRIM)
			slab("DoorTrim", leaf[1], leaf[2], 0, 0.6, 0.3, 0.45, BARN_TRIM)
			local brace = ghost(part(parent, "DoorBrace", Vector3.zero, Vector3.new(0.5, 9.6, 0.12), nil, BARN_TRIM))
			brace.CFrame = CFrame.new((leaf[1] + leaf[2]) / 2, 5, v + side * 0.37) * CFrame.Angles(0, 0, 0.39)
		end
		-- Over the doorway: a lintel and a hayloft door in the gable.
		slab("Lintel", x0 + 4, x1 - 4, BARN_ROOF + 0.6, BARN_WALL, 0, 0.3, BARN_TRIM)
		slab("HayloftDoor", xm - 3, xm + 3, BARN_WALL + 0.8, BARN_WALL + 5, -0.1, 0.25, BARN_RED)
		slab("HayloftTrim", xm - 3.4, xm + 3.4, BARN_WALL + 5, BARN_WALL + 5.4, -0.1, 0.3, BARN_TRIM)
	end
	-- Beams across under the ceiling. Thin (under MapService's MIN_DECOR), so they block no ceiling cell nor the
	-- walls' top rows: at 0.6 deep they shut the whole ceiling to traps.
	for z = z0 + 4, z1 - 4, 8 do
		decor(parent, "Beam", x0 + 4, BARN_ROOF - 0.5, z - 0.5, x1 - 4, BARN_ROOF, z + 0.5, BEAM)
	end
end

-- The Lookout: a scarecrow and benches, lanterns either side of the Hill gate; the steps up from the Creek road and
-- the stairs down to the Core yard.
local function dressLookout(parent: Instance)
	local sx, sz = middle(20, 22)
	local f = folder(parent, "Scarecrow")
	box(f, "Pole", sx - 0.25, LOOKOUT, sz - 0.25, sx + 0.25, LOOKOUT + 7, sz + 0.25, BEAM)
	decor(f, "Arms", sx - 3, LOOKOUT + 5, sz - 0.2, sx + 3, LOOKOUT + 5.4, sz + 0.2, BEAM)
	decor(f, "Shirt", sx - 1.2, LOOKOUT + 3.2, sz - 0.5, sx + 1.2, LOOKOUT + 5.8, sz + 0.5, CLOTH)
	ball(f, "Head", Vector3.new(sx, LOOKOUT + 6.9, sz), Vector3.one * 1.6, SACK)
	decor(f, "HatBrim", sx - 1.3, LOOKOUT + 7.5, sz - 1.3, sx + 1.3, LOOKOUT + 7.7, sz + 1.3, HAY)
	decor(f, "HatTop", sx - 0.7, LOOKOUT + 7.7, sz - 0.7, sx + 0.7, LOOKOUT + 8.7, sz + 0.7, HAY)
	for _, cell in { { 15, 23 }, { 29, 22 } } do
		local bx, bz = middle(cell[1], cell[2])
		box(parent, "Bench", bx - 3, LOOKOUT + 1.2, bz - 0.6, bx + 3, LOOKOUT + 1.5, bz + 0.6, PLANKS)
		for _, x in { bx - 2.4, bx + 2.4 } do
			box(parent, "BenchLeg", x - 0.2, LOOKOUT, bz - 0.4, x + 0.2, LOOKOUT + 1.2, bz + 0.4, BEAM)
		end
	end
	-- Lanterns on the Lookout's south edge either side of the Hill gate (column 9).
	for _, c in { 7, 11 } do
		local x, z = middle(c, 24)
		lanternPost(parent, x, LOOKOUT, z - 1.2, 3)
	end
	-- The steps rising south from the Creek road's east end to the landing; the stairs from the Lookout down to the
	-- Core yard.
	stair(parent, "Steps", 32, 20, 34, 23, 0, LOOKOUT, true)
	stair(parent, "YardStairs", 25, 22, 26, 24, RAISE, LOOKOUT - RAISE, false)
end

-- The Windmill (the players' spawn room): a stone tower, a timber upper storey with a gabled cap, sails on its west
-- end over the Core yard; sacks and a millstone inside, a lantern over the door.
local function dressWindmill(parent: Instance)
	local x0, z0, x1, z1 = rect(29, 25, 34, 30)
	-- The doorway: the tower's west column at rows 27-28.
	local _, d0, _, d1 = rect(29, 27, 29, 28)
	-- Flush with the tower's west face, so it roofs the doorway too.
	box(parent, "UpperStorey", x0, MILL, z0 + 1, x1 - 1, MILL + 7, z1 - 1, MILL_WOOD)
	gable(parent, "MillCap", x0, z0, x1, z1, MILL + 7, 6, "X", SLATE_ROOF)
	-- The sails turn on an axle a stud out from the tower, clear of its face.
	local hub = CFrame.new(x0 - 1, MILL + 6, CORE_Z)
	local axle = ghost(part(parent, "Hub", Vector3.zero, Vector3.new(3, 2.4, 2.4), nil, BEAM)) :: Part
	axle.Shape = Enum.PartType.Cylinder
	axle.CFrame = hub * CFrame.new(0.5 + 1, 0, 0)
	for k = 0, 3 do
		local arm = hub * CFrame.Angles(math.pi / 4 + k * math.pi / 2, 0, 0)
		local spar = ghost(part(parent, "SailSpar", Vector3.zero, Vector3.new(0.4, 14, 0.4), nil, BEAM))
		spar.CFrame = arm * CFrame.new(0.3, 7.5, 0)
		local sail = ghost(part(parent, "Sail", Vector3.zero, Vector3.new(0.15, 10, 2.6), nil, SAIL))
		sail.CFrame = arm * CFrame.new(-0.05, 9, 1.55)
	end
	-- The door: a timber lintel over the opening, a lantern beside it.
	decor(parent, "DoorLintel", x0, RAISE + 10, d0, x0 + 4, MILL, d1, MILL_WOOD)
	decor(parent, "DoorLanternArm", x0 - 1, RAISE + 8, d0 - 2.2, x0, RAISE + 8.3, d0 - 1.8, MapKit.IRON)
	light(decor(parent, "DoorLantern", x0 - 1.5, RAISE + 6.6, d0 - 2.5, x0 - 0.5, RAISE + 8, d0 - 1.5, LAMP), 20, 0.8)
	-- Inside: sacks against the east wall and a millstone in the corner (clear of the spawn's middle).
	local east = x1 - 4
	for k, z in { z1 - 5.8, z1 - 7.7, z1 - 9.6 } do
		ball(parent, "Sack", Vector3.new(east - 1.2, RAISE + 0.9, z), Vector3.new(1.8, 1.9 + k % 2 * 0.3, 1.6), SACK)
	end
	local stone = ghost(
		part(
			parent,
			"Millstone",
			Vector3.new(east - 2.2, RAISE + 0.5, z0 + 6.3),
			Vector3.new(1, 3, 3),
			CFrame.Angles(0, 0, math.pi / 2),
			STONE
		)
	) :: Part
	stone.Shape = Enum.PartType.Cylinder
	hangingLantern(parent, (x0 + 4 + east) / 2, MILL, CORE_Z)
end

-- The Hill: sunflowers over the field with a rail along its edge, lanterns behind the Core.
local function dressHill(parent: Instance)
	local top = RAISE + 1.2
	for c = 1, 17 do
		for r = 29, 32 do
			local x, z = middle(c, r)
			local jx, jz = ((c * 7 + r * 3) % 5 - 2) * 0.35, ((c * 3 + r * 5) % 5 - 2) * 0.35
			local tall = 3 + (c + r) % 3 * 0.5
			decor(parent, "Stem", x + jx - 0.15, top, z + jz - 0.15, x + jx + 0.15, top + tall, z + jz + 0.15, STEM)
			-- Heads face north, over the Hill road.
			local face = ghost(
				part(
					parent,
					"Sunflower",
					Vector3.new(x + jx, top + tall + 0.6, z + jz + 0.3),
					Vector3.new(0.2, 2, 2),
					CFrame.Angles(0, math.pi / 2, 0),
					PETALS
				)
			) :: Part
			face.Shape = Enum.PartType.Cylinder
			local seeds = ghost(
				part(
					parent,
					"SunflowerSeeds",
					Vector3.new(x + jx, top + tall + 0.6, z + jz + 0.45),
					Vector3.new(0.12, 1, 1),
					CFrame.Angles(0, math.pi / 2, 0),
					SEEDS
				)
			) :: Part
			seeds.Shape = Enum.PartType.Cylinder
		end
	end
	-- A rail along the field's north edge, posts every 8 studs.
	local x0, _, x1, fieldNorth = rect(1, 29, 17, 32)
	local fz = fieldNorth - 0.4
	decor(parent, "FieldRail", x0, top + 1.4, fz - 0.15, x1, top + 1.7, fz + 0.15, BEAM)
	for x = x0 + 2, x1 - 2, 8 do
		decor(parent, "FieldPost", x - 0.2, top, fz - 0.2, x + 0.2, top + 2, fz + 0.2, BEAM)
	end
	-- Lanterns behind the Core either side of the shop.
	for _, x in { CORE_X - 10, CORE_X + 10 } do
		lanternPost(parent, x, RAISE, -61)
	end
end

-- The key at (c, r), or nil off the plan.
local function keyAt(c: number, r: number): MapPlan.Key?
	local text = ROWS[r + 1]
	if not text or c < 0 or c >= #text then
		return nil
	end
	return KEYS[string.sub(text, c + 1, c + 1)]
end

-- How far a trunk stands out of the wall: under MapService's MIN_DECOR (0.6), so the wall's trap cells stay open.
local TRUNK_OUT = 0.55
-- Beside a buildable floor the trunks stand on a log sill (0.9.53.0): they start over BuildRules.blockDecor's reach
-- (2 studs) off the floor, and the sill stands out under its inset (0.2), so the floor cells along the wall stay open.
local SILL = 2.1
local SILL_OUT = 0.15
local SILL_LOOK = look("6A4B30", Enum.Material.Wood)
-- A sill, by face: the axis it runs along, the face's place, which way it faces, the floor's top and the cell
-- spans along it.
type Sill = { along: string, face: number, out: number, base: number, spans: { { number } } }

-- The tree wall: touching trunks along every inner face of the edge's block, from the ground beside it (from a log
-- sill beside a buildable floor) up into a band of round crowns along the top (all see-only). Rows 6-9 of the west
-- face hold the gate: a log lintel over it.
local function dressTreeWall(parent: Instance)
	local f = folder(parent, "TreeWall")
	local sills: { [string]: Sill } = {}
	local seed = 0
	for r = 0, #ROWS - 1 do
		for c = 0, #ROWS[1] - 1 do
			if keyAt(c, r) ~= KEYS["#"] then
				continue
			end
			seed += 1
			local x0, z0, x1, z1 = rect(c, r, c, r)
			local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
			for _, d in { { 0, -1 }, { 0, 1 }, { 1, 0 }, { -1, 0 } } do
				local near = keyAt(c + d[1], r + d[2])
				local gate = c == 0 and d[1] == 1 and r >= 6 and r <= 9
				if not near or near == KEYS["#"] or near.top >= PALISADE or gate then
					continue
				end
				local floor = near.kind == "Floor"
				local base = math.max(near.top, 0) + (if floor then SILL else 0)
				-- Uneven widths, so the creases between them don't line up like a fence.
				local width = 3 + (seed * 7 + c + r) % 4 * 0.35
				-- Its face toward the neighbour: d's direction from the cell's middle, 2 studs out.
				local fx, fz = cx + d[1] * 2, cz - d[2] * 2
				if floor then
					local along = if d[1] == 0 then "X" else "Z"
					local place = if d[1] == 0 then fz else fx
					local out = if d[1] == 0 then -d[2] else d[1]
					local key = `{along}{place}:{out}:{near.top}`
					local sill = sills[key] or { along = along, face = place, out = out, base = near.top, spans = {} }
					sills[key] = sill
					table.insert(sill.spans, if d[1] == 0 then { x0, x1 } else { z0, z1 })
				end
				local back = width / 2 - TRUNK_OUT
				-- Nudged along the face a little, either way, but no more than SILL_OUT past its cell toward a
				-- buildable floor cell beside its neighbour, so it blocks no cell there either.
				local shift = ((seed * 3 + c) % 3 - 1) * 0.35
				for _, s in { -1, 1 } do
					local side = keyAt(c + d[1] + (if d[1] == 0 then s else 0), r + d[2] - (if d[1] == 0 then 0 else s))
					local most = 2 + SILL_OUT - width / 2
					if side and side.kind == "Floor" and shift * s > most then
						shift = s * most
					end
				end
				local tx = fx - d[1] * back + (if d[1] == 0 then shift else 0)
				local tz = fz + d[2] * back + (if d[2] == 0 then shift else 0)
				local top = PALISADE + 1.5 + (seed % 3) * 0.6
				local trunk = ghost(
					part(
						f,
						"Trunk",
						Vector3.new(tx, (base + top) / 2, tz),
						Vector3.new(top - base, width, width),
						CFrame.Angles(0, 0, math.pi / 2),
						TRUNKS[seed % #TRUNKS + 1]
					)
				) :: Part
				trunk.Shape = Enum.PartType.Cylinder
			end
			-- Crowns over the wall's middle, their lowest point over 20.2 so they clear every wall grid's top row
			-- (the Lookout's reaches 20).
			local size = 8 + (seed * 5) % 4
			local lift = 21 + size / 2 - 0.8
			ball(f, "Crown", Vector3.new(cx, lift, cz), Vector3.one * size, CANOPY[seed % #CANOPY + 1])
		end
	end
	-- Each sill in unbroken runs, from half a stud inside the wall to SILL_OUT out of it. The ones along Z are a
	-- hair taller, so where two meet in a corner their tops don't share a plane.
	for _, sill in sills do
		table.sort(sill.spans, function(a, b)
			return a[1] < b[1]
		end)
		local runs: { { number } } = {}
		for _, span in sill.spans do
			local last = runs[#runs]
			if last and span[1] <= last[2] + 1e-3 then
				last[2] = math.max(last[2], span[2])
			else
				table.insert(runs, { span[1], span[2] })
			end
		end
		local top = sill.base + SILL + (if sill.along == "Z" then 0.02 else 0)
		local a, b = sill.face - sill.out * 0.5, sill.face + sill.out * SILL_OUT
		local lo, hi = math.min(a, b), math.max(a, b)
		for _, run in runs do
			if sill.along == "X" then
				decor(f, "Sill", run[1], sill.base, lo, run[2], top, hi, SILL_LOOK)
			else
				decor(f, "Sill", lo, sill.base, run[1], hi, top, run[2], SILL_LOOK)
			end
		end
	end
	-- The gate's lintel: a log across the west face over the doorway (rows 6-9, up to 12).
	local _, gz0, _, gz1 = rect(0, 6, 0, 9)
	local face = WEST + 4
	local log = ghost(
		part(
			f,
			"GateLintel",
			Vector3.new(face - 1.6 + TRUNK_OUT, 14, (gz0 + gz1) / 2),
			Vector3.new(gz1 - gz0 + 4, 3.2, 3.2),
			CFrame.Angles(0, math.pi / 2, 0),
			TRUNKS[1]
		)
	) :: Part
	log.Shape = Enum.PartType.Cylinder
end

local function build(model: Model)
	local plan = MapPlan.build(model, WEST, NORTH, ROWS, KEYS, ROOFS, PLANKS)
	MapPlan.ramp(plan, "HillRamp", 1, 20, 4, 24, RAISE, 0, "N", ROAD)

	local dressing = folder(model, "Dressing")
	dressTreeWall(dressing)
	dressOrchard(dressing)
	dressFarmhouse(dressing)
	dressCreek(dressing)
	dressBarn(dressing)
	dressLookout(dressing)
	dressWindmill(dressing)
	dressHill(dressing)

	-- The west gate across the Orchard Road (rows 6-9).
	local gates = folder(model, "Gates")
	local _, roadSouth, _, roadNorth = rect(1, 6, 1, 9)
	local roadMid = (roadSouth + roadNorth) / 2
	MapKit.gate(gates, "Lane1West", "Z", roadMid - 6, roadMid + 6, WEST + 4, 1, roadMid)

	-- The Farm gate on the Creek road, just west of where the Barn's two ways meet, and the Hill gate: each centred
	-- on one column of cells (21 and 9), so its NoBuild covers that column whole and no cell beside it.
	local quarter = CFrame.Angles(0, math.pi / 2, 0)
	local stay = Vector3.new(15.8, 6, 4)
	local farmX, farmZ = middle(21, 16)
	local hillX, hillZ = middle(9, 25)
	MapKit.marker(model, "CheckpointFarm", Vector3.new(farmX, 3, farmZ - 6), stay, { "Checkpoint", "NoBuild" }, quarter)
	MapKit.marker(
		model,
		"CheckpointHill",
		Vector3.new(hillX, RAISE + 3, hillZ - 6),
		stay,
		{ "Checkpoint", "NoBuild" },
		quarter
	)

	MapKit.coreDais(model, CORE_X, RAISE, CORE_Z, -1, FIELDSTONE)
	part(model, "Core", Vector3.new(CORE_X, RAISE + 8, CORE_Z), Vector3.new(6, 6, 6), nil, CORE, { "Core" }).CanCollide =
		false
	-- Inside the Windmill.
	local sx0, _, sx1 = rect(30, 26, 33, 29)
	MapKit.marker(
		model,
		"PlayerSpawn",
		Vector3.new((sx0 + sx1) / 2, RAISE + 0.5, CORE_Z),
		Vector3.new(6, 1, 6),
		{ "PlayerSpawn" }
	)
	-- The shop behind the Core, its front (-Z) toward it (+Z).
	MapKit.marker(
		model,
		"ShopStall",
		Vector3.new(CORE_X, RAISE + 5.5, -60.5),
		Vector3.new(9, 11, 7),
		{ "ShopStall", "NoBuild" },
		CFrame.Angles(0, math.pi, 0)
	)
	MapKit.marker(
		model,
		"ShopStallNoBuild",
		Vector3.new(CORE_X, RAISE + 5.5, -60),
		Vector3.new(12, 11, 12),
		{ "NoBuild" }
	)

	-- A bright midday (MapService.loadArena).
	model:SetAttribute("LightingClockTime", 13.5)
	model:SetAttribute("LightingBrightness", 2.5)
	model:SetAttribute("LightingAmbient", Color3.fromRGB(100, 96, 86))
	model:SetAttribute("LightingOutdoorAmbient", Color3.fromRGB(150, 146, 132))
	model:SetAttribute("LightingExposureCompensation", 0)
end

function MillbrookFarmMap.build(): Model
	local model = Instance.new("Model")
	model.Name = ID
	build(model)
	model.WorldPivot = Config.ARENA_ORIGIN
	return model
end

MillbrookFarmMap.ID = ID

return MillbrookFarmMap
