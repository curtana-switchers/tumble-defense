--!strict
-- Part helpers for code-built maps (MapBuilders; ROBLOX.md, Maps). Every helper takes its parent; positions are
-- the map's own (authored at the origin), z +north.
local MapKit = {}

export type Look = { color: Color3, material: Enum.Material }

function MapKit.look(hex: string, material: Enum.Material): Look
	return { color = Color3.fromHex(hex), material = material }
end

MapKit.MARKER = MapKit.look("FF00FF", Enum.Material.SmoothPlastic)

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

-- Seen but never touched, hit or walked around (enemies skip non-colliding parts).
function MapKit.ghost(p: BasePart): BasePart
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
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
	local p = MapKit.ghost(MapKit.part(parent, name, position, size, rotation, MapKit.MARKER, tags))
	p.Transparency, p.CastShadow = 1, false
	return p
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
-- the walk surface (1 thick below it). Inset 0.05 at the sides, so its edges never meet a wall face.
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
	style: Look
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

return MapKit
