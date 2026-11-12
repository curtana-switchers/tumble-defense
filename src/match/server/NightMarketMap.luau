--!strict
-- Night Market (DESIGN: Maps), built in code when the match server starts (layout from the user's minimap, approved
-- 2026-11-10). A walled town at night, sloping down to the south, crammed with homes (user: like the first Night
-- Market's half-timbered houses).
-- The upper town (4 up): the North Street along the top wall, from the north gate's court (8 up, a ramp down) to the
-- east gate at its far end; the covered West Arcade down the west wall, with its Band from the west gate to the Main
-- Street; the Main Street down the middle; the East Street (covered) down the east wall. Each of the three (the
-- Arcade, the Main Street's wide stairs, the East Street) drops to the Lantern Plaza (0) in the south, where the Core
-- stands on a raised Stage reached only by its north ramp: the funnel, where every lane meets (DESIGN: Lanes and map
-- tiers). Two great lantern plinths flank the Stage; the shop stands behind the Core. Tumble Pits either side of the
-- foot of the Main Street's stairs (Claude's default until the user marks pits).
-- Homes: every house block (and the town beyond the wall) is cut into narrow lots of their own height, colour and
-- roof. Below a wall grid's top every front is flat dressing (under 0.6 off the wall, BuildRules.blockDecor), so each
-- wall still takes 2x2 traps; the upper storeys jut out over the open streets above it, as in a crowded old town.
-- Lanes: 1 north gate, 2 west gate (into the Band), 3 east gate (the North Street's east end).
-- x -84..100, z -100..100 (z +north). Layout: MapPlan, read the rows below as a top-down picture.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local MapKit = require(script.Parent.MapKit)
local MapPlan = require(script.Parent.MapPlan)

local ID = "NightMarket"
local WEST, NORTH = -84, 100
local CELL = Config.GRID_CELL_SIZE
local UPPER = 4 -- the upper town's streets
local COURT = 8 -- the north gate's court
local STAGE = 4 -- the Core's Stage
local CANOPY = UPPER + 16 -- the covered streets' ceilings
local WALL = UPPER + 24 -- the town wall
local HOUSE_TOP = UPPER + 16 -- the house blocks' tops: no wall grid reaches past them; the homes' upper storeys start here
local JETTY = 1.5 -- how far an upper storey juts over an open street
local CORE_Z = -70

local look = MapKit.look
local STREET = look("6E6A66", Enum.Material.Cobblestone)
local ARCADE = look("5A5450", Enum.Material.Slate)
local PLAZA = look("5E5A62", Enum.Material.Slate)
local COURT_LOOK = look("7A746C", Enum.Material.Cobblestone)
local STAGE_LOOK = look("B8A890", Enum.Material.Limestone)
local WALLS = look("6A645E", Enum.Material.Cobblestone)
local TRIM = look("4A4440", Enum.Material.Slate)
local BEAMS = look("5A4030", Enum.Material.WoodPlanks)
local WOOD = look("7A5A3C", Enum.Material.WoodPlanks)
local TIMBER = look("4A3426", Enum.Material.Wood)
local DOORS = look("3A281C", Enum.Material.Wood)
local CORD = look("2A2420", Enum.Material.Fabric)
local LIT = look("FFC870", Enum.Material.Neon)
local DARK = look("2A3040", Enum.Material.Glass)
local GOLD = look("E2B84A", Enum.Material.Metal)
local BREW = look("6AE86A", Enum.Material.Neon)
local FLAME = look("FFB347", Enum.Material.Neon)
local PLASTER = {
	look("C8B89A", Enum.Material.Plaster),
	look("B89A84", Enum.Material.Plaster),
	look("A8B0A0", Enum.Material.Plaster),
	look("C4A88C", Enum.Material.Plaster),
	look("9A8E9E", Enum.Material.Plaster),
	look("D2C6A8", Enum.Material.Plaster),
}
local ROOFS = {
	look("7A3A32", Enum.Material.Slate),
	look("3E5A5A", Enum.Material.Slate),
	look("5A4636", Enum.Material.Slate),
	look("4A3E5A", Enum.Material.Slate),
	look("6A5A3A", Enum.Material.Slate),
}
local CLOTH = {
	look("B83A3A", Enum.Material.Fabric),
	look("D8A040", Enum.Material.Fabric),
	look("3A7A8A", Enum.Material.Fabric),
	look("7A4A9A", Enum.Material.Fabric),
}
local LANTERNS = {
	look("FF7A4A", Enum.Material.Neon),
	look("FFC060", Enum.Material.Neon),
	look("FF5A6A", Enum.Material.Neon),
}
local GOODS = {
	look("E8803A", Enum.Material.SmoothPlastic),
	look("8AC84A", Enum.Material.SmoothPlastic),
	look("E8D04A", Enum.Material.SmoothPlastic),
	look("C84A6A", Enum.Material.SmoothPlastic),
}
local CORE = look("5AD8FF", Enum.Material.Neon)
local LIGHT = Color3.fromRGB(255, 190, 120)

local KEYS: { [string]: MapPlan.Key } = {
	["#"] = { kind = "Solid", top = WALL, look = WALLS, cap = TRIM, merlons = true },
	T = { kind = "Solid", top = HOUSE_TOP, look = PLASTER[5] }, -- the town beyond the wall (homes on it)
	d = { kind = "Solid", top = 24, look = WOOD }, -- a wooden loading deck outside the north wall
	h = { kind = "Solid", top = HOUSE_TOP, look = PLASTER[1] }, -- a house block (homes on it)
	P = { kind = "Solid", top = 14, look = WALLS, cap = TRIM }, -- a great lantern plinth beside the Stage
	g = { kind = "Floor", top = COURT, look = COURT_LOOK, cap = WALLS },
	u = { kind = "Floor", top = UPPER, look = STREET, cap = WALLS },
	a = { kind = "Floor", top = UPPER, look = ARCADE, cap = WALLS },
	p = { kind = "Floor", top = 0, look = PLAZA },
	s = { kind = "Floor", top = STAGE, look = STAGE_LOOK, cap = TRIM },
	r = { kind = "Ramp", top = 0, look = STREET },
	o = { kind = "Pit", top = 0 },
}

-- col 0         1         2         3         4
--     0123456789012345678901234567890123456789012345
local ROWS = {
	"TTTTTTTTTTTTTTT############TTTTTTTTTTTTTTTTTTT", -- 0
	"TTTTTTTTTTTTTTT#gggggggggg#TTTTTTTTTTTTTTTTTTT", -- 1
	"TTTTTTTTTTTTTTT#gggggggggg#TTTTTTTTTTTTTTTTTTT", -- 2
	"TTTTTTTTTTTTTTT#gggggggggg#TTTddddddddTTTTTTTT", -- 3
	"TTTTTTTTTTTTTTT#gggggggggg#TTTddddddddTTTTTTTT", -- 4
	"TTTTTTTTTTTTTTT#gggggggggg#TTTddddddddTTTTTTTT", -- 5
	"TTTTTTTTTTTTTTT#rrrrrrrrrr#TTTddddddddTTTTTTTT", -- 6
	"################rrrrrrrrrr####################", -- 7
	"#uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu#", -- 8
	"#uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu#", -- 9
	"#uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu#", -- 10
	"#uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu#", -- 11
	"#uuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuuu#", -- 12
	"#aaaaahhhhhhhhhhuuuuuuuuuuhhhhhhhhhhhuuuu#####", -- 13
	"#aaaaahhhhhhhhhhuuuuuuuuuuhhhhhhhhhhhuuuu#TTTT", -- 14
	"#aaaaahhhhhhhhhhuuuuuuuuuuhhhhhhhhhhhuuuu#TTTT", -- 15
	"#aaaaahhhhhhhhhhuuuuuuuuuuhhhhhhhhhhhuuuu#TTTT", -- 16
	"#aaaaahhhhhhhhhhuuuuuuuuuuhhhhhhhhhhhuuuu#TTTT", -- 17
	"#aaaaahhhhhhhhhhuuuuuuuuuuhhhhhhhhhhhuuuu#TTTT", -- 18
	"#aaaaahhhhhhhhhhuuuuuuuuuuhhhhhhhhhhhuuuu#TTTT", -- 19
	"#aaaaahhhhhhhhhhuuuuuuuuuuhhhhhhhhhhhuuuu#TTTT", -- 20
	"#aaaaaaaaaaaaaaauuuuuuuuuuhhhhhhhhhhhuuuu#TTTT", -- 21
	"#aaaaaaaaaaaaaaauuuuuuuuuuhhhhhhhhhhhuuuu#TTTT", -- 22
	"#aaaaaaaaaaaaaaauuuuuuuuuuhhhhhhhhhhhuuuu#TTTT", -- 23
	"#aaaaaaaaaaaaaaauuuuuuuuuuhhhhhhhhhhhuuuu#TTTT", -- 24
	"#aaaaahhhhhhhhuuuuuuuuuuuuhhhhhhhhhhhuuuu#TTTT", -- 25
	"#aaaaahhhhhhhhuuuuuuuuuuuuhhhhhhhhhhhuuuu#TTTT", -- 26
	"#aaaaahhhhhhhhuuuuuuuuuuuuhhhhhhhhhhhuuuu#TTTT", -- 27
	"#aaaaahhhhhhhhrrrrrrrrrrrrhhhhhhhhhhhuuuu#TTTT", -- 28
	"#aaaaahhhhhhhhrrrrrrrrrrrrhhhhhhhhhhhuuuu#TTTT", -- 29
	"#aaaaahhhhhhhhrrrrrrrrrrrrhhhhhhhhhhhuuuu#TTTT", -- 30
	"#aaaaahhhhhhhhooppppppppoohhhhhhhhhhhuuuu#TTTT", -- 31
	"#aaaaahhhhhhhhooppppppppoohhhhhhhhhhhrrrr#TTTT", -- 32
	"#rrrrrhhhhhhhhooppppppppoohhhhhhhhhhhrrrr#TTTT", -- 33
	"#rrrrrhhhhhhhhooppppppppoohhhhhhhhhhhrrrr#TTTT", -- 34
	"#pppppppppppppppppppppppppppppppppppppppp#TTTT", -- 35
	"#pppppppppppppppppppppppppppppppppppppppp#TTTT", -- 36
	"#ppppppppppppppprrrrrrrrrrppppppppppppppp#TTTT", -- 37
	"#ppppppppppppppprrrrrrrrrrppppppppppppppp#TTTT", -- 38
	"#ppppppppppppppsssssssssssspppppppppppppp#TTTT", -- 39
	"#ppppppppPPPpppsssssssssssspppPPPpppppppp#TTTT", -- 40
	"#ppppppppPPPpppsssssssssssspppPPPpppppppp#TTTT", -- 41
	"#ppppppppPPPpppsssssssssssspppPPPpppppppp#TTTT", -- 42
	"#ppppppppppppppsssssssssssspppppppppppppp#TTTT", -- 43
	"#ppppppppppppppsssssssssssspppppppppppppp#TTTT", -- 44
	"#ppppppppppppppsssssssssssspppppppppppppp#TTTT", -- 45
	"#ppppppppppppppsssssssssssspppppppppppppp#TTTT", -- 46
	"#pppppppppppppppppppppppppppppppppppppppp#TTTT", -- 47
	"#pppppppppppppppppppppppppppppppppppppppp#TTTT", -- 48
	"##########################################TTTT", -- 49
}

-- Ceilings: { c0, r0, c1, r1, underside }.
local CEILINGS = {
	{ 1, 13, 5, 32, CANOPY }, -- the West Arcade
	{ 6, 21, 15, 24, CANOPY }, -- its Band to the Main Street
	{ 37, 13, 40, 31, CANOPY }, -- the East Street
}

-- Cells { c0, r0, c1, r1 } cut into homes: the house blocks in the town, then the town beyond the wall.
local BLOCKS = {
	{ 6, 13, 15, 20 },
	{ 6, 25, 13, 34 },
	{ 26, 13, 36, 27 },
	{ 26, 28, 36, 34 },
}
local BEYOND = {
	{ 0, 0, 14, 6 },
	{ 27, 0, 45, 2 },
	{ 27, 3, 29, 6 },
	{ 38, 3, 45, 6 },
	{ 42, 14, 45, 49 },
}

-- The gates' doorways on the wall's faces, kept clear of dressing: { along, v, u0, u1 }.
local GATE_ZONES = {
	{ along = "X", v = NORTH - 4, u0 = -6, u1 = 6 },
	{ along = "Z", v = WEST + 4, u0 = 2, u1 = 14 },
	{ along = "Z", v = WEST + 45 * CELL, u0 = 52, u1 = 64 },
}

local part, ghost, box, folder = MapKit.part, MapKit.ghost, MapKit.box, MapKit.folder

local NightMarketMap = {}

-- The key of the cell under x, z, or nil off the plan.
local function keyAt(x: number, z: number): MapPlan.Key?
	local c, r = math.floor((x - WEST) / CELL), math.floor((NORTH - z) / CELL)
	local row = ROWS[r + 1]
	if not row or c < 0 or c >= #row then
		return nil
	end
	return KEYS[string.sub(row, c + 1, c + 1)]
end

local function covered(x: number, z: number): boolean
	local c, r = math.floor((x - WEST) / CELL), math.floor((NORTH - z) / CELL)
	for _, roof in CEILINGS do
		if c >= roof[1] and c <= roof[3] and r >= roof[2] and r <= roof[4] then
			return true
		end
	end
	return false
end

-- The ground's top at an open cell (a floor, ramp or pit), or nil where it is solid or off the plan.
local function groundAt(x: number, z: number): number?
	local key = keyAt(x, z)
	if not key or key.kind == "Solid" then
		return nil
	end
	return if key.kind == "Floor" or key.kind == "Plain" then key.top else 0
end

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

-- A ghost box on a wall face: `along` its run, v the face, `out` +1/-1 the way off it, from off0 to off1 off it.
local function onFace(
	parent: Instance,
	name: string,
	along: string,
	v: number,
	out: number,
	u0: number,
	u1: number,
	y0: number,
	y1: number,
	off0: number,
	off1: number,
	style: MapKit.Look
): BasePart
	local a, b = v + out * off0, v + out * off1
	local p0 = MapKit.at(along, u0, y0, math.min(a, b))
	local p1 = MapKit.at(along, u1, y1, math.max(a, b))
	return decor(parent, name, p0.X, p0.Y, p0.Z, p1.X, p1.Y, p1.Z, style)
end

local function wedge(parent: Instance, name: string, center: Vector3, size: Vector3, out: Vector3, style: MapKit.Look)
	-- A wedge's full height is at its back: its back away from `out`.
	return ghost(part(parent, name, center, size, CFrame.lookAt(Vector3.zero, out), style, nil, "WedgePart"))
end

local function glow(p: BasePart, range: number, brightness: number?)
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color = range, brightness or 0.9, LIGHT
	light.Parent = p
end

local function lantern(parent: Instance, at: Vector3, style: MapKit.Look, light: number?): BasePart
	local ball = ghost(part(parent, "Lantern", at, Vector3.one * 1.2, nil, style)) :: Part
	ball.Shape = Enum.PartType.Ball
	ball.CastShadow = false
	if light then
		glow(ball, light)
	end
	return ball
end

-- A sagging string of paper lanterns from a to b, a light in its middle lantern if `light`.
local function lanternString(parent: Instance, a: Vector3, b: Vector3, light: number?, seed: number)
	local f = folder(parent, "LanternString")
	local length = (b - a).Magnitude
	local sag = math.min(1.5, length * 0.06)
	local function at(t: number): Vector3
		return a:Lerp(b, t) - Vector3.yAxis * sag * 4 * t * (1 - t)
	end
	for i = 1, 4 do
		local p, q = at((i - 1) / 4), at(i / 4)
		local mid = (p + q) / 2
		local cord = ghost(part(f, "Cord", mid, Vector3.new(0.12, 0.12, (q - p).Magnitude), nil, CORD))
		cord.CFrame = CFrame.lookAt(mid, q)
		cord.CastShadow = false
	end
	local count = math.max(1, math.floor(length / 4))
	local middle = math.ceil(count / 2)
	for i = 1, count do
		lantern(
			f,
			at(i / (count + 1)) - Vector3.yAxis * 0.9,
			LANTERNS[(seed + i) % #LANTERNS + 1],
			if i == middle then light else nil
		)
	end
end

-- Lot edges from a to b: 8 or 12 studs apart (two or three cells), none narrower than 8.
local function cuts(rng: Random, a: number, b: number): { number }
	local list = { a }
	local at = a
	while b - at > 12 do
		local step = if rng:NextInteger(0, 1) == 0 then 8 else 12
		if b - at - step < 8 then
			step = 8
		end
		at += step
		table.insert(list, at)
	end
	table.insert(list, b)
	return list
end

type Side = { along: string, v: number, out: number, u0: number, u1: number }
type Sides = { [string]: boolean }

-- A home's front at street level, on the block's face `side`, its street's floor at `floor` (the lowest along it)
-- and `door` under its middle: corner posts, plaster in the home's colour, a sill rail, a storey beam, a door (a sign
-- over some), windows. All flat (BuildRules.blockDecor), so the wall's 2x2 trap spots stay free.
local function front(parent: Instance, side: Side, floor: number, door: number, style: MapKit.Look, rng: Random)
	local along, v, out, u0, u1 = side.along, side.v, side.out, side.u0, side.u1
	onFace(parent, "Post", along, v, out, u0, u0 + 0.5, floor, HOUSE_TOP, 0.03, 0.3, TIMBER)
	onFace(parent, "Post", along, v, out, u1 - 0.5, u1, floor, HOUSE_TOP, 0.03, 0.3, TIMBER)
	onFace(parent, "Plaster", along, v, out, u0 + 0.5, u1 - 0.5, floor, HOUSE_TOP, 0.03, 0.08, style)
	onFace(parent, "Sill", along, v, out, u0 + 0.5, u1 - 0.5, floor, floor + 0.6, 0.08, 0.25, TIMBER)
	local tall = HOUSE_TOP - floor
	local windowRows: { number } = {}
	if tall >= 12 then
		onFace(parent, "Beam", along, v, out, u0 + 0.5, u1 - 0.5, floor + 8, floor + 8.5, 0.08, 0.25, TIMBER)
		table.insert(windowRows, floor + 10)
	end
	if tall >= 18 then
		table.insert(windowRows, floor + 14.5)
	end
	local mid = (u0 + u1) / 2
	if door <= floor + 1 then
		onFace(parent, "Door", along, v, out, mid - 1.5, mid + 1.5, door + 0.6, door + 6.5, 0.08, 0.22, DOORS)
		if rng:NextInteger(1, 3) == 1 then
			local cloth = CLOTH[rng:NextInteger(1, #CLOTH)]
			onFace(parent, "Sign", along, v, out, mid - 2, mid + 2, door + 6.8, door + 7.7, 0.08, 0.2, cloth)
		end
		if u1 - u0 >= 12 then
			for _, u in { mid - 4, mid + 4 } do
				onFace(parent, "Window", along, v, out, u - 1.1, u + 1.1, door + 2.6, door + 5.2, 0.08, 0.2, DARK)
			end
		end
	end
	for _, y in windowRows do
		local k = 0
		while u0 + 2 + k * 4 + 1.4 <= u1 - 0.6 do
			local u = u0 + 2 + k * 4
			local pane = if rng:NextInteger(1, 3) ~= 1 then LIT else DARK
			onFace(parent, "Window", along, v, out, u - 1.1, u + 1.1, y, y + 2.6, 0.08, 0.2, pane)
			onFace(parent, "WindowSill", along, v, out, u - 1.4, u + 1.4, y - 0.4, y, 0.08, 0.35, TIMBER)
			k += 1
		end
	end
end

-- One home on a block: its upper storeys from `base` up, jutting JETTY over each open, uncovered street beside it
-- (`jetty`, by side W, E, S, N), a timber band, a gable roof with eaves over the block's edges (`edges`), sometimes
-- a chimney, windows on its street sides. Returns its plaster, for its front below.
local function home(
	parent: Instance,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	base: number,
	edges: Sides,
	streets: Sides,
	jetty: Sides,
	rng: Random
): MapKit.Look
	local f = folder(parent, "Home")
	local style = PLASTER[rng:NextInteger(1, #PLASTER)]
	local top = base + 2 * rng:NextInteger(4, 9)
	box(f, "Storeys", x0, base, z0, x1, top, z1, style)
	local w = if jetty.W then x0 - JETTY else x0
	local e = if jetty.E then x1 + JETTY else x1
	local s = if jetty.S then z0 - JETTY else z0
	local n = if jetty.N then z1 + JETTY else z1
	local low = base + 0.4
	if jetty.W then
		decor(f, "Jetty", w, low, z0, x0, top, z1, style)
		decor(f, "JettyBeam", w, base, z0, x0, low, z1, TIMBER)
	end
	if jetty.E then
		decor(f, "Jetty", x1, low, z0, e, top, z1, style)
		decor(f, "JettyBeam", x1, base, z0, e, low, z1, TIMBER)
	end
	if jetty.S then
		decor(f, "Jetty", w, low, s, e, top, z0, style)
		decor(f, "JettyBeam", w, base, s, e, low, z0, TIMBER)
	end
	if jetty.N then
		decor(f, "Jetty", w, low, z1, e, top, n, style)
		decor(f, "JettyBeam", w, base, z1, e, low, n, TIMBER)
	end
	-- Windows on every street side, a row per storey above the block.
	local sides: { { key: string, along: string, v: number, out: number, u0: number, u1: number } } = {
		{ key = "W", along = "Z", v = w, out = -1, u0 = s, u1 = n },
		{ key = "E", along = "Z", v = e, out = 1, u0 = s, u1 = n },
		{ key = "S", along = "X", v = s, out = -1, u0 = w, u1 = e },
		{ key = "N", along = "X", v = n, out = 1, u0 = w, u1 = e },
	}
	for _, side in sides do
		if not streets[side.key] then
			continue
		end
		local y = base + 2.4
		while y + 3 <= top - 0.8 do
			local k = 0
			while side.u0 + 2 + k * 4 + 1.4 <= side.u1 - 0.6 do
				local u = side.u0 + 2 + k * 4
				local pane = if rng:NextInteger(1, 3) ~= 1 then LIT else DARK
				onFace(f, "Window", side.along, side.v, side.out, u - 1.1, u + 1.1, y, y + 2.6, 0, 0.2, pane)
				k += 1
			end
			y += 4.5
		end
	end
	-- Band and eaves stand out only over the block's edges, so neighbours' never overlap.
	local function margin(key: string, by: number): number
		return if edges[key] then by else 0
	end
	decor(
		f,
		"Band",
		w - margin("W", 0.1),
		top,
		s - margin("S", 0.1),
		e + margin("E", 0.1),
		top + 0.6,
		n + margin("N", 0.1),
		TIMBER
	)
	local roof = ROOFS[rng:NextInteger(1, #ROOFS)]
	local rise = rng:NextInteger(3, 5)
	local y = top + 0.6 + rise / 2
	local ew, ee = w - margin("W", 0.5), e + margin("E", 0.5)
	local es, en = s - margin("S", 0.5), n + margin("N", 0.5)
	local alongX = if ee - ew == en - es then rng:NextInteger(0, 1) == 0 else ee - ew > en - es
	if alongX then
		local zm = (es + en) / 2
		local size = Vector3.new(ee - ew, rise, zm - es)
		wedge(f, "Roof", Vector3.new((ew + ee) / 2, y, (es + zm) / 2), size, -Vector3.zAxis, roof)
		wedge(f, "Roof", Vector3.new((ew + ee) / 2, y, (zm + en) / 2), size, Vector3.zAxis, roof)
	else
		local xm = (ew + ee) / 2
		local size = Vector3.new(en - es, rise, xm - ew)
		wedge(f, "Roof", Vector3.new((ew + xm) / 2, y, (es + en) / 2), size, -Vector3.xAxis, roof)
		wedge(f, "Roof", Vector3.new((xm + ee) / 2, y, (es + en) / 2), size, Vector3.xAxis, roof)
	end
	if rng:NextInteger(1, 3) == 1 then
		local cx = (x0 + x1) / 2 + (if rng:NextInteger(0, 1) == 0 then -1 else 1) * (x1 - x0) / 4
		local cz = (z0 + z1) / 2 + (if rng:NextInteger(0, 1) == 0 then -1 else 1) * (z1 - z0) / 4
		decor(f, "Chimney", cx - 0.8, top, cz - 0.8, cx + 0.8, top + rise + 2.5, cz + 0.8, TRIM)
	end
	return style
end

type Edge = { key: string, side: Side, probe: (number) -> Vector2 }

-- Cuts every block into homes; in the town each home also gets a front on its block's street sides.
local function homes(parent: Instance, rng: Random)
	local function blocks(rects: { { number } }, inTown: boolean)
		for _, b in rects do
			local bx0, bz0 = WEST + b[1] * CELL, NORTH - (b[4] + 1) * CELL
			local bx1, bz1 = WEST + (b[3] + 1) * CELL, NORTH - b[2] * CELL
			local xs, zs = cuts(rng, bx0, bx1), cuts(rng, bz0, bz1)
			for i = 1, #xs - 1 do
				for j = 1, #zs - 1 do
					local x0, x1, z0, z1 = xs[i], xs[i + 1], zs[j], zs[j + 1]
					local list: { Edge } = {}
					if x0 == bx0 then
						table.insert(list, {
							key = "W",
							side = { along = "Z", v = x0, out = -1, u0 = z0, u1 = z1 },
							probe = function(u: number): Vector2
								return Vector2.new(x0 - 2, u)
							end,
						})
					end
					if x1 == bx1 then
						table.insert(list, {
							key = "E",
							side = { along = "Z", v = x1, out = 1, u0 = z0, u1 = z1 },
							probe = function(u: number): Vector2
								return Vector2.new(x1 + 2, u)
							end,
						})
					end
					if z0 == bz0 then
						table.insert(list, {
							key = "S",
							side = { along = "X", v = z0, out = -1, u0 = x0, u1 = x1 },
							probe = function(u: number): Vector2
								return Vector2.new(u, z0 - 2)
							end,
						})
					end
					if z1 == bz1 then
						table.insert(list, {
							key = "N",
							side = { along = "X", v = z1, out = 1, u0 = x0, u1 = x1 },
							probe = function(u: number): Vector2
								return Vector2.new(u, z1 + 2)
							end,
						})
					end
					local edges: Sides, streets: Sides, jetty: Sides = {}, {}, {}
					local fronts: { { side: Side, floor: number, door: number } } = {}
					for _, edge in list do
						edges[edge.key] = true
						if not inTown then
							continue
						end
						-- The street along this side: its lowest floor, whether all of it is open and any is covered.
						local lowest, open, roofed = math.huge, true, false
						local u = edge.side.u0 + 2
						while u < edge.side.u1 do
							local p = edge.probe(u)
							local ground = groundAt(p.X, p.Y)
							if ground then
								lowest = math.min(lowest, ground)
							else
								open = false
							end
							roofed = roofed or covered(p.X, p.Y)
							u += CELL
						end
						if lowest == math.huge then
							continue
						end
						streets[edge.key] = true
						jetty[edge.key] = open and not roofed
						local m = edge.probe((edge.side.u0 + edge.side.u1) / 2)
						table.insert(fronts, { side = edge.side, floor = lowest, door = groundAt(m.X, m.Y) or lowest })
					end
					local style = home(parent, x0, z0, x1, z1, HOUSE_TOP, edges, streets, jetty, rng)
					for _, fr in fronts do
						front(parent, fr.side, fr.floor, fr.door, style, rng)
					end
				end
			end
		end
	end
	blocks(BLOCKS, true)
	blocks(BEYOND, false)
end

-- A canopy's cloth gable over a ceiling, and lamp plates set flat under it.
local function canopy(plan: MapPlan.Plan, parent: Instance, roof: { number }, seed: number)
	local x0, z0, x1, z1 = MapPlan.rect(plan, roof[1], roof[2], roof[3], roof[4])
	local cloth = CLOTH[seed % #CLOTH + 1]
	local top = roof[5] + 2 + 1.5
	local alongX = x1 - x0 >= z1 - z0
	if alongX then
		local zm = (z0 + z1) / 2
		local size = Vector3.new(x1 - x0, 3, zm - z0)
		wedge(parent, "CanopyCloth", Vector3.new((x0 + x1) / 2, top, (z0 + zm) / 2), size, -Vector3.zAxis, cloth)
		wedge(parent, "CanopyCloth", Vector3.new((x0 + x1) / 2, top, (zm + z1) / 2), size, Vector3.zAxis, cloth)
	else
		local xm = (x0 + x1) / 2
		local size = Vector3.new(z1 - z0, 3, xm - x0)
		wedge(parent, "CanopyCloth", Vector3.new((x0 + xm) / 2, top, (z0 + z1) / 2), size, -Vector3.xAxis, cloth)
		wedge(parent, "CanopyCloth", Vector3.new((xm + x1) / 2, top, (z0 + z1) / 2), size, Vector3.xAxis, cloth)
	end
	-- A lamp every 16 studs down the middle: a plate 0.4 under the ceiling (under 0.6, so it blocks no cell).
	local length = if alongX then x1 - x0 else z1 - z0
	local count = math.max(1, math.floor(length / 16))
	local y = roof[5]
	for i = 1, count do
		local t = (i - 0.5) / count
		local cx = if alongX then x0 + t * (x1 - x0) else (x0 + x1) / 2
		local cz = if alongX then (z0 + z1) / 2 else z0 + t * (z1 - z0)
		decor(parent, "LampFrame", cx - 1.2, y - 0.2, cz - 1.2, cx + 1.2, y, cz + 1.2, TIMBER)
		local plate = decor(parent, "LampPlate", cx - 0.9, y - 0.4, cz - 0.9, cx + 0.9, y - 0.2, cz + 0.9, LANTERNS[2])
		plate.CastShadow = false
		glow(plate, 26)
	end
end

-- A lantern on a bracket off a wall face at p, `out` the way off it.
local function wallLantern(parent: Instance, p: Vector3, out: Vector3)
	local arm = p + out * 0.55 + Vector3.yAxis * 1
	local bracket =
		ghost(part(parent, "Bracket", arm, Vector3.new(0.25, 0.25, 1.3), CFrame.lookAt(Vector3.zero, out), TIMBER))
	bracket.CastShadow = false
	lantern(parent, p + out * 1.2, LANTERNS[2], 26)
end

-- The town wall: a lantern every 16 studs just over its trap grid (none under a ceiling), a flat cloth banner
-- between every other pair; none by a gate.
local function dressWalls(plan: MapPlan.Plan, parent: Instance)
	local k = 0
	for _, face in plan.faces do
		local behind = MapKit.at(face.along, (face.u0 + face.u1) / 2, 0, face.v - face.out * 2)
		if keyAt(behind.X, behind.Z) ~= KEYS["#"] or face.rows < 3 then
			continue
		end
		local u = face.u0 + 8
		while u <= face.u1 - 4 do
			local nearGate = false
			for _, g in GATE_ZONES do
				if g.along == face.along and g.v == face.v and u > g.u0 - 8 and u < g.u1 + 8 then
					nearGate = true
				end
			end
			local ahead = MapKit.at(face.along, u, 0, face.v + face.out * 2)
			if not nearGate then
				k += 1
				if not covered(ahead.X, ahead.Z) then
					local y = face.floor + face.rows * CELL + 1
					wallLantern(parent, MapKit.at(face.along, u, y, face.v), MapKit.at(face.along, 0, 0, face.out))
				end
				if k % 2 == 0 and u + 10 <= face.u1 then
					local b, y0 = u + 8, face.floor
					local cloth = CLOTH[k % #CLOTH + 1]
					onFace(
						parent,
						"Banner",
						face.along,
						face.v,
						face.out,
						b - 2,
						b + 2,
						y0 + 4,
						y0 + 14,
						0.05,
						0.2,
						cloth
					)
					onFace(
						parent,
						"BannerRod",
						face.along,
						face.v,
						face.out,
						b - 2.4,
						b + 2.4,
						y0 + 14,
						y0 + 14.4,
						0.05,
						0.4,
						GOLD
					)
				end
			end
			u += 16
		end
	end
end

-- A market stall: a counter (it closes its cells) under a cloth roof on posts.
local function stall(parent: Instance, x0: number, z0: number, x1: number, z1: number, seed: number): Folder
	local f = folder(parent, "Stall")
	box(f, "Counter", x0, 0, z0, x1, 3, z1, WOOD)
	for _, c in { { x0 + 0.2, z0 + 0.2 }, { x1 - 0.6, z0 + 0.2 }, { x0 + 0.2, z1 - 0.6 }, { x1 - 0.6, z1 - 0.6 } } do
		decor(f, "StallPost", c[1], 3, c[2], c[1] + 0.4, 7, c[2] + 0.4, TIMBER)
	end
	decor(f, "StallRoof", x0 - 0.5, 7, z0 - 0.5, x1 + 0.5, 7.4, z1 + 0.5, CLOTH[seed % #CLOTH + 1])
	return f
end

local function goods(f: Instance, x0: number, z0: number, x1: number, z1: number, seed: number)
	local zm = (z0 + z1) / 2
	for i = 0, 2 do
		local gx = x0 + 1.2 + i * ((x1 - x0 - 2.4) / 2)
		local s = 0.6 + (i + seed) % 2 * 0.3
		decor(f, "Goods", gx - s, 3, zm - s, gx + s, 3 + s * 1.4, zm + s, GOODS[(i + seed) % #GOODS + 1])
	end
end

-- The plaza: stalls in its south corners (an armourer's under a shield, a brewer's cauldron), a brazier and a pole
-- on each plinth, lantern strings across the Stage and from the poles to the houses and the south wall.
local function dressPlaza(parent: Instance)
	local f = folder(parent, "Plaza")
	local armourer = stall(f, -76, -92, -68, -88, 1)
	goods(armourer, -76, -92, -68, -88, 1)
	local blue = look("3A6AB8", Enum.Material.Metal)
	ghost(part(armourer, "Shield", Vector3.new(-72, 9, -90), Vector3.new(2.6, 3.2, 0.3), nil, blue)).CastShadow = false
	decor(armourer, "ShieldBoss", -72.5, 8.5, -89.85, -71.5, 9.5, -89.6, GOLD)
	goods(stall(f, -60, -92, -52, -88, 2), -60, -92, -52, -88, 2)
	goods(stall(f, 52, -92, 60, -88, 3), 52, -92, 60, -88, 3)
	local brewer = stall(f, 68, -92, 76, -88, 4)
	local iron = look("2A2A30", Enum.Material.Metal)
	local upright = CFrame.Angles(0, 0, math.pi / 2)
	local pot =
		ghost(part(brewer, "Cauldron", Vector3.new(72, 4.2, -90), Vector3.new(2.4, 3, 3), upright, iron)) :: Part
	pot.Shape = Enum.PartType.Cylinder
	local brew =
		ghost(part(brewer, "Brew", Vector3.new(72, 5.3, -90), Vector3.new(0.1, 2.6, 2.6), upright, BREW)) :: Part
	brew.Shape = Enum.PartType.Cylinder
	brew.CastShadow = false
	glow(brew, 16)

	for _, x in { -42, 42 } do
		decor(f, "Brazier", x - 2, 14, -68, x + 2, 15.2, -64, GOLD)
		local fire = decor(f, "Fire", x - 1.4, 15.2, -67.4, x + 1.4, 16.6, -64.6, FLAME)
		fire.CastShadow = false
		glow(fire, 40, 1.2)
		decor(f, "Pole", x - 0.3, 14, -61, x + 0.3, 23, -60.4, TIMBER)
	end
	local west, east = Vector3.new(-42, 22.5, -60.7), Vector3.new(42, 22.5, -60.7)
	lanternString(f, west, east, 40, 1)
	lanternString(f, west, Vector3.new(-30, 21.5, -41.4), nil, 2)
	lanternString(f, east, Vector3.new(22, 21.5, -41.4), nil, 3)
	for k, x in { -64, -28, 28, 64 } do
		lanternString(f, Vector3.new(x, 22, -95.9), if x < 0 then west else east, 30, k)
	end
end

-- Lantern strings across the open streets, from the wall or one jutting storey to the one across.
local function dressStreets(parent: Instance)
	local f = folder(parent, "Streets")
	for k, x in { -52, -36, 28, 44, 58 } do
		lanternString(
			f,
			Vector3.new(x, 23, 67.9),
			Vector3.new(x, 23, 48 + JETTY - 0.1),
			if k % 2 == 1 then 30 else nil,
			k
		)
	end
	for k, z in { 42, 30, -6 } do
		local west = (if z < 0 then -28 else -20) + JETTY - 0.1
		lanternString(f, Vector3.new(west, 23, z), Vector3.new(20 - JETTY + 0.1, 23, z), 30, k)
	end
end

-- The deck outside the north wall: crates and barrels on its planks.
local function dressDeck(parent: Instance)
	local f = folder(parent, "Deck")
	decor(f, "Crate", 40, 24, 82, 43, 27, 85, WOOD)
	decor(f, "Crate", 40.4, 27, 82.4, 42.6, 29.2, 84.6, WOOD)
	decor(f, "Crate", 50, 24, 78, 53, 27, 81, WOOD)
	for _, c in { { 46, 86 }, { 60, 80 } } do
		local size = Vector3.new(2.8, 2.6, 2.6)
		local barrel = ghost(
			part(f, "Barrel", Vector3.new(c[1], 25.4, c[2]), size, CFrame.Angles(0, 0, math.pi / 2), WOOD)
		) :: Part
		barrel.Shape = Enum.PartType.Cylinder
	end
end

local function build(model: Model)
	local plan = MapPlan.build(model, WEST, NORTH, ROWS, KEYS, CEILINGS, BEAMS)

	MapPlan.ramp(plan, "CourtRamp", 16, 6, 25, 7, UPPER, COURT, "N", COURT_LOOK)
	MapPlan.ramp(plan, "ArcadeRamp", 1, 33, 5, 34, 0, UPPER, "N", ARCADE)
	MapPlan.ramp(plan, "MainStairs", 14, 28, 25, 30, 0, UPPER, "N", STREET)
	MapPlan.ramp(plan, "EastRamp", 37, 32, 40, 34, 0, UPPER, "N", STREET)
	-- Open on both sides: closed underneath like the Stage.
	MapPlan.ramp(plan, "StageRamp", 16, 37, 25, 38, STAGE, 0, "N", STAGE_LOOK, TRIM)

	local town = folder(model, "Town")
	homes(town, Random.new(20261110))
	dressDeck(town)
	local overhead = folder(model, "Overhead")
	for i, roof in CEILINGS do
		canopy(plan, overhead, roof, i)
	end
	dressStreets(overhead)
	dressWalls(plan, folder(model, "WallDressing"))
	dressPlaza(folder(model, "Market"))

	-- Gates, numbered in the order they open (Config.MAP_GROUP_RUNS `lanes`).
	local gates = folder(model, "Gates")
	MapKit.gate(gates, "Lane1North", "X", -6, 6, NORTH - 4, -1, 0, nil, COURT)
	MapKit.gate(gates, "Lane2West", "Z", 2, 14, WEST + 4, 1, 8, nil, UPPER)
	MapKit.gate(gates, "Lane3East", "Z", 52, 64, WEST + 45 * CELL, -1, 58, nil, UPPER)

	-- Checkpoints where each way drops to the plaza: the Arcade, under the Main Street's stairs, the East Street.
	local stay = 6
	local tags = { "Checkpoint", "NoBuild" }
	MapKit.marker(model, "CheckpointWest", Vector3.new(-70, UPPER + 3, -26), Vector3.new(19.8, stay, 4), tags)
	MapKit.marker(model, "CheckpointMain", Vector3.new(-4, 3, -30), Vector3.new(31.8, stay, 4), tags)
	MapKit.marker(model, "CheckpointEast", Vector3.new(72, UPPER + 3, -22), Vector3.new(15.8, stay, 4), tags)

	-- The Core on the Stage, the shop behind it (its front, -Z, turned to face the plaza).
	box(model, "Dais", -6, STAGE, CORE_Z - 6, 6, STAGE + 2, CORE_Z + 6, TRIM)
	part(model, "Core", Vector3.new(0, STAGE + 8, CORE_Z), Vector3.new(6, 6, 6), nil, CORE, { "Core" }).CanCollide =
		false
	MapKit.marker(model, "PlayerSpawn", Vector3.new(-14, STAGE + 0.5, -80), Vector3.new(8, 1, 8), { "PlayerSpawn" })
	MapKit.marker(
		model,
		"ShopStall",
		Vector3.new(0, STAGE + 5.5, -84.5),
		Vector3.new(9, 11, 7),
		{ "ShopStall", "NoBuild" },
		CFrame.Angles(0, math.pi, 0)
	)
	MapKit.marker(model, "ShopStallNoBuild", Vector3.new(0, STAGE + 5.5, -84), Vector3.new(12, 11, 12), { "NoBuild" })

	-- Night: the town lit by its lanterns (MapService.loadArena).
	model:SetAttribute("LightingClockTime", 20.6)
	model:SetAttribute("LightingBrightness", 1.2)
	model:SetAttribute("LightingAmbient", Color3.fromRGB(70, 66, 84))
	model:SetAttribute("LightingOutdoorAmbient", Color3.fromRGB(96, 100, 132))
	model:SetAttribute("LightingExposureCompensation", 0)
end

function NightMarketMap.build(): Model
	local model = Instance.new("Model")
	model.Name = ID
	build(model)
	model.WorldPivot = Config.ARENA_ORIGIN
	return model
end

NightMarketMap.ID = ID

return NightMarketMap
