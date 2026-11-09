--!strict
-- Castle Keep (DESIGN: Maps), built in code when the match server starts. A castle interior, mirrored east-west:
-- two gatehouses in the south wall (an EnemySpawn each), and from each a lane runs north up the castle's side, past a
-- pit along its inner edge, turns in under a roof and through a checkpoint gate into the throne hall, where both
-- lanes meet at the Core on its dais. Between the lanes lies the inner ward, closed to enemies (its archways are too
-- narrow for a walk cell, ROBLOX.md, Maps): players take the hall's archway into the chapel and the ward, and from
-- the ward an archway onto each lane past its pit, and over the ward's ruined wall (a crate climb up either side,
-- the jump puzzle) to an archway into each gatehouse.
-- Interior x -64..64, z -56..56 (z +north); floors' tops at 0, walls WALL high. Lane walls are a walk cell thick:
-- two back-to-back GridSurface slabs, so traps mount on either face.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local MapKit = require(script.Parent.MapKit)

local ID = "CastleKeep"
local WALL = 20
local ROOF = 16 -- underside of the lane roofs
local RUIN = 12 -- the ward's ruined wall top
local ARCH = { half = 4, jamb = 1, top = 12 } -- an archway: its gap +-half, jambs inside it, the lintel from `top`
local CRATE = 4 -- a climb crate's footprint
local RISE = 3 -- each climb step's rise

type Look = { color: Color3, material: Enum.Material }
local function look(hex: string, material: Enum.Material): Look
	return { color = Color3.fromHex(hex), material = material }
end
local STONE = look("8E8A84", Enum.Material.Cobblestone)
local WALLS = look("9A968E", Enum.Material.Brick)
local TRIM = look("707076", Enum.Material.Slate)
local HALL = look("7A5A3C", Enum.Material.WoodPlanks)
local GRASS = look("647648", Enum.Material.Grass)
local ROOFS = look("6E4A32", Enum.Material.WoodPlanks)
local RUINS = look("7E7A72", Enum.Material.Slate)
local CRATES = look("9C7A54", Enum.Material.WoodPlanks)
local PIT = look("1A141F", Enum.Material.Slate)
local DOOR = look("1A141F", Enum.Material.SmoothPlastic)
local IRON = look("3A3A40", Enum.Material.Metal)
local BANNER = look("A8323A", Enum.Material.Fabric)
local GOLD = look("E2B84A", Enum.Material.Metal)
local THRONE = look("6B3E26", Enum.Material.Wood)
local CORE = look("5AD8FF", Enum.Material.Neon)
local MARKER = look("FF00FF", Enum.Material.SmoothPlastic)

-- Rotations by which way the part's +Y face points. Wall slabs: size (length, 2, height).
local UP = CFrame.identity
local DOWN = CFrame.new(0, 0, 0, 1, 0, 0, 0, -1, 0, 0, 0, -1)
local FACE_N = CFrame.new(0, 0, 0, 1, 0, 0, 0, 0, -1, 0, 1, 0) -- faces +Z, length along X
local FACE_S = CFrame.new(0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0) -- faces -Z, length along X
local FACE_E = CFrame.new(0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0) -- faces +X, length along Z
local FACE_W = CFrame.new(0, 0, 0, 0, -1, 0, 0, 0, 1, -1, 0, 0) -- faces -X, length along Z
-- An archway's springs (wedges under the lintel), for a wall along X; turned a quarter for one along Z.
local SPRING_LOW = CFrame.new(0, 0, 0, 0, 0, -1, 0, -1, 0, -1, 0, 0)
local SPRING_HIGH = CFrame.new(0, 0, 0, 0, 0, 1, 0, -1, 0, 1, 0, 0)
local QUARTER = CFrame.Angles(0, -math.pi / 2, 0)

local CastleKeepMap = {}

local model: Model

local function part(
	parent: Instance,
	name: string,
	position: Vector3,
	size: Vector3,
	rotation: CFrame?,
	style: Look,
	tags: { string }?,
	className: string?
): BasePart
	local p = Instance.new((className or "Part") :: any) :: BasePart
	p.Name = name
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = CFrame.new(position) * (rotation or UP)
	p.Color, p.Material = style.color, style.material
	for _, tag in tags or {} :: { string } do
		p:AddTag(tag)
	end
	p.Parent = parent
	return p
end

-- Seen but never touched, hit or walked around (enemies skip non-colliding parts).
local function ghost(p: BasePart): BasePart
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	return p
end

local function marker(name: string, position: Vector3, size: Vector3, tags: { string }, rotation: CFrame?): BasePart
	local p = ghost(part(model, name, position, size, rotation, MARKER, tags))
	p.Transparency, p.CastShadow = 1, false
	return p
end

local function folder(name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = model
	return f
end

-- A box from corner (x0, y0, z0) to (x1, y1, z1).
local function box(
	parent: Instance,
	name: string,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	style: Look
): BasePart
	return part(
		parent,
		name,
		Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		Vector3.new(x1 - x0, y1 - y0, z1 - z0),
		UP,
		style
	)
end

-- A floor grid from (x0, z0) to (x1, z1), its top at 0.
local function floor(parent: Instance, name: string, x0: number, z0: number, x1: number, z1: number, style: Look)
	part(
		parent,
		name,
		Vector3.new((x0 + x1) / 2, -1, (z0 + z1) / 2),
		Vector3.new(x1 - x0, 2, z1 - z0),
		UP,
		style,
		{ "GridSurface" }
	)
end

-- A wall's run: `along` "X" or "Z"; u is along the run, v across it. World point of (u, y, v).
local function at(along: string, u: number, y: number, v: number): Vector3
	return if along == "X" then Vector3.new(u, y, v) else Vector3.new(v, y, u)
end

-- A GridSurface wall slab 2 thick from u0 to u1 and y0 to y1, its face at v facing `facing` (+1/-1 along v).
local function slab(
	parent: Instance,
	name: string,
	along: string,
	u0: number,
	u1: number,
	v: number,
	facing: number,
	y0: number,
	y1: number
)
	local rotation = if along == "X"
		then (if facing > 0 then FACE_N else FACE_S)
		else (if facing > 0 then FACE_E else FACE_W)
	part(
		parent,
		name,
		at(along, (u0 + u1) / 2, (y0 + y1) / 2, v - facing),
		Vector3.new(u1 - u0, 2, y1 - y0),
		rotation,
		WALLS,
		{ "GridSurface" }
	)
end

-- A coping along the top of a run from u0 to u1, `width` across, centred on v.
local function coping(parent: Instance, name: string, along: string, u0: number, u1: number, v: number, width: number)
	local size = if along == "X" then Vector3.new(u1 - u0, 2.7, width) else Vector3.new(width, 2.7, u1 - u0)
	part(parent, name, at(along, (u0 + u1) / 2, WALL + 1.1, v), size, UP, TRIM)
end

-- A divider a walk cell thick along `along` from u0 to u1, centred on v: two back-to-back slabs, an archway at
-- each of `arches` (a u on a cell edge: its jambs close both cells either side, so only players pass), a coping
-- from cu0 to cu1 (default u0..u1; reach under a neighbour's coping's edge, never over it).
local function divider(
	parent: Instance,
	name: string,
	along: string,
	u0: number,
	u1: number,
	v: number,
	arches: { number }?,
	cu0: number?,
	cu1: number?
)
	local cuts: { number } = table.clone(arches or {})
	table.sort(cuts)
	local from = u0
	local function run(to: number, y0: number, y1: number, piece: string)
		slab(parent, `{name}{piece}A`, along, from, to, v - 2, -1, y0, y1)
		slab(parent, `{name}{piece}B`, along, from, to, v + 2, 1, y0, y1)
	end
	for i, a in cuts do
		run(a - ARCH.half, 0, WALL, tostring(i))
		from = a - ARCH.half
		run(a + ARCH.half, ARCH.top, WALL, `Lintel{i}`)
		from = a + ARCH.half
		local jambSize = if along == "X"
			then Vector3.new(ARCH.jamb, ARCH.top, 4.2)
			else Vector3.new(4.2, ARCH.top, ARCH.jamb)
		local springSize = Vector3.new(4.2, 2.5, 2.5)
		local turn = if along == "X" then CFrame.identity else QUARTER
		for side = -1, 1, 2 do
			local edge = a + side * (ARCH.half - ARCH.jamb / 2)
			part(parent, `{name}Jamb{i}`, at(along, edge, ARCH.top / 2, v), jambSize, UP, TRIM)
			part(
				parent,
				`{name}Spring{i}`,
				at(along, a + side * 1.75, ARCH.top - 1.25, v),
				springSize,
				turn * (if side < 0 then SPRING_LOW else SPRING_HIGH),
				TRIM,
				nil,
				"WedgePart"
			)
		end
	end
	run(u1, 0, WALL, tostring(#cuts + 1))
	coping(parent, `{name}Coping`, along, cu0 or u0, cu1 or u1, v, 4.4)
end

-- One side's lane walls, ward edge, pit, roofs and climb; `s` is -1 (west) or 1 (east). Everything is placed by
-- its west-side x times -s, so the east is the west's mirror.
local function side(s: number)
	local tag = if s < 0 then "West" else "East"
	local function x(west: number): number
		return west * -s
	end
	-- An x range given by its west-side ends, in increasing order.
	local function xs(a: number, b: number): (number, number)
		local p, q = x(a), x(b)
		return math.min(p, q), math.max(p, q)
	end

	local floors = model:FindFirstChild("Floor") :: Folder
	local a0, a1 = xs(-64, -36)
	floor(floors, `{tag}Gatehouse`, a0, -56, a1, -28, STONE)
	floor(floors, `{tag}LaneNorth`, a0, -8, a1, 8, STONE)
	local o0, o1 = xs(-64, -48)
	floor(floors, `{tag}PitOuter`, o0, -28, o1, -8, STONE)
	local i0, i1 = xs(-40, -36)
	floor(floors, `{tag}PitInner`, i0, -28, i1, -8, STONE)

	-- The pit along the lane's inner edge: a hole in the floor over a deep shaft.
	local pit = folder(`{tag}Pit`)
	local p0, p1 = xs(-48, -40)
	local w0, w1 = xs(-50, -38)
	box(pit, "PitBottom", p0, -42, -28, p1, -40, -8, PIT)
	local outer0, outer1 = xs(-50, -48)
	local inner0, inner1 = xs(-40, -38)
	box(pit, "PitWallOuter", outer0, -40, -28, outer1, -2, -8, PIT)
	box(pit, "PitWallInner", inner0, -40, -28, inner1, -2, -8, PIT)
	box(pit, "PitWallSouth", w0, -40, -30, w1, -2, -28, PIT)
	box(pit, "PitWallNorth", w0, -40, -8, w1, -2, -6, PIT)
	local tumble = box(pit, "TumblePit", p0, -40, -28, p1, -4, -8, MARKER)
	ghost(tumble).Transparency = 1
	tumble.CastShadow = false
	tumble:AddTag("TumblePit")

	-- Walls: the lane's inner wall (archways onto the lane past the pit and into the gatehouse), the turn's south
	-- wall over the ward, the chapel's side and the hall's south wall west of the lane's mouth.
	local walls = model:FindFirstChild("Walls") :: Folder
	divider(walls, `{tag}LaneInner`, "Z", -56, 12, x(-38), { -48, 0 }, -55.8, 12.2)
	local t0, t1 = xs(-36, -20)
	divider(walls, `{tag}TurnSouth`, "X", t0, t1, 10, nil, if s < 0 then -35.8 else 20.2, if s < 0 then -20.2 else 35.8)
	divider(walls, `{tag}Chapel`, "Z", 8, 32, x(-18), nil, 7.8, 32.2)
	local h0, h1 = xs(-64, -36)
	divider(walls, `{tag}HallSouth`, "X", h0, h1, 30, nil, if s < 0 then -63.8 else 35.8, if s < 0 then -35.8 else 63.8)

	-- Roofs over the gatehouse and the lane's turn: ceiling grids.
	local roofs = model:FindFirstChild("Roofs") :: Folder
	local g0, g1 = xs(-64, -40)
	part(
		roofs,
		`{tag}GatehouseRoof`,
		Vector3.new((g0 + g1) / 2, ROOF + 1, -48),
		Vector3.new(g1 - g0, 2, 16),
		DOWN,
		ROOFS
	) -- no grid: the gate's no-trap zone would leave only a 1-cell strip down each side
	local r0, r1 = xs(-64, -36)
	part(
		roofs,
		`{tag}TurnRoof`,
		Vector3.new((r0 + r1) / 2, ROOF + 1, 20),
		Vector3.new(r1 - r0, 2, 16),
		DOWN,
		ROOFS,
		{ "GridSurface" }
	)

	-- The gate across the turn, between the inner wall's end and the hall wall's: every enemy crosses it.
	marker(
		`Checkpoint{tag}`,
		Vector3.new(x(-38), 3, 20),
		Vector3.new(15.8, 6, 4),
		{ "Checkpoint", "NoBuild" },
		CFrame.Angles(0, math.pi / 2, 0)
	)

	-- The gatehouse: a barred gate in the south wall, the spawn before it.
	local gate = folder(`{tag}Gate`)
	local d0, d1 = xs(-58, -46)
	ghost(box(gate, "Doorway", d0, 0, -56, d1, 12, -55.6, DOOR))
	for i = 0, 5 do
		local bx = x(-57 + i * 2.2)
		ghost(box(gate, "Bar", bx - 0.2, 0, -55.6, bx + 0.2, 12, -55.2, IRON))
	end
	for _, y in { 4, 8 } do
		ghost(box(gate, "Rail", d0, y - 0.2, -55.55, d1, y + 0.2, -55.3, IRON))
	end
	marker(`EnemySpawn{tag}`, Vector3.new(x(-52), 0.5, -49), Vector3.new(8, 1, 8), { "EnemySpawn" })
	MapKit.gateNoBuild(gate, `{tag}GateNoBuild`, "X", x(-52), -56, 1)

	-- The jump puzzle: crate climbs up either side of the ruined wall, three steps of RISE each, CRATE square with
	-- gaps of 2 between them and 3 to the wall.
	local climb = folder(`{tag}Climb`)
	local function crates(name: string, westX: number, z: number, count: number)
		for level = 1, count do
			local inset = if level == 1 then 0 else 0.2
			local cx0, cx1 = xs(westX - CRATE / 2 + inset, westX + CRATE / 2 - inset)
			box(
				climb,
				`{name}Crate{level}`,
				cx0,
				(level - 1) * RISE,
				z - CRATE / 2 + inset,
				cx1,
				level * RISE,
				z + CRATE / 2 - inset,
				CRATES
			)
		end
	end
	-- North side (from the ward's north half), climbing east; south side, climbing west.
	crates("North1", -30, -15, 1)
	crates("North2", -24, -15, 2)
	crates("North3", -18, -15, 3)
	crates("South1", -6, -29, 1)
	crates("South2", -12, -29, 2)
	crates("South3", -18, -29, 3)
end

local function build()
	local floors = folder("Floor")
	folder("Walls")
	folder("Roofs")
	floor(floors, "Hall", -64, 32, 64, 56, HALL)
	floor(floors, "North", -64, 8, 64, 32, STONE)
	floor(floors, "Ward", -36, -56, 36, 8, GRASS)
	side(-1)
	side(1)

	-- Outer walls (inward GridSurfaces), corner posts, copings.
	local walls = model:FindFirstChild("Walls") :: Folder
	slab(walls, "SouthWall", "X", -64, 64, -56, 1, 0, WALL)
	slab(walls, "NorthWall", "X", -64, 64, 56, -1, 0, WALL)
	slab(walls, "WestWall", "Z", -56, 56, -64, 1, 0, WALL)
	slab(walls, "EastWall", "Z", -56, 56, 64, -1, 0, WALL)
	for _, cx in { -65, 65 } do
		for _, cz in { -57, 57 } do
			box(walls, "CornerPost", cx - 1, 0, cz - 1, cx + 1, WALL, cz + 1, WALLS)
		end
	end
	coping(walls, "SouthCoping", "X", -66.2, 66.2, -57, 2.4)
	coping(walls, "NorthCoping", "X", -66.2, 66.2, 57, 2.4)
	coping(walls, "WestCoping", "Z", -55.8, 55.8, -65, 2.4)
	coping(walls, "EastCoping", "Z", -55.8, 55.8, 65, 2.4)
	-- The hall's south wall over the chapel, with the players' archway into it.
	divider(walls, "ChapelNorth", "X", -16, 16, 30, { 0 }, -15.8, 15.8)

	-- The ward's ruined wall: players only cross it by the climbs.
	local ward = folder("Ward")
	box(ward, "RuinedWall", -36, 0, -24, 36, RUIN, -20, RUINS)
	MapKit.gridFaces(ward, "RuinedWallGrid", -36, -24, 36, -20, 0, RUIN)

	-- The throne hall: the Core on its dais, the throne behind it, pillars and banners.
	local hall = folder("Hall")
	box(hall, "Dais", -5, 0, 41, 5, 2, 51, TRIM)
	box(hall, "ThroneBack", -3, 0, 53, 3, 11, 55, THRONE)
	box(hall, "ThroneSeat", -3, 0, 51.5, 3, 3, 53, THRONE)
	for _, px in { -48, 48 } do
		for _, pz in { 40, 50 } do
			box(hall, "Pillar", px - 2, 0, pz - 2, px + 2, WALL, pz + 2, TRIM)
			MapKit.gridFaces(hall, "PillarGrid", px - 2, pz - 2, px + 2, pz + 2, 0, WALL)
		end
	end
	for _, bx in { -24, -12, 12, 24 } do
		ghost(box(hall, "Banner", bx - 2, 6, 55.6, bx + 2, 16, 55.8, BANNER)).CastShadow = false
		ghost(box(hall, "BannerRod", bx - 2.6, 16, 55.5, bx + 2.6, 16.4, 55.9, GOLD))
	end
	part(model, "Core", Vector3.new(0, 5, 46), Vector3.new(6, 6, 6), UP, CORE, { "Core" }).CanCollide = false
	marker("PlayerSpawn", Vector3.new(0, 0.5, 37), Vector3.new(8, 1, 8), { "PlayerSpawn" })
	local front = CFrame.Angles(0, -math.pi / 2, 0) -- its front (-Z) toward +X, into the hall
	marker("ShopStall", Vector3.new(-56, 5.5, 44), Vector3.new(9, 11, 7), { "ShopStall", "NoBuild" }, front)
	marker("ShopStallNoBuild", Vector3.new(-57, 5.5, 44), Vector3.new(12, 11, 12), { "NoBuild" })
end

function CastleKeepMap.build(): Model
	model = Instance.new("Model")
	model.Name = ID
	build()
	model.WorldPivot = Config.ARENA_ORIGIN
	return model
end

CastleKeepMap.ID = ID

return CastleKeepMap
