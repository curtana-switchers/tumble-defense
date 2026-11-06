--!strict
-- The lobby hub's toys (DESIGN: Lobby, 0.5.4.0), built into the lobby model by LobbyMap. The bounce corner: a strip
-- of mat out from the spawn toward the wall between two gates, with a Swinging Log on an A-frame across it (a
-- `LobbyLog` model, swung and hitting on each client), then a chain of Spring Pads (`BouncePad` triggers, each with
-- its `Launch` velocity) that throw a player from one to the next and into a pile of hay bales by the wall.
-- The pads and log are the match traps' own models (DefenseModel). No two faces share a plane: the mat sits 0.05
-- over the hub floor and everything on it only touches it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DefenseModel = require(ReplicatedStorage.Shared.DefenseModel)

local LobbyPlay = {}

local BOUNCE_ANGLE = 67.5 -- the free slot between the Map2 and Weapon Yard gates, clockwise from -Z
local MAT = { from = 15, to = 63.5, width = 11, top = 0.05 }
local LOG = { out = 23, pivot = 12.6, middle = 3.2, width = 9, legSpread = 3.5, side = 6 }
-- Each pad: how far out, and its launch (studs/s) out along the strip and up. Each throws you onto the next; the
-- last into the hay.
local PADS = {
	{ out = 33, along = 18, up = 55 },
	{ out = 43, along = 18, up = 55 },
	{ out = 53, along = 13, up = 58 },
}
local PAD_SIZE = 6
local TRIGGER_HEIGHT = 4 -- a pad's trigger box rises this far off the mat
local HAY = { out = 60.5, depth = 5, width = 11, height = 2.4 }

type Look = { color: Color3, material: Enum.Material }
local WOOD: Look = { color = Color3.fromHex("6E4A2E"), material = Enum.Material.Wood }
local MAT_LOOK: Look = { color = Color3.fromHex("B5523B"), material = Enum.Material.Fabric }
local MAT_EDGE: Look = { color = Color3.fromHex("E2B84A"), material = Enum.Material.Fabric }
local HAY_LOOK: Look = { color = Color3.fromHex("D9BE84"), material = Enum.Material.Grass }
local TWINE: Look = { color = Color3.fromHex("8A6A3E"), material = Enum.Material.Fabric }

local function part(parent: Instance, name: string, cframe: CFrame, size: Vector3, look: Look): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cframe
	p.Color, p.Material = look.color, look.material
	p.Parent = parent
	return p
end

-- In the frame pointing out along `degrees` (clockwise, 0 is -Z): `side` studs right, `y` up, `out` from the centre.
local function frameAt(degrees: number): (number, number, number) -> CFrame
	local a = math.rad(degrees)
	local frame = CFrame.lookAlong(Vector3.zero, Vector3.new(math.sin(a), 0, -math.cos(a)))
	return function(side: number, y: number, out: number): CFrame
		return frame * CFrame.new(side, y, -out)
	end
end

-- A beam from `a` to `b`, `thick` square, running `bury` past `a` (into the floor).
local function beam(parent: Instance, name: string, a: Vector3, b: Vector3, thick: number, bury: number)
	local dir = (b - a).Unit
	local from = a - dir * bury
	part(parent, name, CFrame.lookAt((from + b) / 2, b), Vector3.new(thick, thick, (b - from).Magnitude), WOOD)
end

local function swingingLog(parent: Instance, at: (number, number, number) -> CFrame)
	local stats = Config.DEFENSES.SwingingLog
	local body = Vector3.new(LOG.width, stats.height, 2)
	-- Turned over, so the body's top face (+Y) points down from under the crossbar; its X runs across the strip.
	local cframe = at(0, LOG.pivot + body.Y / 2, LOG.out) * CFrame.Angles(math.pi, 0, 0)
	local log = DefenseModel.build("SwingingLog", stats, cframe, body)
	log.Name = "BounceLog"
	log:SetAttribute("SwingLength", LOG.pivot - LOG.middle)
	DefenseModel.poseSwing(log, 0)
	log:AddTag("LobbyLog")
	log.Parent = parent

	local frame = Instance.new("Model")
	frame.Name = "LogFrame"
	local barY = LOG.pivot + body.Y + 0.42
	part(frame, "Crossbar", at(0, barY, LOG.out), Vector3.new(2 * LOG.side + 1, 0.8, 0.8), WOOD)
	for _, side in { -LOG.side, LOG.side } do
		local top = at(side, barY, LOG.out).Position
		for _, lean in { -LOG.legSpread, LOG.legSpread } do
			beam(frame, "Leg", at(side, 0, LOG.out + lean).Position, top, 0.8, 0.4)
		end
	end
	frame.Parent = parent
end

local function springPad(
	parent: Instance,
	at: (number, number, number) -> CFrame,
	spec: { out: number, along: number, up: number }
)
	local stats = Config.DEFENSES.SpringPad
	local size = Vector3.new(PAD_SIZE, stats.height, PAD_SIZE)
	local pad = DefenseModel.build("SpringPad", stats, at(0, MAT.top + stats.height / 2, spec.out), size)
	pad.Name = "BouncePad"
	local trigger = part(
		pad,
		"Trigger",
		at(0, MAT.top + TRIGGER_HEIGHT / 2, spec.out),
		Vector3.new(PAD_SIZE, TRIGGER_HEIGHT, PAD_SIZE),
		MAT_LOOK
	)
	trigger.Transparency = 1
	trigger.CanCollide, trigger.CanTouch, trigger.CanQuery, trigger.CastShadow = false, false, false, false
	local out = at(0, 0, 1).Position - at(0, 0, 0).Position
	trigger:SetAttribute("Launch", out * spec.along + Vector3.yAxis * spec.up)
	trigger:AddTag("BouncePad")
	pad.Parent = parent
end

local function hayPile(parent: Instance, at: (number, number, number) -> CFrame)
	-- Two rows of bales, the back row a touch taller so no tops share a plane.
	local width = HAY.width / 2
	for row, depthAt in { HAY.out - HAY.depth / 4, HAY.out + HAY.depth / 4 } do
		local height = HAY.height + (row - 1) * 0.6
		for _, side in { -width / 2, width / 2 } do
			local y = MAT.top + height / 2
			local bale = part(
				parent,
				"HayBale",
				at(side, y, depthAt),
				Vector3.new(width - 0.1, height, HAY.depth / 2 - 0.1),
				HAY_LOOK
			)
			bale.CFrame *= CFrame.Angles(0, math.rad((side + row) * 1.3), 0)
			part(parent, "Twine", bale.CFrame, Vector3.new(0.3, height + 0.04, HAY.depth / 2 - 0.06), TWINE)
		end
	end
end

-- Builds the hub's toys into `parent`.
function LobbyPlay.build(parent: Instance)
	local corner = Instance.new("Model")
	corner.Name = "BounceCorner"
	local at = frameAt(BOUNCE_ANGLE)
	local length = MAT.to - MAT.from
	local middle = (MAT.from + MAT.to) / 2
	part(corner, "Mat", at(0, MAT.top - 0.05, middle), Vector3.new(MAT.width, 0.1, length), MAT_LOOK)
	for _, side in { -1, 1 } do
		part(
			corner,
			"MatEdge",
			at(side * (MAT.width / 2 + 0.25), MAT.top - 0.02, middle),
			Vector3.new(0.6, 0.08, length + 0.2), -- past the mat's ends, so no end faces line up
			MAT_EDGE
		)
	end
	swingingLog(corner, at)
	for _, spec in PADS do
		springPad(corner, at, spec)
	end
	hayPile(corner, at)
	corner.Parent = parent
end

return LobbyPlay
