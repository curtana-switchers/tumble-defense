--!strict
-- The hub's ambient life (0.5.4.7), built into the lobby model by LobbyMap: goblin sweepers walking arcs round the
-- spawn where the floor is clear (between the bounce corner, the dome climb, the campfire and the bowling lane),
-- each a `LobbySweeper` model in green skin and a brown tunic, pushing a broom. A Model with an unseen PrimaryPart
-- `Root` at the body's middle, its goblin's parts and a `Broom` model; nothing collides, so the client's poses never
-- disagree with the server's. SweeperService knocks them over when players bump them; the client poses them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CourseRules = require(ReplicatedStorage.Shared.CourseRules)
local LobbyDecor = require(script.Parent.LobbyDecor)
local LobbyPlay = require(script.Parent.LobbyPlay)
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

-- The arcs (studs from the centre, degrees clockwise from -Z); 2+ studs clear of anything on the floor.
local RADIUS = 26
local PATHS: { SweeperRules.Path } = {
	{ radius = RADIUS, from = -38, to = 38 }, -- in front of the spawn, past the Loadout and Unlocks counters
	{ radius = RADIUS, from = 96, to = 138 }, -- by the dome climb
	{ radius = RADIUS, from = 182, to = 264 }, -- behind the spawn, past the Daily and Season counters
}

-- The broom's handle in goblin units (radius), body middle at 0 facing -Z: its top, its bristles' middle on the
-- floor; the hands hold it at these shares down it.
local HANDS_OUT = { Vector3.new(-0.75, -0.45, -0.1), Vector3.new(0.75, -0.45, -0.1) } -- a course goblin's hands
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

local function sweeper(parent: Instance, path: SweeperRules.Path, index: number)
	local r = STYLE.radius
	local model = Instance.new("Model")
	model.Name = `Sweeper{index}`
	local floor, facing = SweeperRules.walk(path, 0)
	local body = CFrame.lookAlong(floor + Vector3.new(0, LobbyLife.STAND * r, 0), facing)

	local root = ghost(model, "Root", Enum.PartType.Block, body, Vector3.one * 0.2, STYLE.skin)
	root.Transparency = 1
	model.PrimaryPart = root
	local hands = {}
	for i, share in GRIPS do
		hands[i] = TOP:Lerp(FOOT, share)
	end
	local goblin = LobbyDecor.goblin(model, body, hands, nil, nil, STYLE)
	goblin.Name = "Goblin"

	-- The broom: the handle from a little over the top hand down to the bristles, the bristles across it at the
	-- floor, a band where they meet.
	local broom = Instance.new("Model")
	broom.Name = "Broom"
	local top = TOP + (TOP - FOOT).Unit * 0.25
	local down = (FOOT - top).Unit
	local handleTo = FOOT - down * 0.2
	local function at(v: Vector3): Vector3
		return body:PointToWorldSpace(v * r)
	end
	ghost(
		broom,
		"Handle",
		Enum.PartType.Cylinder,
		CFrame.lookAt(at((top + handleTo) / 2), at(handleTo)) * CFrame.Angles(0, math.pi / 2, 0),
		Vector3.new((handleTo - top).Magnitude * r, 0.1 * r, 0.1 * r),
		HANDLE
	)
	-- Bristles: across the body (X), along the handle's line squashed flat to the floor.
	local bristles = CFrame.lookAt(at(FOOT), at(FOOT) + body:VectorToWorldSpace(Vector3.new(0, 0, -1)))
	ghost(broom, "Bristles", Enum.PartType.Block, bristles, Vector3.new(0.95, 0.36, 0.26) * r, STRAW)
	ghost(
		broom,
		"Band",
		Enum.PartType.Block,
		bristles * CFrame.new(0, 0.18 * r + 0.06, 0),
		Vector3.new(0.36 * r, 0.12, 0.16 * r),
		BAND
	)
	broom.Parent = model

	local ATTR = SweeperRules.ATTR
	model:SetAttribute(ATTR.Radius, path.radius)
	model:SetAttribute(ATTR.From, path.from)
	model:SetAttribute(ATTR.To, path.to)
	model:SetAttribute(ATTR.WalkFrom, 0)
	model:SetAttribute(ATTR.WalkTau, 0)
	model:SetAttribute(ATTR.TumbleAt, 0)
	model:SetAttribute(ATTR.TumbleDir, Vector3.zAxis)
	model:SetAttribute(ATTR.TumbleFrom, floor)
	model:SetAttribute(ATTR.TumbleTo, floor)
	model:SetAttribute(ATTR.TumblePower, 1)
	model:SetAttribute(ATTR.TumbleSlam, 0)
	model:SetAttribute(ATTR.TumbleHome, floor)
	model.Parent = parent
	model:AddTag("LobbySweeper")
	return model
end

-- A goblin playing at the bounce corner (CourseRules, LobbyCourseGoblin): built at the strip's origin, posed by each
-- client. `Frame` is the strip's frame, its `Index` picks its place in the rota.
local function courseGoblin(parent: Instance, frame: CFrame, index: number)
	local r = Config.LOBBY_LIFE.courseRadius
	local style = table.clone(STYLE)
	style.radius = r
	local model = Instance.new("Model")
	model.Name = `CourseGoblin{index}`
	local body = frame * CFrame.new(0, LobbyLife.STAND * r, 0)
	local root = ghost(model, "Root", Enum.PartType.Block, frame, Vector3.one * 0.2, style.skin)
	root.Transparency = 1
	model.PrimaryPart = root
	local goblin = LobbyDecor.goblin(model, body, HANDS_OUT, nil, nil, style)
	goblin.Name = "Goblin"
	model:SetAttribute("Frame", frame)
	model:SetAttribute("Index", index)
	model.Parent = parent
	model:AddTag("LobbyCourseGoblin")
end

LobbyLife.RADIUS = STYLE.radius
LobbyLife.sweepers = {} :: { Model }

function LobbyLife.build(parent: Instance)
	local folder = Instance.new("Folder")
	folder.Name = "Sweepers"
	folder.Parent = parent
	table.clear(LobbyLife.sweepers)
	for i, path in PATHS do
		table.insert(LobbyLife.sweepers, sweeper(folder, path, i))
	end
	local frame = LobbyPlay.courseFrame
	if frame then
		local course = Instance.new("Folder")
		course.Name = "CourseGoblins"
		course.Parent = parent
		for i = 1, CourseRules.count() do
			courseGoblin(course, frame, i)
		end
	end
end

return LobbyLife
