--!strict
-- Night Market (DESIGN: Maps), built in code when the match server starts: a lantern-lit town at night, mirrored
-- east-west. Three spawns: a gate in the west wall, one in the east wall and one at the main street's south end.
-- The side paths go in from their gate, north up their side street (a checkpoint gate near its top) and east (or
-- west) along a lane into the Lantern Plaza in the north, where the Core stands; the middle path walks the main
-- street north (its checkpoint early), crosses the market square round the Cellar pit and the stalls and walks on
-- north into the plaza. The three meet only in the plaza. Alleys between the houses are players' shortcuts (their
-- floors are no walk floors, ROBLOX.md, Maps): from each side street into the square and onto the main street, and
-- from the square into the plaza. Overhead: canopies over a stretch of every path (ceiling grids, their undersides at
-- CANOPY) and lantern strings across the streets; the houses' walls are wall grids.
-- Interior x -64..64, z -64..64 (z +north); floors' tops at 0. Coordinates below are the west half's (x < 0), mirrored
-- for the east; the main street, square and plaza span the middle.
local CollectionService = game:GetService("CollectionService")

local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local MapKit = require(script.Parent.MapKit)

local ID = "NightMarket"
local CANOPY = 16 -- canopies' undersides
local RISE = 4 -- house roofs' rise
local GATE_WALL = 20 -- the walls round the gates: their no-trap zones reach the top, leaving no lone row above
local AWNING = 5 -- an awning's width, just over its door (it blocks the wall cells it covers)
local POST = 2 -- house corner posts' footprint (thin: a post's width is wall no trap can go on)

local look = MapKit.look
local STREET = look("6E6A66", Enum.Material.Cobblestone)
local SQUARE = look("8A6E58", Enum.Material.Brick)
local PLAZA = look("5E5A62", Enum.Material.Slate)
local ALLEY = look("4E4A48", Enum.Material.Cobblestone)
local TIMBER = look("4A3426", Enum.Material.Wood)
local PLASTER = {
	look("C8B89A", Enum.Material.Plaster),
	look("B89A84", Enum.Material.Plaster),
	look("A8B0A0", Enum.Material.Plaster),
	look("C4A88C", Enum.Material.Plaster),
}
local ROOFS = {
	look("7A3A32", Enum.Material.Slate),
	look("3E5A5A", Enum.Material.Slate),
	look("5A4636", Enum.Material.Slate),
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
local LIT = look("FFC870", Enum.Material.Neon)
local DARK = look("2A3040", Enum.Material.Glass)
local DOORS = look("3A281C", Enum.Material.Wood)
local CORD = look("2A2420", Enum.Material.Fabric)
local WOOD = look("7A5A3C", Enum.Material.WoodPlanks)
local BEAMS = look("5A4030", Enum.Material.WoodPlanks)
local WALLS = look("6A645E", Enum.Material.Cobblestone)
local TRIM = look("4A4440", Enum.Material.Slate)
local GOLD = look("E2B84A", Enum.Material.Metal)
local GOODS = {
	look("E8803A", Enum.Material.SmoothPlastic),
	look("8AC84A", Enum.Material.SmoothPlastic),
	look("E8D04A", Enum.Material.SmoothPlastic),
	look("C84A6A", Enum.Material.SmoothPlastic),
}
local CORE = look("5AD8FF", Enum.Material.Neon)
local LIGHT = Color3.fromRGB(255, 190, 120)

local part, ghost, box, folder = MapKit.part, MapKit.ghost, MapKit.box, MapKit.folder

-- Rectangles { x0, z0, x1, z1 }. The west half's, mirrored for the east.
local SIDE_STREETS = {
	{ -64, -52, -40, -36 }, -- in from the west gate
	{ -56, -36, -40, 40 }, -- the side street north
	{ -40, 24, -20, 40 }, -- the lane into the plaza
}
local ALLEYS = {
	{ -40, -8, -28, -4 }, -- side street to the square
	{ -20, 8, -16, 24 }, -- square to the plaza
	{ -40, -40, -8, -36 }, -- side street's foot to the main street
}
-- Houses { x0, z0, x1, z1, height }: every cell the streets and alleys leave.
local HOUSES = {
	{ -64, -64, -48, -52, 20 },
	{ -48, -64, -32, -52, 16 },
	{ -32, -64, -20, -52, 12 },
	{ -20, -64, -8, -52, 16 },
	{ -64, -36, -56, -20, 20 },
	{ -64, -20, -56, -4, 20 },
	{ -64, -4, -56, 12, 16 },
	{ -64, 12, -56, 28, 12 },
	{ -64, 28, -56, 44, 16 },
	{ -64, 44, -56, 64, 20 },
	{ -56, 40, -40, 64, 20 },
	{ -40, 40, -20, 64, 20 },
	{ -40, -52, -24, -40, 16 },
	{ -24, -52, -8, -40, 20 },
	{ -40, -36, -24, -24, 16 },
	{ -24, -36, -8, -24, 12 },
	{ -40, -24, -28, -8, 20 },
	{ -40, -4, -28, 8, 16 },
	{ -40, 8, -28, 24, 20 },
	{ -28, 8, -20, 24, 20 },
	{ -16, 8, -8, 24, 20 },
}
-- Canopies over the paths, per side: the gate street's mouth, the side street, the lane.
local SIDE_CANOPIES = { { -48, -52, -40, -36 }, { -56, -24, -40, -8 }, { -40, 24, -20, 40 } }
-- The middle: the main street south and north of the square.
local MAIN_STREET = { -8, -64, 8, -24 }
local SQUARE_AREA = { -28, -24, 28, 8 }
local NORTH_STREET = { -8, 8, 8, 24 }
local PLAZA_AREA = { -20, 24, 20, 64 }
local MID_CANOPIES = { { -8, -48, 8, -36 }, { -8, 8, 8, 24 } }
local CELLAR = { -4, -12, 4, -4 }
local STALLS = { { -24, -20, -16, -16 }, { -24, 0, -16, 4 } }

local NightMarketMap = {}

-- A rectangle on side `s` (-1 west as written, +1 the east's mirror).
local function side(r: { number }, s: number): { number }
	if s < 0 then
		return r
	end
	local copy = table.clone(r)
	copy[1], copy[3] = -r[3], -r[1]
	return copy
end

local open: { { number } } = { MAIN_STREET, SQUARE_AREA, NORTH_STREET, PLAZA_AREA }
for _, s in { -1, 1 } do
	for _, r in SIDE_STREETS do
		table.insert(open, side(r, s))
	end
	for _, r in ALLEYS do
		table.insert(open, side(r, s))
	end
end

local function isOpen(x: number, z: number): boolean
	for _, r in open do
		if x > r[1] and x < r[3] and z > r[2] and z < r[4] then
			return true
		end
	end
	return false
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
	return ghost(box(parent, name, p0.X, p0.Y, p0.Z, p1.X, p1.Y, p1.Z, style))
end

local function wedge(parent: Instance, name: string, center: Vector3, size: Vector3, out: Vector3, style: MapKit.Look)
	-- A wedge's full height is at its back (+Z): its back away from `out`.
	return ghost(part(parent, name, center, size, CFrame.lookAt(Vector3.zero, out), style, nil, "WedgePart"))
end

local function lantern(parent: Instance, at: Vector3, style: MapKit.Look, light: number?): BasePart
	local ball = ghost(part(parent, "Lantern", at, Vector3.one * 1.2, nil, style)) :: Part
	ball.Shape = Enum.PartType.Ball
	ball.CastShadow = false
	if light then
		local glow = Instance.new("PointLight")
		glow.Range, glow.Brightness, glow.Color = light, 0.9, LIGHT
		glow.Parent = ball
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
	local pieces = 4
	for i = 1, pieces do
		local p, q = at((i - 1) / pieces), at(i / pieces)
		local mid = (p + q) / 2
		local cord = ghost(part(f, "Cord", mid, Vector3.new(0.12, 0.12, (q - p).Magnitude), nil, CORD))
		cord.CFrame = CFrame.lookAt(mid, q)
		cord.CastShadow = false
	end
	local count = math.max(1, math.floor(length / 4))
	local middle = math.ceil(count / 2)
	for i = 1, count do
		local t = i / (count + 1)
		lantern(
			f,
			at(t) - Vector3.yAxis * 0.9,
			LANTERNS[(seed + i) % #LANTERNS + 1],
			if i == middle then light else nil
		)
	end
end

-- A lantern on a bracket off a wall face at p, `out` the way off it.
local function wallLantern(parent: Instance, p: Vector3, out: Vector3)
	local arm = p + out * 0.55 + Vector3.yAxis * 1 -- its back end 0.1 into the wall
	ghost(part(parent, "Bracket", arm, Vector3.new(0.25, 0.25, 1.3), CFrame.lookAt(Vector3.zero, out), TIMBER)).CastShadow =
		false
	lantern(parent, p + out * 1.2, LANTERNS[2], 26)
end

-- A house front's dressing on the face at v (along `along`, u0..u1 between the posts, `out` off it): a door, an
-- awning over it, and windows, some lit, a row per storey.
local function front(
	parent: Instance,
	along: string,
	v: number,
	out: number,
	u0: number,
	u1: number,
	height: number,
	seed: number
)
	local length = u1 - u0
	if length < 4 then
		return
	end
	local mid = (u0 + u1) / 2
	onFace(parent, "Door", along, v, out, mid - 1.5, mid + 1.5, 0, 6, 0.1, 0.3, DOORS)
	local normal = MapKit.at(along, 0, 0, out)
	local awning = MapKit.at(along, mid, 7.25, v + out * 1.25)
	wedge(parent, "Awning", awning, Vector3.new(math.min(length, AWNING), 1.5, 2.5), normal, CLOTH[seed % #CLOTH + 1])
	local rows: { number } = if height >= 16 then { 9, 13.5 } else { 9 }
	for r, y in rows do
		for k = 0, math.floor(length / 4) - 1 do
			local u = u0 + 2 + k * 4
			local lit = (seed * 7 + k * 3 + r * 5) % 3 ~= 0
			onFace(parent, "Window", along, v, out, u - 1.1, u + 1.1, y, y + 2.6, 0.1, 0.3, if lit then LIT else DARK)
			onFace(parent, "Sill", along, v, out, u - 1.4, u + 1.4, y - 0.4, y, 0.1, 0.5, TIMBER)
		end
	end
end

-- A half-timbered house: corner posts, wall grids between them, a cap and a gable roof; its faces onto a street,
-- alley or square dressed (front).
local function house(parent: Instance, name: string, r: { number }, seed: number)
	local x0, z0, x1, z1, h = r[1], r[2], r[3], r[4], r[5]
	local f = folder(parent, name)
	local style = PLASTER[seed % #PLASTER + 1]
	for _, c in { { x0, z0 }, { x1 - POST, z0 }, { x0, z1 - POST }, { x1 - POST, z1 - POST } } do
		box(f, "Post", c[1], 0, c[2], c[1] + POST, h, c[2] + POST, TIMBER)
	end
	type Face = { name: string, along: string, u0: number, u1: number, v: number, out: number, past: Vector2 }
	local faces: { Face } = {
		{
			name = "South",
			along = "X",
			u0 = x0 + POST,
			u1 = x1 - POST,
			v = z0,
			out = -1,
			past = Vector2.new((x0 + x1) / 2, z0 - 2),
		},
		{
			name = "North",
			along = "X",
			u0 = x0 + POST,
			u1 = x1 - POST,
			v = z1,
			out = 1,
			past = Vector2.new((x0 + x1) / 2, z1 + 2),
		},
		{
			name = "West",
			along = "Z",
			u0 = z0 + POST,
			u1 = z1 - POST,
			v = x0,
			out = -1,
			past = Vector2.new(x0 - 2, (z0 + z1) / 2),
		},
		{
			name = "East",
			along = "Z",
			u0 = z0 + POST,
			u1 = z1 - POST,
			v = x1,
			out = 1,
			past = Vector2.new(x1 + 2, (z0 + z1) / 2),
		},
	}
	for i, face in faces do
		if face.u1 > face.u0 then
			local wall = MapKit.slab(f, face.name, face.along, face.u0, face.u1, face.v, face.out, 0, h, style)
			if isOpen(face.past.X, face.past.Y) then
				front(f, face.along, face.v, face.out, face.u0, face.u1, h, seed + i)
			else
				-- Backing onto another house: nobody can reach it, so it's no grid.
				CollectionService:RemoveTag(wall, "GridSurface")
			end
		end
	end
	box(f, "Cap", x0, h, z0, x1, h + 1, z1, TIMBER)
	local roof = ROOFS[seed % #ROOFS + 1]
	if x1 - x0 >= z1 - z0 then
		local zm = (z0 + z1) / 2
		local size = Vector3.new(x1 - x0, RISE, zm - z0)
		wedge(f, "Roof", Vector3.new((x0 + x1) / 2, h + 1 + RISE / 2, (z0 + zm) / 2), size, -Vector3.zAxis, roof)
		wedge(f, "Roof", Vector3.new((x0 + x1) / 2, h + 1 + RISE / 2, (zm + z1) / 2), size, Vector3.zAxis, roof)
	else
		local xm = (x0 + x1) / 2
		local size = Vector3.new(z1 - z0, RISE, xm - x0)
		wedge(f, "Roof", Vector3.new((x0 + xm) / 2, h + 1 + RISE / 2, (z0 + z1) / 2), size, -Vector3.xAxis, roof)
		wedge(f, "Roof", Vector3.new((xm + x1) / 2, h + 1 + RISE / 2, (z0 + z1) / 2), size, Vector3.xAxis, roof)
	end
end

-- A canopy over a street: a ceiling grid, its underside at CANOPY, under a cloth gable along the street.
local function canopy(parent: Instance, name: string, r: { number }, seed: number)
	local x0, z0, x1, z1 = r[1], r[2], r[3], r[4]
	part(
		parent,
		name,
		Vector3.new((x0 + x1) / 2, CANOPY + 1, (z0 + z1) / 2),
		Vector3.new(x1 - x0, 2, z1 - z0),
		MapKit.DOWN,
		BEAMS,
		{ "GridSurface" }
	)
	local cloth = CLOTH[seed % #CLOTH + 1]
	local top = CANOPY + 2 + 1.5
	if x1 - x0 >= z1 - z0 then
		local zm = (z0 + z1) / 2
		local size = Vector3.new(x1 - x0, 3, zm - z0)
		wedge(parent, `{name}Cloth`, Vector3.new((x0 + x1) / 2, top, (z0 + zm) / 2), size, -Vector3.zAxis, cloth)
		wedge(parent, `{name}Cloth`, Vector3.new((x0 + x1) / 2, top, (zm + z1) / 2), size, Vector3.zAxis, cloth)
	else
		local xm = (x0 + x1) / 2
		local size = Vector3.new(z1 - z0, 3, xm - x0)
		wedge(parent, `{name}Cloth`, Vector3.new((x0 + xm) / 2, top, (z0 + z1) / 2), size, -Vector3.xAxis, cloth)
		wedge(parent, `{name}Cloth`, Vector3.new((xm + x1) / 2, top, (z0 + z1) / 2), size, Vector3.xAxis, cloth)
	end
end

-- A market stall: a counter (it closes its cells) with goods on it under a cloth roof on posts.
local function stall(parent: Instance, r: { number }, seed: number)
	local x0, z0, x1, z1 = r[1], r[2], r[3], r[4]
	local f = folder(parent, "Stall")
	box(f, "Counter", x0, 0, z0, x1, 3, z1, WOOD)
	for _, c in { { x0 + 0.2, z0 + 0.2 }, { x1 - 0.6, z0 + 0.2 }, { x0 + 0.2, z1 - 0.6 }, { x1 - 0.6, z1 - 0.6 } } do
		ghost(box(f, "StallPost", c[1], 3, c[2], c[1] + 0.4, 7, c[2] + 0.4, TIMBER))
	end
	ghost(box(f, "StallRoof", x0 - 0.5, 7, z0 - 0.5, x1 + 0.5, 7.4, z1 + 0.5, CLOTH[seed % #CLOTH + 1]))
	for i = 0, 2 do
		local gx = x0 + 1.2 + i * ((x1 - x0 - 2.4) / 2)
		local s = 0.6 + (i + seed) % 2 * 0.3
		ghost(
			box(
				f,
				"Goods",
				gx - s,
				3,
				(z0 + z1) / 2 - s,
				gx + s,
				3 + s * 1.4,
				(z0 + z1) / 2 + s,
				GOODS[(i + seed) % #GOODS + 1]
			)
		)
	end
end

-- A tall lantern post (it closes its cell) with a big lantern on top.
local function lanternPost(parent: Instance, x: number, z: number)
	box(parent, "LanternPost", x - 0.5, 0, z - 0.5, x + 0.5, 12, z + 0.5, TIMBER)
	ghost(box(parent, "LanternPostCap", x - 1.2, 12, z - 1.2, x + 1.2, 12.4, z + 1.2, GOLD))
	local big = lantern(parent, Vector3.new(x, 14, z), LANTERNS[1], 34)
	big.Size = Vector3.one * 2.8
end

local function build(model: Model)
	local floors = folder(model, "Floor")
	local walls = folder(model, "Walls")
	local town = folder(model, "Town")
	local overhead = folder(model, "Overhead")
	local market = folder(model, "Market")

	-- Floors: the walk floors (streets, the square round the Cellar, the plaza) and the alleys' plain floors.
	MapKit.floor(floors, "MainStreet", MAIN_STREET[1], MAIN_STREET[2], MAIN_STREET[3], MAIN_STREET[4], 0, STREET)
	MapKit.floorAround(
		floors,
		"Square",
		SQUARE_AREA[1],
		SQUARE_AREA[2],
		SQUARE_AREA[3],
		SQUARE_AREA[4],
		0,
		SQUARE,
		CELLAR
	)
	MapKit.floor(floors, "NorthStreet", NORTH_STREET[1], NORTH_STREET[2], NORTH_STREET[3], NORTH_STREET[4], 0, STREET)
	MapKit.floor(floors, "Plaza", PLAZA_AREA[1], PLAZA_AREA[2], PLAZA_AREA[3], PLAZA_AREA[4], 0, PLAZA)
	MapKit.pit(market, "Cellar", CELLAR[1], CELLAR[2], CELLAR[3], CELLAR[4])

	local seed = 0
	for _, s in { -1, 1 } do
		local tag = if s < 0 then "West" else "East"
		for i, r in SIDE_STREETS do
			local q = side(r, s)
			MapKit.floor(floors, `{tag}Street{i}`, q[1], q[2], q[3], q[4], 0, STREET)
		end
		for i, r in ALLEYS do
			local q = side(r, s)
			box(floors, `{tag}Alley{i}`, q[1], -2, q[2], q[3], 0, q[4], ALLEY)
		end
		for i, r in HOUSES do
			seed += 1
			house(town, `{tag}House{i}`, side(r, s), seed)
		end
		for i, r in SIDE_CANOPIES do
			canopy(overhead, `{tag}Canopy{i}`, side(r, s), i + (if s < 0 then 0 else 2))
		end
		for i, r in STALLS do
			stall(market, side(r, s), i + (if s < 0 then 0 else 1))
		end

		-- The gate street's wall and its gate; the side street's checkpoint near its top.
		MapKit.slab(walls, `{tag}GateWall`, "Z", -52, -36, s * 64, -s, 0, 20, WALLS)
		box(
			walls,
			`{tag}GateWallCoping`,
			math.min(s * 66.2, s * 63.8),
			19.75,
			-52.2,
			math.max(s * 66.2, s * 63.8),
			21.05, -- just over the houses' caps it overlaps
			-35.8,
			TRIM
		)
		MapKit.gate(walls, tag, "Z", -50, -38, s * 64, -s, -44, GATE_WALL)
		MapKit.marker(
			model,
			`Checkpoint{tag}`,
			Vector3.new(s * 48, 3, 16),
			Vector3.new(15.8, 6, 4),
			{ "Checkpoint", "NoBuild" }
		)

		-- Lantern strings: across the side street, over the lane's alleys, and lanterns under each canopy.
		local function x(v: number): number
			return s * v
		end
		for k, z in { -32, 0, 12 } do
			lanternString(overhead, Vector3.new(x(-56), 13, z), Vector3.new(x(-40), 13, z), 30, k)
		end
		lanternString(overhead, Vector3.new(x(-34), 9, -8), Vector3.new(x(-34), 9, -4), nil, 1)
		lanternString(overhead, Vector3.new(x(-20), 9, 16), Vector3.new(x(-16), 9, 16), nil, 2)
		for k, ax in { -32, -16 } do
			lanternString(overhead, Vector3.new(x(ax), 9, -40), Vector3.new(x(ax), 9, -36), nil, k)
		end
		wallLantern(overhead, Vector3.new(x(-56), 11, -52), Vector3.zAxis)
		wallLantern(overhead, Vector3.new(x(-60), 11, -36), -Vector3.zAxis)
		wallLantern(overhead, Vector3.new(x(-56), 11, -16), Vector3.xAxis * -s)
		wallLantern(overhead, Vector3.new(x(-40), 11, -16), Vector3.xAxis * s)
		wallLantern(overhead, Vector3.new(x(-34), 11, 24), Vector3.zAxis)
		wallLantern(overhead, Vector3.new(x(-30), 11, 40), -Vector3.zAxis)
		wallLantern(overhead, Vector3.new(x(-8), 11, -46), Vector3.xAxis * -s)
		wallLantern(overhead, Vector3.new(x(-8), 11, 16), Vector3.xAxis * -s)
		lanternPost(market, x(18), 62)
	end

	-- The main street's gate wall and gate, its checkpoint between the houses past the canopy.
	MapKit.slab(walls, "SouthGateWall", "X", -8, 8, -64, 1, 0, 20, WALLS)
	box(walls, "SouthGateWallCoping", -8.2, 19.75, -66.2, 8.2, 21, -63.8, TRIM)
	MapKit.gate(walls, "South", "X", -6, 6, -64, 1, 0, GATE_WALL)
	MapKit.marker(
		model,
		"CheckpointSouth",
		Vector3.new(0, 3, -30),
		Vector3.new(15.8, 6, 4),
		{ "Checkpoint", "NoBuild" }
	)
	for _, c in MID_CANOPIES do
		canopy(overhead, "MainCanopy", c, 3)
	end
	lanternString(overhead, Vector3.new(-8, 13, -60), Vector3.new(8, 13, -60), 30, 0)
	lanternString(overhead, Vector3.new(-8, 13, -28), Vector3.new(8, 13, -28), 30, 1)

	-- The square: lantern strings criss-crossing it, east-west over north-south.
	for k, z in { -16, 0 } do
		lanternString(overhead, Vector3.new(-28, 15, z), Vector3.new(28, 15, z), 36, k)
	end
	for k, sx in { -12, 12 } do
		lanternString(overhead, Vector3.new(sx, 13, -24), Vector3.new(sx, 13, 8), 32, k + 1)
	end

	-- The plaza: its north wall, lantern strings, the Core on its dais; players start here; the shop in a corner.
	MapKit.slab(walls, "PlazaNorth", "X", -20, 20, 64, -1, 0, 24, WALLS)
	box(walls, "PlazaNorthCoping", -20.2, 23.75, 63.8, 20.2, 25, 66.2, TRIM)
	for i, bx in { -14, -6, 2, 10 } do
		onFace(walls, "Banner", "X", 64, -1, bx, bx + 4, 9, 20, 0.1, 0.3, CLOTH[i])
		onFace(walls, "BannerRod", "X", 64, -1, bx - 0.4, bx + 4.4, 20, 20.4, 0.1, 0.5, GOLD)
	end
	for k, z in { 44, 52, 60 } do
		lanternString(overhead, Vector3.new(-20, 16, z), Vector3.new(20, 16, z), 36, k)
	end
	box(market, "Dais", -4, 0, 48, 4, 2, 56, TRIM)
	part(model, "Core", Vector3.new(0, 6, 52), Vector3.new(6, 6, 6), nil, CORE, { "Core" }).CanCollide = false
	MapKit.marker(model, "PlayerSpawn", Vector3.new(0, 0.5, 36), Vector3.new(8, 1, 8), { "PlayerSpawn" })
	MapKit.marker(model, "ShopStall", Vector3.new(-12, 5.5, 58), Vector3.new(9, 11, 7), { "ShopStall", "NoBuild" })
	MapKit.marker(model, "ShopStallNoBuild", Vector3.new(-12, 5.5, 58), Vector3.new(12, 11, 12), { "NoBuild" })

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
