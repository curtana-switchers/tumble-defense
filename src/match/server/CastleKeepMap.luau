--!strict
-- Castle Keep (DESIGN: Maps), built in code when the match server starts (layout approved by the user 2026-11-09).
-- Three regions: the grass Entrance (purple) at
-- ground level inside the north gate; the open-air Hedge Garden (green), raised on cobblestone, reached by a ramp on
-- either side of its middle platform; and the Castle (blue), raised to the Garden's height, whose two wings and Core
-- hall form a U round the Garden. The Entrance's walls are low, to see the world beyond, all but the north gate's
-- surround. The shop stands in an alcove in the back wall, behind the Core.
-- Lanes: 1 (north gate) crosses the Entrance and the Garden, then the south passage into the Core hall (the funnel
-- near the Core). 2 (west gate, raised with the Castle) crosses the west wing and its doorway into the Garden, or takes
-- the postern down to the Core hall. 3 (east gate, raised, low on the east wall) walks the cloister to the Core hall.
-- Redirects (Barricades close a doorway and routes take the next): each wing's doorway into the Garden joins lanes 2
-- and 3 to lane 1's path, and lane 1 to the wings.
-- x -80..80, z -74..66 (z +north). Layout: MapPlan, read the rows below as a top-down picture.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local MapKit = require(script.Parent.MapKit)
local MapPlan = require(script.Parent.MapPlan)

local ID = "CastleKeep"
local WEST, NORTH = -80, 66
local RAISE = 6 -- the Hedge Garden's and the Castle's floors
local CASTLE_ROOF = RAISE + 24 -- underside of the Castle's roofs
local INNER = CASTLE_ROOF + 3 -- inner walls, one cell thick, and pillars (a stud over the 2-thick roofs)
local WALL = INNER + 4 -- curtain walls' tops
local MASS = CASTLE_ROOF -- the flat roofs of the buildings between rooms
local LOW_WALL = 12 -- the walls round the Entrance, low enough to see the world beyond
local HEDGE = RAISE + 4 -- hedges' tops
local CORE_Z = -46

local look = MapKit.look
local CASTLE = look("8A8780", Enum.Material.Cobblestone)
local FLAGS = look("A29D93", Enum.Material.Slate)
local CASTLE_WALLS = look("9A9184", Enum.Material.Brick)
local OUTER = look("8C857A", Enum.Material.Brick)
local TRIM = look("6E6A66", Enum.Material.Slate)
local COBBLE = look("8E8A84", Enum.Material.Cobblestone)
local ENTRANCE = look("6F9447", Enum.Material.Grass)
local GARDEN = look("7DA552", Enum.Material.Grass)
local HEDGES = look("3D6B2C", Enum.Material.LeafyGrass)
local HEDGE_FOOT = look("2C4F20", Enum.Material.LeafyGrass)
local IVY = look("456F32", Enum.Material.LeafyGrass)
local DIRT = look("8A6A48", Enum.Material.Ground)
local ROOFS = look("6E4A32", Enum.Material.WoodPlanks)
local BEAM = look("5A3A26", Enum.Material.Wood)
local MASS_TOP = look("5C5754", Enum.Material.Slate)
local PATH = look("A0968A", Enum.Material.Cobblestone)
local BANNER = look("C84B4B", Enum.Material.Fabric)
local CARPET = look("A8323A", Enum.Material.Fabric)
local GOLD = look("E2B84A", Enum.Material.Metal)
local CRATE = look("9C7448", Enum.Material.WoodPlanks)
local FLAME = look("FFB347", Enum.Material.Neon)
local LAMP = look("FFDDA6", Enum.Material.Neon)
local FLOWERS = {
	look("F2A7C3", Enum.Material.SmoothPlastic),
	look("F7E07A", Enum.Material.SmoothPlastic),
	look("F4F1EA", Enum.Material.SmoothPlastic),
}
local LIGHT = Color3.fromRGB(255, 196, 130)
local CORE = look("5AD8FF", Enum.Material.Neon)

local KEYS: { [string]: MapPlan.Key } = {
	["#"] = { kind = "Solid", top = WALL, look = OUTER, cap = TRIM },
	["+"] = { kind = "Solid", top = INNER, look = CASTLE_WALLS },
	L = { kind = "Solid", top = LOW_WALL, look = OUTER, cap = TRIM },
	x = { kind = "Solid", top = MASS, look = MASS_TOP },
	O = { kind = "Solid", top = INNER, look = TRIM },
	c = { kind = "Floor", top = RAISE, look = CASTLE, cap = CASTLE_WALLS },
	e = { kind = "Floor", top = 0, look = ENTRANCE },
	G = { kind = "Floor", top = RAISE, look = GARDEN, cap = COBBLE },
	h = { kind = "Solid", top = HEDGE, look = HEDGES },
	-- Every pit here is cut into the raised floor: the walls beside it take their grids from that floor's top.
	o = { kind = "Pit", top = RAISE },
	r = { kind = "Ramp", top = 0, look = PATH },
}

-- col 0         1         2         3
--     0123456789012345678901234567890123456789
local ROWS = {
	"LLLLLLLLLLLLLLLLL######LLLLLLLLLLLLLLLLL", -- 0
	"LLLLLLLLLLLLLLLLL+eeee+LLLLLLLLLLLLLLLLL", -- 1
	"LLLLLLLLLLLLLLLLL+eeee+LLLLLLLLLLLLLLLLL", -- 2
	"LLLLLLLLLLeeeeeeeeeeeeeeeeeeeeLLLLLLLLLL", -- 3
	"LLLLLLLLLLeeeeeeeeeeeeeeeeeeeeLLLLLLLLLL", -- 4
	"LLLLLLLLLLeeeeeeeeeeeeeeeeeeeeLLLLLLLLLL", -- 5
	"#+++++++++eeeeeeeeeeeeeeeeeeee+++++++++#", -- 6
	"#+ccccccc+rrrrGGGGGGGGGGGGrrrr+ccccccc+#", -- 7
	"#+ccccccc+rrrrGGGGGGGGGGGGrrrr+ccccccc+#", -- 8
	"#+cccOOcc+rrrrGGGGGGGGGGGGrrrr+ccOOccc+#", -- 9
	"#ccccOOcccGGGGGGGGGGGGGGGGGGGG+ccOOccc+#", -- 10
	"#cccccccccGGGGGGGGGGGGGGGGGGGG+ccccccc+#", -- 11
	"#cccccccccGGhhhhGGGGGGGGhhhhGG+ccccccc+#", -- 12
	"#cccccccccGGGGGGGGGGGGGGGGGGGGcccccccc+#", -- 13
	"#+cccccoo+GGGGGGGGGGGGGGGGGGGGcccccccc+#", -- 14
	"#+cccccoo+GGGGGGGGGGGGGGGGGGGGcccccccc+#", -- 15
	"#+cccccoo+GGhhhhGGGGGGGGhhhhGGcccccccc+#", -- 16
	"#+cccccoo+GGGGGGGGGGGGGGGGGGGG+ccccccc+#", -- 17
	"#+++cccoo+GGGGGGGGGGGGGGGGGGGG+cccccccc#", -- 18
	"#xx+cccoo+++++++++cccc+++++++++cccccccc#", -- 19
	"#xx+cccoo+xxxxxxx+cccc+xxxxxxx+cccccccc#", -- 20
	"#xx+cccoo+++++++++cccc+++++++++cccccccc#", -- 21
	"#xx+cccoo+cooooooccccccooooooc+cccc++++#", -- 22
	"#xx+cccoo+cooooooccccccooooooc+cccc+xxx#", -- 23
	"#xx+cccoo+cccccccccccccccccccc+cccc+xxx#", -- 24
	"#xx+ccccc+cccccccccccccccccccc+cccc+xxx#", -- 25
	"#xx+ccccccccccccccccccccccccccccccc+xxx#", -- 26
	"#xx+cccccccccOOcccccccccOOccccccccc+xxx#", -- 27
	"#xx+cccccccccOOcccccccccOOccccccccc+xxx#", -- 28
	"#xx+ccccccccccccccccccccccccccccccc+xxx#", -- 29
	"#xx+ccccc+cccccccccccccccccccc+cccc+xxx#", -- 30
	"#xx+ccccc+cccccccccccccccccccc+cccc+xxx#", -- 31
	"##################cccc##################", -- 32
	"##################cccc##################", -- 33
	"########################################", -- 34
}

local CastleKeepMap = {}

-- The Castle's ceilings: { c0, r0, c1, r1, underside }.
local CASTLE_ROOFS = {
	{ 1, 10, 1, 13, CASTLE_ROOF }, -- lane 2's entry
	{ 2, 7, 8, 17, CASTLE_ROOF }, -- the west wing
	{ 4, 18, 8, 31, CASTLE_ROOF }, -- the west postern
	{ 31, 7, 37, 17, CASTLE_ROOF }, -- the east wing
	{ 31, 18, 38, 21, CASTLE_ROOF }, -- the cloister's top and lane 3's entry
	{ 31, 22, 34, 31, CASTLE_ROOF }, -- the cloister
	{ 18, 19, 21, 21, CASTLE_ROOF }, -- the south passage
	{ 9, 22, 30, 31, CASTLE_ROOF }, -- the Core hall
	{ 18, 32, 21, 33, CASTLE_ROOF }, -- the shop's alcove behind the Core
	{ 9, 10, 9, 13, CASTLE_ROOF }, -- the west wing's doorway into the Garden
	{ 30, 13, 30, 16, CASTLE_ROOF }, -- the east wing's doorway into the Garden
}

local box, part, ghost, folder = MapKit.box, MapKit.part, MapKit.ghost, MapKit.folder

-- Cells c0..c1, r0..r1 as world x0, z0, x1, z1.
local function rect(c0: number, r0: number, c1: number, r1: number): (number, number, number, number)
	return WEST + c0 * 4, NORTH - (r1 + 1) * 4, WEST + (c1 + 1) * 4, NORTH - r0 * 4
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

-- A box on a wall face: u0..u1 along it, y0..y1, standing off0..off1 out from it.
local function onFace(
	parent: Instance,
	name: string,
	face: MapPlan.Face,
	u0: number,
	u1: number,
	y0: number,
	y1: number,
	off0: number,
	off1: number,
	style: MapKit.Look
): BasePart
	local a, b = face.v + face.out * off0, face.v + face.out * off1
	local p0 = MapKit.at(face.along, u0, y0, math.min(a, b))
	local p1 = MapKit.at(face.along, u1, y1, math.max(a, b))
	return decor(parent, name, p0.X, p0.Y, p0.Z, p1.X, p1.Y, p1.Z, style)
end

local function light(p: BasePart, range: number, brightness: number)
	local glow = Instance.new("PointLight")
	glow.Range, glow.Brightness, glow.Color = range, brightness, LIGHT
	glow.Parent = p
end

local function underRoof(x: number, z: number): boolean
	local c, r = math.floor((x - WEST) / 4), math.floor((NORTH - z) / 4)
	for _, roof in CASTLE_ROOFS do
		if c >= roof[1] and c <= roof[3] and r >= roof[2] and r <= roof[4] then
			return true
		end
	end
	return false
end

-- Battlements on the curtain and the Entrance's low walls: a merlon centred on every cell edge that drops away (to
-- lower ground, a lower wall or outside the map), so they come evenly every 4 studs on both sides of a wall.
local CRENELLATED = { ["#"] = true, L = true }
local function crenellate(parent: Instance)
	local function topAt(c: number, r: number): number?
		local row = ROWS[r + 1]
		if not row or c < 0 or c >= #row then
			return nil
		end
		local key = KEYS[string.sub(row, c + 1, c + 1)]
		return if key.kind == "Solid" then key.top else -math.huge
	end
	for r = 0, #ROWS - 1 do
		for c = 0, #ROWS[1] - 1 do
			local char = string.sub(ROWS[r + 1], c + 1, c + 1)
			if not CRENELLATED[char] then
				continue
			end
			local wallTop = KEYS[char].top
			local top = wallTop + 1 -- over the cap
			local x0, z0, x1, z1 = rect(c, r, c, r)
			local xm, zm = (x0 + x1) / 2, (z0 + z1) / 2
			for _, d in { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
				local near = topAt(c + d[1], r + d[2])
				if near == nil or near < wallTop then
					if d[1] == 0 then
						-- The row above (d -1) is north, +z.
						local edge = if d[2] < 0 then z1 else z0
						local inner = if d[2] < 0 then edge - 1 else edge + 1
						decor(
							parent,
							"Merlon",
							xm - 1,
							top,
							math.min(edge, inner),
							xm + 1,
							top + 2,
							math.max(edge, inner),
							TRIM
						)
					else
						local edge = if d[1] < 0 then x0 else x1
						local inner = if d[1] < 0 then edge + 1 else edge - 1
						decor(
							parent,
							"Merlon",
							math.min(edge, inner),
							top,
							zm - 1,
							math.max(edge, inner),
							top + 2,
							zm + 1,
							TRIM
						)
					end
				end
			end
		end
	end
end

-- Banners centred on each wall of the Castle, torches either side of them, then banner and torch in turn outward,
-- every 8 studs; all above the trap grids (16 studs). Beams under its ceilings.
local function dressCastle(plan: MapPlan.Plan, parent: Instance)
	local hang = RAISE + 18
	for _, face in plan.faces do
		local middle = (face.u0 + face.u1) / 2
		local sample = MapKit.at(face.along, middle, 0, face.v + face.out * 2)
		if face.floor ~= RAISE or face.rows < 4 or face.u1 - face.u0 < 10 or not underRoof(sample.X, sample.Z) then
			continue
		end
		for k = 0, math.floor((face.u1 - face.u0) / 16) do
			local sides: { number } = if k == 0 then { 1 } else { -1, 1 }
			for _, side in sides do
				local u = middle + side * k * 8
				local point = MapKit.at(face.along, u, 0, face.v)
				local banner = k % 2 == 0
				local margin = if banner then 2.5 else 1.5
				-- The shop's alcove has the great banner in the middle.
				local behindCore = math.abs(point.X) < 7 and point.Z < -66
				if u - margin < face.u0 or u + margin > face.u1 or behindCore then
					continue
				end
				if banner then
					onFace(parent, "Banner", face, u - 1.5, u + 1.5, hang - 4, hang + 3, 0.05, 0.2, BANNER)
					onFace(parent, "BannerBadge", face, u - 0.5, u + 0.5, hang - 0.5, hang + 0.5, 0.2, 0.3, GOLD)
					onFace(parent, "BannerRod", face, u - 2, u + 2, hang + 3, hang + 3.4, 0.05, 0.5, GOLD)
				else
					onFace(parent, "Sconce", face, u - 0.4, u + 0.4, hang - 1.2, hang, 0, 0.8, MapKit.IRON)
					local flame = onFace(parent, "Flame", face, u - 0.3, u + 0.3, hang, hang + 0.9, 0.2, 0.8, FLAME)
					flame.CastShadow = false
					light(flame, 18, 0.8)
				end
			end
		end
	end
	-- Beams under the ceilings, all running east-west on one 12-stud lattice through the Core (the chandelier hangs
	-- from one), clear of each ceiling's edges.
	for i, roof in CASTLE_ROOFS do
		local x0, z0, x1, z1 = rect(roof[1], roof[2], roof[3], roof[4])
		local y = roof[5]
		local z = CORE_Z + math.ceil((z0 + 1.5 - CORE_Z) / 12) * 12
		-- None in one-cell doorways and entries: their lintels fill them.
		while z <= z1 - 1.5 and roof[3] > roof[1] do
			decor(parent, `Beam{i}`, x0, y - 0.5, z - 0.6, x1, y, z + 0.6, BEAM)
			z += 12
		end
	end
end

-- Stone over a doorway from 18 studs up, with a corbel each side, so the redirect doorways read as doors.
local function doorway(parent: Instance, along: string, u0: number, u1: number, v0: number, v1: number, top: number)
	local function piece(name: string, a: number, b: number, y0: number, y1: number)
		local p0, p1 = MapKit.at(along, a, y0, v0), MapKit.at(along, b, y1, v1)
		decor(parent, name, p0.X, p0.Y, p0.Z, p1.X, p1.Y, p1.Z, CASTLE_WALLS)
	end
	piece("Lintel", u0, u1, RAISE + 18, top)
	piece("Corbel", u0, u0 + 1.5, RAISE + 16.5, RAISE + 18)
	piece("Corbel", u1 - 1.5, u1, RAISE + 16.5, RAISE + 18)
end

local function dressDoorways(parent: Instance)
	doorway(parent, "Z", 10, 26, -44, -40, CASTLE_ROOF) -- west wing to the Garden
	decor(parent, "LintelFace", -40, CASTLE_ROOF, 10, -39.8, INNER, 26, CASTLE_WALLS)
	doorway(parent, "Z", -2, 14, 40, 44, CASTLE_ROOF) -- east wing to the Garden
	decor(parent, "LintelFace", 39.8, CASTLE_ROOF, -2, 40, INNER, 14, CASTLE_WALLS)
	doorway(parent, "Z", -54, -38, -44, -40, CASTLE_ROOF) -- west postern to the Core hall
	doorway(parent, "Z", -54, -38, 40, 44, CASTLE_ROOF) -- cloister to the Core hall
	doorway(parent, "X", -8, 8, -14, -9.8, CASTLE_ROOF) -- the south passage, Garden end
	decor(parent, "LintelFace", -8, CASTLE_ROOF, -10, 8, INNER, -9.8, CASTLE_WALLS) -- over the passage roof's edge
	doorway(parent, "X", -8, 8, -22, -18, CASTLE_ROOF) -- the south passage, Core hall end
end

-- A low plinth (under 0.6, so it blocks no cell) and a capital under the ceiling.
local function dressPillars(parent: Instance)
	for _, c in { { 33, 9 }, { 5, 9 }, { 24, 27 }, { 13, 27 } } do
		local x0, z0, x1, z1 = rect(c[1], c[2], c[1] + 1, c[2] + 1)
		decor(parent, "PillarFoot", x0 - 0.5, RAISE, z0 - 0.5, x1 + 0.5, RAISE + 0.5, z1 + 0.5, TRIM)
		decor(parent, "PillarHead", x0 - 0.5, CASTLE_ROOF - 1.5, z0 - 0.5, x1 + 0.5, CASTLE_ROOF, z1 + 0.5, TRIM)
	end
end

-- A stone lip round each pit and a broken iron grate hanging into each end.
local function dressPits(parent: Instance)
	-- Lipped sides: none against a wall.
	local pits: { { cells: { number }, sides: string } } = {
		{ cells = { 23, 22, 28, 23 }, sides = "SWE" },
		{ cells = { 11, 22, 16, 23 }, sides = "SWE" },
		{ cells = { 7, 14, 8, 24 }, sides = "NSW" },
	}
	for i, pit in pits do
		local c = pit.cells
		local x0, z0, x1, z1 = rect(c[1], c[2], c[3], c[4])
		local y0, y1 = RAISE, RAISE + 0.3
		local sides = pit.sides
		local w0 = if string.find(sides, "W") then x0 - 0.6 else x0
		local e1 = if string.find(sides, "E") then x1 + 0.6 else x1
		if string.find(sides, "N") then
			decor(parent, "PitLip", w0, y0, z1, e1, y1, z1 + 0.6, TRIM)
		end
		if string.find(sides, "S") then
			decor(parent, "PitLip", w0, y0, z0 - 0.6, e1, y1, z0, TRIM)
		end
		if string.find(sides, "W") then
			decor(parent, "PitLip", x0 - 0.6, y0, z0, x0, y1, z1, TRIM)
		end
		if string.find(sides, "E") then
			decor(parent, "PitLip", x1, y0, z0, x1 + 0.6, y1, z1, TRIM)
		end
		-- A grate hangs into each end of the pit (west and east for wide pits, north and south for long ones).
		local wide = x1 - x0 >= z1 - z0
		local span = if wide then z1 - z0 - 0.8 else x1 - x0 - 0.8
		local hinges: { CFrame } = if wide
			then {
				CFrame.new(x0 + 0.3, RAISE - 0.3, (z0 + z1) / 2) * CFrame.Angles(0, 0, -0.9),
				CFrame.new(x1 - 0.3, RAISE - 0.3, (z0 + z1) / 2) * CFrame.Angles(0, math.pi, -0.9),
			}
			else {
				CFrame.new((x0 + x1) / 2, RAISE - 0.3, z1 - 0.3) * CFrame.Angles(-0.9, 0, 0),
				CFrame.new((x0 + x1) / 2, RAISE - 0.3, z0 + 0.3)
					* CFrame.Angles(0, math.pi, 0)
					* CFrame.Angles(-0.9, 0, 0),
			}
		for e, hinge in hinges do
			local grate = folder(parent, `Grate{i}_{e}`)
			for k = 0, 3 do
				local across = -span / 2 + k * span / 3
				local offset = if wide then CFrame.new(1.6, 0, across) else CFrame.new(across, 0, -1.6)
				local size = if wide then Vector3.new(3.2, 0.3, 0.3) else Vector3.new(0.3, 0.3, 3.2)
				local bar = ghost(part(grate, "GrateBar", Vector3.zero, size, nil, MapKit.IRON))
				bar.CFrame = hinge * offset
			end
			local crossSize = if wide then Vector3.new(0.3, 0.3, span) else Vector3.new(span, 0.3, 0.3)
			local cross = ghost(part(grate, "GrateRail", Vector3.zero, crossSize, nil, MapKit.IRON))
			cross.CFrame = hinge * (if wide then CFrame.new(2.6, 0.31, 0) else CFrame.new(0, 0.31, -2.6))
		end
	end
end

-- The Core hall: a stepped dais, a red carpet up from the south passage, a great banner over the shop in the alcove
-- behind and an iron chandelier over the Core.
local function dressHall(parent: Instance)
	decor(parent, "DaisStep", -8, RAISE - 0.5, -54, 8, RAISE + 1, -38, TRIM)
	decor(parent, "Carpet", -4, RAISE, -38, 4, RAISE + 0.1, -22, CARPET)
	decor(parent, "CarpetEdge", -4.4, RAISE, -38, -4, RAISE + 0.1, -22, GOLD)
	decor(parent, "CarpetEdge", 4, RAISE, -38, 4.4, RAISE + 0.1, -22, GOLD)
	decor(parent, "GreatBanner", -5, RAISE + 13, -70, 5, RAISE + 23, -69.8, BANNER)
	decor(parent, "GreatBannerBadge", -1.5, RAISE + 17, -69.8, 1.5, RAISE + 20, -69.7, GOLD)
	decor(parent, "GreatBannerRod", -6, RAISE + 23, -70, 6, RAISE + 23.5, -69.5, GOLD)
	for _, c in { { -28, -58 }, { 16, -40 }, { -36, -40 } } do
		decor(parent, "Flagstones", c[1], RAISE, c[2], c[1] + 4, RAISE + 0.1, c[2] + 4, FLAGS)
	end
	local y = CASTLE_ROOF - 7
	decor(parent, "ChandelierChain", -0.15, y, -46.15, 0.15, CASTLE_ROOF - 0.5, -45.85, MapKit.IRON)
	decor(parent, "ChandelierBar", -3, y - 0.3, -49.3, 3, y, -48.7, MapKit.IRON)
	decor(parent, "ChandelierBar", -3, y - 0.3, -43.3, 3, y, -42.7, MapKit.IRON)
	decor(parent, "ChandelierBar", -3.3, y - 0.3, -48.7, -2.7, y, -43.3, MapKit.IRON)
	decor(parent, "ChandelierBar", 2.7, y - 0.3, -48.7, 3.3, y, -43.3, MapKit.IRON)
	for _, c in { { -3, -49 }, { 3, -49 }, { -3, -43 }, { 3, -43 } } do
		local candle = decor(parent, "Candle", c[1] - 0.2, y, c[2] - 0.2, c[1] + 0.2, y + 0.8, c[2] + 0.2, FLAME)
		candle.CastShadow = false
	end
	local glow = decor(parent, "ChandelierGlow", -0.2, y - 0.6, -46.2, 0.2, y - 0.3, -45.8, FLAME)
	glow.CastShadow = false
	light(glow, 40, 1.2)
end

-- The Hedge Garden: a worn path from both ramps to the south passage, hedges with a dark foot and flowers, ivy on
-- the platform's cliff, a lamp post at each of its front corners.
local function dressGarden(parent: Instance)
	local top = RAISE + 0.1
	decor(parent, "Path", -34, RAISE, 20, 34, top, 24, DIRT)
	decor(parent, "Path", -34, RAISE, 24, -30, top, 26, DIRT)
	decor(parent, "Path", 30, RAISE, 24, 34, top, 26, DIRT)
	decor(parent, "Path", -3, RAISE, -10, 3, top, 20, DIRT)
	local seed = 0
	for _, h in { { 12, 12, 15 }, { 24, 12, 27 }, { 12, 16, 15 }, { 24, 16, 27 } } do
		local x0, z0, x1, z1 = rect(h[1], h[2], h[3], h[2])
		decor(parent, "HedgeFoot", x0 - 0.15, RAISE, z0 - 0.15, x1 + 0.15, RAISE + 1, z1 + 0.15, HEDGE_FOOT)
		for k = 1, 5 do
			seed += 1
			local x = x0 + 1.4 + (k - 1) * (x1 - x0 - 2.8) / 4
			local z = z0 + 1.2 + (seed * 0.7) % 1.6
			local flower =
				decor(parent, "Flower", x - 0.3, HEDGE, z - 0.3, x + 0.3, HEDGE + 0.5, z + 0.3, FLOWERS[seed % 3 + 1])
			flower.CastShadow = false
		end
	end
	for _, ivy in { { -23, 3.5, -17 }, { -14, 2, -8 }, { -2, 4, 3 }, { 7, 2.5, 13 }, { 17, 3, 22 } } do
		decor(parent, "Ivy", ivy[1], ivy[2], 38, ivy[3], RAISE - 0.4, 38.2, IVY)
	end
	for _, x in { -22, 22 } do
		decor(parent, "LampPost", x - 0.4, RAISE, 35.6, x + 0.4, RAISE + 8, 36.4, MapKit.IRON)
		decor(parent, "LampCap", x - 0.9, RAISE + 9.6, 35.1, x + 0.9, RAISE + 10, 36.9, MapKit.IRON)
		local lamp = decor(parent, "Lamp", x - 0.7, RAISE + 8, 35.3, x + 0.7, RAISE + 9.6, 36.7, LAMP)
		lamp.CastShadow = false
		light(lamp, 24, 0.7)
	end
end

-- The Entrance: a dirt track from the gate to both ramps, crates and a barrel in its back corners.
local function dressEntrance(parent: Instance)
	decor(parent, "Track", -3, 0, 46, 3, 0.1, 62, DIRT)
	decor(parent, "Track", -34, 0, 42, 34, 0.1, 46, DIRT)
	decor(parent, "Track", -34, 0, 38, -30, 0.1, 42, DIRT)
	decor(parent, "Track", 30, 0, 38, 34, 0.1, 42, DIRT)
	for _, side in { -1, 1 } do
		local x = side * 38
		decor(parent, "Crate", x - 1.5, 0, 50.5, x + 1.5, 3, 53.5, CRATE)
		decor(parent, "Crate", x - 1.1, 3, 51, x + 1.1, 5.2, 53.2, CRATE)
		local barrel = ghost(
			part(
				parent,
				"Barrel",
				Vector3.new(x - side * 3.4, 1.2, 52),
				Vector3.new(2.4, 2.4, 2.4),
				CFrame.Angles(0, 0, math.pi / 2),
				CRATE
			)
		) :: Part
		barrel.Shape = Enum.PartType.Cylinder
	end
end

local function build(model: Model)
	local plan = MapPlan.build(model, WEST, NORTH, ROWS, KEYS, CASTLE_ROOFS, ROOFS)

	MapPlan.ramp(plan, "GardenWestRamp", 10, 7, 13, 9, RAISE, 0, "N", PATH)
	MapPlan.ramp(plan, "GardenEastRamp", 26, 7, 29, 9, RAISE, 0, "N", PATH)

	local dressing = folder(model, "Dressing")
	crenellate(dressing)
	dressCastle(plan, dressing)
	dressDoorways(dressing)
	dressPillars(dressing)
	dressPits(dressing)
	dressHall(dressing)
	dressGarden(dressing)
	dressEntrance(dressing)

	local gates = MapKit.folder(model, "Gates")
	-- Numbered in the order they open (Config.MAP_GROUP_RUNS `lanes`).
	MapKit.gate(gates, "Lane1North", "X", -6, 6, 62, -1, 0)
	MapKit.gate(gates, "Lane2West", "Z", 12, 24, -76, 1, 18, nil, RAISE)
	MapKit.gate(gates, "Lane3East", "Z", -20, -8, 76, -1, -14, nil, RAISE)

	-- Checkpoints in the Castle's four side doorways and the south passage into the Core hall (user 2026-11-09).
	local quarter = CFrame.Angles(0, math.pi / 2, 0)
	local stay = Vector3.new(15.8, 6, 4)
	local checkpoints: { { name: string, x: number, z: number } } = {
		{ name = "CheckpointWestGarden", x = -42, z = 18 },
		{ name = "CheckpointEastGarden", x = 42, z = 6 },
		{ name = "CheckpointWestHall", x = -42, z = -46 },
		{ name = "CheckpointEastHall", x = 42, z = -46 },
	}
	for _, spot in checkpoints do
		MapKit.marker(
			model,
			spot.name,
			Vector3.new(spot.x, RAISE + 3, spot.z),
			stay,
			{ "Checkpoint", "NoBuild" },
			quarter
		)
	end
	MapKit.marker(model, "CheckpointCore", Vector3.new(0, RAISE + 3, -20), stay, { "Checkpoint", "NoBuild" })

	MapKit.box(model, "Dais", -6, RAISE, -52, 6, RAISE + 2, -40, TRIM)
	MapKit.part(model, "Core", Vector3.new(0, RAISE + 8, -46), Vector3.new(6, 6, 6), nil, CORE, { "Core" }).CanCollide =
		false
	MapKit.marker(model, "PlayerSpawn", Vector3.new(0, RAISE + 0.5, -30), Vector3.new(8, 1, 8), { "PlayerSpawn" })
	-- The shop in its alcove behind the Core, its front (-Z) toward the hall (+Z).
	local front = CFrame.Angles(0, math.pi, 0)
	MapKit.marker(
		model,
		"ShopStall",
		Vector3.new(0, RAISE + 5.5, -66.5),
		Vector3.new(9, 11, 7),
		{ "ShopStall", "NoBuild" },
		front
	)
	MapKit.marker(model, "ShopStallNoBuild", Vector3.new(0, RAISE + 5.5, -66), Vector3.new(12, 11, 12), { "NoBuild" })

	-- A warm afternoon (MapService.loadArena).
	model:SetAttribute("LightingClockTime", 15.2)
	model:SetAttribute("LightingBrightness", 2.2)
	model:SetAttribute("LightingAmbient", Color3.fromRGB(92, 86, 80))
	model:SetAttribute("LightingOutdoorAmbient", Color3.fromRGB(140, 132, 122))
	model:SetAttribute("LightingExposureCompensation", 0)
end

function CastleKeepMap.build(): Model
	local model = Instance.new("Model")
	model.Name = ID
	build(model)
	model.WorldPivot = Config.ARENA_ORIGIN
	return model
end

CastleKeepMap.ID = ID

return CastleKeepMap
