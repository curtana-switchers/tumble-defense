--!strict
-- The hub's ambient life (0.5.4.7), built into the lobby model by LobbyMap: goblins walking arcs round the hub
-- where the floor is clear of the counters, seats and the dome climb, and away from the gates (where players walk to
-- the pads): sweepers pushing a broom and, since 0.5.71.0 (user 2026-11-12: about 10 goblins to kick, in place of the
-- toys), wanderers strolling with their arms swinging. Each is a `LobbySweeper` model in green skin and a brown
-- tunic: a Model with an unseen PrimaryPart `Root` at the body's middle, its goblin's parts and, for a sweeper, a
-- `Broom` model; nothing collides, so the client's poses never disagree with the server's. GoblinService knocks
-- them over when players bump them; the client poses them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyDecor = require(script.Parent.LobbyDecor)
local SweeperRules = require(ReplicatedStorage.Shared.SweeperRules)

local LobbyLife = {}

type Look = { color: Color3, material: Enum.Material }
local function look(hex: string, material: Enum.Material): Look
	return { color = Color3.fromHex(hex), material = material }
end
local STYLE: LobbyDecor.GoblinStyle = {
	radius = 1.3,
	skin = look("8CCD46", Enum.Material.SmoothPlastic), -- the match Goblin's
	cloth = look("965532", Enum.Material.Fabric),
	eye = look("F5F0DC", Enum.Material.SmoothPlastic),
	dark = look("19191E", Enum.Material.SmoothPlastic),
}
local HANDLE = look("8B5A2B", Enum.Material.Wood)
local STRAW = look("D9B856", Enum.Material.Fabric)
local BAND = look("B43C32", Enum.Material.Fabric)

-- The arcs (studs from the centre, degrees clockwise from -Z; the counters stand 40 out at -22.5, 22.5, 157.5 (the
-- leaderboard), 202.5 and 247.5, the gates' mouths at the multiples of 45 from about 50 out); 2+ studs clear of
-- anything on the floor. A wanderer walks without a broom.
type Walk = SweeperRules.Path & { broom: boolean }
local RADIUS = 26
local PATHS: { Walk } = {
	{ radius = RADIUS, from = -38, to = 38, broom = true }, -- in front of the spawn, past the Loadout and Unlocks counters
	{ radius = RADIUS, from = 96, to = 138, broom = true }, -- by the dome climb
	{ radius = RADIUS, from = 182, to = 264, broom = true }, -- behind the spawn, past the Daily and Season counters
	{ radius = 52, from = 58, to = 77, broom = false }, -- the slot by the Map3 gate (the bounce corner's)
	{ radius = 52, from = 283, to = 302, broom = false }, -- the slot by the Map1 gate (Goblin Bowling's)
	{ radius = 34, from = 52, to = 86, broom = false }, -- between the Unlocks counter and the dome climb
	{ radius = 34, from = 272, to = 306, broom = false }, -- between the Season and Loadout counters
	{ radius = 17, from = 130, to = 230, broom = false }, -- round the back of the spawn
	{ radius = 33, from = 177, to = 193, broom = false }, -- between the campfire and the Daily counter
	{ radius = 52, from = 148, to = 168, broom = false }, -- behind the leaderboard
}

local HANDS_DOWN = { Vector3.new(-0.62, -0.62, 0), Vector3.new(0.62, -0.62, 0) } -- a wanderer's hands, at its sides
-- The broom's handle in goblin units (radius), body middle at 0 facing -Z: its top, its bristles' middle on the
-- floor; the hands hold it at these shares down it.
local TOP = Vector3.new(-0.2, -0.1, -0.55)
local FOOT = Vector3.new(0, -0.83, -1.45)
local GRIPS = { 0.2, 0.5 }
LobbyLife.STAND = 1.03 -- the body's middle over the floor, in radii (the feet's bottoms)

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

-- The broom, in the hands of a goblin whose body middle is at `body`: the handle from a little over the top hand
-- down to the bristles, the bristles across it at the floor, a band where they meet.
local function broom(model: Model, body: CFrame)
	local r = STYLE.radius
	local brush = Instance.new("Model")
	brush.Name = "Broom"
	local top = TOP + (TOP - FOOT).Unit * 0.25
	local down = (FOOT - top).Unit
	local handleTo = FOOT - down * 0.2
	local function at(v: Vector3): Vector3
		return body:PointToWorldSpace(v * r)
	end
	ghost(
		brush,
		"Handle",
		Enum.PartType.Cylinder,
		CFrame.lookAt(at((top + handleTo) / 2), at(handleTo)) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new((handleTo - top).Magnitude * r, 0.1 * r, 0.1 * r),
		HANDLE
	)
	-- Bristles: across the body (X), along the handle's line squashed flat to the floor.
	local bristles = CFrame.lookAt(at(FOOT), at(FOOT) + body:VectorToWorldSpace(Vector3.new(0, 0, -1)))
	ghost(brush, "Bristles", Enum.PartType.Block, bristles, Vector3.new(0.95, 0.36, 0.26) * r, STRAW)
	ghost(
		brush,
		"Band",
		Enum.PartType.Block,
		bristles * CFrame.new(0, 0.18 * r + 0.06, 0),
		Vector3.new(0.36 * r, 0.12, 0.16 * r),
		BAND
	)
	brush.Parent = model
end

local function walker(parent: Instance, path: Walk, index: number)
	local r = STYLE.radius
	local model = Instance.new("Model")
	model.Name = if path.broom then `Sweeper{index}` else `Wanderer{index}`
	local floor, facing = SweeperRules.walk(path, 0)
	local body = CFrame.lookAlong(floor + Vector3.new(0, LobbyLife.STAND * r, 0), facing)

	local root = ghost(model, "Root", Enum.PartType.Block, body, Vector3.one * 0.2, STYLE.skin)
	root.Transparency = 1
	model.PrimaryPart = root
	local hands = HANDS_DOWN
	if path.broom then
		hands = {}
		for i, share in GRIPS do
			hands[i] = TOP:Lerp(FOOT, share)
		end
	end
	local goblin = LobbyDecor.goblin(model, body, hands, nil, nil, STYLE)
	goblin.Name = "Goblin"
	if path.broom then
		broom(model, body)
	end

	local ATTR = SweeperRules.ATTR
	model:SetAttribute(ATTR.Radius, path.radius)
	model:SetAttribute(ATTR.From, path.from)
	model:SetAttribute(ATTR.To, path.to)
	model:SetAttribute(ATTR.WalkFrom, 0)
	model:SetAttribute(ATTR.WalkTau, 0)
	model.Parent = parent
	model:AddTag("LobbySweeper")
	return model
end

LobbyLife.RADIUS = STYLE.radius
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
