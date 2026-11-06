--!strict
-- The lobby hub's toys (DESIGN: Lobby, 0.5.4.0), built into the lobby model by LobbyMap. The bounce corner: a strip
-- of mat out from the spawn toward the wall between two gates, with a Swinging Log on an A-frame across it (a
-- `LobbyLog` model, swung and hitting on each client), then a chain of Spring Pads (`BouncePad` triggers, each with
-- its `Launch` velocity) that throw a player from one to the next and into a pile of hay bales by the wall.
-- The pads and log are the match traps' own models (DefenseModel). No two faces share a plane: the mat sits 0.05
-- over the hub floor and everything on it only touches it.
-- Goblin Bowling (0.5.4.1, run by BowlingService): a raised lane in the slot between the Test Levels and Map3 gates,
-- ten straw goblins at its far end over a pit, a rack (`BowlingRack`) at the foul line and two signs over the pit.
-- The dome climb (0.5.4.2): in the slot between the Weapon Yard and Style gates, stacks of crates by the wall, then
-- planks hung from the ceiling on brass rods, each a short easy jump up and in, to a railed perch at the dome's edge.
-- Every jump rises CLIMB.rise with a small gap; the perch sits low enough under the ceiling that no jump from it
-- reaches the dome's ring (the only way onto the roof).
local PhysicsService = game:GetService("PhysicsService")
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

local BOWLING_ANGLE = 292.5 -- the free slot between the Test Levels and Map3 gates
-- The lane, in studs out from the centre along its slot: the deck's top, its near end (`approach`, steps before
-- it), the foul line, its far end (`to`, the pit's front) and the pit's back; the deck's width and the lane's
-- between the rails, the rails' height over the deck, the pit walls' top; the goblins' first row, row spacing and
-- spacing across.
local BOWL = {
	deck = 1.6,
	approach = 15.5,
	foul = 19.5,
	to = 50.5,
	pitBack = 60.5,
	width = 10,
	inner = 8.3,
	rail = 0.9,
	pitTop = 3.4,
	pins = 44.6,
	row = 1.7,
	across = 1.8,
}
local CLIMB_ANGLE = 112.5 -- the free slot between the Weapon Yard and Style gates
-- The climb: each step's top rises `rise` over the last; a step is `step` square. Steps (in order, centres in studs
-- out from the centre and right of the slot's middle): crate stacks, then hung planks. The perch spans `perch`
-- (out, from..to) and `perchWidth` across; the ceiling's underside is at `ceiling`.
type ClimbStep = { out: number, side: number, crates: number?, rods: number? }
local CLIMB = {
	rise = 2.8,
	step = 3.6,
	plank = 0.5,
	steps = {
		{ out = 60.5, side = 0, crates = 1 },
		{ out = 56, side = -4, crates = 2 },
		{ out = 51.5, side = 0, crates = 3 },
		{ out = 47, side = 4, rods = 1 }, -- rods on its right edge (+1), clear of the jumps on and off
		{ out = 42.5, side = 0, rods = -1 },
	} :: { ClimbStep },
	perch = { 36, 40.3 },
	perchWidth = 9,
	rail = 1.1,
	ceiling = 24,
}
LobbyPlay.CLIMB = CLIMB

-- Collision groups: the ball and goblins, and the guard that keeps players (Default) off the lane but not them.
local BOWLING_GUARD = "BowlingGuard"
LobbyPlay.PINS_GROUP = "BowlingPins"

-- What BowlingService needs: the lane model, its rack, the goblins' folder, the two signs (LobbySign Notes) and the
-- lane's frame (at the deck's top on the centre line, -Z out along the lane, +X to the bowler's right).
export type Bowling = {
	lane: Model,
	rack: BasePart,
	goblins: Folder,
	best: BasePart,
	game: BasePart,
	origin: CFrame,
}
LobbyPlay.BOWL = BOWL
LobbyPlay.bowling = nil :: Bowling?

type Look = { color: Color3, material: Enum.Material }
local WOOD: Look = { color = Color3.fromHex("6E4A2E"), material = Enum.Material.Wood }
local MAT_LOOK: Look = { color = Color3.fromHex("B5523B"), material = Enum.Material.Fabric }
local MAT_EDGE: Look = { color = Color3.fromHex("E2B84A"), material = Enum.Material.Fabric }
local HAY_LOOK: Look = { color = Color3.fromHex("D9BE84"), material = Enum.Material.Grass }
local TWINE: Look = { color = Color3.fromHex("8A6A3E"), material = Enum.Material.Fabric }
local LANE_LOOK: Look = { color = Color3.fromHex("C9955A"), material = Enum.Material.WoodPlanks }
local BRASS: Look = { color = Color3.fromHex("CE9C42"), material = Enum.Material.Metal }
local BALL_LOOK: Look = { color = Color3.fromHex("3B4A6B"), material = Enum.Material.SmoothPlastic }
local SIGN_LOOK: Look = { color = Color3.fromHex("4A2F1E"), material = Enum.Material.Wood }
local BURLAP: Look = { color = Color3.fromHex("C8A86B"), material = Enum.Material.Fabric }
local GOBLIN_SKIN: Look = { color = Color3.fromHex("8BA347"), material = Enum.Material.Fabric }
local STITCH: Look = { color = Color3.fromHex("2B2118"), material = Enum.Material.Fabric }
LobbyPlay.BALL_LOOK = BALL_LOOK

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

-- Goblin Bowling (0.5.4.1): the straw goblin, a burlap sack on a round wooden foot with a green sack head, ears, a
-- nose and a rope belt, every part welded to its Body (the only part with mass, light so the ball scatters it).
local function strawGoblin(parent: Instance, ground: CFrame): Model
	local goblin = Instance.new("Model")
	goblin.Name = "StrawGoblin"
	local body = part(goblin, "Body", ground * CFrame.new(0, 0.2 + 0.75, 0), Vector3.new(1.2, 1.5, 0.9), BURLAP)
	body.CustomPhysicalProperties = PhysicalProperties.new(0.35, 0.5, 0.3)
	goblin.PrimaryPart = body
	local function piece(name: string, cframe: CFrame, size: Vector3, look: Look, shape: Enum.PartType?): BasePart
		local p = part(goblin, name, cframe, size, look)
		if shape then
			p.Shape = shape
		end
		p.Massless = true
		-- Held by its weld; only the Body is anchored while it stands.
		p.Anchored = false
		return p
	end
	local upright = CFrame.Angles(0, 0, math.pi / 2)
	piece("Foot", ground * CFrame.new(0, 0.1, 0) * upright, Vector3.new(0.2, 1.3, 1.3), WOOD, Enum.PartType.Cylinder)
	piece("Belt", body.CFrame * CFrame.new(0, -0.2, 0), Vector3.new(1.26, 0.18, 0.96), TWINE)
	local head = piece("Head", body.CFrame * CFrame.new(0, 1.2, 0), Vector3.one * 1.05, GOBLIN_SKIN, Enum.PartType.Ball)
	for _, side in { -1, 1 } do
		-- Ears out to the sides, tipped up (short of the next goblin's).
		piece(
			"Ear",
			head.CFrame * CFrame.new(side * 0.6, 0.12, 0) * CFrame.Angles(0, 0, side * math.rad(20)),
			Vector3.new(0.48, 0.16, 0.34),
			GOBLIN_SKIN
		)
		piece("Eye", head.CFrame * CFrame.new(side * 0.2, 0.08, -0.48), Vector3.new(0.14, 0.14, 0.1), STITCH)
	end
	piece("Nose", head.CFrame * CFrame.new(0, -0.08, -0.55), Vector3.new(0.18, 0.26, 0.2), GOBLIN_SKIN)
	piece("Tuft", head.CFrame * CFrame.new(0, 0.55, 0.05), Vector3.new(0.5, 0.22, 0.4), HAY_LOOK)
	for _, p in goblin:GetChildren() do
		if p ~= body and p:IsA("BasePart") then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = body, p
			weld.Parent = body
		end
	end
	for _, p in goblin:GetChildren() do
		if p:IsA("BasePart") then
			p.CollisionGroup = LobbyPlay.PINS_GROUP
		end
	end
	goblin.Parent = parent
	return goblin
end

-- The lane: a raised wooden deck (steps up its near end, the approach, then a brass foul line), rails along it, the
-- straw goblins in a triangle near its far end, and the pit below that end (hay bed, plank walls). Two signs over
-- the pit, the best game and the game on. An unseen guard over the lane and pit keeps players off (it blocks the
-- Default group, not the ball's and goblins' BowlingPins group). Faces never share a plane: steps run into the
-- deck, the hay into the deck's end, the rails stop short of it.
local function bowlingLane(parent: Instance, at: (number, number, number) -> CFrame): Bowling
	local lane = Instance.new("Model")
	lane.Name = "GoblinBowling"
	local L = BOWL
	local deckLength = L.to - L.approach
	part(
		lane,
		"Deck",
		at(0, (L.deck - 0.1) / 2, (L.approach + L.to) / 2),
		Vector3.new(L.width, L.deck + 0.1, deckLength),
		LANE_LOOK
	)
	part(
		lane,
		"Step",
		at(0, (L.deck / 2 - 0.1) / 2, (L.approach - 2 + L.approach + 0.1) / 2),
		Vector3.new(L.width - 4, L.deck / 2 + 0.1, 2.1),
		WOOD
	)
	part(lane, "FoulLine", at(0, L.deck, L.foul), Vector3.new(L.inner, 0.04, 0.3), BRASS)
	for _, side in { -1, 1 } do
		part(
			lane,
			"Rail",
			at(side * (L.inner / 2 + 0.4), L.deck + L.rail / 2 - 0.4, (L.foul + L.to - 0.2) / 2),
			Vector3.new(0.8, L.rail + 0.8, L.to - 0.2 - L.foul),
			WOOD
		)
		part(
			lane,
			"PitWall",
			at(side * (L.width / 2 + 0.4), (L.pitTop - 0.1) / 2, (L.to + L.pitBack) / 2),
			Vector3.new(0.8, L.pitTop + 0.1, L.pitBack - L.to),
			WOOD
		)
	end
	part(lane, "PitBack", at(0, (L.pitTop - 0.2) / 2, L.pitBack - 0.4), Vector3.new(L.width, L.pitTop, 0.7), WOOD)
	part(
		lane,
		"PitHay",
		at(0, 0.15, (L.to - 0.1 + L.pitBack - 0.75) / 2),
		Vector3.new(L.width - 0.1, 0.5, L.pitBack - 0.75 - L.to + 0.1),
		HAY_LOOK
	)

	-- The rack the bowler rolls from (BowlingRack: its prompt), two balls on it.
	local rack = part(lane, "BowlingRack", at(-3.4, L.deck + 0.6, L.approach + 2), Vector3.new(1.6, 1.2, 2.6), WOOD)
	rack:AddTag("BowlingRack")
	for _, z in { -0.6, 0.6 } do
		local ball = part(lane, "RackBall", rack.CFrame * CFrame.new(0, 1.15, z), Vector3.one * 1.1, BALL_LOOK)
		ball.Shape = Enum.PartType.Ball
		ball.CanCollide = false
	end

	-- The two signs over the pit, facing the hub, on posts standing on its back wall.
	local back = L.pitBack - 0.4
	local signs = {}
	for i, spec in { { title = "GOBLIN BOWLING", y = 8.9 }, { title = "THIS GAME", y = 5.6 } } do
		local board = part(
			lane,
			"BowlingSign",
			at(0, spec.y, back - 0.35) * CFrame.Angles(0, math.pi, 0),
			Vector3.new(10, 3, 0.3),
			SIGN_LOOK
		)
		board.CanCollide, board.CanQuery, board.CanTouch = false, false, false
		board:SetAttribute("Title", spec.title)
		board:AddTag("LobbySign")
		signs[i] = board
	end
	for _, side in { -1, 1 } do
		part(
			lane,
			"SignPost",
			at(side * 4.2, (L.pitTop - 0.2 + 10.2) / 2, back),
			Vector3.new(0.4, 10.2 - L.pitTop + 0.2, 0.4),
			WOOD
		)
	end

	local guard = part(
		lane,
		"BowlingGuard",
		at(0, 7, (L.foul + L.pitBack) / 2),
		Vector3.new(L.width + 1.6, 14, L.pitBack - L.foul),
		WOOD
	)
	guard.Transparency = 1
	guard.CanQuery, guard.CanTouch, guard.CastShadow = false, false, false
	guard.CollisionGroup = BOWLING_GUARD

	-- The goblins in a triangle, its point toward the bowler; rows of 1 to 4.
	local pins = Instance.new("Folder")
	pins.Name = "Goblins"
	local row, n = 0, 0
	while n < Config.LOBBY_PLAY.bowlGoblins do
		for i = 0, row do
			if n >= Config.LOBBY_PLAY.bowlGoblins then
				break
			end
			-- Facing the bowler.
			strawGoblin(pins, at((i - row / 2) * L.across, L.deck, L.pins + row * L.row) * CFrame.Angles(0, math.pi, 0))
			n += 1
		end
		row += 1
	end
	pins.Parent = lane
	lane.Parent = parent
	return {
		lane = lane,
		rack = rack,
		goblins = pins,
		best = signs[1],
		game = signs[2],
		origin = at(0, L.deck, 0),
	}
end

-- The dome climb (0.5.4.2). Crates stand on the floor, each turned a little (no two stacked sides share a plane);
-- planks and the perch hang from the ceiling on brass rods that run into it. The perch's rail is a bar between its
-- corner rods on every side but the one the last plank comes from.
local function domeClimb(parent: Instance, at: (number, number, number) -> CFrame)
	local climb = Instance.new("Model")
	climb.Name = "DomeClimb"
	local C = CLIMB
	local function rod(side: number, out: number, bottom: number, thick: number)
		local top = C.ceiling + 0.3
		part(climb, "ClimbRod", at(side, (bottom + top) / 2, out), Vector3.new(thick, top - bottom, thick), BRASS)
	end
	for level, spec in C.steps do
		local top = level * C.rise
		if spec.crates then
			local height = top / spec.crates
			for i = 1, spec.crates do
				local yaw = math.rad(if (level + i) % 2 == 0 then 2 else -2)
				part(
					climb,
					"ClimbCrate",
					at(spec.side, height * (i - 0.5), spec.out) * CFrame.Angles(0, yaw, 0),
					Vector3.new(C.step, height, C.step),
					if i % 2 == 0 then LANE_LOOK else WOOD
				)
			end
		else
			part(
				climb,
				"ClimbPlank",
				at(spec.side, top - C.plank / 2, spec.out),
				Vector3.new(C.step, C.plank, C.step),
				LANE_LOOK
			)
			local edge = C.step / 2 - 0.35
			for _, along in { -edge, edge } do
				rod(spec.side + (spec.rods or 1) * edge, spec.out + along, top - C.plank - 0.2, 0.3)
			end
		end
	end

	local top = (#C.steps + 1) * C.rise
	local from, to = C.perch[1], C.perch[2]
	local thick = 0.6
	part(
		climb,
		"Perch",
		at(0, top - thick / 2, (from + to) / 2),
		Vector3.new(C.perchWidth, thick, to - from),
		LANE_LOOK
	)
	local inset = 0.3
	local sides = { -(C.perchWidth / 2 - inset), C.perchWidth / 2 - inset }
	local inner, outer = from + inset, to - inset
	for _, side in sides do
		for _, out in { inner, outer } do
			rod(side, out, top - thick - 0.2, 0.36)
		end
		-- Side rails, rod to rod.
		part(
			climb,
			"PerchRail",
			at(side, top + C.rail, (inner + outer) / 2),
			Vector3.new(0.22, 0.22, outer - inner),
			BRASS
		)
	end
	-- The rail on the dome's side.
	part(climb, "PerchRail", at(0, top + C.rail, inner), Vector3.new(sides[2] - sides[1], 0.22, 0.22), BRASS)
	climb.Parent = parent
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

	for _, group in { LobbyPlay.PINS_GROUP, BOWLING_GUARD } do
		if not PhysicsService:IsCollisionGroupRegistered(group) then
			PhysicsService:RegisterCollisionGroup(group)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(LobbyPlay.PINS_GROUP, BOWLING_GUARD, false)
	LobbyPlay.bowling = bowlingLane(parent, frameAt(BOWLING_ANGLE))
	domeClimb(parent, frameAt(CLIMB_ANGLE))
end

return LobbyPlay
