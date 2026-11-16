--!strict
-- Millbrook Farm (DESIGN: Maps), the first easy map, built in code when the match server starts (layout drafted by
-- Claude, approved by the user 2026-11-12; reworked 2026-11-16, M9: roomier yard, Windmill and Lookout, lanes 4
-- wide for 2x2 footprints, road walls 3 cells high). One lane in an S across a sunny farm: in at the west gate, east
-- along the Orchard Road; south through the roofed Barn (the shorter way) or round it by the Barnyard path, so a
-- Barricade in the Barn sends the lane round; west over the Creek bridge, a pit on both sides; up the Hill ramp and
-- east to the Core beside the Windmill. Checkpoints at the Farm gate (where the two ways meet) and the Hill gate.
-- The Lookout, a terrace between the Creek road and the Hill road, is for players only: it overlooks both roads and
-- the Core yard, with steps up from the Creek road's east end and stairs from the Core yard.
-- Players spawn inside the Windmill.
-- x -72..72, z -60..60 (z +north). Layout: MapPlan, read the rows below as a top-down picture.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local MapKit = require(script.Parent.MapKit)
local MapPlan = require(script.Parent.MapPlan)

local ID = "MillbrookFarm"
local WEST, NORTH = -72, 60
local RAISE = 4 -- the Hill road's and the Core yard's floors
local LOOKOUT = 12 -- the Lookout's floor: 2 cells over the Hill road, 3 over the Creek road
-- Over the Lookout by more than a jump (7.2), with its 1-stud cap.
local PALISADE = 20
-- 3 cells: a wall trap on its upper rows clears a floor trap at its foot (BuildRules.hitsBody).
local LOW_WALL = 12
local HOUSE = 18
local BARN_WALL = 14
local BARN_ROOF = 12 -- underside of the Barn's ceiling
local MILL = RAISE + 16
local CORE_X, CORE_Z = 20, -36

local look = MapKit.look
local LOGS = look("7A5A3C", Enum.Material.Wood)
local LOG_TOPS = look("5E4430", Enum.Material.Wood)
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
local DEEP_WATER = look("2F6A99", Enum.Material.SmoothPlastic)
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
	["#"] = { kind = "Solid", top = PALISADE, look = LOGS, cap = LOG_TOPS, merlons = true },
	L = { kind = "Solid", top = LOW_WALL, look = STONE, cap = STONE_CAP },
	F = { kind = "Solid", top = HOUSE, look = PLASTER },
	B = { kind = "Solid", top = BARN_WALL, look = BARN_RED },
	M = { kind = "Solid", top = MILL, look = MILL_STONE },
	-- The sunflower field's soil: over a stud above the Hill road, so enemies keep off it.
	v = { kind = "Solid", top = RAISE + 1.2, look = SOIL },
	w = { kind = "Solid", top = -0.6, look = WATER },
	d = { kind = "Floor", top = 0, look = ROAD },
	b = { kind = "Floor", top = 0, look = BARN_FLOOR },
	y = { kind = "Floor", top = 0, look = STRAW },
	["="] = { kind = "Floor", top = 0, look = PLANKS },
	-- The Lookout: a floor (it takes traps and towers) enemies can't reach, its steps and stairs on Plain cells.
	P = { kind = "Floor", top = LOOKOUT, look = GRASS, cap = FIELDSTONE },
	H = { kind = "Floor", top = RAISE, look = ROAD, cap = FIELDSTONE },
	Y = { kind = "Floor", top = RAISE, look = GRASS, cap = FIELDSTONE },
	-- Plain: the Orchard Road's verge, the farm's yards, the Lookout's steps (q) and stairs (s), the Windmill (n).
	q = { kind = "Plain", top = 0, look = GRASS },
	s = { kind = "Plain", top = RAISE, look = FIELDSTONE },
	n = { kind = "Plain", top = RAISE, look = MILL_FLOOR },
	o = { kind = "Pit", top = 0 },
	r = { kind = "Ramp", top = 0, look = ROAD },
}

-- col 0         1         2         3
--     012345678901234567890123456789012345
local ROWS = {
	"####################################", -- 0
	"#qqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqqq#", -- 1
	"#dddddddddddddddddddddddddddddddddd#", -- 2
	"#dddddddddddddddddddddddddddddddddd#", -- 3
	"#dddddddddddddddddddddddddddddddddd#", -- 4
	"#dddddddddddddddddddddddddddddddddd#", -- 5
	"#LLLLLLLLLLLLLLLLLLLLLLLLBbbbbByyyy#", -- 6
	"#qFFFFFFFqqooowwwwwwqqqqqBbbbbByyyy#", -- 7
	"#qFFFFFFFqqooowwwwwwqqqqqBbbbbByyyy#", -- 8
	"#qFFFFFFFqqooowwwwwwqqqqqBbbbbByyyy#", -- 9
	"#qFFFFFFFqqooowwwwwwqqqqqBbbbbByyyy#", -- 10
	"#LLLLLLLLLLoooLLLLLLLLLLLBbbbbByyyy#", -- 11
	"#dddddddddd===ddddddddddddddddddddd#", -- 12
	"#dddddddddd===ddddddddddddddddddddd#", -- 13
	"#dddddddddd===ddddddddddddddddddddd#", -- 14
	"#dddddddddd===ddddddddddddddddddddd#", -- 15
	"#rrrrPPPPPPoooPPPPPPPPPPPPPPPPPPqqq#", -- 16
	"#rrrrPPPPPPoooPPPPPPPPPPPPPPPPPPqqq#", -- 17
	"#rrrrPPPPPPPPPPPPPPPPPPPPssPPPPPqqq#", -- 18
	"#rrrrPPPPPPPPPPPPPPPPPPPPssPPPPPqqq#", -- 19
	"#rrrrPPPPPPPPPPPPPPPPPPPPssPPPPPPPP#", -- 20
	"#HHHHHHHHHHHHHHHHHYYYYYYYYYYYMMMMMM#", -- 21
	"#HHHHHHHHHHHHHHHHHYYYYYYYYYYYMnnnnM#", -- 22
	"#HHHHHHHHHHHHHHHHHYYYYYYYYYYYnnnnnM#", -- 23
	"#HHHHHHHHHHHHHHHHHYYYYYYYYYYYnnnnnM#", -- 24
	"#vvvvvvvvvvvvvvvvvYYYYYYYYYYYMnnnnM#", -- 25
	"#vvvvvvvvvvvvvvvvvYYYYYYYYYYYMMMMMM#", -- 26
	"#vvvvvvvvvvvvvvvvvYYYYYYYYYYYYYYYYY#", -- 27
	"#vvvvvvvvvvvvvvvvvYYYYYYYYYYYYYYYYY#", -- 28
	"####################################", -- 29
}

-- The Barn's ceiling: { c0, r0, c1, r1, underside }.
local ROOFS = {
	{ 26, 6, 29, 11, BARN_ROOF },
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

-- An apple tree on cell (c, r) standing on `y`: a trunk that closes its cell (and blocks building there), a leafy
-- crown of three balls and apples on it.
local function tree(parent: Instance, c: number, r: number, y: number, seed: number)
	local x, z = middle(c, r)
	local f = folder(parent, "AppleTree")
	box(f, "Trunk", x - 0.6, y, z - 0.6, x + 0.6, y + 6, z + 0.6, BARK)
	local crowns = { { 0, 8.2, 0, 6.6 }, { -1.7, 7.2, 1.1, 4.6 }, { 1.6, 7.4, -1.2, 4.8 } }
	for _, o in crowns do
		ball(f, "Leaves", Vector3.new(x + o[1], y + o[2], z + o[3]), Vector3.one * o[4], LEAVES)
	end
	for k = 1, 5 do
		local angle = seed * 1.7 + k * 1.26
		local tilt = 0.35 + (k % 3) * 0.25
		local dir = Vector3.new(math.cos(angle) * math.cos(tilt), math.sin(tilt), math.sin(angle) * math.cos(tilt))
		ball(f, "Apple", Vector3.new(x, y + 8.2, z) + dir * 3.25, Vector3.one * 0.7, APPLE)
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

-- The Orchard Road: apple trees along its north verge, hay bales by the junction, apple trees in the corner by the
-- Barn.
local function dressOrchard(parent: Instance)
	for i, c in { 3, 8, 13, 18, 23 } do
		tree(parent, c, 1, 0, i)
	end
	for i, cell in { { 20, 7 }, { 22, 8 }, { 24, 7 }, { 21, 10 }, { 23, 10 } } do
		tree(parent, cell[1], cell[2], 0, i + 5)
	end
	local x, z = middle(28, 1)
	bale(parent, x, 0, z + 0.4, "X")
	-- A smaller one on top, inside the cell so it closes no other.
	box(parent, "HayBale", x - 1.5, 2.4, z - 0.6, x + 1.7, 4.6, z + 1.4, HAY)
	bale(parent, x + 4, 0, z + 0.4, "X")
	local lx, lz = middle(33, 1)
	lanternPost(parent, lx, 0, lz)
end

-- The farmhouse: white walls with dark beams, windows above the low walls, a tiled roof and a chimney; vegetable
-- rows in its garden.
local function dressFarmhouse(parent: Instance)
	local x0, z0, x1, z1 = rect(2, 7, 8, 10)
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

-- The pond: lily pads, reeds round its edges and two ducks.
local function dressPond(parent: Instance)
	local x0, z0, x1, z1 = rect(14, 7, 19, 10)
	local cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
	for k, pad in { { -5, 2 }, { 1, -5 }, { 8, 5 }, { 5, -6 }, { -2, -2 }, { -8, -4 } } do
		local p = ghost(
			part(
				parent,
				"LilyPad",
				Vector3.new(cx + pad[1], -0.55, cz + pad[2]),
				Vector3.new(0.1, 1.6 + k % 2 * 0.6, 1.6 + k % 2 * 0.6),
				CFrame.Angles(0, 0, math.pi / 2),
				LILY
			)
		) :: Part
		p.Shape = Enum.PartType.Cylinder
	end
	for k = 0, 11 do
		local x = x0 + 1 + k * (x1 - x0 - 2) / 11
		local z = if k % 2 == 0 then z0 + 0.8 else z1 - 0.8
		decor(parent, "Reed", x - 0.15, -0.6, z - 0.15, x + 0.15, 2.2 + k % 3 * 0.5, z + 0.15, REED)
	end
	for _, d in { { 0, 0, 0.4 }, { 6, -3, -2.2 } } do
		local turn = CFrame.new(cx + d[1], -0.6, cz + d[2]) * CFrame.Angles(0, d[3], 0)
		local body = ghost(part(parent, "Duck", Vector3.zero, Vector3.new(1.1, 0.8, 1.6), nil, DUCK))
		body.CFrame = turn * CFrame.new(0, 0.4, 0)
		local head = ghost(part(parent, "DuckHead", Vector3.zero, Vector3.new(0.6, 0.6, 0.6), nil, DUCK))
		head.CFrame = turn * CFrame.new(0, 1.05, -0.65)
		local beak = ghost(part(parent, "DuckBeak", Vector3.zero, Vector3.new(0.3, 0.16, 0.4), nil, BEAK))
		beak.CFrame = turn * CFrame.new(0, 1.0, -1.1)
	end
end

-- Water far down the creek's gullies, so the pits read as a brook below the bridge; lanterns either end of it.
local function dressCreek(parent: Instance)
	for _, cells in { { 11, 7, 13, 11 }, { 11, 16, 13, 17 } } do
		local x0, z0, x1, z1 = rect(cells[1], cells[2], cells[3], cells[4])
		decor(parent, "Brook", x0, -14.4, z0, x1, -14, z1, DEEP_WATER)
	end
	-- On the low walls' caps north of the bridge and the Lookout's edge south of it.
	for _, c in { 10, 14 } do
		local x, z = middle(c, 11)
		lanternPost(parent, x, LOW_WALL + 1, z, 3)
		local sx, sz = middle(c, 16)
		lanternPost(parent, sx, LOOKOUT, sz + 1.2, 3)
	end
	-- Planks across the bridge.
	local x0, z0, x1 = rect(11, 12, 13, 15)
	for k = 0, 7 do
		local z = z0 + 0.5 + k * 2
		decor(parent, "BridgePlank", x0, 0, z - 0.06, x1, 0.08, z + 0.06, BEAM)
	end
end

-- The Barn: open doors at both ends, a hayloft door and white trim, a slate roof, beams and lanterns inside.
local function dressBarn(parent: Instance)
	local x0, z0, x1, z1 = rect(25, 6, 30, 11)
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
	-- Beams across under the ceiling and two hanging lanterns between them. Thin (under MapService's MIN_DECOR), so
	-- they block no ceiling cell nor the walls' top rows: at 0.6 deep they shut the whole ceiling to traps.
	for z = z0 + 4, z1 - 4, 8 do
		decor(parent, "Beam", x0 + 4, BARN_ROOF - 0.5, z - 0.5, x1 - 4, BARN_ROOF, z + 0.5, BEAM)
	end
	hangingLantern(parent, xm, BARN_ROOF, z0 + 8)
	hangingLantern(parent, xm, BARN_ROOF, z0 + 16)
end

-- The Lookout: a scarecrow and benches, lanterns either side of the Hill gate; the steps up from the Creek road and
-- the stairs down to the Core yard.
local function dressLookout(parent: Instance)
	local sx, sz = middle(20, 17)
	local f = folder(parent, "Scarecrow")
	box(f, "Pole", sx - 0.25, LOOKOUT, sz - 0.25, sx + 0.25, LOOKOUT + 7, sz + 0.25, BEAM)
	decor(f, "Arms", sx - 3, LOOKOUT + 5, sz - 0.2, sx + 3, LOOKOUT + 5.4, sz + 0.2, BEAM)
	decor(f, "Shirt", sx - 1.2, LOOKOUT + 3.2, sz - 0.5, sx + 1.2, LOOKOUT + 5.8, sz + 0.5, CLOTH)
	ball(f, "Head", Vector3.new(sx, LOOKOUT + 6.9, sz), Vector3.one * 1.6, SACK)
	decor(f, "HatBrim", sx - 1.3, LOOKOUT + 7.5, sz - 1.3, sx + 1.3, LOOKOUT + 7.7, sz + 1.3, HAY)
	decor(f, "HatTop", sx - 0.7, LOOKOUT + 7.7, sz - 0.7, sx + 0.7, LOOKOUT + 8.7, sz + 0.7, HAY)
	for _, cell in { { 16, 19 }, { 29, 18 } } do
		local bx, bz = middle(cell[1], cell[2])
		box(parent, "Bench", bx - 3, LOOKOUT + 1.2, bz - 0.6, bx + 3, LOOKOUT + 1.5, bz + 0.6, PLANKS)
		for _, x in { bx - 2.4, bx + 2.4 } do
			box(parent, "BenchLeg", x - 0.2, LOOKOUT, bz - 0.4, x + 0.2, LOOKOUT + 1.2, bz + 0.4, BEAM)
		end
	end
	-- Lanterns on the Lookout's south edge either side of the Hill gate (column 9).
	for _, c in { 7, 11 } do
		local x, z = middle(c, 20)
		lanternPost(parent, x, LOOKOUT, z - 1.2, 3)
	end
	-- The steps rising south from the Creek road's east end to the landing; the stairs from the Lookout down to the
	-- Core yard.
	stair(parent, "Steps", 32, 16, 34, 19, 0, LOOKOUT, true)
	stair(parent, "YardStairs", 25, 18, 26, 20, RAISE, LOOKOUT - RAISE, false)
end

-- The Windmill (the players' spawn room): a stone tower, a timber upper storey with a gabled cap, sails on its west
-- end over the Core yard; sacks and a millstone inside, a lantern over the door.
local function dressWindmill(parent: Instance)
	local x0, z0, x1, z1 = rect(29, 21, 34, 26)
	-- The doorway: the tower's west column at rows 23-24.
	local _, d0, _, d1 = rect(29, 23, 29, 24)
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
		for r = 25, 28 do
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
	local x0, _, x1, fieldNorth = rect(1, 25, 17, 28)
	local fz = fieldNorth - 0.4
	decor(parent, "FieldRail", x0, top + 1.4, fz - 0.15, x1, top + 1.7, fz + 0.15, BEAM)
	for x = x0 + 2, x1 - 2, 8 do
		decor(parent, "FieldPost", x - 0.2, top, fz - 0.2, x + 0.2, top + 2, fz + 0.2, BEAM)
	end
	-- Lanterns behind the Core either side of the shop.
	for _, x in { CORE_X - 10, CORE_X + 10 } do
		lanternPost(parent, x, RAISE, -53)
	end
end

local function build(model: Model)
	local plan = MapPlan.build(model, WEST, NORTH, ROWS, KEYS, ROOFS, PLANKS)
	MapPlan.ramp(plan, "HillRamp", 1, 16, 4, 20, RAISE, 0, "N", ROAD)

	local dressing = folder(model, "Dressing")
	dressOrchard(dressing)
	dressFarmhouse(dressing)
	dressPond(dressing)
	dressCreek(dressing)
	dressBarn(dressing)
	dressLookout(dressing)
	dressWindmill(dressing)
	dressHill(dressing)

	-- The west gate across the Orchard Road (rows 2-5).
	local gates = folder(model, "Gates")
	local _, roadSouth, _, roadNorth = rect(1, 2, 1, 5)
	local roadMid = (roadSouth + roadNorth) / 2
	MapKit.gate(gates, "Lane1West", "Z", roadMid - 6, roadMid + 6, WEST + 4, 1, roadMid)

	-- The Farm gate on the Creek road, just west of where the Barn's two ways meet, and the Hill gate: each centred
	-- on one column of cells (21 and 9), so its NoBuild covers that column whole and no cell beside it.
	local quarter = CFrame.Angles(0, math.pi / 2, 0)
	local stay = Vector3.new(15.8, 6, 4)
	local farmX, farmZ = middle(21, 12)
	local hillX, hillZ = middle(9, 21)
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
	local sx0, _, sx1 = rect(30, 22, 33, 25)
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
		Vector3.new(CORE_X, RAISE + 5.5, -52.5),
		Vector3.new(9, 11, 7),
		{ "ShopStall", "NoBuild" },
		CFrame.Angles(0, math.pi, 0)
	)
	MapKit.marker(
		model,
		"ShopStallNoBuild",
		Vector3.new(CORE_X, RAISE + 5.5, -52),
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
