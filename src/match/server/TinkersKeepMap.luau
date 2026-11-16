--!strict
-- Tinker's Keep (DESIGN: Maps), the tutorial's map and an easy map (0.9.42.0): a small flying island over the clouds, built in code when the
-- match server starts (M7, layout from docs/tutorial-storyboard.md, Island spots). One lane: enemies cross a rope
-- bridge from the Dock (a floating rock) to the Fork. The Short-cut runs straight south down a gorge to the Core
-- yard's mouth; a Barricade line across its mouth sends the lane the long way: down the Ledge along the island's
-- west edge (the drop beside it is the pit: enemies fall into the clouds, an invisible rail keeps players on),
-- through the Ledge gate, east through the roofed Hall (the kill box: ceiling and wall grids, boss-sized) and north
-- into the mouth. The Core yard holds the Core, the shop and the players' spawn; the Tinker's workshop and garden
-- (players only) are north of it, through a gap in the yard's wall. The walls round the Fork and the Core yard are 3
-- cells high (0.9.42.0, were 1), so 2x2 wall traps fit them (rows 1-2) beside floor traps.
-- x -72..72, z -56..56 (z +north). Layout: MapPlan, read the rows below as a top-down picture.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local TutorialRules = require(game:GetService("ReplicatedStorage").Shared.TutorialRules)
local MapKit = require(script.Parent.MapKit)
local MapPlan = require(script.Parent.MapPlan)

local ID = "TinkersKeep"
local WEST, NORTH = -72, 56
local CELL = Config.GRID_CELL_SIZE
local CLIFF = 20
local HALL = 18 -- the Hall's walls, level with its roof's top
local HALL_ROOF = 16 -- underside of the Hall's ceiling
local LOW_WALL = 12
local WORKSHOP = 14
local CORE_X, CORE_Z = 52, -16
-- The players' rail round the island: how far out past the edge and how high.
local RAIL_GAP, RAIL_THICK, RAIL_TOP = 0.1, 0.4, 40

local look = MapKit.look
local ROCK = look("8E8576", Enum.Material.Slate)
local DARK_ROCK = look("6E655A", Enum.Material.Slate)
local DEEP_ROCK = look("5C544B", Enum.Material.Slate)
local DOCK_ROCK = look("9A9283", Enum.Material.Slate)
local GRASS = look("7DBA55", Enum.Material.Grass)
local ROAD = look("B8925E", Enum.Material.Ground)
local PLANKS = look("8A6239", Enum.Material.WoodPlanks)
local HALL_FLOOR = look("A39E93", Enum.Material.Cobblestone)
local MASONRY = look("B3A58C", Enum.Material.Brick)
local MASONRY_CAP = look("8F8370", Enum.Material.Slate)
local STONE = look("A39E93", Enum.Material.Cobblestone)
local STONE_CAP = look("85807A", Enum.Material.Slate)
local FLAGSTONE = look("C2B8A4", Enum.Material.Pavement)
local PLASTER = look("EDE4D2", Enum.Material.Plaster)
local ROOF = look("4F6FA8", Enum.Material.Slate)
local HALL_ROOF_LOOK = look("5A5450", Enum.Material.Slate)
local BEAM = look("5A3A26", Enum.Material.Wood)
local ROPE = look("C8A870", Enum.Material.Fabric)
local WINDOW = look("3D5A73", Enum.Material.Glass)
local BRASS = look("C9A23A", Enum.Material.Metal)
local LEAVES = look("4F8F38", Enum.Material.Grass)
local BARK = look("6B4A2F", Enum.Material.Wood)
local LAMP = look("FFDDA6", Enum.Material.Neon)
local LIGHT = Color3.fromRGB(255, 210, 150)
local CORE = look("5AD8FF", Enum.Material.Neon)

local KEYS: { [string]: MapPlan.Key } = {
	-- Open sky; `~` is the drop beside the Ledge (its Tumble Pit added below).
	["."] = { kind = "Void", top = 0 },
	["~"] = { kind = "Void", top = 0 },
	["#"] = { kind = "Solid", top = CLIFF, look = ROCK, cap = GRASS },
	H = { kind = "Solid", top = HALL, look = MASONRY, cap = MASONRY_CAP },
	L = { kind = "Solid", top = LOW_WALL, look = STONE, cap = STONE_CAP },
	w = { kind = "Solid", top = WORKSHOP, look = PLASTER },
	k = { kind = "Floor", top = 0, look = DOCK_ROCK },
	b = { kind = "Floor", top = 0, look = PLANKS },
	g = { kind = "Floor", top = 0, look = GRASS },
	d = { kind = "Floor", top = 0, look = ROAD },
	s = { kind = "Floor", top = 0, look = HALL_FLOOR },
	y = { kind = "Floor", top = 0, look = FLAGSTONE },
	-- The workshop's garden: players only.
	q = { kind = "Plain", top = 0, look = GRASS },
}

-- Dock (k) and its bridge (b), the Fork (g, rows 1-5), the Ledge (g, cols 9-12) over the drop (~), the Short-cut
-- (d) down the gorge, the mouth and Core yard (y), the Hall (s, roofed over cols 13-24), the workshop (w); the
-- garden's gate (q, cols 28-29 of row 7) before the workshop's door.
-- col 0         1         2         3
--     012345678901234567890123456789012345
local ROWS = {
	".........LLLLLLLLLLLLLqqqqqqqqqqqqqq", -- 0
	"kkkkk....ggggggggggggLqqqqwwwwwwqqqq", -- 1
	"kkkkkbbbbggggggggggggLqqqqwwwwwwqqqq", -- 2
	"kkkkkbbbbggggggggggggLqqqqwwwwwwqqqq", -- 3
	"kkkkkbbbbggggggggggggLqqqqwwwwwwqqqq", -- 4
	"kkkkk....ggggggggggggLqqqqwwwwwwqqqq", -- 5
	"~~~~~~~~~gggg####dddd####qqqqqqqqqqq", -- 6
	"~~~~~~~~~gggg####dddd####LLLqqLLLLLL", -- 7
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyL", -- 8
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyL", -- 9
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyL", -- 10
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyL", -- 11
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyL", -- 12
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyL", -- 13
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyL", -- 14
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyL", -- 15
	"~~~~~~~~~gggg####yyyyyyyyyyyyyyyyyyL", -- 16
	"~~~~~~~~~gggg####yyyyyyyyyyyyyyyyyyL", -- 17
	"........Hgggg####yyyyyyyyyyyyyyyyyyL", -- 18
	"........Hgggg####yyyyyyyyyyyyyyyyyyL", -- 19
	"........Hgggg########ssssHyyyyyyyyyL", -- 20
	"........Hgggg########ssssHyyyyyyyyyL", -- 21
	"........HssssssssssssssssHyyyyyyyyyL", -- 22
	"........HssssssssssssssssHyyyyyyyyyL", -- 23
	"........HssssssssssssssssHyyyyyyyyyL", -- 24
	"........HssssssssssssssssHyyyyyyyyyL", -- 25
	"........HssssssssssssssssHyyyyyyyyyL", -- 26
	"........HHHHHHHHHHHHHHHHHHLLLLLLLLLL", -- 27
}

-- The Hall's ceiling: { c0, r0, c1, r1, underside }.
local ROOFS = {
	{ 13, 22, 24, 26, HALL_ROOF },
}

local TinkersKeepMap = {}

local box, part, ghost, folder = MapKit.box, MapKit.part, MapKit.ghost, MapKit.folder

-- Cells c0..c1, r0..r1 as world x0, z0, x1, z1.
local function rect(c0: number, r0: number, c1: number, r1: number): (number, number, number, number)
	return WEST + c0 * CELL, NORTH - (r1 + 1) * CELL, WEST + (c1 + 1) * CELL, NORTH - r0 * CELL
end

-- The middle of cell (c, r).
local function middle(c: number, r: number): (number, number)
	local x0, z0, x1, z1 = rect(c, r, c, r)
	return (x0 + x1) / 2, (z0 + z1) / 2
end

-- See-only dressing (BuildRules.blockDecor).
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
		local west, east = Vector3.new((x0 + mid) / 2, y, (z0 + z1) / 2), Vector3.new((mid + x1) / 2, y, (z0 + z1) / 2)
		part(parent, name, west, size, CFrame.Angles(0, math.pi / 2, 0), style, nil, "WedgePart")
		part(parent, name, east, size, CFrame.Angles(0, -math.pi / 2, 0), style, nil, "WedgePart")
	else
		local mid = (z0 + z1) / 2
		local size = Vector3.new(x1 - x0, rise, mid - z0)
		part(parent, name, Vector3.new((x0 + x1) / 2, y, (z0 + mid) / 2), size, nil, style, nil, "WedgePart")
		local north = Vector3.new((x0 + x1) / 2, y, (mid + z1) / 2)
		part(parent, name, north, size, CFrame.Angles(0, math.pi, 0), style, nil, "WedgePart")
	end
end

-- A small tree standing on `y` at (x, z): a trunk and three leafy balls, all see-only.
local function tree(parent: Instance, x: number, y: number, z: number, scale: number)
	local f = folder(parent, "Tree")
	decor(f, "Trunk", x - 0.5 * scale, y, z - 0.5 * scale, x + 0.5 * scale, y + 5 * scale, z + 0.5 * scale, BARK)
	for _, o in { { 0, 6.6, 0, 5.2 }, { -1.3, 5.8, 0.9, 3.6 }, { 1.2, 6, -1, 3.8 } } do
		ball(
			f,
			"Leaves",
			Vector3.new(x + o[1] * scale, y + o[2] * scale, z + o[3] * scale),
			Vector3.one * o[4] * scale,
			LEAVES
		)
	end
end

-- A lantern on a see-only post standing on (x, y, z).
local function lanternPost(parent: Instance, x: number, y: number, z: number, height: number)
	local f = folder(parent, "LanternPost")
	decor(f, "Post", x - 0.3, y, z - 0.3, x + 0.3, y + height, z + 0.3, BEAM)
	decor(f, "LanternCap", x - 0.7, y + height + 1.4, z - 0.7, x + 0.7, y + height + 1.7, z + 0.7, MapKit.IRON)
	light(decor(f, "Lantern", x - 0.5, y + height, z - 0.5, x + 0.5, y + height + 1.4, z + 0.5, LAMP), 22, 0.8)
end

-- A lantern hanging from a ceiling at `y` over (x, z).
local function hangingLantern(parent: Instance, x: number, y: number, z: number)
	decor(parent, "LanternChain", x - 0.1, y - 2, z - 0.1, x + 0.1, y, z + 0.1, MapKit.IRON)
	decor(parent, "LanternCap", x - 0.7, y - 2.3, z - 0.7, x + 0.7, y - 2, z + 0.7, MapKit.IRON)
	light(decor(parent, "Lantern", x - 0.5, y - 3.7, z - 0.5, x + 0.5, y - 2.3, z + 0.5, LAMP), 24, 0.9)
end

local function isVoid(column: number, row: number): boolean
	local text = ROWS[row + 1]
	if not text or column < 0 or column >= #text then
		return true
	end
	return KEYS[string.sub(text, column + 1, column + 1)].kind == "Void"
end

-- The players' rail: an invisible wall just past every edge of the island over open sky, from under the floor to
-- RAIL_TOP, so nobody walks or jumps off. Only players touch it: no hits (CanQuery off), and it stands in cells
-- enemies never walk (knocked enemies still fly over it into the drop). One part per unbroken run of edge.
local function rails(parent: Instance)
	local f = folder(parent, "Rails")
	local sides = {
		{ dc = 0, dr = -1, alongX = true, out = 1 },
		{ dc = 0, dr = 1, alongX = true, out = -1 },
		{ dc = 1, dr = 0, alongX = false, out = 1 },
		{ dc = -1, dr = 0, alongX = false, out = -1 },
	}
	local columns, rows = #ROWS[1], #ROWS
	for _, side in sides do
		local lines = if side.alongX then rows else columns
		local steps = if side.alongX then columns else rows
		for line = 0, lines - 1 do
			local start: number? = nil
			for step = 0, steps do
				local c = if side.alongX then step else line
				local r = if side.alongX then line else step
				local edge = step < steps and not isVoid(c, r) and isVoid(c + side.dc, r + side.dr)
				if edge and not start then
					start = step
				elseif not edge and start then
					local c0 = if side.alongX then start else line
					local c1 = if side.alongX then step - 1 else line
					local r0 = if side.alongX then line else start
					local r1 = if side.alongX then line else step - 1
					local x0, z0, x1, z1 = rect(c0, r0, c1, r1)
					if side.alongX then
						local v = if side.out > 0 then z1 + RAIL_GAP else z0 - RAIL_GAP - RAIL_THICK
						z0, z1 = v, v + RAIL_THICK
					else
						local v = if side.out > 0 then x1 + RAIL_GAP else x0 - RAIL_GAP - RAIL_THICK
						x0, x1 = v, v + RAIL_THICK
					end
					local rail = box(f, "Rail", x0, -2, z0, x1, RAIL_TOP, z1, MapKit.MARKER)
					rail.Transparency, rail.CastShadow = 1, false
					rail.CanQuery, rail.CanTouch = false, false
					start = nil
				end
			end
		end
	end
end

-- Stepped rock under the island and the Dock, narrowing downward into the clouds: each layer `inset` in from the
-- rock above's footprint and nudged by `shift`, hidden under the one above.
local function underside(parent: Instance)
	local f = folder(parent, "Underside")
	local function stack(name: string, x0: number, z0: number, x1: number, z1: number, layers: { { number } })
		for i, l in layers do
			local inset, sx, sz, y0, y1 = l[1], l[2], l[3], l[4], l[5]
			local style = if i % 2 == 0 then DARK_ROCK elseif i == 1 then ROCK else DEEP_ROCK
			box(f, name, x0 + inset + sx, y0, z0 + inset + sz, x1 - inset + sx, y1, z1 - inset + sz, style)
		end
	end
	-- The island (cols 9-35), and the strip under the Hall's west wall (col 8).
	local x0, z0, x1, z1 = rect(9, 0, 35, 27)
	stack("Island", x0, z0, x1, z1, {
		{ 0.25, 0, 0, -10, -1.5 },
		{ 5, 2, -3, -18, -10 },
		{ 13, -4, 2, -26, -18 },
		{ 24, 3, 4, -34, -26 },
		{ 36, -2, -2, -44, -34 },
	})
	local wx0, wz0, wx1, wz1 = rect(8, 18, 8, 27)
	box(f, "Island", wx0 + 0.25, -8, wz0 + 0.25, wx1 + 0.25, -1.5, wz1 - 0.25, ROCK)
	local dx0, dz0, dx1, dz1 = rect(0, 1, 4, 5)
	stack("Dock", dx0, dz0, dx1, dz1, {
		{ 0.25, 0, 0, -9, -1.5 },
		{ 3, 0.5, -0.5, -15, -9 },
		{ 6.5, -0.5, 0.5, -21, -15 },
	})
end

-- The Dock: boulders on the rock's corners, a lantern; the rope bridge's posts, ropes and plank seams.
local function dressDock(parent: Instance)
	for i, cell in { { 0, 1 }, { 4, 1 }, { 0, 5 }, { 4, 5 } } do
		local x, z = middle(cell[1], cell[2])
		local cx, cz = if cell[1] == 0 then x - 1 else x + 1, if cell[2] == 1 then z + 1 else z - 1
		ball(parent, "Boulder", Vector3.new(cx, 0.4, cz), Vector3.one * (2.6 + i % 2 * 0.8), DARK_ROCK)
	end
	local lx, lz = middle(0, 3)
	lanternPost(parent, lx - 1, 0, lz, 5)
	local bx0, bz0, bx1, bz1 = rect(5, 2, 8, 4)
	for _, z in { bz1 + 0.5, bz0 - 0.5 } do
		for _, x in { bx0 + 0.3, bx1 - 0.3 } do
			decor(parent, "BridgePost", x - 0.3, -1, z - 0.3, x + 0.3, 4.2, z + 0.3, BEAM)
		end
		for _, y in { 1.8, 3.4 } do
			decor(parent, "BridgeRope", bx0 + 0.6, y - 0.1, z - 0.1, bx1 - 0.6, y + 0.1, z + 0.1, ROPE)
		end
	end
	for x = bx0 + 1, bx1 - 1, 2 do
		decor(parent, "BridgePlank", x - 0.06, 0, bz0 + 0.2, x + 0.06, 0.08, bz1 - 0.2, BEAM)
	end
end

-- The Hall: beams across under its ceiling, hanging lanterns, a slate roof over its walls, and a board closing the
-- gap under the roof's west overhang.
local function dressHall(parent: Instance)
	local x0, z0, x1, z1 = rect(13, 22, 24, 26)
	-- Thin (under MapService's MIN_DECOR), so they block no ceiling cell.
	for x = x0 + 8, x1 - 4, 8 do
		decor(parent, "Beam", x - 0.5, HALL_ROOF - 0.5, z0, x + 0.5, HALL_ROOF, z1, BEAM)
	end
	-- Clear of the kill box's ceiling spots (Cloud over x0 + 8..16, Crusher over x0 + 24..32) and the beams.
	for _, x in { x0 + 20, x0 + 44 } do
		hangingLantern(parent, x, HALL_ROOF, (z0 + z1) / 2)
	end
	-- Over the Hall's south wall (row 27) to the cliff (row 21's south face).
	local _, sz0 = rect(13, 27, 13, 27)
	gable(parent, "HallRoof", x0 - 1, sz0 - 0.5, x1 + 1, z1, HALL + 1, 7, "X", HALL_ROOF_LOOK)
	decor(parent, "Fascia", x0 - 0.4, HALL_ROOF, z0, x0, HALL + 1, z1, BEAM)
	-- And over the exit (cols 21-24), where no wall closes the gap under the roof's north edge.
	decor(parent, "FasciaExit", WEST + 21 * CELL, HALL_ROOF, z1, x1, HALL + 1, z1 + 0.4, BEAM)
end

-- The Tinker's workshop: a blue slate roof, a chimney, a door and windows, a brass gear over the door; trees in its
-- garden.
local function dressWorkshop(parent: Instance)
	local x0, z0, x1, z1 = rect(26, 1, 31, 5)
	gable(parent, "WorkshopRoof", x0 - 1, z0 - 1, x1 + 1, z1 + 1, WORKSHOP, 7, "X", ROOF)
	decor(parent, "Chimney", x1 - 6, WORKSHOP + 2, z1 - 6, x1 - 4, WORKSHOP + 9, z1 - 4, STONE)
	local mx = (x0 + x1) / 2
	decor(parent, "Door", mx - 2, 0, z0 - 0.2, mx + 2, 7, z0, BEAM)
	for _, x in { x0 + 4, x1 - 4 } do
		decor(parent, "Window", x - 1.5, 3.5, z0 - 0.1, x + 1.5, 7, z0, WINDOW)
		decor(parent, "WindowSill", x - 1.8, 3.2, z0 - 0.3, x + 1.8, 3.5, z0, BEAM)
	end
	-- The gear: a brass disc a hair off the wall, thinner teeth round it and a hub through it.
	local at = CFrame.new(mx, 10.5, z0 - 0.35)
	local disc = ghost(part(parent, "Gear", Vector3.zero, Vector3.new(0.6, 5, 5), nil, BRASS)) :: Part
	disc.Shape = Enum.PartType.Cylinder
	disc.CFrame = at * CFrame.Angles(0, math.pi / 2, 0)
	for k = 0, 7 do
		local tooth = ghost(part(parent, "GearTooth", Vector3.zero, Vector3.new(1.1, 1.2, 0.4), nil, BRASS))
		tooth.CFrame = at * CFrame.Angles(0, 0, k * math.pi / 4) * CFrame.new(0, 2.7, 0)
	end
	local hub = ghost(part(parent, "GearHub", Vector3.zero, Vector3.new(1, 1.4, 1.4), nil, MapKit.IRON)) :: Part
	hub.Shape = Enum.PartType.Cylinder
	hub.CFrame = at * CFrame.new(0, 0, -0.25) * CFrame.Angles(0, math.pi / 2, 0)
	for i, cell in { { 23, 2 }, { 24, 5 }, { 34, 2 }, { 33, 6 } } do
		local x, z = middle(cell[1], cell[2])
		tree(parent, x, 0, z, 1 + i % 2 * 0.2)
	end
end

-- Small trees on the gorge's cliffs, lanterns on the low walls round the Fork and the Core yard.
local function dressCliffsAndYard(parent: Instance)
	for i, cell in { { 14, 9 }, { 15, 15 }, { 22, 8 }, { 23, 13 }, { 15, 20 } } do
		local x, z = middle(cell[1], cell[2])
		tree(parent, x, CLIFF + 1, z, 0.8 + i % 2 * 0.15)
	end
	for _, cell in { { 12, 0 }, { 18, 0 }, { 26, 7 }, { 34, 7 }, { 35, 14 }, { 35, 22 }, { 28, 27 }, { 33, 27 } } do
		local x, z = middle(cell[1], cell[2])
		lanternPost(parent, x, LOW_WALL + 1, z, 2)
	end
end

local function build(model: Model)
	MapPlan.build(model, WEST, NORTH, ROWS, KEYS, ROOFS, HALL_ROOF_LOOK)
	rails(model)
	underside(model)

	local dressing = folder(model, "Dressing")
	dressDock(dressing)
	dressHall(dressing)
	dressWorkshop(dressing)
	dressCliffsAndYard(dressing)

	-- The drop beside the Ledge (cols 0-8, rows 6-17): enemies knocked over the edge fall into the clouds.
	local px0, pz0, px1, pz1 = rect(0, 6, 8, 17)
	MapKit.marker(
		model,
		"LedgeDrop",
		Vector3.new((px0 + px1) / 2, -22, (pz0 + pz1) / 2),
		Vector3.new(px1 - px0, 36, pz1 - pz0),
		{ "TumblePit" }
	)

	-- Enemies arrive on the Dock; nothing is built on it or its bridge.
	local sx, sz = middle(2, 3)
	MapKit.marker(model, "EnemySpawnDock", Vector3.new(sx, 0.5, sz), Vector3.new(8, 1, 8), { "EnemySpawn" })
	local nx0, nz0, nx1, nz1 = rect(0, 1, 8, 5)
	MapKit.marker(
		model,
		"DockNoBuild",
		Vector3.new((nx0 + nx1) / 2, 10, (nz0 + nz1) / 2),
		Vector3.new(nx1 - nx0, 24, nz1 - nz0),
		{ "NoBuild" }
	)

	-- The Ledge gate between the Ledge and the Hall, centred on row 19 so its NoBuild covers that row only.
	local gx, gz = middle(10, 19)
	MapKit.marker(
		model,
		"CheckpointLedge",
		Vector3.new(gx + CELL / 2, 3, gz),
		Vector3.new(15.8, 6, 4),
		{ "Checkpoint", "NoBuild" }
	)

	MapKit.coreDais(model, CORE_X, 0, CORE_Z, -1, FLAGSTONE)
	part(model, "Core", Vector3.new(CORE_X, 8, CORE_Z), Vector3.new(6, 6, 6), nil, CORE, { "Core" }).CanCollide = false
	-- In the Core yard's north part, a walk from the mouth.
	MapKit.marker(model, "PlayerSpawn", Vector3.new(60, 0.5, 12), Vector3.new(6, 1, 6), { "PlayerSpawn" })
	-- The tutorial's spots (TutorialRules.SPOT_TAG): tiles on a build grid's face (a step's `tile`, the hook's kill
	-- box, Config.TUTORIAL_MATCH.hook), on the corner a 2x2 form's 4 cells share (every trap but the auras is 2x2
	-- since 0.9.40.0; the Barricade line's ends too, so its pieces sit edge to edge). Mouth: the Arrow Tower's, in
	-- the yard just off the mouth where both routes meet, a walk from the spawn; Brawl: in the lane between it and
	-- the Core, where the basics' arrow sends the player to punch wave 1's goblins. The hook's: Spring Pads on the
	-- Ledge's drop side, the Rain Cloud and Stone Crusher on the Hall's ceiling, the Lightning Spire and Ballista on
	-- its south wall, the Barricade line across the Short-cut's foot (CutWest to CutEast). Stand: where the hook's
	-- player stands, in the lane in the Hall's exit facing into it, so whatever the kill box leaves walks into them.
	-- Just off the face of the Hall's south wall (row 27).
	local hallWall = NORTH - 27 * CELL + 0.5
	local spots: { [string]: Vector3 } = {
		Mouth = Vector3.new(WEST + 26 * CELL, 0.5, NORTH - 16 * CELL),
		Brawl = Vector3.new(select(1, middle(24, 17)), 0.5, select(2, middle(24, 17))),
		PadNorth = Vector3.new(WEST + 10 * CELL, 0.5, NORTH - 11 * CELL),
		PadSouth = Vector3.new(WEST + 10 * CELL, 0.5, NORTH - 15 * CELL),
		Cloud = Vector3.new(WEST + 16 * CELL, HALL_ROOF - 0.5, NORTH - 24 * CELL),
		Crusher = Vector3.new(WEST + 20 * CELL, HALL_ROOF - 0.5, NORTH - 24 * CELL),
		Spire = Vector3.new(WEST + 18 * CELL, 8, hallWall),
		Ballista = Vector3.new(WEST + 23 * CELL, 8, hallWall),
		-- The counters beat's Rust Gargoyle (Config.TUTORIAL_MATCH.counters): on the Hall's ceiling over the lane at its
		-- west end, beside the Rain Cloud, so its rust reaches armor before the Stone Crusher's Heavy slams break it (on
		-- a wall its 6-stud reach falls short of the lane).
		Gargoyle = Vector3.new(WEST + 14 * CELL, HALL_ROOF - 0.5, NORTH - 24 * CELL),
		-- The kill box beat's Canopy (the mount lesson): over the lane just north of the Hall's exit (cols 22-23, rows
		-- 18-19), under open sky, so the walk to the Stand passes under it.
		Canopy = Vector3.new(WEST + 23 * CELL, 0.5, NORTH - 19 * CELL),
		-- The Barricade line across the Short-cut's foot (cols 17-20, rows 14-15): two pieces.
		CutWest = Vector3.new(WEST + 18 * CELL, 0.5, NORTH - 15 * CELL),
		CutEast = Vector3.new(WEST + 20 * CELL, 0.5, NORTH - 15 * CELL),
		-- The funnel beat's walk (Config.TUTORIAL_MATCH.funnel): into the Hall from the yard, along it to its west
		-- end, then north over the Ledge gate to the ring on the Ledge: on the lane's middle line (between cols 10 and
		-- 11), so wave 2's goblins walk into the player and stop there, the drop to the west.
		HallDoor = Vector3.new(select(1, middle(23, 23)), 0.5, select(2, middle(23, 23))),
		HallWest = Vector3.new(WEST + 11 * CELL, 0.5, select(2, middle(11, 23))),
		Ring = Vector3.new(WEST + 11 * CELL, 0.5, select(2, middle(12, 16))),
	}
	for name, at in spots do
		local spot = MapKit.marker(model, `Spot{name}`, at, Vector3.one, { TutorialRules.SPOT_TAG })
		spot:SetAttribute(TutorialRules.SPOT_ATTR, name)
	end
	local standX, standZ = middle(22, 20)
	local stand = MapKit.marker(
		model,
		"SpotStand",
		Vector3.new(standX + CELL / 2, 3, standZ),
		Vector3.one,
		{ TutorialRules.SPOT_TAG }
	)
	stand:SetAttribute(TutorialRules.SPOT_ATTR, "Stand")
	-- The shop south of the Core, its front (-Z) toward it (+Z).
	MapKit.marker(
		model,
		"ShopStall",
		Vector3.new(CORE_X, 5.5, -38.5),
		Vector3.new(9, 11, 7),
		{ "ShopStall", "NoBuild" },
		CFrame.Angles(0, math.pi, 0)
	)
	MapKit.marker(model, "ShopStallNoBuild", Vector3.new(CORE_X, 5.5, -38), Vector3.new(12, 11, 12), { "NoBuild" })

	-- A bright, clear sky (MapService.loadArena).
	model:SetAttribute("LightingClockTime", 13)
	model:SetAttribute("LightingBrightness", 2.6)
	model:SetAttribute("LightingAmbient", Color3.fromRGB(104, 104, 112))
	model:SetAttribute("LightingOutdoorAmbient", Color3.fromRGB(156, 160, 176))
	model:SetAttribute("LightingExposureCompensation", 0)
end

function TinkersKeepMap.build(): Model
	local model = Instance.new("Model")
	model.Name = ID
	build(model)
	model.WorldPivot = Config.ARENA_ORIGIN
	return model
end

TinkersKeepMap.ID = ID

return TinkersKeepMap
