--!strict
-- Decoration around a map, matching the ambience (birds, leaves, a breeze), built on this client only (both places).
-- Trees, bushes and rocks stand in a band outside the map's footprint (its visible parts seen from above, minus
-- the ones `skip` leaves out), never inside it, so nothing is in the way of routes, building or the camera. A few
-- birds sit on treetops, a small flock flies over now and then, and leaves drift down from the trees. Arenas also
-- get a grass field around them (`field`), so their walls stand on something. Every part is see-only (SeeOnly):
-- it ignores collisions, touches and raycasts (weapons, building, the camera) but fades when it blocks the view in
-- the match. Low detail (Detail): fewer trees, clouds and leaves, no shadows, rarer flocks; the drift, leaves, wisps
-- and perched birds move about 10 times a second (LowMotion.every), and not at all with Moving parts Off (nor do
-- flocks set out). Placement is seeded by the map's name, so every player
-- sees the same trees. Config.SCENERY holds the numbers. The "Spooky" style (a map's `scenery`) grows a deeper,
-- denser wood of bare dead trees and near-black pines on dark ground, with crows, dead leaves and drifting
-- will-o'-wisps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Detail = require(ReplicatedStorage.Shared.Detail)
local LowMotion = require(ReplicatedStorage.Shared.LowMotion)
local SeeOnly = require(ReplicatedStorage.Shared.SeeOnly)

local Scenery = {}

local S = Config.SCENERY

type Look = { color: Color3, material: Enum.Material }
local function look(hex: string, material: Enum.Material): Look
	return { color = Color3.fromHex(hex), material = material }
end
local GRASS = look("6FA052", Enum.Material.Grass)
local BARK = look("6B4A2F", Enum.Material.Wood)
local BIRCH = look("D9D2C3", Enum.Material.Wood)
local ROCK = look("8A857C", Enum.Material.Slate)
local LEAVES = {
	look("5E9B45", Enum.Material.Grass),
	look("4F8A3C", Enum.Material.Grass),
	look("72AE4E", Enum.Material.Grass),
	look("8DB04A", Enum.Material.Grass),
}
local PINE = { look("3E7046", Enum.Material.Grass), look("35613D", Enum.Material.Grass) }
-- Falling leaves: mostly green, a few turning.
local LEAF_COLORS = { "6FA84A", "8DB04A", "C9A23A", "C76F2E", "5E9B45" }
-- Birds: body, wing, belly.
local BIRD_COLORS = {
	{ "6B4E35", "4E3826", "D9C3A0" },
	{ "4A4A52", "33333A", "C8C8CC" },
	{ "A8452E", "6E2E20", "E0B48C" },
}
local BEAK = Color3.fromHex("E0A030")
-- The Spooky style's.
local SPOOKY_GROUND = look("3A4A30", Enum.Material.Grass)
local DEAD_BARK = { look("2F2721", Enum.Material.Wood), look("4A443E", Enum.Material.Wood) }
local DARK_PINE = { look("1F3326", Enum.Material.Grass), look("26392B", Enum.Material.Grass) }
local DARK_ROCK = look("55524D", Enum.Material.Slate)
local CROWS = { { "1C1C20", "121216", "2A2A30" } }
local DEAD_LEAVES = { "6B4A2A", "7E5A30", "5A4630", "8A6A3A" }
local WISP = look("C8F5E0", Enum.Material.Neon)
local CLOUD = look("F4F7FB", Enum.Material.SmoothPlastic)
local CLOUD_SHADE = look("DCE4EE", Enum.Material.SmoothPlastic)
local CLOUD_LAYER = look("E6EDF5", Enum.Material.SmoothPlastic)
local CLOUD_TOP = look("FFFFFF", Enum.Material.SmoothPlastic)
local ISLET_DEEP = look("6E655A", Enum.Material.Slate)
local ISLET_LAMP = look("FFDDA6", Enum.Material.Neon)

local function part(parent: Instance, name: string, cframe: CFrame, size: Vector3, style: Look, shape: Enum.PartType?)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	SeeOnly.mark(p)
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Size = size
	p.CFrame = cframe
	p.Color, p.Material = style.color, style.material
	p.Parent = parent
	return p
end

-- A vertical cylinder (Roblox cylinders run along X) of `height` and `width` with its bottom at `base`.
local function post(parent: Instance, name: string, base: Vector3, height: number, width: number, style: Look)
	return part(
		parent,
		name,
		CFrame.new(base + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(height, width, width),
		style,
		Enum.PartType.Cylinder
	)
end

-- The XZ box (min, max) around `model`'s visible parts, minus those `skip` names.
function Scenery.footprint(model: Instance, skip: { [string]: boolean }?): (Vector2, Vector2)
	local lo, hi = Vector2.new(math.huge, math.huge), Vector2.new(-math.huge, -math.huge)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 and not (skip and skip[d.Name]) then
			local r = d.CFrame
			local h = d.Size / 2
			-- Half extents of the rotated box along world X and Z.
			local ex = math.abs(r.XVector.X) * h.X + math.abs(r.YVector.X) * h.Y + math.abs(r.ZVector.X) * h.Z
			local ez = math.abs(r.XVector.Z) * h.X + math.abs(r.YVector.Z) * h.Y + math.abs(r.ZVector.Z) * h.Z
			local p = r.Position
			lo = Vector2.new(math.min(lo.X, p.X - ex), math.min(lo.Y, p.Z - ez))
			hi = Vector2.new(math.max(hi.X, p.X + ex), math.max(hi.Y, p.Z + ez))
		end
	end
	return lo, hi
end

-- Tree spots (XZ) in the band from S.margin to S.margin + `band` (default S.band) outside the box (lo, hi), at
-- least `spacing` (default S.spacing) apart, within `limit` (an XZ box) if given; at most `count`.
function Scenery.spots(
	lo: Vector2,
	hi: Vector2,
	rng: Random,
	count: number,
	limit: { lo: Vector2, hi: Vector2 }?,
	band: number?,
	spacing: number?
)
	local apart = spacing or S.spacing
	local inLo, inHi = lo - Vector2.one * S.margin, hi + Vector2.one * S.margin
	local outLo, outHi = inLo - Vector2.one * (band or S.band), inHi + Vector2.one * (band or S.band)
	if limit then
		local edge = Vector2.one * S.limitInset
		outLo = Vector2.new(math.max(outLo.X, limit.lo.X + edge.X), math.max(outLo.Y, limit.lo.Y + edge.Y))
		outHi = Vector2.new(math.min(outHi.X, limit.hi.X - edge.X), math.min(outHi.Y, limit.hi.Y - edge.Y))
	end
	local spots: { Vector2 } = {}
	if outHi.X <= outLo.X or outHi.Y <= outLo.Y then
		return spots
	end
	for _ = 1, count * 30 do
		if #spots >= count then
			break
		end
		local p = Vector2.new(rng:NextNumber(outLo.X, outHi.X), rng:NextNumber(outLo.Y, outHi.Y))
		local inside = p.X > inLo.X and p.X < inHi.X and p.Y > inLo.Y and p.Y < inHi.Y
		local ok = not inside
		if ok then
			for _, q in spots do
				if (q - p).Magnitude < apart then
					ok = false
					break
				end
			end
		end
		if ok then
			table.insert(spots, p)
		end
	end
	return spots
end

-- A canopy ball a leaf or a bird can use: its centre and radius.
type Crown = { center: Vector3, radius: number, leafy: boolean }

local function oak(parent: Instance, base: Vector3, rng: Random, crowns: { Crown })
	local height = rng:NextNumber(5, 8)
	local trunk = rng:NextNumber(1.2, 1.8)
	post(parent, "Trunk", base - Vector3.new(0, 0.5, 0), height + 0.5 + 2, trunk, BARK)
	local top = base + Vector3.new(0, height, 0)
	local size = rng:NextNumber(8, 11)
	local balls = {
		{ at = Vector3.new(0, size * 0.3, 0), size = size },
		{ at = Vector3.new(size * 0.32, 0, rng:NextNumber(-1, 1)), size = size * 0.72 },
		{ at = Vector3.new(-size * 0.3, size * 0.05, rng:NextNumber(-1, 1)), size = size * 0.68 },
	}
	local spin = CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
	for i, b in balls do
		local center = top + spin:VectorToWorldSpace(b.at)
		part(
			parent,
			"Leaves",
			CFrame.new(center),
			Vector3.one * b.size,
			LEAVES[rng:NextInteger(1, #LEAVES)],
			Enum.PartType.Ball
		)
		if i == 1 then
			table.insert(crowns, { center = center, radius = b.size / 2, leafy = true })
		end
	end
end

local function pine(parent: Instance, base: Vector3, rng: Random, crowns: { Crown }, needles: { Look }?, bark: Look?)
	local tiers = rng:NextInteger(3, 4)
	local width = rng:NextNumber(8, 10)
	post(parent, "Trunk", base - Vector3.new(0, 0.5, 0), 4, 1.2, bark or BARK)
	local y = 2.5
	local palette = needles or PINE
	local style = palette[rng:NextInteger(1, #palette)]
	for i = 1, tiers do
		local w = width * (1 - (i - 1) / (tiers + 0.5))
		-- Tiers overlap by 0.4 so no two faces share a plane.
		post(parent, "Needles", base + Vector3.new(0, y, 0), 2.4, w, style)
		y += 2
	end
	post(parent, "Tip", base + Vector3.new(0, y, 0), 2, 1.6, style)
	table.insert(crowns, { center = base + Vector3.new(0, y + 1.6, 0), radius = 0.4, leafy = false })
end

local function birch(parent: Instance, base: Vector3, rng: Random, crowns: { Crown })
	local height = rng:NextNumber(7, 10)
	post(parent, "Trunk", base - Vector3.new(0, 0.5, 0), height + 0.5 + 1.5, 0.9, BIRCH)
	local size = rng:NextNumber(5, 7)
	local center = base + Vector3.new(0, height + size * 0.25, 0)
	part(
		parent,
		"Leaves",
		CFrame.new(center),
		Vector3.new(size, size * 1.4, size),
		LEAVES[rng:NextInteger(3, #LEAVES)],
		Enum.PartType.Ball
	)
	-- A Ball part is a sphere as wide as its smallest side, so the crown is `size` across (birds hovered over the
	-- taller box: playtest 2026-11-05).
	table.insert(crowns, { center = center, radius = size / 2, leafy = true })
end

-- A bare dead tree: a leaning trunk and crooked branches (some forked), all one dark bark. A crow can sit on its
-- top.
local function deadTree(parent: Instance, base: Vector3, rng: Random, crowns: { Crown })
	local height = rng:NextNumber(6, 9)
	local width = rng:NextNumber(0.9, 1.3)
	local bark = DEAD_BARK[rng:NextInteger(1, #DEAD_BARK)]
	local lean = CFrame.Angles(rng:NextNumber(-0.12, 0.12), 0, rng:NextNumber(-0.12, 0.12))
	local foot = CFrame.new(base - Vector3.new(0, 0.5, 0)) * lean
	part(
		parent,
		"Trunk",
		foot * CFrame.new(0, (height + 0.5) / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(height + 0.5, width, width),
		bark,
		Enum.PartType.Cylinder
	)
	local function branch(from: CFrame, length: number, thick: number, depth: number)
		-- `from` points the branch's way along its +Y.
		part(parent, "Branch", from * CFrame.new(0, length / 2, 0), Vector3.new(thick, length, thick), bark)
		if depth > 0 then
			local tip = from * CFrame.new(0, length * rng:NextNumber(0.55, 0.85), 0)
			for _ = 1, 2 do
				local turn = CFrame.Angles(0, rng:NextNumber(0, 2 * math.pi), 0)
					* CFrame.Angles(rng:NextNumber(0.4, 0.8), 0, 0)
				branch(tip * turn, length * rng:NextNumber(0.45, 0.65), thick * 0.65, depth - 1)
			end
		end
	end
	local count = rng:NextInteger(3, 5)
	for i = 1, count do
		local y = height * (0.45 + 0.5 * i / count)
		local yaw = (i / count) * 2 * math.pi + rng:NextNumber(-0.5, 0.5)
		local tilt = rng:NextNumber(0.5, 1.1)
		local at = foot * CFrame.new(0, y, 0) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(tilt, 0, 0)
		branch(at, rng:NextNumber(2.5, 4.5), width * 0.45, if rng:NextNumber() < 0.6 then 1 else 0)
	end
	local top = foot * CFrame.new(0, height + 0.5, 0)
	table.insert(crowns, { center = top.Position, radius = 0.1, leafy = false })
end

local function bush(parent: Instance, base: Vector3, rng: Random)
	for _ = 1, rng:NextInteger(1, 3) do
		local s = rng:NextNumber(2.5, 4)
		local at = base + Vector3.new(rng:NextNumber(-1.5, 1.5), s * 0.25, rng:NextNumber(-1.5, 1.5))
		part(parent, "Bush", CFrame.new(at), Vector3.one * s, LEAVES[rng:NextInteger(1, #LEAVES)], Enum.PartType.Ball)
	end
end

local function rock(parent: Instance, base: Vector3, rng: Random, style: Look?)
	local s = Vector3.new(rng:NextNumber(1.5, 3.5), rng:NextNumber(1, 2), rng:NextNumber(1.5, 3))
	local tilt = CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3))
	part(parent, "Rock", CFrame.new(base + Vector3.new(0, s.Y * 0.3, 0)) * tilt, s, style or ROCK)
end

-- A small bird, parts in the order bird() poses them: body, head, beak, left wing, right wing.
local function newBird(parent: Instance, rng: Random, palette: { { string } }?): { BasePart }
	local colors = palette or BIRD_COLORS
	local c = colors[rng:NextInteger(1, #colors)]
	local model = Instance.new("Model")
	model.Name = "Bird"
	local function piece(name: string, size: Vector3, hex: string | Color3, shape: Enum.PartType?)
		local p = part(model, name, CFrame.identity, size, look("000000", Enum.Material.SmoothPlastic), shape)
		p.Color = if typeof(hex) == "string" then Color3.fromHex(hex) else hex
		p.CastShadow = false
		return p
	end
	local parts: { BasePart } = {
		piece("Body", Vector3.new(0.7, 0.6, 1.1), c[1], Enum.PartType.Ball),
		piece("Head", Vector3.new(0.5, 0.5, 0.5), c[3], Enum.PartType.Ball),
		piece("Beak", Vector3.new(0.12, 0.12, 0.3), BEAK),
		piece("WingL", Vector3.new(0.9, 0.08, 0.55), c[2]),
		piece("WingR", Vector3.new(0.9, 0.08, 0.55), c[2]),
	}
	model.Parent = parent
	return parts
end

-- CFrames for a bird's parts at `at` (facing its -Z), wings raised by `flap` radians (0 = folded along the body).
local function birdPose(at: CFrame, flap: number, folded: boolean): { CFrame }
	local wingL, wingR
	if folded then
		-- Laid along the body, tips back.
		wingL = at * CFrame.new(-0.3, 0.08, 0.15) * CFrame.Angles(0, 0, 1.25) * CFrame.Angles(0, math.pi / 2, 0)
		wingR = at * CFrame.new(0.3, 0.08, 0.15) * CFrame.Angles(0, 0, -1.25) * CFrame.Angles(0, math.pi / 2, 0)
	else
		wingL = at * CFrame.new(-0.3, 0.1, 0) * CFrame.Angles(0, 0, flap) * CFrame.new(-0.45, 0, 0)
		wingR = at * CFrame.new(0.3, 0.1, 0) * CFrame.Angles(0, 0, -flap) * CFrame.new(0.45, 0, 0)
	end
	return {
		at,
		at * CFrame.new(0, 0.3, -0.55),
		at * CFrame.new(0, 0.27, -0.88),
		wingL,
		wingR,
	}
end

-- One cloud: `count` balls heaped round `at` (its base's middle) `size` across, the biggest low and wide, smaller
-- ones piled on top; the lowest in the shade colour, the top ones white. Returns its parts.
local function cloud(
	folder: Instance,
	rng: Random,
	at: Vector3,
	size: number,
	count: number,
	tall: number
): { BasePart }
	local parts: { BasePart } = {}
	for k = 1, count do
		local share = (k - 1) / math.max(count - 1, 1)
		-- Early balls spread wide along the base, later ones smaller and higher toward the middle.
		local radius = size * (0.55 - 0.25 * share) * rng:NextNumber(0.85, 1.15)
		local angle = rng:NextNumber(0, 2 * math.pi)
		local spread = size * (0.5 - 0.35 * share) * rng:NextNumber(0.4, 1)
		local lift = size * tall * share * rng:NextNumber(0.6, 1)
		local center = at + Vector3.new(math.cos(angle) * spread, lift - radius * 0.35, math.sin(angle) * spread)
		local style = if k <= math.ceil(count / 3) then CLOUD_SHADE elseif k == count then CLOUD_TOP else CLOUD
		local p = part(folder, "Cloud", CFrame.new(center), Vector3.one * radius * 2, style, Enum.PartType.Ball)
		p.CastShadow = false
		table.insert(parts, p)
	end
	return parts
end

-- The Sky style's clouds and floating rocks round a flying island's footprint (lo, hi) (S.sky): a cloud sea below
-- (heaped clouds over a flat layer, so the view down ends in white), tall cloud towers far out, a few small clouds
-- drifting past at the island's height (fewer in low detail) and small floating islets. Returns the drift's per-frame
-- step, or nil.
local function skyScene(
	folder: Instance,
	lo: Vector2,
	hi: Vector2,
	ground: number,
	seed: number,
	low: boolean
): ((dt: number) -> ())?
	local K = S.sky
	local rng = Random.new(seed + 5)
	-- 3x3 tiles (a part is at most 2048 across), so the layer's edge lies far out in the haze.
	local tile = 2000
	for i = -1, 1 do
		for j = -1, 1 do
			local layer = part(
				folder,
				"CloudLayer",
				CFrame.new((lo.X + hi.X) / 2 + i * tile, ground - K.layerDrop, (lo.Y + hi.Y) / 2 + j * tile),
				Vector3.new(tile, 1, tile),
				CLOUD_LAYER
			)
			layer.CastShadow = false
		end
	end
	local center = (lo + hi) / 2
	local half = math.max(hi.X - lo.X, hi.Y - lo.Y) / 2

	-- The sea: heaped clouds round the island, half sunk in the layer so their bottoms are flat, none deep under it
	-- (its rock fills the view there), bigger further out.
	local reach = Vector2.one * K.seaReach
	local outerLo, outerHi = lo - reach, hi + reach
	local count = if low then math.floor(K.puffs * S.lowShare) else K.puffs
	local placed, tries = 0, 0
	while placed < count and tries < count * 20 do
		tries += 1
		local x, z = rng:NextNumber(outerLo.X, outerHi.X), rng:NextNumber(outerLo.Y, outerHi.Y)
		if x > lo.X + 10 and x < hi.X - 10 and z > lo.Y + 10 and z < hi.Y - 10 then
			continue
		end
		placed += 1
		local away = math.clamp(((Vector2.new(x, z) - center).Magnitude - half) / K.seaReach, 0, 1)
		local size = rng:NextNumber(K.puffSize[1], K.puffSize[2]) * (1 + away * 0.6)
		local at = Vector3.new(x, ground - K.seaDrop + rng:NextNumber(-3, 2), z)
		cloud(folder, rng, at, size, rng:NextInteger(K.puffBalls[1], K.puffBalls[2]), 0.35)
	end

	-- Towers: tall heaps far out, rising past the island's height.
	for _ = 1, if low then math.ceil(K.towers / 2) else K.towers do
		local angle = rng:NextNumber(0, 2 * math.pi)
		local spot = center
			+ Vector2.new(math.cos(angle), math.sin(angle))
				* (half + rng:NextNumber(K.towerReach[1], K.towerReach[2]))
		local size = rng:NextNumber(K.towerSize[1], K.towerSize[2])
		cloud(folder, rng, Vector3.new(spot.X, ground - K.seaDrop, spot.Y), size, K.towerBalls, K.towerTall)
	end

	-- Floating islets: a grass top on a tapering heap of tilted rocks, some with a bush or a lamp.
	for i = 1, K.islets do
		local angle = rng:NextNumber(0, 2 * math.pi)
		local spot = center
			+ Vector2.new(math.cos(angle), math.sin(angle))
				* (half + rng:NextNumber(K.isletReach[1], K.isletReach[2]))
		local top = ground + rng:NextNumber(K.isletHeight[1], K.isletHeight[2])
		local width = rng:NextNumber(8, 16)
		local base = Vector3.new(spot.X, top, spot.Y)
		local disc = part(
			folder,
			"IsletGrass",
			CFrame.new(base - Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Vector3.new(1.2, width, width),
			GRASS,
			Enum.PartType.Cylinder
		)
		disc.CastShadow = false
		for k, l in { { 0.62, 0.42 }, { 0.42, 0.42 }, { 0.22, 0.38 } } do
			local w = width * l[1] * 1.4
			local y = top - 1.2 - width * l[2] * (k - 0.5)
			part(
				folder,
				"IsletRock",
				CFrame.new(spot.X + rng:NextNumber(-1, 1), y, spot.Y + rng:NextNumber(-1, 1))
					* CFrame.Angles(
						rng:NextNumber(-0.25, 0.25),
						rng:NextNumber(0, math.pi),
						rng:NextNumber(-0.25, 0.25)
					),
				Vector3.new(w, width * l[2], w),
				if k == 1 then ROCK else ISLET_DEEP
			)
		end
		if i % 3 == 0 then
			post(folder, "IsletLampPost", base, 3.2, 0.3, BARK)
			local lamp = part(folder, "IsletLamp", CFrame.new(base + Vector3.new(0, 3.7, 0)), Vector3.one, ISLET_LAMP)
			lamp.CastShadow = false
		elseif i % 3 == 1 then
			local bushAt = base + Vector3.new(rng:NextNumber(-2, 2), 1, rng:NextNumber(-2, 2))
			part(folder, "IsletBush", CFrame.new(bushAt), Vector3.one * 3, LEAVES[1], Enum.PartType.Ball)
		end
	end

	-- Drifting clouds: small heaps at the island's height, carried along the wind across a band round it and
	-- starting again upwind once past it.
	type Drifter = { parts: { BasePart }, offsets: { Vector3 }, at: Vector3 }
	local drifters: { Drifter } = {}
	local wind = Vector3.new(S.wind.X, 0, S.wind.Y).Unit
	local side = Vector3.new(-wind.Z, 0, wind.X)
	local span = half + K.driftReach
	local middle = Vector3.new(center.X, 0, center.Y)
	for _ = 1, if low then math.ceil(K.drifters * S.lowShare) else K.drifters do
		local along = rng:NextNumber(-span, span)
		-- Beside the island's width or past it, never through it.
		local lateral = (half + rng:NextNumber(K.driftGap[1], K.driftGap[2]))
			* (if rng:NextNumber() < 0.5 then -1 else 1)
		local at = middle
			+ wind * along
			+ side * lateral
			+ Vector3.new(0, ground + rng:NextNumber(K.driftHeight[1], K.driftHeight[2]), 0)
		local parts = cloud(folder, rng, at, rng:NextNumber(K.driftSize[1], K.driftSize[2]), 4, 0.3)
		local offsets = {}
		for _, p in parts do
			table.insert(offsets, p.Position - at)
		end
		table.insert(drifters, { parts = parts, offsets = offsets, at = at })
	end
	return function(dt: number)
		local list, frames = {}, {}
		for _, d in drifters do
			d.at += wind * K.driftSpeed * dt
			local ahead = (d.at - middle):Dot(wind)
			if ahead > span then
				d.at -= wind * span * 2
			end
			for k, p in d.parts do
				table.insert(list, p)
				table.insert(frames, CFrame.new(d.at + d.offsets[k]))
			end
		end
		workspace:BulkMoveTo(list, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Builds the scenery around `model` into a folder in Workspace, gone when the model goes. Options: `skip` (part
-- names left out of the footprint, e.g. a ground part), `ground` (the grass top's height; else the model's highest
-- big floor top minus 0.6), `field` (lay grass around the footprint), `limit` (keep trees inside this XZ box, e.g.
-- the existing grass).
function Scenery.around(
	model: Model,
	options: {
		skip: { [string]: boolean }?,
		ground: number?,
		field: boolean?,
		limit: { lo: Vector2, hi: Vector2 }?,
		flockHeight: { number }?, -- in place of S.flockHeight (the lobby's flocks fly over its dome)
		style: string?, -- "Spooky" (a map's `scenery`), else the leafy default
	}
): Folder
	local spooky = options.style == "Spooky"
	-- A flying island: clouds and floating rocks instead of a grass field and trees.
	local sky = options.style == "Sky"
	local SP = S.spooky
	local folder = Instance.new("Folder")
	folder.Name = "Scenery"
	local lo, hi = Scenery.footprint(model, options.skip)
	if lo.X > hi.X then
		folder.Parent = workspace
		return folder
	end
	local ground = options.ground
	if not ground then
		local best, area = 0, -1
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and d:HasTag("GridSurface") and d.CFrame.UpVector.Y > 0.9 then
				local a = d.Size.X * d.Size.Z
				if a > area then
					best, area = d.Position.Y + d.Size.Y / 2, a
				end
			end
		end
		ground = (if area >= 0 then best else model:GetPivot().Position.Y) - S.groundDrop
	end
	assert(ground, "no ground height")
	local low = Detail.low()
	local seed = 0
	for i = 1, #model.Name do
		seed = (seed * 31 + string.byte(model.Name, i)) % 2147483647
	end
	local rng = Random.new(seed)

	local limit = options.limit
	if options.field and not sky then
		-- Four slabs framing the footprint, each tucked S.fieldTuck under its walls; north and south run the full width.
		local tuck, reach, thick = S.fieldTuck, S.fieldReach, 1
		local y = ground - thick / 2
		local iLo, iHi = lo + Vector2.one * tuck, hi - Vector2.one * tuck
		local oLo, oHi = iLo - Vector2.one * reach, iHi + Vector2.one * reach
		local function slab(aLo: Vector2, aHi: Vector2)
			local size = aHi - aLo
			local mid = (aLo + aHi) / 2
			local p = part(
				folder,
				"Grass",
				CFrame.new(mid.X, y, mid.Y),
				Vector3.new(size.X, thick, size.Y),
				if spooky then SPOOKY_GROUND else GRASS
			)
			p.CastShadow = false
		end
		slab(Vector2.new(oLo.X, oLo.Y), Vector2.new(oHi.X, iLo.Y))
		slab(Vector2.new(oLo.X, iHi.Y), Vector2.new(oHi.X, oHi.Y))
		slab(Vector2.new(oLo.X, iLo.Y), Vector2.new(iLo.X, iHi.Y))
		slab(Vector2.new(iHi.X, iLo.Y), Vector2.new(oHi.X, iHi.Y))
		limit = limit or { lo = oLo, hi = oHi }
	end

	-- Trees: one per S.perTree studs of the band's inner edge, capped.
	local perimeter = 2 * ((hi.X - lo.X) + (hi.Y - lo.Y)) + 8 * S.margin
	local count = if spooky
		then math.min(SP.maxTrees, math.floor(perimeter / SP.perTree))
		else math.min(S.maxTrees, math.floor(perimeter / S.perTree))
	local treeScale = if spooky then SP.treeScale else S.treeScale
	if low then
		count = math.floor(count * S.lowShare)
	end
	local drift: ((dt: number) -> ())? = nil
	if sky then
		count = 0
		drift = skyScene(folder, lo, hi, ground, seed, low)
	end
	local trees = Instance.new("Folder")
	trees.Name = "Trees"
	local crowns: { Crown } = {}
	local band, spacing = if spooky then SP.band else nil, if spooky then SP.spacing else nil
	for _, spot in Scenery.spots(lo, hi, rng, count, limit, band, spacing) do
		local base = Vector3.new(spot.X, ground, spot.Y)
		local kind = rng:NextNumber()
		local tree = Instance.new("Model")
		tree.Name = "Tree"
		if kind < 0.85 then
			-- Trees are built small, then scaled about their base so they show over a map's walls.
			local first = #crowns + 1
			if spooky then
				if kind < 0.55 then
					deadTree(tree, base, rng, crowns)
				else
					pine(tree, base, rng, crowns, DARK_PINE, DEAD_BARK[1])
				end
			elseif kind < 0.45 then
				oak(tree, base, rng, crowns)
			elseif kind < 0.7 then
				pine(tree, base, rng, crowns)
			else
				birch(tree, base, rng, crowns)
			end
			local scale = rng:NextNumber(treeScale[1], treeScale[2])
			tree.WorldPivot = CFrame.new(base)
			tree:ScaleTo(scale)
			-- A crown reaching over the map would hang into its space (and the camera's): push the tree out.
			local tLo, tHi = Scenery.footprint(tree)
			local keepLo, keepHi = lo - Vector2.one * S.overhang, hi + Vector2.one * S.overhang
			local shift = Vector3.zero
			if tHi.X > keepLo.X and tLo.X < keepHi.X and tHi.Y > keepLo.Y and tLo.Y < keepHi.Y then
				local sx = if base.X > hi.X then keepHi.X - tLo.X elseif base.X < lo.X then keepLo.X - tHi.X else 0
				local sz = if base.Z > hi.Y then keepHi.Y - tLo.Y elseif base.Z < lo.Y then keepLo.Y - tHi.Y else 0
				-- Along the one axis that needs the least move.
				if sx ~= 0 and (sz == 0 or math.abs(sx) <= math.abs(sz)) then
					shift = Vector3.new(sx, 0, 0)
				else
					shift = Vector3.new(0, 0, sz)
				end
				tree:PivotTo(tree:GetPivot() + shift)
			end
			for i = first, #crowns do
				local crown = crowns[i]
				crown.center = base + (crown.center - base) * scale + shift
				crown.radius *= scale
			end
			base += shift
		elseif kind < 0.95 and not spooky then
			bush(tree, base, rng)
		else
			rock(tree, base, rng, if spooky then DARK_ROCK else nil)
		end
		-- A bush or rock beside some trees (only rocks in a spooky wood).
		if kind < 0.85 and rng:NextNumber() < 0.3 then
			local side = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)).Unit * rng:NextNumber(4.5, 7)
			if rng:NextNumber() < 0.7 and not spooky then
				bush(tree, base + side, rng)
			else
				rock(tree, base + side, rng, if spooky then DARK_ROCK else nil)
			end
		end
		tree.Parent = trees
	end
	-- Yard trees: each invisible `TreeSpot` part in the map (the lobby's, between its wings) plants a tree there,
	-- scaled so no part reaches past its `Room` attribute (the clear radius round it); never pushed.
	local yardRng = Random.new(seed + 2)
	local yardCrowns: { Crown } = {}
	for _, spot in model:GetDescendants() do
		if not (spot:IsA("BasePart") and spot.Name == "TreeSpot") then
			continue
		end
		local base = spot.Position
		local tree = Instance.new("Model")
		tree.Name = "Tree"
		local first = #yardCrowns + 1
		local kind = yardRng:NextNumber()
		if kind < 0.5 then
			oak(tree, base, yardRng, yardCrowns)
		elseif kind < 0.75 then
			pine(tree, base, yardRng, yardCrowns)
		else
			birch(tree, base, yardRng, yardCrowns)
		end
		local tLo, tHi = Scenery.footprint(tree)
		local reach = 0.1
		for _, corner in { tLo, tHi, Vector2.new(tLo.X, tHi.Y), Vector2.new(tHi.X, tLo.Y) } do
			reach = math.max(reach, (corner - Vector2.new(base.X, base.Z)).Magnitude)
		end
		local room = spot:GetAttribute("Room")
		local scale = math.clamp((if type(room) == "number" then room else reach) / reach, 0.8, S.treeScale[2])
		tree.WorldPivot = CFrame.new(base)
		tree:ScaleTo(scale)
		for i = first, #yardCrowns do
			local crown = yardCrowns[i]
			crown.center = base + (crown.center - base) * scale
			crown.radius *= scale
		end
		tree.Parent = trees
	end
	-- The Spooky wall: staggered rows of big trees round the band, close enough that their crowns overlap and the view
	-- out ends in forest. Never casts shadows (it is far out and many parts); no birds on it.
	if spooky then
		local W = SP.wall
		local wallRng = Random.new(seed + 4)
		local wall = Instance.new("Folder")
		wall.Name = "Wall"
		local unused: { Crown } = {}
		for row = 0, W.rows - 1 do
			local d = S.margin + SP.band + W.gap + row * W.rowGap
			local rLo, rHi = lo - Vector2.one * d, hi + Vector2.one * d
			local corners = { rLo, Vector2.new(rHi.X, rLo.Y), rHi, Vector2.new(rLo.X, rHi.Y) }
			for side = 1, 4 do
				local a, b = corners[side], corners[side % 4 + 1]
				local length = (b - a).Magnitude
				local dir = (b - a).Unit
				-- Every other row starts half a step along, so the rows fill each other's gaps.
				local t = if row % 2 == 1 then W.step / 2 else 0
				while t < length do
					local jitter = Vector2.new(wallRng:NextNumber(-1, 1), wallRng:NextNumber(-1, 1)) * W.jitter
					local spot = a + dir * t + jitter
					local base = Vector3.new(spot.X, ground, spot.Y)
					local tree = Instance.new("Model")
					tree.Name = "Tree"
					if wallRng:NextNumber() < W.deadShare then
						deadTree(tree, base, wallRng, unused)
					else
						pine(tree, base, wallRng, unused, DARK_PINE, DEAD_BARK[1])
					end
					tree.WorldPivot = CFrame.new(base)
					tree:ScaleTo(wallRng:NextNumber(W.scale[1], W.scale[2]))
					tree.Parent = wall
					t += W.step
				end
			end
		end
		-- The black backing: four slabs round the last row, overlapping at the corners.
		local d = S.margin + SP.band + W.gap + (W.rows - 1) * W.rowGap + W.backing
		local bLo, bHi = lo - Vector2.one * d, hi + Vector2.one * d
		local thick, tall = 2, W.backingHeight
		local black = look("000000", Enum.Material.SmoothPlastic)
		local y = ground - 1 + (tall + 1) / 2
		local width, depth = bHi.X - bLo.X + thick, bHi.Y - bLo.Y + thick
		for _, slab in
			{
				{ Vector3.new((bLo.X + bHi.X) / 2, y, bLo.Y), Vector3.new(width, tall + 1, thick) },
				{ Vector3.new((bLo.X + bHi.X) / 2, y, bHi.Y), Vector3.new(width, tall + 1, thick) },
				{ Vector3.new(bLo.X, y, (bLo.Y + bHi.Y) / 2), Vector3.new(thick, tall + 1, depth - thick * 2) },
				{ Vector3.new(bHi.X, y, (bLo.Y + bHi.Y) / 2), Vector3.new(thick, tall + 1, depth - thick * 2) },
			}
		do
			part(wall, "Backing", CFrame.new(slab[1]), slab[2], black)
		end
		for _, p in wall:GetDescendants() do
			if p:IsA("BasePart") then
				p.CastShadow = false
			end
		end
		wall.Parent = trees
	end
	if low then
		for _, d in trees:GetDescendants() do
			if d:IsA("BasePart") then
				d.CastShadow = false
			end
		end
	end
	trees.Parent = folder

	-- Perched birds on treetops, now and then turning their heads (a quick turn of the whole bird).
	local perched: { { parts: { BasePart }, at: CFrame, next: number } } = {}
	local birdRng = Random.new(seed + 1)
	-- Some on the yard trees (seen from the lobby's windows), the rest on the band's.
	for _, pool in { { crowns = yardCrowns, count = S.yardPerched }, { crowns = crowns, count = S.perched } } do
		local free = table.clone(pool.crowns)
		for _ = 1, math.min(pool.count, #free) do
			local crown = table.remove(free, birdRng:NextInteger(1, #free)) :: Crown
			local at = CFrame.new(crown.center + Vector3.new(0, crown.radius + 0.15, 0))
				* CFrame.Angles(0, birdRng:NextNumber(0, 2 * math.pi), 0)
			local parts = newBird(folder, birdRng, if spooky then CROWS else nil)
			workspace:BulkMoveTo(parts, birdPose(at, 0, true), Enum.BulkMoveMode.FireCFrameChanged)
			table.insert(perched, { parts = parts, at = at, next = os.clock() + birdRng:NextNumber(1, 5) })
		end
	end
	table.move(yardCrowns, 1, #yardCrowns, #crowns + 1, crowns)
	local leafy: { Crown } = {}
	for _, crown in crowns do
		if crown.leafy then
			table.insert(leafy, crown)
		end
	end

	-- Drifting leaves: a pool that falls from random crowns and starts again.
	type Leaf = { part: BasePart, from: Vector3, t: number, speed: number, sway: number, phase: number }
	local leaves: { Leaf } = {}
	local leafRng = Random.new()
	local leafColors = if spooky then DEAD_LEAVES else LEAF_COLORS
	local function relaunch(leaf: Leaf)
		local crown = leafy[leafRng:NextInteger(1, #leafy)]
		local offset = Vector3.new(leafRng:NextNumber(-1, 1), leafRng:NextNumber(-0.6, 0), leafRng:NextNumber(-1, 1))
		leaf.from = crown.center + offset * crown.radius
		leaf.t = 0
		leaf.speed = leafRng:NextNumber(S.leafFall[1], S.leafFall[2])
		leaf.sway = leafRng:NextNumber(0.6, 1.4)
		leaf.phase = leafRng:NextNumber(0, 2 * math.pi)
	end
	if #leafy > 0 then
		for _ = 1, if low then math.ceil(S.leaves * S.lowShare) else S.leaves do
			local p = part(
				folder,
				"Leaf",
				CFrame.identity,
				Vector3.new(0.5, 0.05, 0.35),
				look(leafColors[leafRng:NextInteger(1, #leafColors)], Enum.Material.SmoothPlastic)
			)
			p.CastShadow = false
			local leaf: Leaf = { part = p, from = Vector3.zero, t = 0, speed = 1, sway = 1, phase = 0 }
			relaunch(leaf)
			-- Start part-way down so they don't all fall together.
			leaf.t = leafRng:NextNumber(0, 4)
			table.insert(leaves, leaf)
		end
	end

	-- A flock crossing over the map now and then.
	local center = Vector3.new((lo.X + hi.X) / 2, ground, (lo.Y + hi.Y) / 2)
	local span = math.max(hi.X - lo.X, hi.Y - lo.Y) / 2 + S.margin + S.band + 20
	type Flock = {
		birds: { { parts: { BasePart }, offset: Vector3, phase: number } },
		from: Vector3,
		dir: Vector3,
		t: number,
		length: number,
	}
	local flock: Flock? = nil
	local nextFlock = os.clock() + birdRng:NextNumber(S.flockEvery[1] * 0.3, S.flockEvery[1])
	local wind = Vector3.new(S.wind.X, 0, S.wind.Y)

	-- Will-o'-wisps (Spooky): pale lights low among the trees, bobbing and drifting a little (at LowMotion's pace).
	type Wisp = { part: BasePart, home: Vector3, phase: number }
	local wisps: { Wisp } = {}
	if spooky then
		local wispRng = Random.new(seed + 3)
		for _, spot in Scenery.spots(lo, hi, wispRng, SP.wisps, limit, SP.band, SP.spacing * 2) do
			local y = ground + wispRng:NextNumber(SP.wispHeight[1], SP.wispHeight[2])
			local home = Vector3.new(spot.X, y, spot.Y)
			local p = part(folder, "Wisp", CFrame.new(home), Vector3.one * 1.6, WISP, Enum.PartType.Ball)
			p.CastShadow = false
			local light = Instance.new("PointLight")
			light.Range, light.Brightness, light.Color = 16, 1.6, WISP.color
			light.Parent = p
			local wisp: Wisp = { part = p :: BasePart, home = home, phase = wispRng:NextNumber(0, 2 * math.pi) }
			table.insert(wisps, wisp)
		end
	end

	local motionKey = {}
	local connection = RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local step = LowMotion.every(motionKey, dt)
		if drift and step then
			drift(step)
		end
		if #wisps > 0 and step then
			local list, frames = {}, {}
			for _, w in wisps do
				local t = now * 0.6 + w.phase
				table.insert(list, w.part)
				table.insert(
					frames,
					CFrame.new(w.home + Vector3.new(math.sin(t) * 2, math.sin(t * 1.7) * 0.8, math.cos(t * 0.8) * 2))
				)
			end
			workspace:BulkMoveTo(list, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
		if step then
			for _, bird in perched do
				if now >= bird.next then
					bird.next = now + leafRng:NextNumber(1.5, 6)
					bird.at *= CFrame.Angles(0, leafRng:NextNumber(-1.2, 1.2), 0)
					workspace:BulkMoveTo(bird.parts, birdPose(bird.at, 0, true), Enum.BulkMoveMode.FireCFrameChanged)
				end
			end
			if #leaves > 0 then
				local list, frames = {}, {}
				for _, leaf in leaves do
					leaf.t += step
					local fall = leaf.speed * leaf.t
					local y = leaf.from.Y - fall
					if y < ground + 0.05 then
						relaunch(leaf)
						y = leaf.from.Y
					end
					local swing = math.sin(leaf.t * 2 * leaf.sway + leaf.phase)
					local pos = leaf.from
						+ wind * leaf.t
						+ Vector3.new(swing * 0.8, 0, math.cos(leaf.t * 1.7 + leaf.phase) * 0.5)
					table.insert(list, leaf.part)
					table.insert(
						frames,
						CFrame.new(pos.X, y, pos.Z)
							* CFrame.Angles(swing * 0.7, leaf.t * 1.5 + leaf.phase, math.cos(leaf.t * 2.3) * 0.5)
					)
				end
				workspace:BulkMoveTo(list, frames, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end
		if not flock and now >= nextFlock and LowMotion.mode() ~= "Off" then
			local angle = birdRng:NextNumber(0, 2 * math.pi)
			local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local side = Vector3.new(-dir.Z, 0, dir.X)
			local heights = options.flockHeight or S.flockHeight
			local height = birdRng:NextNumber(heights[1], heights[2])
			local from = center
				- dir * span
				+ side * birdRng:NextNumber(-span * 0.4, span * 0.4)
				+ Vector3.new(0, height, 0)
			local birds = {}
			for i = 1, birdRng:NextInteger(S.flock[1], S.flock[2]) do
				-- A loose V behind the leader.
				local row = math.floor(i / 2)
				local offset = -dir * row * 2.2
					+ side * row * 1.8 * (if i % 2 == 0 then 1 else -1)
					+ Vector3.new(0, birdRng:NextNumber(-0.6, 0.6), 0)
				table.insert(birds, {
					parts = newBird(folder, birdRng, if spooky then CROWS else nil),
					offset = offset,
					phase = birdRng:NextNumber(0, 6.28),
				})
			end
			flock = { birds = birds, from = from, dir = dir, t = 0, length = span * 2 + 10 }
		end
		local f = flock
		if f then
			f.t += dt
			local travelled = f.t * S.flockSpeed
			-- Moving parts Off mid-flight: the flock goes rather than hanging still in the sky.
			if travelled > f.length or LowMotion.mode() == "Off" then
				for _, bird in f.birds do
					local m = bird.parts[1].Parent
					if m then
						m:Destroy()
					end
				end
				flock = nil
				local every = S.flockEvery
				nextFlock = now + birdRng:NextNumber(every[1], every[2]) * (if Detail.low() then 2 else 1)
			else
				local list, frames = {}, {}
				for _, bird in f.birds do
					local pos = f.from + f.dir * travelled + bird.offset
					-- Flap in bursts, gliding between them.
					local beat = f.t * 13 + bird.phase
					local gliding = math.sin(f.t * 0.9 + bird.phase) > 0.55
					local flap = if gliding then -0.15 else math.sin(beat) * 0.9
					local at = CFrame.lookAt(pos, pos + f.dir)
						* CFrame.new(0, if gliding then 0 else math.sin(beat) * 0.12, 0)
					for k, cf in birdPose(at, flap, false) do
						table.insert(list, bird.parts[k])
						table.insert(frames, cf)
					end
				end
				workspace:BulkMoveTo(list, frames, Enum.BulkMoveMode.FireCFrameChanged)
			end
		end
	end)
	folder.Destroying:Connect(function()
		connection:Disconnect()
	end)
	model.Destroying:Connect(function()
		folder:Destroy()
	end)
	folder.Parent = workspace
	return folder
end

return Scenery
