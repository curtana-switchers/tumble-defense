--!strict
-- Tinker's Keep (DESIGN: Maps), the tutorial's map and an easy map (0.9.42.0): the Tinker's flying workshop island
-- over the clouds, built in code when the match server starts (M7, layout from docs/tutorial-storyboard.md, Island
-- spots). One lane: enemies cross a rope bridge from the Dock (a floating rock, an airship moored off it) to the
-- Fork. The Short-cut runs straight south down a gorge to the Core yard's mouth; a Barricade line across its mouth
-- sends the lane the long way: down the Ledge along the island's west edge (the drop beside it is the pit: enemies
-- fall into the clouds), through the Ledge gate, east through the roofed Hall (the kill box: ceiling and wall grids,
-- boss-sized) and north into the mouth. The Core yard holds the Core, the shop and the players' spawn; the Tinker's
-- workshop and garden (players only) are north of it, through a gate in the yard's railing. The walls round the Fork
-- are 3 cells high (0.9.42.0, were 1), so 2x2 wall traps fit them (rows 1-2) beside floor traps; the yard's edges are
-- a railing on a ledge (0.9.49.0 east and south, 0.9.49.1 north; user 2026-11-16: the walls hid the view), which
-- knocked enemies bounce off and players can hop.
-- No invisible walls (ROBLOX.md, Maps; user 2026-11-16): players may jump off any edge (PlayerService downs a fall),
-- and every edge enemies walk has a Tumble Pit past it, so knocks carry them off into the clouds.
-- Look (0.9.49.0): craggy rock under a ragged rim, strata and grassy overhangs on the cliffs, propellers on brass
-- outriggers holding the island up, a windmill and a boiler on the cliffs piped together, the Hall a copper-roofed
-- works with smokestacks and gears, the workshop timber-framed in a fenced garden with a steam engine and a tethered
-- balloon. Every piece of it is see-only dressing: wall dressing stays under BuildRules.blockDecor's 0.6 (strata) or
-- above the wall grids (overhangs), and nothing stands on a lane floor. Gears and propellers turn on clients
-- (MapKit.spinner). Seeded, so every server builds the same rocks.
-- x -72..72, z -56..56 (z +north). Layout: MapPlan, read the rows below as a top-down picture.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local TutorialRules = require(game:GetService("ReplicatedStorage").Shared.TutorialRules)
local MapKit = require(script.Parent.MapKit)
local MapPlan = require(script.Parent.MapPlan)
local SeeOnly = require(game:GetService("ReplicatedStorage").Shared.SeeOnly)

local ID = "TinkersKeep"
local WEST, NORTH = -72, 56
local CELL = Config.GRID_CELL_SIZE
local CLIFF = 20
local HALL = 18 -- the Hall's walls, level with its roof's top
local HALL_ROOF = 16 -- underside of the Hall's ceiling
local LOW_WALL = 12
local WORKSHOP = 14
local CORE_X, CORE_Z = 52, -16
local SEED = 1607
-- How far past the Dock the Tumble Pits reach (studs): knocks off its outer edges land in them.
local DOCK_DROP = 24

local look = MapKit.look
local ROCK = look("8E8576", Enum.Material.Slate)
local DARK_ROCK = look("6E655A", Enum.Material.Slate)
local DOCK_ROCK = look("9A9283", Enum.Material.Slate)
local SAND_ROCK = look("A89E8A", Enum.Material.Slate)
local CRAG =
	{ look("857C6E", Enum.Material.Rock), look("6E655A", Enum.Material.Rock), look("78705F", Enum.Material.Rock) }
local DEEP_CRAG = { look("5C544B", Enum.Material.Rock), look("675E52", Enum.Material.Rock) }
local GRASS = look("7DBA55", Enum.Material.Grass)
local MOSS = look("6E9E4A", Enum.Material.Grass)
local VINE = look("4E7F36", Enum.Material.Grass)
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
local COPPER = look("5E9C88", Enum.Material.Slate)
local SOOT_BRICK = look("8A4A3A", Enum.Material.Brick)
local BEAM = look("5A3A26", Enum.Material.Wood)
local CRATE = look("A87A4A", Enum.Material.WoodPlanks)
local PROP_WOOD = look("9A6B3F", Enum.Material.Wood)
local ROPE = look("C8A870", Enum.Material.Fabric)
local WINDOW = look("3D5A73", Enum.Material.Glass)
local BRASS = look("C9A23A", Enum.Material.Metal)
local CANVAS = look("C8463C", Enum.Material.Fabric)
local CANVAS_BAND = look("EFE3C8", Enum.Material.Fabric)
local LEAVES = look("4F8F38", Enum.Material.Grass)
local LEAVES_LIGHT = look("68A845", Enum.Material.Grass)
local BARK = look("6B4A2F", Enum.Material.Wood)
local LAMP = look("FFDDA6", Enum.Material.Neon)
local LIFT_STONE = look("5AD8FF", Enum.Material.Neon)
local FLOWERS = {
	look("E0566A", Enum.Material.SmoothPlastic),
	look("F2C14E", Enum.Material.SmoothPlastic),
	look("9B6FD1", Enum.Material.SmoothPlastic),
	look("F28C3A", Enum.Material.SmoothPlastic),
}
local LIGHT = Color3.fromRGB(255, 210, 150)
local SMOKE = Color3.fromRGB(205, 205, 210)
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
	-- The ledge outside the yard's railing: players only.
	f = { kind = "Plain", top = 0, look = STONE_CAP },
}

-- Dock (k) and its bridge (b), the Fork (g, rows 1-5), the Ledge (g, cols 9-12) over the drop (~), the Short-cut
-- (d) down the gorge, the mouth and Core yard (y), the Hall (s, roofed over cols 13-24), the workshop (w); the
-- garden's gate (q, cols 28-29 of row 7) before the workshop's door; the ledge (f) under the yard's railing.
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
	"~~~~~~~~~gggg####dddd####fffqqffffff", -- 7
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyf", -- 8
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyf", -- 9
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyf", -- 10
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyf", -- 11
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyf", -- 12
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyf", -- 13
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyf", -- 14
	"~~~~~~~~~gggg####dddd####yyyyyyyyyyf", -- 15
	"~~~~~~~~~gggg####yyyyyyyyyyyyyyyyyyf", -- 16
	"~~~~~~~~~gggg####yyyyyyyyyyyyyyyyyyf", -- 17
	"........Hgggg####yyyyyyyyyyyyyyyyyyf", -- 18
	"........Hgggg####yyyyyyyyyyyyyyyyyyf", -- 19
	"........Hgggg########ssssHyyyyyyyyyf", -- 20
	"........Hgggg########ssssHyyyyyyyyyf", -- 21
	"........HssssssssssssssssHyyyyyyyyyf", -- 22
	"........HssssssssssssssssHyyyyyyyyyf", -- 23
	"........HssssssssssssssssHyyyyyyyyyf", -- 24
	"........HssssssssssssssssHyyyyyyyyyf", -- 25
	"........HssssssssssssssssHyyyyyyyyyf", -- 26
	"........HHHHHHHHHHHHHHHHHHffffffffff", -- 27
}

-- The Hall's ceiling: { c0, r0, c1, r1, underside }.
local ROOFS = {
	{ 13, 22, 24, 26, HALL_ROOF },
}

-- The cliffs' faces: which axis each runs along, where it stands, which way it faces (+1/-1 along the other axis),
-- its span and whether an overhang tops it (none under the Hall's roof).
-- The cliffs' rock layers: their edges' heights (the last just over the wall grids' 16) and looks, bottom up.
local STRATA = { 0, 3.2, 6.8, 10.6, 13.8, 16.6 }
local STRATA_LOOKS = {
	look("7E7567", Enum.Material.Slate),
	SAND_ROCK,
	look("948A79", Enum.Material.Slate),
	look("B5A88F", Enum.Material.Slate),
	DARK_ROCK,
}

type CliffFace = { along: string, v: number, out: number, u0: number, u1: number, lip: boolean, top: number? }
local CLIFF_FACES: { CliffFace } = {
	{ along = "Z", v = -20, out = -1, u0 = -32, u1 = 32, lip = true }, -- west cliff over the Ledge
	{ along = "Z", v = -4, out = 1, u0 = -24, u1 = 32, lip = true }, -- west cliff over the gorge and mouth
	{ along = "X", v = 32, out = 1, u0 = -20, u1 = -4, lip = true }, -- west cliff over the Fork
	-- The Hall's north wall: layers end over 2 under its ceiling (BuildRules.blockDecor's reach), so no ceiling cell
	-- is blocked.
	{ along = "X", v = -32, out = -1, u0 = -20, u1 = 12, lip = false, top = 13.5 },
	{ along = "X", v = -24, out = 1, u0 = -4, u1 = 12, lip = true }, -- over the mouth
	{ along = "Z", v = 12, out = 1, u0 = -32, u1 = -24, lip = true }, -- by the Hall's exit
	{ along = "Z", v = 12, out = -1, u0 = -8, u1 = 32, lip = true }, -- east cliff over the gorge
	{ along = "Z", v = 28, out = 1, u0 = -8, u1 = 32, lip = true }, -- east cliff over the yard and garden
	{ along = "X", v = 32, out = 1, u0 = 16, u1 = 28, lip = true }, -- east cliff over the garden
	{ along = "X", v = -8, out = -1, u0 = 12, u1 = 28, lip = true }, -- east cliff over the yard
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

-- A see-only part placed at `cf`, as a ball or cylinder when `shape` says.
local function piece(
	parent: Instance,
	name: string,
	cf: CFrame,
	size: Vector3,
	style: MapKit.Look,
	shape: Enum.PartType?
): Part
	local p = ghost(part(parent, name, cf.Position, size, nil, style)) :: Part
	if shape then
		p.Shape = shape
	end
	p.CFrame = cf
	return p
end

local function ball(parent: Instance, name: string, at: Vector3, size: Vector3, style: MapKit.Look): Part
	return piece(parent, name, CFrame.new(at), size, style, Enum.PartType.Ball)
end

-- A see-only rod (a cylinder) `thick` across from a to b.
local function rod(parent: Instance, name: string, a: Vector3, b: Vector3, thick: number, style: MapKit.Look): Part
	local mid, dir = (a + b) / 2, b - a
	-- A cylinder runs along its X: turn X to the rod's way (straight up or down has no look-at up vector).
	local cf = if math.abs(dir.Unit.Y) > 0.99
		then CFrame.new(mid) * CFrame.Angles(0, 0, math.pi / 2)
		else CFrame.lookAt(mid, b) * CFrame.Angles(0, math.pi / 2, 0)
	return piece(parent, name, cf, Vector3.new(dir.Magnitude, thick, thick), style, Enum.PartType.Cylinder)
end

-- A brass gear facing along `at`'s look (its axle): a disc, a darker hub and teeth a hair thinner than the disc so
-- no faces share a plane. Turns at `rate` (MapKit.spinner) when given.
local function gear(parent: Instance, name: string, at: CFrame, radius: number, thick: number, rate: number?): Instance
	local holder: Instance = if rate then MapKit.spinner(parent, name, at, rate) else folder(parent, name)
	local axle = at * CFrame.Angles(0, math.pi / 2, 0)
	piece(holder, "GearDisc", axle, Vector3.new(thick, radius * 2, radius * 2), BRASS, Enum.PartType.Cylinder)
	local hub = Vector3.new(thick + 0.3, radius * 0.7, radius * 0.7)
	piece(holder, "GearHub", axle, hub, MapKit.IRON, Enum.PartType.Cylinder)
	local teeth = math.max(8, math.floor(radius * 3))
	for k = 0, teeth - 1 do
		piece(
			holder,
			"GearTooth",
			at * CFrame.Angles(0, 0, k * 2 * math.pi / teeth) * CFrame.new(0, radius + 0.25, 0),
			Vector3.new(radius * 0.32, 1.1, thick - 0.1),
			BRASS
		)
	end
	return holder
end

-- A propeller turning round `at`'s look at `rate`: a brass hub and pitched wooden blades.
local function propeller(parent: Instance, name: string, at: CFrame, radius: number, blades: number, rate: number)
	local m = MapKit.spinner(parent, name, at, rate)
	ball(m, "PropHub", at.Position, Vector3.one * 1.4, BRASS)
	for k = 0, blades - 1 do
		piece(
			m,
			"PropBlade",
			at
				* CFrame.Angles(0, 0, k * 2 * math.pi / blades)
				* CFrame.new(0, radius / 2 + 0.4, 0)
				* CFrame.Angles(0, 0.4, 0),
			Vector3.new(1.3, radius, 0.2),
			PROP_WOOD
		)
	end
end

-- A smoke plume from `at`: a few soft grey puffs a second, drifting up.
local function smoke(parent: BasePart, offset: Vector3, size: number)
	local a = Instance.new("Attachment")
	a.Position = offset
	a.Parent = parent
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(SMOKE)
	e.LightEmission = 0
	e.Rate = 2
	e.Lifetime = NumberRange.new(4, 6)
	e.Speed = NumberRange.new(2.5, 4)
	e.SpreadAngle = Vector2.new(12, 12)
	e.Acceleration = Vector3.new(0.8, 0.3, 0.3)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size),
		NumberSequenceKeypoint.new(1, size * 2.6),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-20, 20)
	e.Parent = a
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
	for i, o in { { 0, 6.6, 0, 5.2 }, { -1.3, 5.8, 0.9, 3.6 }, { 1.2, 6, -1, 3.8 }, { 0.3, 7.9, 0.4, 3 } } do
		ball(
			f,
			"Leaves",
			Vector3.new(x + o[1] * scale, y + o[2] * scale, z + o[3] * scale),
			Vector3.one * o[4] * scale,
			if i % 2 == 0 then LEAVES_LIGHT else LEAVES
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

local function pick<T>(rng: Random, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

-- The island's ragged rim: a rock under every edge over open sky (not the rope bridge's), its top just under the
-- floor and jutting out past the edge, some trailing a vine or a root.
local function rims(parent: Instance, rng: Random)
	local f = folder(parent, "Rims")
	for r = 0, #ROWS - 1 do
		for c = 0, #ROWS[1] - 1 do
			if isVoid(c, r) or string.sub(ROWS[r + 1], c + 1, c + 1) == "b" then
				continue
			end
			for _, d in { { 0, -1 }, { 0, 1 }, { 1, 0 }, { -1, 0 } } do
				-- Every other cell along an edge: each rock spans about two.
				if not isVoid(c + d[1], r + d[2]) or (c + r) % 2 == 1 then
					continue
				end
				local x, z = middle(c, r)
				-- Rows run south (-z).
				local out = Vector3.new(d[1], 0, -d[2])
				local along = Vector3.new(out.Z, 0, -out.X)
				local edge = Vector3.new(x, 0, z) + out * (CELL / 2)
				local length, depth, height = rng:NextNumber(8, 10.5), rng:NextNumber(3, 5), rng:NextNumber(2.5, 5.5)
				-- Tilts small enough that no corner rises past -0.24, under the floor's top.
				local top = -0.6 - rng:NextNumber(0, 0.6)
				local at = edge
					+ out * rng:NextNumber(-0.4, 1.4)
					+ along * rng:NextNumber(-0.8, 0.8)
					+ Vector3.new(0, top - height / 2, 0)
				local cf = CFrame.lookAt(at, at + out)
					* CFrame.Angles(
						rng:NextNumber(-0.06, 0.06),
						rng:NextNumber(-0.25, 0.25),
						rng:NextNumber(-0.06, 0.06)
					)
				piece(f, "RimRock", cf, Vector3.new(length, height, depth), pick(rng, CRAG))
				if rng:NextNumber() < 0.3 then
					local from = edge + out * rng:NextNumber(0.6, 1.4) + along * rng:NextNumber(-1.5, 1.5)
					local y = top - 0.4
					local hang = rng:NextNumber(3, 9)
					local style = if rng:NextNumber() < 0.7 then VINE else BARK
					rod(f, "Vine", from + Vector3.new(0, y, 0), from + Vector3.new(0, y - hang, 0), 0.35, style)
				end
			end
		end
	end
end

-- Craggy rock under a footprint (x0..x1, z0..z1), narrowing downward: per layer { inset, y0, y1 }, a hidden core
-- and tilted chunks round its edge.
local function crag(
	parent: Instance,
	rng: Random,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	layers: { { number } }
)
	for i, l in layers do
		local inset, y0, y1 = l[1], l[2], l[3]
		local ax0, az0, ax1, az1 = x0 + inset, z0 + inset, x1 - inset, z1 - inset
		local palette = if i > #layers / 2 then DEEP_CRAG else CRAG
		if ax1 - ax0 > 6 and az1 - az0 > 6 then
			decor(parent, "CragCore", ax0 + 2, y0 + 0.5, az0 + 2, ax1 - 2, y1 - 0.5, az1 - 2, palette[1])
		end
		local corners = {
			Vector2.new(ax0, az0),
			Vector2.new(ax1, az0),
			Vector2.new(ax1, az1),
			Vector2.new(ax0, az1),
		}
		for side = 1, 4 do
			local a, b = corners[side], corners[side % 4 + 1]
			local length = (b - a).Magnitude
			local dir = (b - a).Unit
			local out = Vector2.new(dir.Y, -dir.X)
			local yaw = math.atan2(-dir.Y, dir.X)
			local t = rng:NextNumber(0, 3)
			while t < length do
				local w = math.min(rng:NextNumber(11, 16), length + 2)
				local p = a + dir * (t + w / 2 - 1) + out * rng:NextNumber(-1.5, 0.8)
				local h = (y1 - y0) * rng:NextNumber(1, 1.3)
				local cf = CFrame.new(p.X, (y0 + y1) / 2 - rng:NextNumber(0, 1.5), p.Y)
					* CFrame.Angles(0, yaw, 0)
					* CFrame.Angles(rng:NextNumber(-0.15, 0.15), rng:NextNumber(-0.2, 0.2), rng:NextNumber(-0.15, 0.15))
				piece(parent, "Crag", cf, Vector3.new(w, h, rng:NextNumber(4, 7)), pick(rng, palette))
				t += w * rng:NextNumber(0.6, 0.8)
			end
		end
	end
end

-- Under the island: the crag under the main rock, the Hall's west strip and the Dock, spikes and a glowing lift
-- stone under the keel.
local function underside(parent: Instance, rng: Random)
	local f = folder(parent, "Underside")
	local x0, z0, x1, z1 = rect(9, 0, 35, 27)
	decor(f, "Island", x0 + 0.25, -10, z0 + 0.25, x1 - 0.25, -1.5, z1 - 0.25, ROCK)
	crag(f, rng, x0, z0, x1, z1, {
		{ 1, -16, -6 },
		{ 7, -24, -14 },
		{ 16, -32, -22 },
		{ 27, -41, -30 },
		{ 38, -50, -39 },
		{ 46, -58, -48 },
	})
	local wx0, wz0, wx1, wz1 = rect(8, 18, 8, 27)
	decor(f, "Island", wx0 + 0.25, -8, wz0 + 0.25, wx1 + 0.25, -1.5, wz1 - 0.25, ROCK)
	crag(f, rng, wx0, wz0, wx1 + 2, wz1, { { 0, -12, -5 } })
	local dx0, dz0, dx1, dz1 = rect(0, 1, 4, 5)
	decor(f, "Dock", dx0 + 0.25, -9, dz0 + 0.25, dx1 - 0.25, -1.5, dz1 - 0.25, ROCK)
	crag(f, rng, dx0, dz0, dx1, dz1, { { 1, -13, -5 }, { 4, -19, -11 }, { 7, -25, -17 } })
	-- The keel: hanging spikes round a lift stone.
	local kx, kz = (x0 + x1) / 2, (z0 + z1) / 2
	for k = 0, 5 do
		local angle = k * math.pi / 3 + rng:NextNumber(-0.3, 0.3)
		local reach = rng:NextNumber(4, 8)
		local at = Vector3.new(kx + math.cos(angle) * reach, -60 - rng:NextNumber(0, 3), kz + math.sin(angle) * reach)
		piece(
			f,
			"Spike",
			CFrame.new(at) * CFrame.Angles(rng:NextNumber(-0.25, 0.25), angle, rng:NextNumber(-0.25, 0.25)),
			Vector3.new(3.5, rng:NextNumber(8, 13), 3.5),
			pick(rng, DEEP_CRAG)
		)
	end
	local stone = ball(f, "LiftStone", Vector3.new(kx, -66, kz), Vector3.one * 5, LIFT_STONE)
	stone.CastShadow = false
	local glow = Instance.new("PointLight")
	glow.Range, glow.Brightness, glow.Color = 30, 1.2, LIFT_STONE.color
	glow.Parent = stone
	for k = 0, 2 do
		local angle = k * 2 * math.pi / 3
		local a = Vector3.new(kx + math.cos(angle) * 6, -57, kz + math.sin(angle) * 6)
		rod(f, "LiftChain", a, Vector3.new(kx, -64, kz), 0.3, MapKit.IRON)
	end
end

-- The island's propellers: brass outriggers out of the rock under the edge, each with a nacelle and a rotor turning
-- under it, and a strut back to the rock.
local function outriggers(parent: Instance)
	local f = folder(parent, "Outriggers")
	-- { root on the island's edge, the way out }.
	for i, o in
		{
			{ Vector3.new(68, -3, -40), Vector3.xAxis },
			{ Vector3.new(68, -3, 42), Vector3.xAxis },
			{ Vector3.new(10, -3, -52), -Vector3.zAxis },
			{ Vector3.new(-36, -3, -40), -Vector3.xAxis },
			{ Vector3.new(-14, -3, 52), Vector3.zAxis },
		}
	do
		local root, out = o[1], o[2]
		local tip = root + out * 14
		rod(f, "Arm", root, tip, 1.2, MapKit.IRON)
		rod(
			f,
			"Strut",
			root - out * 2 + Vector3.new(0, -6, 0),
			tip - out * 1.2 + Vector3.new(0, -1.4, 0),
			0.7,
			MapKit.IRON
		)
		rod(f, "Nacelle", tip + Vector3.new(0, 0.6, 0), tip + Vector3.new(0, -2.6, 0), 2.6, BRASS)
		rod(f, "NacelleBand", tip + Vector3.new(0, -0.2, 0), tip + Vector3.new(0, -0.8, 0), 2.9, MapKit.IRON)
		local hub = CFrame.new(tip + Vector3.new(0, -3.3, 0)) * CFrame.Angles(math.pi / 2, 0, 0)
		propeller(f, "Rotor", hub, 6, 3, if i % 2 == 0 then -7 else 7)
	end
end

-- Pits past every edge enemies walk, so a knock carries them off into the clouds (no invisible walls): the drop
-- beside the Ledge, both sides of the rope bridge, and round the Dock's outer edges (its south side is the Ledge's
-- drop). Marker volumes only; the walk grid stretches over them (MapService.getWalk).
local function drops(model: Model)
	local function drop(name: string, x0: number, z0: number, x1: number, z1: number)
		MapKit.marker(
			model,
			name,
			Vector3.new((x0 + x1) / 2, -22, (z0 + z1) / 2),
			Vector3.new(x1 - x0, 36, z1 - z0),
			{ "TumblePit" }
		)
	end
	drop("LedgeDrop", rect(0, 6, 8, 17))
	local bx0, bz0, bx1, bz1 = rect(5, 1, 8, 1)
	drop("BridgeDropNorth", bx0, bz0, bx1, bz1)
	bx0, bz0, bx1, bz1 = rect(5, 5, 8, 5)
	drop("BridgeDropSouth", bx0, bz0, bx1, bz1)
	local dx0, dz0 = rect(0, 6, 8, 17)
	local nx0, nz0, nx1, nz1 = rect(0, 0, 8, 0)
	-- West of the Dock and the Ledge's drop, and north of the Dock (over row 0's open sky).
	drop("DockDropWest", dx0 - DOCK_DROP, dz0, dx0, NORTH)
	drop("DockDropNorth", nx0 - DOCK_DROP, nz0, nx1, nz1 + DOCK_DROP)
end

-- The cliffs: rock layers up each face to the wall grids' top (flat), and above it an overhang of rock under a
-- grassy lip.
local function cliffFaces(parent: Instance, rng: Random)
	local f = folder(parent, "CliffFaces")
	local function at(face: CliffFace, u: number, y: number, outward: number): Vector3
		local w = face.v + face.out * outward
		return if face.along == "X" then Vector3.new(u, y, w) else Vector3.new(w, y, u)
	end
	local function slab(
		face: CliffFace,
		name: string,
		u0: number,
		u1: number,
		y0: number,
		y1: number,
		i0: number,
		i1: number,
		style: MapKit.Look
	)
		-- i0..i1: how far out from the face (negative: into the rock).
		local a, b = at(face, u0, y0, i0), at(face, u1, y1, i1)
		decor(f, name, math.min(a.X, b.X), y0, math.min(a.Z, b.Z), math.max(a.X, b.X), y1, math.max(a.Z, b.Z), style)
	end
	for faceIndex, face in CLIFF_FACES do
		-- Layers from the floor to just over the grid's top, each in runs whose edges wander a little, alternately
		-- 0.08 and 0.18 proud so each layer's edge shows as a small ledge. No more than 0.2: BuildRules.blockDecor
		-- leaves a cell free while dressing reaches under 0.2 into it, so the floor cells at the cliff's foot stay
		-- free.
		local faceTop = face.top or math.huge
		for k = 1, #STRATA - 1 do
			if STRATA[k] >= faceTop then
				break
			end
			-- Short of the face's ends, so runs on faces meeting at a corner never touch, and by a little more each
			-- layer, so the layers' ends never share a plane.
			local u0, u1 = face.u0 + 0.15 + k * 0.04, face.u1 - 0.15 - k * 0.04
			local u = u0
			while u < u1 - 0.01 do
				local stop = math.min(u + rng:NextNumber(10, 24), u1)
				if u1 - stop < 4 then
					stop = u1
				end
				local y0 = if k == 1 then 0 else STRATA[k] + rng:NextNumber(-0.35, 0.35)
				local y1 = math.min(STRATA[k + 1] + rng:NextNumber(-0.35, 0.35), faceTop)
				local proud = if k % 2 == 0 then 0.18 else 0.08
				slab(face, "Strata", u, stop, y0, y1, -0.01, proud, STRATA_LOOKS[(k - 1) % #STRATA_LOOKS + 1])
				u = stop
			end
		end
		if face.lip then
			-- Heights, reaches and depths stepped rather than drawn, so no two pieces that overlap (neighbours, or two
			-- faces' pieces at a corner) share a plane: each face's heights in a band of their own, each piece's step
			-- off its neighbour's.
			local band = (faceIndex - 1) * 0.06
			local u, n = face.u0 + 0.3, 0
			while u < face.u1 - 1 do
				n += 1
				local stop = math.min(u + rng:NextNumber(5, 9), face.u1 - 0.3)
				local reach = 0.6 + (n % 5) * 0.35
				local lift = band + (n % 3) * 0.02
				local top = 20.12 + lift
				slab(face, "Overhang", u, stop, top - 2.6, top, -1.5, reach, pick(rng, CRAG))
				local grass = 21.25 + lift
				local back = -1.7 - (n % 3) * 0.25
				-- From just under its rock's top, so no gap shows between them.
				slab(face, "OverhangGrass", u - 0.15, stop + 0.15, top - 0.1, grass, back, reach + 0.3, MOSS)
				u = stop
			end
		end
	end
end

-- The Dock: boulders on the rock's corners, a lantern, crates, mooring bollards; the rope bridge's posts, sagging
-- ropes and plank seams, and a gear arch where it meets the island; the airship moored off the Dock's north edge.
local function dressDock(parent: Instance)
	for i, cell in { { 0, 1 }, { 4, 1 }, { 0, 5 }, { 4, 5 } } do
		local x, z = middle(cell[1], cell[2])
		local cx, cz = if cell[1] == 0 then x - 1 else x + 1, if cell[2] == 1 then z + 1 else z - 1
		ball(parent, "Boulder", Vector3.new(cx, 0.4, cz), Vector3.one * (2.6 + i % 2 * 0.8), DARK_ROCK)
	end
	local lx, lz = middle(0, 3)
	lanternPost(parent, lx - 1, 0, lz, 5)
	decor(parent, "Crate", -71.5, 0, 35.5, -69.5, 2, 37.5, CRATE)
	piece(parent, "Crate", CFrame.new(-70.4, 2.75, 36.6) * CFrame.Angles(0, 0.35, 0), Vector3.one * 1.5, CRATE)
	local bollards = { Vector3.new(-68, 0, 50.6), Vector3.new(-56, 0, 50.6) }
	for _, b in bollards do
		rod(parent, "Bollard", b, b + Vector3.new(0, 1.4, 0), 1.2, MapKit.IRON)
		ball(parent, "BollardCap", b + Vector3.new(0, 1.5, 0), Vector3.one * 1.3, MapKit.IRON)
	end

	local bx0, bz0, bx1, bz1 = rect(5, 2, 8, 4)
	for _, z in { bz1 + 0.5, bz0 - 0.5 } do
		decor(parent, "BridgePost", bx0 + 0.3 - 0.3, -1, z - 0.3, bx0 + 0.3 + 0.3, 4.2, z + 0.3, BEAM)
		-- The island end's post rises into the arch.
		decor(parent, "ArchPost", bx1 - 0.5, -1, z - 0.3, bx1 - 0.1, 15.5, z + 0.3, BEAM)
		for _, y in { 1.8, 3.4 } do
			local a, b = Vector3.new(bx0 + 0.6, y, z), Vector3.new(bx1 - 0.9, y, z)
			local sag = (a + b) / 2 - Vector3.new(0, 0.7, 0)
			rod(parent, "BridgeRope", a, sag, 0.2, ROPE)
			rod(parent, "BridgeRope", sag, b, 0.2, ROPE)
		end
	end
	for x = bx0 + 1, bx1 - 1, 2 do
		decor(parent, "BridgePlank", x - 0.06, 0, bz0 + 0.2, x + 0.06, 0.08, bz1 - 0.2, BEAM)
	end
	-- High enough that a boss walks under it.
	decor(parent, "ArchBeam", bx1 - 0.6, 15, bz0 - 1, bx1, 16, bz1 + 1, BEAM)
	local archGear = Vector3.new(bx1 - 1, 15.5, (bz0 + bz1) / 2)
	gear(parent, "ArchGear", CFrame.lookAt(archGear, archGear - Vector3.xAxis), 1.7, 0.4, 0.8)

	-- The airship: a red canvas envelope (a capsule) with a cream band and tail fins, a gondola under it with a
	-- propeller astern, moored to the Dock's bollards.
	local ship = folder(parent, "Airship")
	local e = Vector3.new(-62, 26, 92)
	local along = CFrame.new(e) -- the envelope runs along X
	piece(ship, "Envelope", along, Vector3.new(24, 11, 11), CANVAS, Enum.PartType.Cylinder)
	ball(ship, "EnvelopeNose", e + Vector3.new(12, 0, 0), Vector3.one * 11, CANVAS)
	ball(ship, "EnvelopeTail", e + Vector3.new(-12, 0, 0), Vector3.one * 11, CANVAS)
	for _, x in { 0 } do
		piece(
			ship,
			"EnvelopeBand",
			CFrame.new(e + Vector3.new(x, 0, 0)),
			Vector3.new(1.4, 11.3, 11.3),
			CANVAS_BAND,
			Enum.PartType.Cylinder
		)
	end
	piece(ship, "Fin", CFrame.new(e + Vector3.new(-16.5, 6, 0)), Vector3.new(4, 4, 0.3), CANVAS_BAND)
	piece(ship, "Fin", CFrame.new(e + Vector3.new(-16.5, -6, 0)), Vector3.new(4, 4, 0.3), CANVAS_BAND)
	piece(ship, "Fin", CFrame.new(e + Vector3.new(-16.5, 0, 6)), Vector3.new(4, 0.3, 4), CANVAS_BAND)
	piece(ship, "Fin", CFrame.new(e + Vector3.new(-16.5, 0, -6)), Vector3.new(4, 0.3, 4), CANVAS_BAND)
	local g = e + Vector3.new(0, -9.5, 0)
	decor(ship, "Gondola", g.X - 5.5, g.Y - 1.5, g.Z - 2.25, g.X + 5.5, g.Y + 1.5, g.Z + 2.25, PLANKS)
	decor(ship, "GondolaRim", g.X - 5.7, g.Y + 1.5, g.Z - 2.45, g.X + 5.7, g.Y + 1.8, g.Z + 2.45, BRASS)
	for _, x in { -3, 0, 3 } do
		for _, s in { -1, 1 } do
			local z = g.Z + s * 2.25
			decor(
				ship,
				"GondolaWindow",
				g.X + x - 0.8,
				g.Y - 0.4,
				math.min(z, z + s * 0.1),
				g.X + x + 0.8,
				g.Y + 0.8,
				math.max(z, z + s * 0.1),
				WINDOW
			)
		end
	end
	for _, x in { -4.5, 4.5 } do
		for _, z in { -1.8, 1.8 } do
			rod(ship, "Rigging", g + Vector3.new(x, 1.8, z), e + Vector3.new(x * 1.1, -4.5, z * 1.6), 0.15, ROPE)
		end
	end
	local stern = g + Vector3.new(-5.5, 0, 0)
	rod(ship, "PropShaft", stern, stern - Vector3.new(1.2, 0, 0), 0.6, MapKit.IRON)
	propeller(
		ship,
		"AirshipProp",
		CFrame.lookAt(stern - Vector3.new(1.4, 0, 0), stern - Vector3.new(3, 0, 0)),
		2.6,
		3,
		9
	)
	for i, b in bollards do
		local x = if i == 1 then e.X - 6 else e.X + 6
		rod(ship, "MooringRope", b + Vector3.new(0, 1.3, 0), Vector3.new(x, e.Y - 4.9, e.Z - 2), 0.25, ROPE)
	end
end

-- The Hall: beams and hanging lanterns inside; outside a copper roof with a brass ridge, two smokestacks, a gear on
-- its west gable, buttresses, a pipe and meshing gears on its south wall, buttresses on its west wall.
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
	local ry0, rz0, rz1 = HALL + 1, sz0 - 0.5, z1
	gable(parent, "HallRoof", x0 - 1, rz0, x1 + 1, rz1, ry0, 7, "X", COPPER)
	local ridgeZ = (rz0 + rz1) / 2
	rod(parent, "HallRidge", Vector3.new(x0 - 1.2, ry0 + 7, ridgeZ), Vector3.new(x1 + 1.2, ry0 + 7, ridgeZ), 0.8, BRASS)
	decor(parent, "Fascia", x0 - 0.4, HALL_ROOF, z0, x0, HALL + 1, z1, BEAM)
	-- And over the exit (cols 21-24), where no wall closes the gap under the roof's north edge.
	decor(parent, "FasciaExit", WEST + 21 * CELL, HALL_ROOF, z1, x1, HALL + 1, z1 + 0.4, BEAM)
	-- Smokestacks on the south slope.
	for _, x in { -6, 16 } do
		local stack = rod(parent, "Smokestack", Vector3.new(x, 21, -50), Vector3.new(x, 33, -50), 3.2, SOOT_BRICK)
		for _, y in { 30, 32.6 } do
			rod(parent, "StackBand", Vector3.new(x, y - 0.3, -50), Vector3.new(x, y + 0.3, -50), 3.6, BRASS)
		end
		-- The stack's X runs up: its top is +X.
		smoke(stack, Vector3.new(6.2, 0, 0), 2.2)
	end
	gear(
		parent,
		"GableGear",
		CFrame.lookAt(Vector3.new(x0 - 1.6, 22.6, ridgeZ), Vector3.new(x0 - 10, 22.6, ridgeZ)),
		2.6,
		0.6,
		0.5
	)

	-- The south wall's outer face (z = -56) and the west wall's (x = -40).
	local south = NORTH - 28 * CELL
	local westWall = WEST + 8 * CELL
	for _, x in { -34, -24, 16, 26 } do
		decor(parent, "Buttress", x - 0.8, 0, south - 1.4, x + 0.8, 14, south, MASONRY_CAP)
		decor(parent, "ButtressCap", x - 1, 14, south - 1.6, x + 1, 14.3, south, STONE_CAP)
	end
	for _, z in { -48, -36, -24 } do
		decor(parent, "Buttress", westWall - 1.4, 0, z - 0.8, westWall, 14, z + 0.8, MASONRY_CAP)
		decor(parent, "ButtressCap", westWall - 1.6, 14, z - 1, westWall, 14.3, z + 1, STONE_CAP)
	end
	rod(parent, "WallPipe", Vector3.new(westWall + 2, 17, south - 0.7), Vector3.new(30, 17, south - 0.7), 0.8, BRASS)
	for _, x in { -30, 22 } do
		rod(parent, "WallPipe", Vector3.new(x, 17, south - 0.7), Vector3.new(x, 0.5, south - 0.7), 0.8, BRASS)
	end
	local big = Vector3.new(-4, 9, south - 0.6)
	gear(parent, "WallGear", CFrame.lookAt(big, big - Vector3.zAxis), 4.5, 0.6, 0.35)
	local small = big + Vector3.new(7.4 * math.cos(math.rad(35)), 7.4 * math.sin(math.rad(35)) - 0.2, -0.3)
	gear(parent, "WallGear", CFrame.lookAt(small, small - Vector3.zAxis), 2, 0.6, -0.8)
end

-- The Tinker's workshop: a stone plinth, a timber frame over its plaster, portholes, a blue slate roof with a
-- smoking chimney and a weathervane, a turning gear over the door, flower beds, crates and a barrel by the door.
local function dressWorkshop(parent: Instance, rng: Random)
	local x0, z0, x1, z1 = rect(26, 1, 31, 5)
	gable(parent, "WorkshopRoof", x0 - 1, z0 - 1, x1 + 1, z1 + 1, WORKSHOP, 7, "X", ROOF)
	local chimney = decor(parent, "Chimney", x1 - 6, WORKSHOP + 2, z1 - 6, x1 - 4, WORKSHOP + 9, z1 - 4, STONE)
	smoke(chimney, Vector3.new(0, 3.6, 0), 1.4)
	local mx = (x0 + x1) / 2
	decor(parent, "Door", mx - 2, 0, z0 - 0.2, mx + 2, 7, z0, BEAM)
	for _, x in { x0 + 4, x1 - 4 } do
		decor(parent, "Window", x - 1.5, 3.5, z0 - 0.1, x + 1.5, 7, z0, WINDOW)
		decor(parent, "WindowSill", x - 1.8, 3.2, z0 - 0.3, x + 1.8, 3.5, z0, BEAM)
	end
	-- The plinth: the front split round the door, the back full length, the sides between them.
	decor(parent, "Plinth", x0 - 0.3, 0, z0 - 0.3, mx - 2.2, 1.6, z0, STONE_CAP)
	decor(parent, "Plinth", mx + 2.2, 0, z0 - 0.3, x1 + 0.3, 1.6, z0, STONE_CAP)
	decor(parent, "Plinth", x0 - 0.3, 0, z1, x1 + 0.3, 1.6, z1 + 0.3, STONE_CAP)
	decor(parent, "Plinth", x0 - 0.3, 0, z0, x0, 1.6, z1, STONE_CAP)
	decor(parent, "Plinth", x1, 0, z0, x1 + 0.3, 1.6, z1, STONE_CAP)
	-- The timber frame: posts clear of the door and windows, a rail over them, posts up the sides and a rail along
	-- each side.
	for _, x in { x0 + 0.4, x0 + 8, x1 - 8, x1 - 0.4 } do
		decor(parent, "FramePost", x - 0.4, 1.6, z0 - 0.3, x + 0.4, WORKSHOP - 0.2, z0, BEAM)
	end
	decor(parent, "FrameRail", x0 + 0.6, 7.6, z0 - 0.2, x1 - 0.6, 8.2, z0, BEAM)
	for _, x in { x0, x1 } do
		local s = if x == x0 then -1 else 1
		local fx0, fx1 = math.min(x, x + s * 0.3), math.max(x, x + s * 0.3)
		for _, z in { z0 + 6, z1 - 6 } do
			decor(parent, "FramePost", fx0, 1.6, z - 0.4, fx1, WORKSHOP - 0.2, z + 0.4, BEAM)
		end
		local rx0, rx1 = math.min(x, x + s * 0.2), math.max(x, x + s * 0.2)
		decor(parent, "FrameRail", rx0, 7.6, z0 + 0.4, rx1, 8.2, z1 - 0.4, BEAM)
		-- A porthole: brass ring, glass a hair in front of it.
		local rz = (z0 + z1) / 2
		piece(
			parent,
			"PortholeRing",
			CFrame.new(x + s * 0.05, 10.6, rz),
			Vector3.new(0.1, 3.4, 3.4),
			BRASS,
			Enum.PartType.Cylinder
		)
		piece(
			parent,
			"Porthole",
			CFrame.new(x + s * 0.15, 10.6, rz),
			Vector3.new(0.1, 2.6, 2.6),
			WINDOW,
			Enum.PartType.Cylinder
		)
	end
	-- The gear over the door, turning.
	gear(parent, "DoorGear", CFrame.lookAt(Vector3.new(mx, 11.1, z0 - 0.5), Vector3.new(mx, 11.1, z0 - 5)), 2, 0.5, 0.6)
	-- The weathervane on the ridge's east end.
	local vane = Vector3.new(x1 - 4, WORKSHOP + 7, (z0 + z1) / 2)
	rod(parent, "VanePost", vane - Vector3.new(0, 0.4, 0), vane + Vector3.new(0, 3, 0), 0.25, MapKit.IRON)
	local spin = MapKit.spinner(
		parent,
		"Weathervane",
		CFrame.new(vane + Vector3.new(0, 3, 0)) * CFrame.Angles(math.pi / 2, 0, 0),
		0.5
	)
	rod(spin, "VaneArrow", vane + Vector3.new(-2, 3, 0), vane + Vector3.new(2, 3, 0), 0.2, BRASS)
	piece(spin, "VaneTail", CFrame.new(vane + Vector3.new(-1.6, 3, 0)), Vector3.new(1, 1.2, 0.1), BRASS)
	piece(
		spin,
		"VaneHead",
		CFrame.new(vane + Vector3.new(2.1, 3, 0)) * CFrame.Angles(0, 0, math.pi / 4),
		Vector3.new(0.6, 0.6, 0.15),
		BRASS
	)
	-- Flower beds under the windows; crates and a barrel either side of the door.
	for _, x in { x0 + 4, x1 - 4 } do
		decor(parent, "FlowerBed", x - 2, 0, z0 - 1.9, x + 2, 0.6, z0 - 0.4, BEAM)
		for k = 0, 4 do
			ball(
				parent,
				"Flower",
				Vector3.new(x - 1.6 + k * 0.8, 0.95, z0 - 1.15 + rng:NextNumber(-0.3, 0.3)),
				Vector3.one * 0.8,
				pick(rng, FLOWERS)
			)
		end
	end
	decor(parent, "Crate", mx - 4.8, 0, z0 - 2.5, mx - 2.8, 2, z0 - 0.5, CRATE)
	piece(parent, "Crate", CFrame.new(mx - 3.8, 2.75, z0 - 1.5) * CFrame.Angles(0, 0.35, 0), Vector3.one * 1.5, CRATE)
	rod(parent, "Barrel", Vector3.new(mx + 4, 0, z0 - 1.6), Vector3.new(mx + 4, 2.4, z0 - 1.6), 1.8, CRATE)
	rod(parent, "BarrelHoop", Vector3.new(mx + 4, 0.5, z0 - 1.6), Vector3.new(mx + 4, 0.8, z0 - 1.6), 1.9, MapKit.IRON)
	rod(parent, "BarrelHoop", Vector3.new(mx + 4, 1.6, z0 - 1.6), Vector3.new(mx + 4, 1.9, z0 - 1.6), 1.9, MapKit.IRON)
end

-- The garden (players only): trees, a fence along its outer edges, a steam engine with a flywheel, a balloon
-- tethered over its east end.
local function dressGarden(parent: Instance)
	for i, cell in { { 23, 2 }, { 24, 5 }, { 34, 2 }, { 33, 6 } } do
		local x, z = middle(cell[1], cell[2])
		tree(parent, x, 0, z, 1 + i % 2 * 0.2)
	end
	local fence = folder(parent, "Fence")
	local gx0 = WEST + 22 * CELL
	local east, north = WEST + 36 * CELL - 0.6, NORTH - 0.6
	local south = NORTH - 7 * CELL + 0.6
	for x = gx0 + 1.5, east, 4 do
		decor(fence, "FencePost", x - 0.25, 0, north - 0.25, x + 0.25, 3, north + 0.25, BEAM)
	end
	for z = south, north - 1, 4 do
		decor(fence, "FencePost", east - 0.25, 0, z - 0.25, east + 0.25, 3, z + 0.25, BEAM)
	end
	decor(fence, "FencePost", east - 0.25, 0, north - 0.25, east + 0.25, 3, north + 0.25, BEAM)
	for _, y in { 1.2, 2.4 } do
		rod(fence, "FenceRail", Vector3.new(gx0 + 1.5, y, north), Vector3.new(east, y, north), 0.25, BEAM)
		rod(fence, "FenceRail", Vector3.new(east, y, south), Vector3.new(east, y, north), 0.25, BEAM)
	end
	-- Solid, like the yard's railing: a fence players walk through would be no fence (they can hop it).
	for _, p in fence:GetDescendants() do
		if p:IsA("BasePart") then
			SeeOnly.solid(p)
		end
	end

	-- The steam engine: an iron bed, a brass boiler, a chimney and a flywheel on a pedestal.
	local ex, ez = 22, 38
	decor(parent, "EngineBed", ex - 3.5, 0, ez - 1.5, ex + 3.5, 1.2, ez + 1.5, MapKit.IRON)
	rod(parent, "EngineBoiler", Vector3.new(ex - 3.2, 2.6, ez), Vector3.new(ex + 1.3, 2.6, ez), 2.6, BRASS)
	rod(parent, "EngineChimney", Vector3.new(ex - 2.4, 3.5, ez), Vector3.new(ex - 2.4, 7, ez), 0.9, MapKit.IRON)
	decor(parent, "EnginePedestal", ex + 2, 1.2, ez + 0.5, ex + 2.8, 4.4, ez + 1, MapKit.IRON)
	local wheel = Vector3.new(ex + 2.4, 4.4, ez)
	gear(parent, "Flywheel", CFrame.lookAt(wheel, wheel + Vector3.zAxis), 2.2, 0.5, 2)

	-- The balloon: a red envelope with a cream belt, a basket, rigging and a tether to a stake.
	local b = Vector3.new(64, 32, 40)
	ball(parent, "Balloon", b, Vector3.one * 10, CANVAS)
	ball(parent, "BalloonCrown", b + Vector3.new(0, 4.6, 0), Vector3.one * 2.4, CANVAS_BAND)
	rod(parent, "BalloonBelt", b - Vector3.new(0, 0.4, 0), b + Vector3.new(0, 0.4, 0), 10.3, CANVAS_BAND)
	local basket = b - Vector3.new(0, 7.8, 0)
	decor(
		parent,
		"Basket",
		basket.X - 1.5,
		basket.Y - 1.2,
		basket.Z - 1.5,
		basket.X + 1.5,
		basket.Y + 1.2,
		basket.Z + 1.5,
		CRATE
	)
	for _, dx in { -1.3, 1.3 } do
		for _, dz in { -1.3, 1.3 } do
			rod(
				parent,
				"BalloonRope",
				basket + Vector3.new(dx, 1.2, dz),
				b + Vector3.new(dx * 1.4, -4.2, dz * 1.4),
				0.15,
				ROPE
			)
		end
	end
	rod(parent, "Tether", basket - Vector3.new(0, 1.2, 0), Vector3.new(b.X, 0.8, b.Z), 0.2, ROPE)
	rod(parent, "Stake", Vector3.new(b.X, 0, b.Z), Vector3.new(b.X, 0.8, b.Z), 0.6, MapKit.IRON)
end

-- The low walls: a brass pipe along each top toward its outer side, flanged every 8 studs, lanterns as before.
-- The yard's railing (dressFence) has its own.
local function dressWalls(parent: Instance)
	local f = folder(parent, "WallPipes")
	local y = LOW_WALL + 1.35
	-- { c0, r0, c1, r1, way out (x, z) }
	for _, run in
		{
			{ 9, 0, 21, 0, 0, 1 },
			{ 21, 1, 21, 5, 1, 0 },
		}
	do
		local x0, z0, x1, z1 = rect(run[1], run[2], run[3], run[4])
		local ox, oz = run[5], run[6]
		local a, b
		if ox ~= 0 then
			local x = (x0 + x1) / 2 + ox * 0.8
			a, b = Vector3.new(x, y, z0 + 0.5), Vector3.new(x, y, z1 - 0.5)
		else
			local z = (z0 + z1) / 2 + oz * 0.8
			a, b = Vector3.new(x0 + 0.5, y, z), Vector3.new(x1 - 0.5, y, z)
		end
		rod(f, "WallPipe", a, b, 0.7, BRASS)
		local dir = (b - a).Unit
		local length = (b - a).Magnitude
		for t = 4, length - 2, 8 do
			local p = a + dir * t
			rod(f, "PipeFlange", p - dir * 0.2, p + dir * 0.2, 1, MapKit.IRON)
		end
		ball(f, "PipeEnd", a, Vector3.one * 0.9, MapKit.IRON)
		ball(f, "PipeEnd", b, Vector3.one * 0.9, MapKit.IRON)
	end
	for _, cell in { { 12, 0 }, { 18, 0 } } do
		local x, z = middle(cell[1], cell[2])
		lanternPost(parent, x, LOW_WALL + 1, z, 2)
	end
end

-- On the cliff tops: trees, grassy mounds and rocks, the windmill on the west cliff and the boiler on the east one,
-- piped together over the gorge.
local function dressCliffTops(parent: Instance, rng: Random)
	local top = CLIFF + 1
	for i, cell in { { 14, 9 }, { 15, 15 }, { 22, 8 }, { 23, 13 }, { 15, 20 }, { 24, 15 } } do
		local x, z = middle(cell[1], cell[2])
		tree(parent, x, top, z, 0.8 + i % 2 * 0.15)
	end
	for _, spot in
		{
			Vector2.new(-15, 24),
			Vector2.new(-10, -10),
			Vector2.new(-14, -20),
			Vector2.new(-12, -27),
			Vector2.new(22, 26),
			Vector2.new(18, -2),
		}
	do
		local size = rng:NextNumber(5, 8)
		ball(
			parent,
			"Mound",
			Vector3.new(spot.X, top - size / 2 + rng:NextNumber(0.8, 1.4), spot.Y),
			Vector3.one * size,
			MOSS
		)
		piece(
			parent,
			"Rock",
			CFrame.new(spot.X + rng:NextNumber(-3, 3), top + 0.4, spot.Y + rng:NextNumber(-3, 3))
				* CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, math.pi), rng:NextNumber(-0.3, 0.3)),
			Vector3.new(rng:NextNumber(1.5, 2.8), rng:NextNumber(1.2, 2), rng:NextNumber(1.5, 2.6)),
			pick(rng, CRAG)
		)
	end

	-- The windmill: four legs braced crosswise, a deck, a housing and four sails facing the Ledge.
	local w = Vector3.new(-12, top, 4)
	local deck = w.Y + 12
	for _, c in { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } } do
		rod(
			parent,
			"MillLeg",
			w + Vector3.new(c[1] * 2.6, 0, c[2] * 2.6),
			Vector3.new(w.X + c[1] * 1.1, deck, w.Z + c[2] * 1.1),
			0.5,
			BEAM
		)
	end
	for _, s in { -1, 1 } do
		rod(
			parent,
			"MillBrace",
			w + Vector3.new(-2.4, 0.5, s * 2.3),
			Vector3.new(w.X + 1.3, deck - 1, w.Z + s * 1.4),
			0.3,
			BEAM
		)
		rod(
			parent,
			"MillBrace",
			w + Vector3.new(s * 2.3, 0.5, -2.4),
			Vector3.new(w.X + s * 1.4, deck - 1, w.Z + 1.3),
			0.3,
			BEAM
		)
	end
	decor(parent, "MillDeck", w.X - 1.8, deck, w.Z - 1.8, w.X + 1.8, deck + 0.5, w.Z + 1.8, PLANKS)
	decor(parent, "MillHousing", w.X - 2, deck + 0.5, w.Z - 1, w.X + 2, deck + 2.5, w.Z + 1, BRASS)
	piece(parent, "MillTail", CFrame.new(w.X + 3.4, deck + 1.8, w.Z), Vector3.new(3, 2, 0.15), PROP_WOOD)
	local hub = Vector3.new(w.X - 2.4, deck + 1.5, w.Z)
	propeller(parent, "MillSails", CFrame.lookAt(hub, hub - Vector3.xAxis), 6.5, 4, 1.2)

	-- The boiler: a brass tank with a domed top and bands, a stack letting off steam, a gauge.
	local bx, bz = 20, 14
	rod(parent, "BoilerTank", Vector3.new(bx, top, bz), Vector3.new(bx, top + 7, bz), 6, BRASS)
	ball(parent, "BoilerDome", Vector3.new(bx, top + 7, bz), Vector3.one * 6, BRASS)
	for _, y in { 1.5, 5.5 } do
		rod(
			parent,
			"BoilerBand",
			Vector3.new(bx, top + y - 0.25, bz),
			Vector3.new(bx, top + y + 0.25, bz),
			6.3,
			MapKit.IRON
		)
	end
	local steam = rod(
		parent,
		"BoilerStack",
		Vector3.new(bx + 1, top + 9, bz),
		Vector3.new(bx + 1, top + 12, bz),
		0.9,
		MapKit.IRON
	)
	smoke(steam, Vector3.new(1.6, 0, 0), 1)
	piece(
		parent,
		"Gauge",
		CFrame.new(bx - 3.1, top + 4, bz),
		Vector3.new(0.3, 1.6, 1.6),
		PLASTER,
		Enum.PartType.Cylinder
	)
	-- The pipe: off the tank, over the gorge high above the lane, down onto the windmill's cliff.
	local pipeY = top + 5
	local route = {
		Vector3.new(bx - 3, pipeY, bz),
		Vector3.new(-7, pipeY, bz),
		Vector3.new(-7, pipeY, w.Z + 3),
		Vector3.new(-7, top, w.Z + 3),
	}
	for i = 1, #route - 1 do
		rod(parent, "SteamPipe", route[i], route[i + 1], 0.8, BRASS)
		ball(parent, "PipeJoint", route[i + 1], Vector3.one * 1.1, MapKit.IRON)
	end
end

-- The railing round the yard's east, south and north edges: stone posts with a brass top rail and an iron mid rail,
-- all solid (players can hop it; knocked enemies bounce off the ledge's edge right behind it), standing in the ledge
-- clear of the yard's cells (FlowField closes cells a solid part overlaps). The north side has the garden's gate
-- (cols 28-29), a lantern on each gate post; lanterns on four more posts.
local function dressFence(parent: Instance)
	local f = folder(parent, "YardFence")
	local x, z, n = WEST + 35 * CELL + 0.8, NORTH - 27 * CELL - 0.8, NORTH - 8 * CELL + 0.8
	local function line(a: Vector3, b: Vector3, lamps: { number }, last: boolean)
		local steps = math.round((b - a).Magnitude / 4)
		for k = 0, if last then steps else steps - 1 do
			local at = a:Lerp(b, k / steps)
			box(f, "FencePost", at.X - 0.5, 0, at.Z - 0.5, at.X + 0.5, 3.6, at.Z + 0.5, STONE_CAP)
			if table.find(lamps, k) then
				lanternPost(f, at.X, 3.6, at.Z, 0.4)
			else
				decor(f, "PostCap", at.X - 0.65, 3.6, at.Z - 0.65, at.X + 0.65, 3.9, at.Z + 0.65, MASONRY_CAP)
			end
		end
		local top = rod(f, "FenceRail", a + Vector3.new(0, 3.2, 0), b + Vector3.new(0, 3.2, 0), 0.5, BRASS)
		local mid = rod(f, "FenceRail", a + Vector3.new(0, 1.7, 0), b + Vector3.new(0, 1.7, 0), 0.35, MapKit.IRON)
		for _, r in { top, mid } do
			SeeOnly.solid(r)
		end
	end
	-- East: corner to corner; south: from the Hall's east wall to the corner; north: from the east cliff to the
	-- gate, and from the gate to the corner.
	line(Vector3.new(x, 0, n), Vector3.new(x, 0, z), { 5, 13 }, true)
	line(Vector3.new(WEST + 26 * CELL + 0.6, 0, z), Vector3.new(x, 0, z), { 2, 7 }, false)
	line(Vector3.new(WEST + 25 * CELL + 0.6, 0, n), Vector3.new(WEST + 28 * CELL - 0.6, 0, n), { 3 }, true)
	line(Vector3.new(WEST + 30 * CELL + 0.6, 0, n), Vector3.new(x, 0, n), { 0 }, false)
	-- The garden gate between the gate posts (0.9.53.0): the garden's cells are walls to knocked enemies, so the line
	-- they stop at shows. Two low picket leaves, shut and solid like the railing (players hop it); rails on the
	-- garden side, pickets on the yard side.
	local g0, g1 = WEST + 28 * CELL - 0.2, WEST + 30 * CELL + 0.2
	local mid = (g0 + g1) / 2
	for _, y in { 0.6, 1.9 } do
		SeeOnly.solid(decor(f, "GateRail", g0, y - 0.15, n + 0.05, g1, y + 0.15, n + 0.3, PROP_WOOD))
	end
	for _, leaf in { { g0 + 0.4, mid - 0.35 }, { mid + 0.35, g1 - 0.4 } } do
		local count = math.round((leaf[2] - leaf[1]) / 0.8)
		for k = 0, count do
			local px = leaf[1] + (leaf[2] - leaf[1]) * k / count
			local tall = if k == 0 or k == count then 2.6 else 2.3
			SeeOnly.solid(decor(f, "GatePicket", px - 0.22, 0.15, n - 0.15, px + 0.22, tall, n + 0.1, CRATE))
		end
	end
	decor(f, "GateLatch", mid - 0.5, 1.6, n - 0.3, mid + 0.5, 1.8, n - 0.15, MapKit.IRON)
end

local function build(model: Model)
	MapPlan.build(model, WEST, NORTH, ROWS, KEYS, ROOFS, HALL_ROOF_LOOK)
	local rng = Random.new(SEED)
	underside(model, rng)
	rims(model, rng)
	outriggers(model)
	drops(model)

	local dressing = folder(model, "Dressing")
	cliffFaces(dressing, rng)
	dressDock(dressing)
	dressHall(dressing)
	dressWorkshop(dressing, rng)
	dressGarden(dressing)
	dressWalls(dressing)
	dressFence(dressing)
	dressCliffTops(dressing, rng)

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
	-- since 0.9.40.0). Mouth: the Arrow Tower's, in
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
		-- The Barricade line across the Short-cut's foot (cols 17-20, row 15): four 1x1 pieces, on cell middles (the
		-- Barricade is 1x1 again since 0.9.44.4; corner spots left col 17 open).
		CutWest = Vector3.new(select(1, middle(17, 15)), 0.5, select(2, middle(17, 15))),
		CutEast = Vector3.new(select(1, middle(20, 15)), 0.5, select(2, middle(20, 15))),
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
