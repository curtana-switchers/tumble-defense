--!strict
-- Part helpers for code-built maps (MapBuilders; ROBLOX.md, Maps). Every helper takes its parent; positions are
-- the map's own (authored at the origin), z +north.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local SeeOnly = require(ReplicatedStorage.Shared.SeeOnly)

local MapKit = {}

export type Look = { color: Color3, material: Enum.Material }

function MapKit.look(hex: string, material: Enum.Material): Look
	return { color = Color3.fromHex(hex), material = material }
end

MapKit.MARKER = MapKit.look("FF00FF", Enum.Material.SmoothPlastic)
MapKit.PIT = MapKit.look("1A141F", Enum.Material.Slate)
MapKit.DOOR = MapKit.look("1A141F", Enum.Material.SmoothPlastic)
MapKit.IRON = MapKit.look("3A3A40", Enum.Material.Metal)
-- Stage banners (MapKit.stageBanner): a deep crimson cloth under the emblem's navy shield, on dark wooden posts.
local BANNER_CLOTH = MapKit.look("8C2A34", Enum.Material.Fabric)
local POST = MapKit.look("4A3626", Enum.Material.Wood)
-- How far no traps go before a gate, in studs each way (4 cells).
local GATE_CLEAR = 16
-- How far a ramp's fill sits under its walk surface (inside the ramp's 1-stud thickness) and behind each of its
-- sides (the ramp's own are 0.05 in): no face of the two shares a plane.
local FILL_DROP = 0.5
local FILL_INSET = 0.1

-- Rotations by which way the part's +Y face points. Wall slabs: size (length, 2, height).
MapKit.UP = CFrame.identity
MapKit.DOWN = CFrame.new(0, 0, 0, 1, 0, 0, 0, -1, 0, 0, 0, -1)
MapKit.FACE_N = CFrame.new(0, 0, 0, 1, 0, 0, 0, 0, -1, 0, 1, 0) -- faces +Z, length along X
MapKit.FACE_S = CFrame.new(0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0) -- faces -Z, length along X
MapKit.FACE_E = CFrame.new(0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0) -- faces +X, length along Z
MapKit.FACE_W = CFrame.new(0, 0, 0, 0, -1, 0, 0, 0, 1, -1, 0, 0) -- faces -X, length along Z

function MapKit.part(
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
	p.CFrame = CFrame.new(position) * (rotation or MapKit.UP)
	p.Color, p.Material = style.color, style.material
	for _, tag in tags or {} :: { string } do
		p:AddTag(tag)
	end
	p.Parent = parent
	return p
end

-- Seen but never touched, hit or walked around (enemies skip non-colliding parts); fades when it blocks the view
-- (SeeOnly).
function MapKit.ghost(p: BasePart): BasePart
	return SeeOnly.mark(p)
end

-- Unseen: out of every query, ViewGhost's lines too.
local function unseen(p: BasePart): BasePart
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.Transparency, p.CastShadow = 1, false
	return p
end

-- An invisible marker part (ROBLOX.md, Maps: tags).
function MapKit.marker(
	parent: Instance,
	name: string,
	position: Vector3,
	size: Vector3,
	tags: { string },
	rotation: CFrame?
): BasePart
	return unseen(MapKit.part(parent, name, position, size, rotation, MapKit.MARKER, tags))
end

-- A group of parts that clients turn round `at`'s look direction at `rate` radians a second (the Spinner component):
-- build its parts into the returned Model, where they stand at rest. Its hub is an unseen part at `at`.
function MapKit.spinner(parent: Instance, name: string, at: CFrame, rate: number): Model
	local model = Instance.new("Model")
	model.Name = name
	local hub = unseen(MapKit.part(model, "Hub", at.Position, Vector3.one * 0.2, nil, MapKit.MARKER))
	hub.CFrame = at
	model.PrimaryPart = hub
	model:SetAttribute("SpinAxis", Vector3.new(0, 0, -1))
	model:SetAttribute("SpinRate", rate)
	model:AddTag("Spinner")
	model.Parent = parent
	return model
end

function MapKit.folder(parent: Instance, name: string): Folder
	local f = Instance.new("Folder")
	f.Name = name
	f.Parent = parent
	return f
end

-- A box from corner (x0, y0, z0) to (x1, y1, z1).
function MapKit.box(
	parent: Instance,
	name: string,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	style: Look,
	tags: { string }?
): BasePart
	return MapKit.part(
		parent,
		name,
		Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		Vector3.new(x1 - x0, y1 - y0, z1 - z0),
		MapKit.UP,
		style,
		tags
	)
end

-- A floor grid from (x0, z0) to (x1, z1), 2 thick, its top at `top`.
function MapKit.floor(
	parent: Instance,
	name: string,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	top: number,
	style: Look
): BasePart
	return MapKit.box(parent, name, x0, top - 2, z0, x1, top, z1, style, { "GridSurface" })
end

-- A floor grid from (x0, z0) to (x1, z1) with a rectangular `hole` { x0, z0, x1, z1 } inside it: up to four
-- strips around the hole.
function MapKit.floorAround(
	parent: Instance,
	name: string,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	top: number,
	style: Look,
	hole: { number }
)
	local hx0, hz0, hx1, hz1 = hole[1], hole[2], hole[3], hole[4]
	local strips = {
		{ x0, z0, x1, hz0 },
		{ x0, hz1, x1, z1 },
		{ x0, hz0, hx0, hz1 },
		{ hx1, hz0, x1, hz1 },
	}
	for i, s in strips do
		if s[3] > s[1] and s[4] > s[2] then
			MapKit.floor(parent, `{name}{i}`, s[1], s[2], s[3], s[4], top, style)
		end
	end
end

-- A wall's run: `along` "X" or "Z"; u is along the run, v across it. World point of (u, y, v).
function MapKit.at(along: string, u: number, y: number, v: number): Vector3
	return if along == "X" then Vector3.new(u, y, v) else Vector3.new(v, y, u)
end

-- A GridSurface wall slab 2 thick from u0 to u1 and y0 to y1, its face at v facing `facing` (+1/-1 along v).
function MapKit.slab(
	parent: Instance,
	name: string,
	along: string,
	u0: number,
	u1: number,
	v: number,
	facing: number,
	y0: number,
	y1: number,
	style: Look
): BasePart
	local rotation = if along == "X"
		then (if facing > 0 then MapKit.FACE_N else MapKit.FACE_S)
		else (if facing > 0 then MapKit.FACE_E else MapKit.FACE_W)
	return MapKit.part(
		parent,
		name,
		MapKit.at(along, (u0 + u1) / 2, (y0 + y1) / 2, v - facing),
		Vector3.new(u1 - u0, 2, y1 - y0),
		rotation,
		style,
		{ "GridSurface" }
	)
end

-- A walk-only `Ramp` from (x0, z0) to (x1, z1) rising from y0 to y1 toward `toward` ("N" +Z or "E" +X), its top
-- the walk surface (1 thick below it). Inset 0.05 at the sides, so its edges never meet a wall face. With `fill` (a
-- ramp with an open side), the space under it is closed in that look: a wedge standing on the lower end's ground
-- (which must be solid FILL_DROP down), solid to players and skipped by enemy paths (`RampFill`).
function MapKit.ramp(
	parent: Instance,
	name: string,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	y0: number,
	y1: number,
	toward: string,
	style: Look,
	fill: Look?
): BasePart
	local run = if toward == "N" then Vector3.zAxis else Vector3.xAxis
	local across = if toward == "N" then x1 - x0 else z1 - z0
	local length = if toward == "N" then z1 - z0 else x1 - x0
	local slope = (run * length + Vector3.yAxis * (y1 - y0)).Unit
	local right = Vector3.new(0, 1, 0):Cross(run)
	local up = slope:Cross(right)
	local top = Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
	local slant = math.sqrt(length * length + (y1 - y0) ^ 2)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = Vector3.new(across - 0.1, 1, slant)
	p.CFrame = CFrame.fromMatrix(top - up * 0.5, right, up, slope)
	p.Color, p.Material = style.color, style.material
	p:AddTag("Ramp")
	p.Parent = parent
	if fill then
		local rise = math.abs(y1 - y0)
		-- A wedge's full height is at its back (+Z): turn its back toward the high end.
		local turn = (if toward == "N" then 0 else math.pi / 2) + (if y1 < y0 then math.pi else 0)
		MapKit.part(
			parent,
			`{name}Fill`,
			Vector3.new(top.X, math.min(y0, y1) - FILL_DROP + rise / 2, top.Z),
			Vector3.new(across - FILL_INSET * 2, rise, length),
			CFrame.Angles(0, turn, 0),
			fill,
			{ "RampFill" },
			"WedgePart"
		)
	end
	return p
end

-- A wedge from (x0, z0) to (x1, z1), `low` high at its south (or west) end and `high` at its north (or east),
-- standing on y0: a box to `low` and a wedge above it.
function MapKit.slope(
	parent: Instance,
	name: string,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	y0: number,
	low: number,
	high: number,
	toward: string,
	style: Look
)
	if low > y0 then
		MapKit.box(parent, `{name}Base`, x0, y0, z0, x1, low, z1, style)
	end
	local center = Vector3.new((x0 + x1) / 2, (low + high) / 2, (z0 + z1) / 2)
	-- A wedge's full height is at its back (+Z): turn its back toward the high end.
	local rotation = if toward == "N" then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)
	local size = if toward == "N"
		then Vector3.new(x1 - x0, high - low, z1 - z0)
		else Vector3.new(z1 - z0, high - low, x1 - x0)
	MapKit.part(parent, `{name}Wedge`, center, size, rotation, style, nil, "WedgePart")
end

-- Trap grids on the sides of a solid block (a pillar) from (x0, z0) to (x1, z1) and y0 to y1: an invisible
-- GridSurface a hair off each side at least a cell long, in whole cells from the bottom up.
function MapKit.gridFaces(
	parent: Instance,
	name: string,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	y0: number,
	y1: number
)
	local cell, lift = Config.GRID_CELL_SIZE, 0.02
	local height = math.floor((y1 - y0) / cell) * cell
	local x, z, y = (x0 + x1) / 2, (z0 + z1) / 2, y0 + height / 2
	local faces: { { name: string, rotation: CFrame, at: Vector3, long: number } } = {
		{ name = "North", rotation = MapKit.FACE_N, at = Vector3.new(x, y, z1 + lift - 0.5), long = x1 - x0 },
		{ name = "South", rotation = MapKit.FACE_S, at = Vector3.new(x, y, z0 - lift + 0.5), long = x1 - x0 },
		{ name = "East", rotation = MapKit.FACE_E, at = Vector3.new(x1 + lift - 0.5, y, z), long = z1 - z0 },
		{ name = "West", rotation = MapKit.FACE_W, at = Vector3.new(x0 - lift + 0.5, y, z), long = z1 - z0 },
	}
	for _, face in faces do
		local length = math.floor(face.long / cell) * cell
		if length >= cell and height >= cell then
			local surface = MapKit.part(
				parent,
				`{name}{face.name}`,
				face.at,
				Vector3.new(length, 1, height),
				face.rotation,
				MapKit.MARKER,
				{ "GridSurface" }
			)
			surface.Transparency, surface.CastShadow = 1, false
			surface.CanCollide, surface.CanTouch = false, false
		end
	end
end

-- What fills a pit instead of a dark shaft (water, lava, acid): a see-through surface at `level` over an opaque
-- `deep` layer, neither solid, so a knocked body sinks out of sight into the Tumble Pit below.
export type Liquid = { surface: Look, deep: Look, level: number, clarity: number? }

-- A Tumble Pit: a hole (x0, z0)..(x1, z1) in a floor whose top is at 0, over a deep shaft, or filled with `liquid`.
-- A liquid pit has no shaft walls (they'd stand under its surface between neighbouring pits), so pits of one
-- liquid can tile any shape.
function MapKit.pit(parent: Instance, name: string, x0: number, z0: number, x1: number, z1: number, liquid: Liquid?)
	local f = MapKit.folder(parent, name)
	if liquid then
		MapKit.box(f, "PitBottom", x0, -42, z0, x1, -40, z1, liquid.deep)
		local top = MapKit.ghost(
			MapKit.box(f, "LiquidSurface", x0, liquid.level - 0.1, z0, x1, liquid.level + 0.1, z1, liquid.surface)
		)
		top.Transparency, top.CastShadow = liquid.clarity or 0.35, false
		-- Its own sides under the floors' 2-stud slabs, so no gap shows at a bank.
		local deep = MapKit.ghost(
			MapKit.box(f, "LiquidDepth", x0, liquid.level - 1.3, z0, x1, liquid.level - 0.7, z1, liquid.deep)
		)
		deep.CastShadow = false
	else
		MapKit.box(f, "PitBottom", x0, -42, z0, x1, -40, z1, MapKit.PIT)
		MapKit.box(f, "PitWallWest", x0 - 2, -40, z0, x0, -2, z1, MapKit.PIT)
		MapKit.box(f, "PitWallEast", x1, -40, z0, x1 + 2, -2, z1, MapKit.PIT)
		MapKit.box(f, "PitWallSouth", x0 - 2, -40, z0 - 2, x1 + 2, -2, z0, MapKit.PIT)
		MapKit.box(f, "PitWallNorth", x0 - 2, -40, z1, x1 + 2, -2, z1 + 2, MapKit.PIT)
	end
	local tumble = MapKit.ghost(MapKit.box(f, "TumblePit", x0, -40, z0, x1, -4, z1, MapKit.MARKER))
	tumble.Transparency, tumble.CastShadow = 1, false
	tumble:AddTag("TumblePit")
end

-- A hanging stage banner (ROADMAP M6, Stage on show), every part a ghost: a cloth `width` by `height` centred at
-- `center`, its front (-Z) toward the horizontal `facing`, on an iron rod with knobs and a fringe at its foot. The
-- client draws the run's stage emblem on the cloth (StageBanner) and turns the knobs and fringe its metal (StageTrim).
function MapKit.stageBanner(
	parent: Instance,
	name: string,
	center: Vector3,
	facing: Vector3,
	width: number,
	height: number
)
	local turn = CFrame.lookAt(center, center + facing).Rotation
	local function piece(suffix: string, offset: Vector3, size: Vector3, style: Look, tag: string?)
		local p = MapKit.part(parent, `{name}{suffix}`, center + turn:VectorToWorldSpace(offset), size, turn, style)
		if tag then
			p:AddTag(tag)
		end
		return MapKit.ghost(p)
	end
	piece("Cloth", Vector3.zero, Vector3.new(width, height, 0.1), BANNER_CLOTH, "StageBanner")
	-- 0.1 lower than the cloth and a hair wider and thicker, so no face of the two shares a plane.
	piece("Fringe", Vector3.new(0, 0.15 - height / 2, 0), Vector3.new(width + 0.1, 0.5, 0.14), MapKit.IRON, "StageTrim")
	piece("Rod", Vector3.new(0, height / 2 + 0.15, 0), Vector3.new(width + 1, 0.3, 0.2), MapKit.IRON)
	for _, side in { -1, 1 } do
		local knob = Vector3.new(side * (width / 2 + 0.5), height / 2 + 0.15, 0)
		piece("Knob", knob, Vector3.new(0.4, 0.4, 0.4), MapKit.IRON, "StageTrim")
	end
end

-- The Core's dais (ROADMAP M6, Stage on show): a 12-stud square box in `style` from `floor` to 2 above it, centred
-- on (x, z) under the Core; a ring round its top edge the client turns the stage's metal (StageTrim); two stage
-- banners on posts at its back corners (`back` +1/-1 along z: the side away from the lanes, where the shop stands),
-- facing forward and clear of the spinning Core.
function MapKit.coreDais(parent: Instance, x: number, floor: number, z: number, back: number, style: Look)
	local top = floor + 2
	local f = MapKit.folder(parent, "CoreDais")
	MapKit.box(f, "Dais", x - 6, floor, z - 6, x + 6, top, z + 6, style)
	-- The ring: proud of the dais's sides and top, the east and west strips between the north and south ones so no
	-- two share a face.
	local out, inner = 6.08, 5.3
	local function ring(x0: number, z0: number, x1: number, z1: number)
		MapKit.ghost(MapKit.box(f, "Trim", x + x0, top - 0.5, z + z0, x + x1, top + 0.12, z + z1, MapKit.IRON, {
			"StageTrim",
		}))
	end
	ring(-out, -out, out, -inner)
	ring(-out, inner, out, out)
	ring(-out, -inner, -inner, inner)
	ring(inner, -inner, out, inner)
	-- Posts on the ring's back corners, each with a banner just in front of it, hung outward (`reach`) so the Core
	-- hides less of it from the front.
	local post, width, height, reach = 5.5, 3, 5.4, 0.9
	for _, side in { -1, 1 } do
		local px, pz = x + side * post, z + back * post
		MapKit.ghost(
			MapKit.box(f, "BannerPost", px - 0.25, top + 0.12, pz - 0.25, px + 0.25, top + 10, pz + 0.25, POST)
		)
		local center = Vector3.new(px + side * reach, top + 9.4 - 0.15 - height / 2, pz - back * 0.35)
		MapKit.stageBanner(f, "CoreBanner", center, Vector3.new(0, 0, -back), width, height)
	end
end

-- An enemy gate: a barred doorway on a wall's inner face and the spawn before it. `along` is the wall's run,
-- `face` its inner face's v, `inward` +1/-1 the way into the map, the doorway from u0 to u1. The stage's banner
-- hangs on the bars' inner side (MapKit.stageBanner).
function MapKit.gate(
	parent: Instance,
	name: string,
	along: string,
	u0: number,
	u1: number,
	face: number,
	inward: number,
	spawnU: number,
	clearHeight: number?,
	floor: number? -- the floor's height at the gate (0 by default)
)
	local base = floor or 0
	local f = MapKit.folder(parent, `{name}Gate`)
	local function slabAt(piece: string, a: number, b: number, depth0: number, depth1: number, top: number, style)
		local v0, v1 = face + inward * depth0, face + inward * depth1
		local p0 = MapKit.at(along, a, base, math.min(v0, v1))
		local p1 = MapKit.at(along, b, base + top, math.max(v0, v1))
		return MapKit.ghost(MapKit.box(f, piece, p0.X, p0.Y, p0.Z, p1.X, p1.Y, p1.Z, style))
	end
	slabAt("Doorway", u0, u1, 0, 0.4, 12, MapKit.DOOR)
	local bars = math.floor((u1 - u0) / 2.2)
	for i = 0, bars - 1 do
		local u = u0 + 1 + i * 2.2
		slabAt("Bar", u - 0.2, u + 0.2, 0.4, 0.8, 12, MapKit.IRON)
	end
	for _, y in { 4, 8 } do
		local v0, v1 = face + inward * 0.45, face + inward * 0.7
		local p0 = MapKit.at(along, u0, base + y - 0.2, math.min(v0, v1))
		local p1 = MapKit.at(along, u1, base + y + 0.2, math.max(v0, v1))
		MapKit.ghost(MapKit.box(f, "Rail", p0.X, p0.Y, p0.Z, p1.X, p1.Y, p1.Z, MapKit.IRON))
	end
	-- Its rod's back (0.85 in) clear of the bars' and rails' faces.
	local into = MapKit.at(along, 0, 0, inward)
	MapKit.stageBanner(f, "Banner", MapKit.at(along, (u0 + u1) / 2, base + 7.6, face + inward * 0.95), into, 4, 6.4)
	local spot = MapKit.at(along, spawnU, base, face + inward * 6)
	MapKit.marker(parent, `EnemySpawn{name}`, spot + Vector3.new(0, 0.5, 0), Vector3.new(8, 1, 8), { "EnemySpawn" })
	MapKit.gateNoBuild(parent, `{name}GateNoBuild`, along, (u0 + u1) / 2, face, inward, clearHeight, base)
end

-- No traps in the GATE_CLEAR-cell cube before a gate, on its floor, walls or ceiling (user 2026-11-08): centred on the
-- doorway at `middle`, from just behind the wall's face `face` into the map (`inward`). `height` (default GATE_CLEAR)
-- raises it to the top of a wall that would otherwise keep one lone row of cells above it.
function MapKit.gateNoBuild(
	parent: Instance,
	name: string,
	along: string,
	middle: number,
	face: number,
	inward: number,
	height: number?,
	floor: number?
)
	local tall = height or GATE_CLEAR
	local center = MapKit.at(along, middle, (floor or 0) + tall / 2 - 1, face + inward * (GATE_CLEAR / 2 - 1))
	-- A hair over GATE_CLEAR wide, so a side wall exactly at its edge is inside it.
	local size = MapKit.at(along, GATE_CLEAR + 0.2, tall + 2, GATE_CLEAR + 2)
	MapKit.marker(parent, name, center, size, { "NoBuild" })
end

return MapKit
