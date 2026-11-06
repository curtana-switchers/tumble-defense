--!strict
-- Decoration around a map, matching the ambience (birds, leaves, a breeze), built on this client only (both places).
-- Trees, bushes and rocks stand in a band outside the map's footprint (its visible parts seen from above, minus
-- the ones `skip` leaves out), never inside it, so nothing is in the way of routes, building or the camera. A few
-- birds sit on treetops, a small flock flies over now and then, and leaves drift down from the trees. Arenas also
-- get a grass field around them (`field`), so their walls stand on something. Every part ignores collisions, touches
-- and raycasts (weapons, building, Roblox's camera pop-in). Low detail (Detail): fewer trees, no shadows, no
-- drifting leaves, no perched birds turning, rarer flocks. Placement is seeded by the map's name, so every player
-- sees the same trees. Config.SCENERY holds the numbers.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Detail = require(ReplicatedStorage.Shared.Detail)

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

local function part(parent: Instance, name: string, cframe: CFrame, size: Vector3, style: Look, shape: Enum.PartType?)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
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

-- Tree spots (XZ) in the band from S.margin to S.margin + S.band outside the box (lo, hi), at least S.spacing
-- apart, within `limit` (an XZ box) if given; at most `count`.
function Scenery.spots(lo: Vector2, hi: Vector2, rng: Random, count: number, limit: { lo: Vector2, hi: Vector2 }?)
	local inLo, inHi = lo - Vector2.one * S.margin, hi + Vector2.one * S.margin
	local outLo, outHi = inLo - Vector2.one * S.band, inHi + Vector2.one * S.band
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
				if (q - p).Magnitude < S.spacing then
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

local function pine(parent: Instance, base: Vector3, rng: Random, crowns: { Crown })
	local tiers = rng:NextInteger(3, 4)
	local width = rng:NextNumber(8, 10)
	post(parent, "Trunk", base - Vector3.new(0, 0.5, 0), 4, 1.2, BARK)
	local y = 2.5
	local style = PINE[rng:NextInteger(1, #PINE)]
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

local function bush(parent: Instance, base: Vector3, rng: Random)
	for _ = 1, rng:NextInteger(1, 3) do
		local s = rng:NextNumber(2.5, 4)
		local at = base + Vector3.new(rng:NextNumber(-1.5, 1.5), s * 0.25, rng:NextNumber(-1.5, 1.5))
		part(parent, "Bush", CFrame.new(at), Vector3.one * s, LEAVES[rng:NextInteger(1, #LEAVES)], Enum.PartType.Ball)
	end
end

local function rock(parent: Instance, base: Vector3, rng: Random)
	local s = Vector3.new(rng:NextNumber(1.5, 3.5), rng:NextNumber(1, 2), rng:NextNumber(1.5, 3))
	local tilt = CFrame.Angles(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0, 6.28), rng:NextNumber(-0.3, 0.3))
	part(parent, "Rock", CFrame.new(base + Vector3.new(0, s.Y * 0.3, 0)) * tilt, s, ROCK)
end

-- A small bird, parts in the order bird() poses them: body, head, beak, left wing, right wing.
local function newBird(parent: Instance, rng: Random): { BasePart }
	local c = BIRD_COLORS[rng:NextInteger(1, #BIRD_COLORS)]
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
	}
): Folder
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
	if options.field then
		-- Four slabs framing the footprint, each tucked S.fieldTuck under its walls; north and south run the full width.
		local tuck, reach, thick = S.fieldTuck, S.fieldReach, 1
		local y = ground - thick / 2
		local iLo, iHi = lo + Vector2.one * tuck, hi - Vector2.one * tuck
		local oLo, oHi = iLo - Vector2.one * reach, iHi + Vector2.one * reach
		local function slab(aLo: Vector2, aHi: Vector2)
			local size = aHi - aLo
			local mid = (aLo + aHi) / 2
			local p = part(folder, "Grass", CFrame.new(mid.X, y, mid.Y), Vector3.new(size.X, thick, size.Y), GRASS)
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
	local count = math.min(S.maxTrees, math.floor(perimeter / S.perTree))
	if low then
		count = math.floor(count * S.lowShare)
	end
	local trees = Instance.new("Folder")
	trees.Name = "Trees"
	local crowns: { Crown } = {}
	for _, spot in Scenery.spots(lo, hi, rng, count, limit) do
		local base = Vector3.new(spot.X, ground, spot.Y)
		local kind = rng:NextNumber()
		local tree = Instance.new("Model")
		tree.Name = "Tree"
		if kind < 0.85 then
			-- Trees are built small, then scaled about their base so they show over a map's walls.
			local first = #crowns + 1
			if kind < 0.45 then
				oak(tree, base, rng, crowns)
			elseif kind < 0.7 then
				pine(tree, base, rng, crowns)
			else
				birch(tree, base, rng, crowns)
			end
			local scale = rng:NextNumber(S.treeScale[1], S.treeScale[2])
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
		elseif kind < 0.95 then
			bush(tree, base, rng)
		else
			rock(tree, base, rng)
		end
		-- A bush or rock beside some trees.
		if kind < 0.85 and rng:NextNumber() < 0.3 then
			local side = Vector3.new(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)).Unit * rng:NextNumber(4.5, 7)
			if rng:NextNumber() < 0.7 then
				bush(tree, base + side, rng)
			else
				rock(tree, base + side, rng)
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
			local parts = newBird(folder, birdRng)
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
	local function relaunch(leaf: Leaf)
		local crown = leafy[leafRng:NextInteger(1, #leafy)]
		local offset = Vector3.new(leafRng:NextNumber(-1, 1), leafRng:NextNumber(-0.6, 0), leafRng:NextNumber(-1, 1))
		leaf.from = crown.center + offset * crown.radius
		leaf.t = 0
		leaf.speed = leafRng:NextNumber(S.leafFall[1], S.leafFall[2])
		leaf.sway = leafRng:NextNumber(0.6, 1.4)
		leaf.phase = leafRng:NextNumber(0, 2 * math.pi)
	end
	if not low and #leafy > 0 then
		for _ = 1, S.leaves do
			local p = part(
				folder,
				"Leaf",
				CFrame.identity,
				Vector3.new(0.5, 0.05, 0.35),
				look(LEAF_COLORS[leafRng:NextInteger(1, #LEAF_COLORS)], Enum.Material.SmoothPlastic)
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

	local connection = RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		local lowNow = Detail.low()
		if not lowNow then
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
					leaf.t += dt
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
		if not flock and now >= nextFlock then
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
				table.insert(
					birds,
					{ parts = newBird(folder, birdRng), offset = offset, phase = birdRng:NextNumber(0, 6.28) }
				)
			end
			flock = { birds = birds, from = from, dir = dir, t = 0, length = span * 2 + 10 }
		end
		local f = flock
		if f then
			f.t += dt
			local travelled = f.t * S.flockSpeed
			if travelled > f.length then
				for _, bird in f.birds do
					local m = bird.parts[1].Parent
					if m then
						m:Destroy()
					end
				end
				flock = nil
				local every = S.flockEvery
				nextFlock = now + birdRng:NextNumber(every[1], every[2]) * (if lowNow then 2 else 1)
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
