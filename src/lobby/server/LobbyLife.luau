--!strict
-- The hub's ambient life (0.5.4.7), built into the lobby model by LobbyMap: goblins walking arcs round the hub
-- where the floor is clear of the counters, seats and the dome climb, and away from the gates (where players walk to
-- the pads). Since 0.5.72.0 (user 2026-11-12) each has a kind (LobbyGoblinRules.kind: Normal, a Fat one that
-- barely moves when kicked, a Tiny one that flies far) and a job (LobbyGoblinRules.Job): sweepers push a broom,
-- porters (fat) haul a crate, dusters (tiny) wave a feather duster overhead, waiters carry a tray of mugs. Each is a
-- `LobbySweeper` model in green skin and a brown tunic: a Model with an unseen PrimaryPart `Root` at the body's
-- middle, its goblin's parts, a `Held` model (what its job carries) and Kind and Job attributes; nothing collides,
-- so the client's poses never disagree with the server's. GoblinService knocks them over when players bump them;
-- the client poses them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyDecor = require(script.Parent.LobbyDecor)
local LobbyGoblinRules = require(ReplicatedStorage.Shared.LobbyGoblinRules)
local SweeperRules = require(ReplicatedStorage.Shared.SweeperRules)

local LobbyLife = {}

type Job = LobbyGoblinRules.Job
type Look = { color: Color3, material: Enum.Material }
local function look(hex: string, material: Enum.Material): Look
	return { color = Color3.fromHex(hex), material = material }
end
local SKIN = look("8CCD46", Enum.Material.SmoothPlastic) -- the match Goblin's
local CLOTH = look("965532", Enum.Material.Fabric)
local EYE = look("F5F0DC", Enum.Material.SmoothPlastic)
local DARK = look("19191E", Enum.Material.SmoothPlastic)
local HANDLE = look("8B5A2B", Enum.Material.Wood)
local STRAW = look("D9B856", Enum.Material.Fabric)
local BAND = look("B43C32", Enum.Material.Fabric)
local CRATE = look("B4823F", Enum.Material.WoodPlanks)
local SLAT = look("6E4A26", Enum.Material.Wood)
local FEATHER = look("FF9EC4", Enum.Material.SmoothPlastic)
local TRAY = look("A8A8B0", Enum.Material.Metal)
local MUG = look("C9A26B", Enum.Material.Wood)
local FOAM = look("FFF6E0", Enum.Material.SmoothPlastic)

-- Hands and props in goblin units (radius; body middle at 0 facing -Z, -X hand first).
local HANDS_DOWN = { Vector3.new(-0.62, -0.62, 0), Vector3.new(0.62, -0.62, 0) } -- at its sides
-- The broom's handle: its top, its bristles' middle on the floor; the hands hold it at these shares down it.
local TOP = Vector3.new(-0.2, -0.1, -0.55)
local FOOT = Vector3.new(0, -0.83, -1.45)
local GRIPS = { 0.2, 0.5 }
-- A porter's crate in front of its belly (middle, size), hands on its sides.
local CRATE_AT = Vector3.new(0, -0.25, -1)
local CRATE_SIZE = Vector3.new(0.9, 0.7, 0.6)
-- A duster's raised hand and its duster's top (the feathers' middle).
local DUST_HAND = Vector3.new(0.75, 0.15, -0.28)
local DUST_TOP = Vector3.new(0.88, 0.95, -0.3)
-- A waiter's hand under the tray, and the tray's middle.
local SERVE_HAND = Vector3.new(0.85, 0.08, -0.35)
local TRAY_AT = Vector3.new(0.85, 0.2, -0.35)
local TRAY_THICK = 0.06
local TRAY_ACROSS = 0.7
local MUG_TALL = 0.25

LobbyLife.STAND = 1.03 -- the body's middle over the floor, in radii (the feet's bottoms)

-- The arcs (studs from the centre, degrees clockwise from -Z; the counters stand 40 out at -22.5, 22.5, 157.5 (the
-- leaderboard), 202.5 and 247.5, the gates' mouths at the multiples of 45 from about 50 out); 2+ studs clear of
-- anything on the floor. The fat porters walk the roomy slots.
type Walk = SweeperRules.Path & { job: Job, kind: string }
local RADIUS = 26
local PATHS: { Walk } = {
	{ radius = RADIUS, from = -38, to = 38, job = "Sweep" :: Job, kind = "Normal" }, -- in front of the spawn, past the Loadout counter
	{ radius = RADIUS, from = 96, to = 138, job = "Sweep" :: Job, kind = "Normal" }, -- by the dome climb
	{ radius = RADIUS, from = 182, to = 264, job = "Sweep" :: Job, kind = "Normal" }, -- behind the spawn, past the Daily and Pass counters
	{ radius = 46, from = 58, to = 77, job = "Carry" :: Job, kind = "Fat" }, -- the slot by the Map3 gate, inside the Weekly pad
	{ radius = 52, from = 283, to = 302, job = "Serve" :: Job, kind = "Normal" }, -- the slot by the Map1 gate
	{ radius = 34, from = 52, to = 86, job = "Dust" :: Job, kind = "Tiny" }, -- between the workshop corner and the dome climb
	{ radius = 34, from = 272, to = 306, job = "Serve" :: Job, kind = "Normal" }, -- between the Pass and Loadout counters
	{ radius = 17, from = 130, to = 230, job = "Dust" :: Job, kind = "Tiny" }, -- round the back of the spawn
	{ radius = 33, from = 177, to = 193, job = "Serve" :: Job, kind = "Normal" }, -- between the campfire and the Daily counter
	{ radius = 52, from = 148, to = 168, job = "Carry" :: Job, kind = "Fat" }, -- behind the leaderboard
}
local NAMES: { [Job]: string } = { Sweep = "Sweeper", Carry = "Porter", Dust = "Duster", Serve = "Waiter" }
local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis upright

local function ghost(parent: Instance, name: string, shape: Enum.PartType, cframe: CFrame, size: Vector3, style: Look)
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cframe
	p.Color, p.Material = style.color, style.material
	p.Parent = parent
	return p
end

-- A cylinder from world point `a` to `b`, `thick` across.
local function rod(parent: Instance, name: string, a: Vector3, b: Vector3, thick: number, style: Look)
	ghost(
		parent,
		name,
		Enum.PartType.Cylinder,
		CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new((b - a).Magnitude, thick, thick),
		style
	)
end

-- What `job` carries, for a goblin of radius `r` whose body middle is at `body`, into `held`.
local function props(held: Model, job: Job, body: CFrame, r: number)
	local function at(v: Vector3): Vector3
		return body:PointToWorldSpace(v * r)
	end
	if job == "Sweep" then
		-- The handle from a little over the top hand down to the bristles, the bristles across it at the floor, a
		-- band where they meet.
		local top = TOP + (TOP - FOOT).Unit * 0.25
		local down = (FOOT - top).Unit
		rod(held, "Handle", at(top), at(FOOT - down * 0.2), 0.1 * r, HANDLE)
		local bristles = CFrame.lookAt(at(FOOT), at(FOOT) + body:VectorToWorldSpace(Vector3.new(0, 0, -1)))
		ghost(held, "Bristles", Enum.PartType.Block, bristles, Vector3.new(0.95, 0.36, 0.26) * r, STRAW)
		ghost(
			held,
			"Band",
			Enum.PartType.Block,
			bristles * CFrame.new(0, 0.18 * r + 0.06, 0),
			Vector3.new(0.36 * r, 0.12, 0.16 * r),
			BAND
		)
	elseif job == "Carry" then
		-- Two slats round it, standing a little proud of its faces.
		local crate = body * CFrame.new(CRATE_AT * r)
		ghost(held, "Crate", Enum.PartType.Block, crate, CRATE_SIZE * r, CRATE)
		for _, y in { -0.22, 0.22 } do
			ghost(
				held,
				"Slat",
				Enum.PartType.Block,
				crate * CFrame.new(0, y * r, 0),
				Vector3.new(CRATE_SIZE.X * r + 0.06, 0.1 * r, CRATE_SIZE.Z * r + 0.06),
				SLAT
			)
		end
	elseif job == "Dust" then
		local base = DUST_HAND + (DUST_HAND - DUST_TOP).Unit * 0.12
		rod(held, "Handle", at(base), at(DUST_TOP), 0.08 * r, HANDLE)
		ghost(held, "Feathers", Enum.PartType.Ball, CFrame.new(at(DUST_TOP)), Vector3.one * 0.42 * r, FEATHER)
		for _, side in { -1, 1 } do
			ghost(
				held,
				"Feathers",
				Enum.PartType.Ball,
				CFrame.new(at(DUST_TOP + Vector3.new(side * 0.16, 0.12, 0))),
				Vector3.one * 0.26 * r,
				FEATHER
			)
		end
	else
		local tray = body * CFrame.new(TRAY_AT * r)
		ghost(
			held,
			"Tray",
			Enum.PartType.Cylinder,
			tray * VERTICAL,
			Vector3.new(TRAY_THICK, TRAY_ACROSS, TRAY_ACROSS) * r,
			TRAY
		)
		-- Two mugs topped with foam, sunk a hair into the tray (no faces on one plane).
		for i, spot in { Vector3.new(-0.14, 0, 0.08), Vector3.new(0.13, 0, -0.1) } do
			local middle = tray * CFrame.new((spot + Vector3.new(0, TRAY_THICK / 2 - 0.02 + MUG_TALL / 2, 0)) * r)
			ghost(held, `Mug{i}`, Enum.PartType.Cylinder, middle * VERTICAL, Vector3.new(MUG_TALL, 0.17, 0.17) * r, MUG)
			ghost(
				held,
				`Foam{i}`,
				Enum.PartType.Ball,
				middle * CFrame.new(0, MUG_TALL / 2 * r, 0),
				Vector3.one * 0.15 * r,
				FOAM
			)
		end
	end
end

-- Where `job`'s hands are (LobbyDecor.goblin's `hands`).
local function hands(job: Job): { Vector3 }
	if job == "Sweep" then
		local held = {}
		for i, share in GRIPS do
			held[i] = TOP:Lerp(FOOT, share)
		end
		return held
	elseif job == "Carry" then
		local side = CRATE_SIZE.X / 2 + 0.05
		return { CRATE_AT + Vector3.new(-side, 0, 0.1), CRATE_AT + Vector3.new(side, 0, 0.1) }
	elseif job == "Dust" then
		return { HANDS_DOWN[1], DUST_HAND }
	end
	return { HANDS_DOWN[1], SERVE_HAND }
end

local function walker(parent: Instance, path: Walk, index: number)
	local kind = LobbyGoblinRules.kind(path.kind)
	local r = kind.radius
	local model = Instance.new("Model")
	model.Name = `{NAMES[path.job]}{index}`
	local floor, facing = SweeperRules.walk(path, 0)
	local body = CFrame.lookAlong(floor + Vector3.new(0, LobbyLife.STAND * r, 0), facing)

	local root = ghost(model, "Root", Enum.PartType.Block, body, Vector3.one * 0.2, SKIN)
	root.Transparency = 1
	model.PrimaryPart = root
	local goblin = LobbyDecor.goblin(model, body, hands(path.job), nil, nil, {
		radius = r,
		skin = SKIN,
		cloth = CLOTH,
		eye = EYE,
		dark = DARK,
		girth = kind.girth,
	})
	goblin.Name = "Goblin"
	local held = Instance.new("Model")
	held.Name = "Held"
	props(held, path.job, body, r)
	held.Parent = model

	local ATTR = SweeperRules.ATTR
	model:SetAttribute(ATTR.Radius, path.radius)
	model:SetAttribute(ATTR.From, path.from)
	model:SetAttribute(ATTR.To, path.to)
	model:SetAttribute(ATTR.WalkFrom, 0)
	model:SetAttribute(ATTR.WalkTau, 0)
	model:SetAttribute(LobbyGoblinRules.ATTR.Kind, path.kind)
	model:SetAttribute(LobbyGoblinRules.ATTR.Job, path.job)
	model.Parent = parent
	model:AddTag("LobbySweeper")
	return model
end

LobbyLife.goblins = {} :: { Model }

function LobbyLife.build(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Goblins"
	folder.Parent = parent
	table.clear(LobbyLife.goblins)
	for i, path in PATHS do
		table.insert(LobbyLife.goblins, walker(folder, path, i))
	end
end

return LobbyLife
