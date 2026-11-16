--!strict
-- An enemy portal's look (Components.EnemyPortal; user 2026-11-16): a jagged rift standing on the ground with a
-- glowing rim, and through it a tunnel far deeper than the space behind it. The tunnel is drawn for this client's
-- camera: thin layers just behind the rim, each sized and shifted the way a ring at its depth (DEPTHS) would look
-- from the camera, so it always recedes away from the viewer (from the back too) and the rift stays paper-thin seen
-- edge-on. Stars stream out of it, rocks orbit it and sparks of lightning flick off its rim.
-- Frame: `frame` stands on the ground at the rift's foot, its LookVector the way enemies come out; the rift lies in
-- its XY plane. `pose` sets the shape: `open` 0 is a thin crack (the build phase), 1 the open rift; `presence` 0
-- shrinks it into the ground. `step` moves the tunnel, stars, rocks and sparks for the camera.
local PortalLook = {}

-- Rim segments a side, the void's rows, the tunnel's layers, stars, rocks and sparks (each a few segments).
local SEGMENTS = 10
local ROWS = 28
local STARS = 16
local ROCKS = 8
local BOLTS = 5
local BOLT_PARTS = 3
-- How deep each tunnel layer seems (studs; the first is the mouth), and how far the stars start.
local DEPTHS = { 0, 1.8, 4.7, 9.3, 16.7, 28.5, 47, 77, 125, 200 }
local STAR_DEPTH = 160
-- The rim's foot over the ground; the crack's width and height (shares of open); the centre line's sway.
local BASE = 0.3
local CLOSED_WIDTH = 0.08
local CLOSED_HEIGHT = 0.75
local SWAY = 0.6
-- The tunnel's middle up the rift (share of its height) and its mouth's size (shares of the half width and height).
local MIDDLE = 0.44
local MOUTH_X = 0.66
local MOUTH_Y = 0.41
-- The camera's distance off the plane is taken as at least this (edge-on views).
local MIN_VIEW = 2
-- Off the plane toward the viewer: the void behind, the first tunnel layer and the step between layers, the stars.
local VOID_AT = -0.3
local LAYER_AT = -0.2
local LAYER_STEP = 0.05
local STAR_AT = 0.32

local RIM = Color3.fromRGB(245, 205, 255)
local HALO = Color3.fromRGB(160, 60, 240)
local VOID = Color3.fromRGB(14, 4, 32)
local DEEP = Color3.fromRGB(40, 10, 88)
local GLOW = Color3.fromRGB(200, 130, 255)
local CORE = Color3.fromRGB(252, 240, 255)
local ROCK = Color3.fromRGB(56, 50, 70)
local BOLT = Color3.fromRGB(225, 175, 255)
local LIGHT = Color3.fromRGB(170, 90, 255)

export type Look = {
	model: Model,
	pose: (open: number, presence: number) -> (),
	step: (now: number, camera: Vector3, low: boolean) -> (),
	flash: (now: number) -> (),
	destroy: () -> (),
}

local function newPart(parent: Instance, name: string, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Color = color
	part.Material = material or Enum.Material.Neon
	part.Size = Vector3.one * 0.1
	part.Parent = parent
	return part
end

-- A plank's frame from `a` to `b` (points in the rift's plane), `out` off the plane: its X across the plank in the
-- plane, Y off the plane, Z along it.
local function plank(a: Vector3, b: Vector3, out: number): CFrame
	local middle = (a + b) / 2 + Vector3.new(0, 0, out)
	local along = b - a
	if along.Magnitude < 1e-3 then
		along = Vector3.yAxis
	end
	return CFrame.lookAt(middle, middle + along.Unit, Vector3.zAxis)
end

-- The unit normal of segment `a`-`b` in the plane, on side `side` (-1 left, 1 right).
local function outward(a: Vector3, b: Vector3, side: number): Vector3
	local along = b - a
	local normal = if along.Magnitude < 1e-3 then Vector3.xAxis else Vector3.new(along.Y, -along.X, 0).Unit
	return if normal.X * side < 0 then -normal else normal
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- A new look at `frame`, `height` tall and `halfWidth` wide when open, its jags from `seed`, under `parent`.
function PortalLook.new(frame: CFrame, height: number, halfWidth: number, seed: number, parent: Instance): Look
	local rng = Random.new(seed * 7919 + 17)
	local model = Instance.new("Model")
	model.Name = "EnemyPortal"

	local jags: { [number]: { number } } = { [-1] = {}, [1] = {} }
	for _, side in { -1, 1 } do
		for k = 0, SEGMENTS do
			jags[side][k] = rng:NextNumber(0.75, 1.12)
		end
	end
	local swayA, swayB = rng:NextNumber(0, 2 * math.pi), rng:NextNumber(0, 2 * math.pi)
	local function sway(t: number): number
		return SWAY * (0.6 * math.sin(t * 7 + swayA) + 0.4 * math.sin(t * 17 + swayB))
	end
	local function profile(t: number): number
		return math.max(0, math.sin(math.pi * (0.12 + 0.88 * t))) ^ 0.6
	end

	-- Rim and halo planks a side, bottom edge, void rows.
	local edges: { [number]: { Part } } = { [-1] = {}, [1] = {} }
	local halos: { [number]: { Part } } = { [-1] = {}, [1] = {} }
	for _, side in { -1, 1 } do
		for k = 1, SEGMENTS do
			edges[side][k] = newPart(model, "Rim", RIM)
			local halo = newPart(model, "Halo", HALO)
			halo.Transparency = 0.45
			halos[side][k] = halo
		end
	end
	local bottom = newPart(model, "Rim", RIM)
	local rows: { Part } = {}
	for r = 1, ROWS do
		rows[r] = newPart(model, "Void", VOID)
	end
	local layers: { Part } = {}
	for k = 1, #DEPTHS do
		local layer = newPart(model, "Tunnel", if k == #DEPTHS then CORE else DEEP)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = layer
		layers[k] = layer
	end
	local stars: { { part: Part, angle: number, radius: number, phase: number, speed: number } } = {}
	for i = 1, STARS do
		stars[i] = {
			part = newPart(model, "Star", CORE),
			angle = rng:NextNumber(0, 2 * math.pi),
			radius = rng:NextNumber(0.35, 0.9),
			phase = rng:NextNumber(),
			speed = rng:NextNumber(0.35, 0.6),
		}
	end
	local rocks: { { part: Part, size: Vector3, angle: number, speed: number, reach: number, spin: number } } = {}
	for i = 1, ROCKS do
		local size = Vector3.new(rng:NextNumber(0.5, 1.1), rng:NextNumber(0.4, 0.9), rng:NextNumber(0.5, 1))
		rocks[i] = {
			part = newPart(model, "Rock", ROCK, Enum.Material.Slate),
			size = size,
			angle = (i - 1) / ROCKS * 2 * math.pi + rng:NextNumber(-0.3, 0.3),
			speed = rng:NextNumber(0.15, 0.3) * (if i % 2 == 0 then 1 else -1),
			reach = rng:NextNumber(0.8, 2.2),
			spin = rng:NextNumber(0.3, 0.8),
		}
	end
	local bolts: { { parts: { Part }, endsAt: number } } = {}
	for b = 1, BOLTS do
		local parts = {}
		for j = 1, BOLT_PARTS do
			local part = newPart(model, "Spark", BOLT)
			part.Transparency = 1
			parts[j] = part
		end
		bolts[b] = { parts = parts, endsAt = 0 }
	end
	local glow = newPart(model, "Glow", CORE)
	glow.Transparency = 1
	glow.Size = Vector3.one * 0.2
	local light = Instance.new("PointLight")
	light.Color = LIGHT
	light.Shadows = false
	light.Parent = glow
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(Color3.fromRGB(240, 220, 255), Color3.fromRGB(160, 70, 255))
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime = NumberRange.new(1, 2)
	sparks.Speed = NumberRange.new(2, 5)
	sparks.SpreadAngle = Vector2.new(40, 40)
	sparks.EmissionDirection = Enum.NormalId.Front
	sparks.Parent = glow
	model.Parent = parent

	-- The shape now: open, presence, the camera's side (-1 in front), the rim's points, the tunnel's middle and mouth.
	local open, presence, viewer = 0, 0, -1
	local points: { [number]: { Vector3 } } = { [-1] = {}, [1] = {} }
	local middle = Vector3.zero
	local mouthX, mouthY, tall = 0, 0, 0
	local flashAt = -math.huge

	local function shape()
		local width = lerp(CLOSED_WIDTH, 1, open) * presence
		tall = height * lerp(CLOSED_HEIGHT, 1, open) * presence
		for _, side in { -1, 1 } do
			for k = 0, SEGMENTS do
				local t = k / SEGMENTS
				local x = sway(t) * presence + side * halfWidth * profile(t) * jags[side][k] * width
				points[side][k] = Vector3.new(x, BASE + t * tall, 0)
			end
		end
		for _, side in { -1, 1 } do
			for k = 1, SEGMENTS do
				local a, b = points[side][k - 1], points[side][k]
				local length = (b - a).Magnitude
				-- Depths differ by side and segment, so no two rim faces share a plane.
				local edge = edges[side][k]
				edge.Size = Vector3.new(0.5, (if side < 0 then 0.9 else 0.95) + (k % 2) * 0.02, length + 0.45)
				edge.CFrame = frame * plank(a, b, 0)
				local away = outward(a, b, side) * 0.45 * math.min(1, presence * 2)
				local halo = halos[side][k]
				halo.Size = Vector3.new(0.8, (if side < 0 then 0.6 else 0.65) + (k % 2) * 0.02, length + 0.3)
				halo.CFrame = frame * plank(a + away, b + away, 0)
			end
		end
		local left, right = points[-1][0], points[1][0]
		bottom.Size = Vector3.new(0.5, 0.86, math.max(0.05, (right - left).Magnitude + 0.3))
		bottom.CFrame = frame * plank(left, right, 0)
		for r = 1, ROWS do
			local y = BASE + (r - 0.5) / ROWS * tall
			local f = math.clamp((y - BASE) / math.max(tall, 1e-3) * SEGMENTS, 0, SEGMENTS - 1e-3)
			local k = math.floor(f)
			local l = points[-1][k]:Lerp(points[-1][k + 1], f - k).X
			local rr = points[1][k]:Lerp(points[1][k + 1], f - k).X
			rows[r].Size = Vector3.new(math.max(0.05, rr - l), math.max(0.02, tall / ROWS), 0.1)
			rows[r].CFrame = frame * CFrame.new((l + rr) / 2, y, viewer * VOID_AT)
		end
		middle = Vector3.new(sway(MIDDLE) * presence, BASE + MIDDLE * tall, 0)
		mouthX, mouthY = MOUTH_X * halfWidth * width, MOUTH_Y * tall
		for _, rock in rocks do
			rock.part.Size = rock.size * math.max(presence, 0.01)
		end
		glow.CFrame = frame * CFrame.new(middle)
		sparks.Rate = if presence > 0.1 then (3 + 22 * open) * presence else 0
		light.Range = 10 + 12 * open
	end

	local look = {} :: Look
	look.model = model

	function look.pose(newOpen: number, newPresence: number)
		open, presence = newOpen, newPresence
		shape()
	end

	function look.flash(now: number)
		flashAt = now
	end

	local moved: { BasePart } = {}
	local frames: { CFrame } = {}
	local nextBolt = 0

	function look.step(now: number, camera: Vector3, low: boolean)
		if presence <= 0 then
			return
		end
		local eye = frame:PointToObjectSpace(camera)
		local side = if eye.Z < 0 then -1 else 1
		if side ~= viewer then
			viewer = side
			shape()
		end
		table.clear(moved)
		table.clear(frames)
		local away = math.max(math.abs(eye.Z), MIN_VIEW)
		local across = Vector2.new(eye.X - middle.X, eye.Y - middle.Y)
		-- The tunnel shows once the rift is open enough to hold it.
		local shown = math.clamp((lerp(CLOSED_WIDTH, 1, open) * presence - 0.18) / 0.35, 0, 1)
		-- Where a ring `depth` deep looks to be from the camera: its scale and its middle's shift, kept in the mouth.
		local function seen(depth: number): (number, Vector2)
			local scale = away / (away + depth)
			local shift = across * (depth / (away + depth))
			local roomX, roomY = mouthX * (1 - scale) * 0.9, mouthY * (1 - scale) * 0.9
			return scale, Vector2.new(math.clamp(shift.X, -roomX, roomX), math.clamp(shift.Y, -roomY, roomY))
		end
		for k, layer in layers do
			local scale, shift = seen(DEPTHS[k])
			local share = (k - 1) / (#DEPTHS - 1)
			layer.Size = Vector3.new(math.max(0.02, 2 * mouthX * scale), math.max(0.02, 2 * mouthY * scale), 0.03)
			layer.Transparency = 1 - shown
			if k < #DEPTHS then
				-- Bands of light flowing down into the tunnel.
				local band = 0.5 + 0.5 * math.sin((k - now * 2.4) * 1.1)
				layer.Color = DEEP:Lerp(GLOW, math.clamp(share * 0.7 + band * 0.3 - 0.15, 0, 1))
			end
			table.insert(moved, layer)
			table.insert(
				frames,
				frame
					* CFrame.new(middle.X + shift.X, middle.Y + shift.Y, viewer * (LAYER_AT + (k - 1) * LAYER_STEP))
					* CFrame.Angles(0, 0, now * 0.6 * share)
			)
		end
		for _, star in stars do
			if low or shown <= 0 then
				star.part.Transparency = 1
				continue
			end
			local life = (now * star.speed + star.phase) % 1
			local depth = STAR_DEPTH * (1 - life) ^ 2
			local scale, shift = seen(depth)
			local angle = star.angle + now * 0.3 * (1 - scale)
			local x = middle.X + shift.X + math.cos(angle) * mouthX * star.radius * scale
			local y = middle.Y + shift.Y + math.sin(angle) * mouthY * star.radius * scale
			star.part.Size = Vector3.new(0.08 + 0.9 * scale ^ 3, 0.08 + 0.12 * scale, 0.05)
			star.part.Transparency = 1 - shown * math.clamp(life / 0.3, 0, 1)
			table.insert(moved, star.part)
			table.insert(frames, frame * CFrame.new(x, y, viewer * STAR_AT) * CFrame.Angles(0, 0, angle))
		end
		if not low then
			local width = math.max(lerp(CLOSED_WIDTH, 1, open), 0.3) * halfWidth
			for i, rock in rocks do
				local angle = rock.angle + now * rock.speed
				local x = middle.X + math.cos(angle) * (width + 1.4 + rock.reach)
				local y = middle.Y + math.sin(angle) * (tall * 0.5 + 0.6 + rock.reach * 0.5)
				y = math.max(y, 0.6 + rock.size.Y)
				local z = math.sin(now * 0.8 + i) * 1.1
				table.insert(moved, rock.part)
				table.insert(
					frames,
					frame * CFrame.new(x, y, z) * CFrame.Angles(now * rock.spin, now * rock.spin * 0.7, i)
				)
			end
			-- A spark of lightning off a random point of the rim now and then.
			if now >= nextBolt then
				nextBolt = now + 0.08 + math.random() * 0.15
				local bolt = bolts[math.random(BOLTS)]
				local rimSide = if math.random() < 0.5 then -1 else 1
				local k = math.random(2, SEGMENTS - 1)
				local a, b = points[rimSide][k - 1], points[rimSide][k]
				local normal = outward(a, b, rimSide)
				local from = a:Lerp(b, math.random()) + normal * 0.5
				local heading = math.atan2(normal.Y, normal.X)
				for j, part in bolt.parts do
					local turn = heading + (math.random() * 2 - 1) * 0.9
					local to = from + Vector3.new(math.cos(turn), math.sin(turn), 0) * (0.5 + math.random() * 0.6)
					part.Size = Vector3.new(0.12, 0.12 + j * 0.01, (to - from).Magnitude + 0.1)
					part.CFrame = frame * plank(from, to, 0)
					part.Transparency = 0
					from = to
				end
				bolt.endsAt = now + 0.12
			end
		end
		for _, bolt in bolts do
			if (low or now > bolt.endsAt) and bolt.parts[1].Transparency < 1 then
				for _, part in bolt.parts do
					part.Transparency = 1
				end
			end
		end
		local burst = math.max(0, 1 - (now - flashAt) / 0.6)
		light.Brightness = ((0.6 + 2.4 * open) * presence + 6 * burst) * (0.9 + 0.1 * math.sin(now * 9))
		workspace:BulkMoveTo(moved, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	function look.destroy()
		model:Destroy()
	end

	return look
end

return PortalLook
