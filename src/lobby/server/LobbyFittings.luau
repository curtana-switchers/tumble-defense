--!strict
-- The lobby's fittings (DESIGN: Lobby, the Steampunk lobby, part 4: the stalls, floor and props), built by LobbyMap
-- in LobbyWorks's palette (brass on walnut and stone):
-- - a stall: a walnut counter (the part LobbyMap tags) with an iron kick plate, a brass edge, iron corner straps
--   and two meshing gears turning on its front; copper pipe posts with brass struts hold a cloth awning with a
--   striped valance and two hanging lanterns; a copper boiler beside it with a gauge, feeding the counter through a
--   pipe, its stack puffing steam over the awning.
-- - a wall lantern: an iron plate, a brass arm and a caged lamp with its light.
-- - the hub's floor: a walnut ring between brass bands round the spawn's gear, a brass ring under the dome's edge,
--   a walnut walk between brass rails out to every archway with a furnace grate glowing in it and an iron threshold
--   plate under the arch, and a walnut dais on a brass rim under every station.
-- - a wing's floor: the walk runs on down its middle as a runner.
-- - the leaderboard's crown: three meshing gears turning behind its top.
-- Only the counters and boilers collide. Floor pieces are sunk in the floor, each kind's top at its own height
-- (TOP), so none share a plane where they cross; whatever stands proud of a face stands a different distance.
local LobbyWorks = require(script.Parent.LobbyWorks)

local LobbyFittings = {}

type Look = LobbyWorks.Look
type Template = LobbyWorks.Template

local part = LobbyWorks.part
local look = LobbyWorks.look
local dir = LobbyWorks.dir
local BRASS, COPPER, IRON = LobbyWorks.looks.brass, LobbyWorks.looks.copper, LobbyWorks.looks.iron
local PANEL, DIAL, NEEDLE = LobbyWorks.looks.walnut, LobbyWorks.looks.dial, LobbyWorks.looks.needle
local COUNTER = look("6B4428", Enum.Material.Wood)
local FLOOR_WALNUT = look("5E4029", Enum.Material.WoodPlanks)
-- The valance's pale flaps: plastic (Fabric's weave turns cream grey), and darker than cream, which glared.
local CREAM = look("D9C69C", Enum.Material.SmoothPlastic)
local LANTERN = look("FFD9A0", Enum.Material.Neon)
local PLATE = look("3A3A40", Enum.Material.DiamondPlate)
local GLOW = look("E0702A", Enum.Material.Neon)

local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis upright
local ALONG_Z = CFrame.Angles(0, math.pi / 2, 0) -- turns a Cylinder's X axis along Z
local CYLINDER = Enum.PartType.Cylinder
local BALL = Enum.PartType.Ball
local REACH = 70 -- the fittings' gears stand still further than this from the camera

-- A counter's emblem (two gears on its front) and the leaderboard's crown (a big gear between two small ones):
-- teeth, pitch radius and turn rate (radians a second) of the first; each pair shares a tooth pitch.
local EMBLEM = { teeth = 12, radius = 0.6, pinionTeeth = 8, pinionRadius = 0.4, rate = 0.5 }
local CROWN = { teeth = 20, radius = 3, sideTeeth = 12, sideRadius = 1.8, rate = 0.2 }

type Kit = { emblem: Template, emblemPinion: Template, crown: Template, crownSide: Template }
local kit: Kit? = nil
local kitTried = false
local function getKit(): Kit?
	if not kitTried then
		kitTried = true
		local emblem = LobbyWorks.makeGear("EmblemGear", EMBLEM.teeth, EMBLEM.radius, 0.14, 0.24, 0.36, 4)
		local emblemPinion =
			LobbyWorks.makeGear("EmblemPinion", EMBLEM.pinionTeeth, EMBLEM.pinionRadius, 0.12, 0.24, nil, 0)
		local crown = LobbyWorks.makeGear("CrownGear", CROWN.teeth, CROWN.radius, 0.36, 0.7, 2.1, 6)
		local crownSide = LobbyWorks.makeGear("CrownSideGear", CROWN.sideTeeth, CROWN.sideRadius, 0.3, 0.7, 1.05, 4)
		if emblem and emblemPinion and crown and crownSide then
			kit = { emblem = emblem, emblemPinion = emblemPinion, crown = crown, crownSide = crownSide }
		end
	end
	return kit
end

-- `p` as something players bump into.
local function solid(p: Part): Part
	p.CanCollide, p.CanQuery = true, true
	return p
end

-- `p` as small dressing: no shadow.
local function light(p: Part): Part
	p.CastShadow = false
	return p
end

-- A pressure gauge facing `frame`'s -Z, its case's back at the frame: a brass case, a dial a hair proud of it and
-- a needle half sunk in the dial.
local function gauge(parent: Instance, frame: CFrame)
	part(parent, "GaugeCase", frame * CFrame.new(0, 0, -0.15) * ALONG_Z, Vector3.new(0.3, 0.9, 0.9), BRASS, CYLINDER)
	part(parent, "GaugeDial", frame * CFrame.new(0, 0, -0.19) * ALONG_Z, Vector3.new(0.3, 0.72, 0.72), DIAL, CYLINDER)
	part(
		parent,
		"GaugeNeedle",
		frame * CFrame.new(0, 0, -0.34) * CFrame.Angles(0, 0, math.rad(40)) * CFrame.new(0, 0.12, 0),
		Vector3.new(0.07, 0.34, 0.06),
		NEEDLE
	)
end

-- A lantern hanging from `top` (a point inside what it hangs from): a chain, a brass cap, the lamp and its foot.
local function hangingLantern(parent: Instance, top: CFrame)
	light(part(parent, "LanternChain", top * CFrame.new(0, -0.4, 0), Vector3.new(0.08, 0.8, 0.08), IRON))
	light(
		part(
			parent,
			"LanternCap",
			top * CFrame.new(0, -0.8, 0) * VERTICAL,
			Vector3.new(0.16, 0.62, 0.62),
			BRASS,
			CYLINDER
		)
	)
	light(
		part(
			parent,
			"Lantern",
			top * CFrame.new(0, -1.15, 0) * VERTICAL,
			Vector3.new(0.62, 0.44, 0.44),
			LANTERN,
			CYLINDER
		)
	)
	light(
		part(
			parent,
			"LanternFoot",
			top * CFrame.new(0, -1.48, 0) * VERTICAL,
			Vector3.new(0.1, 0.52, 0.52),
			BRASS,
			CYLINDER
		)
	)
end

-- A stall: the counter's size, the pipe posts (from inside the counter up into the awning), the awning (its middle
-- height and how far it sits behind the counter's middle), the valance's flaps (how many along the front and a
-- side, a long and a short one's drop) and the boiler (beside the counter's end, its stack's top).
local STALL = {
	counter = Vector3.new(10, 3, 4),
	post = { x = 4.5, z = 1.5, thick = 0.5, from = 2.6, to = 8.1 },
	awning = { y = 8.3, thick = 0.6, width = 11, depth = 5, z = 0.5 },
	flap = { front = 9, side = 4, long = 0.95, short = 0.7, thick = 0.12 },
	boiler = { x = 6.25, z = 0.9, radius = 0.85, top = 3.3, stack = 10.4 },
}

-- The boiler on the `side` (-1 or 1, along the stall's X) of a stall whose floor frame is `base`.
local function boiler(parent: Instance, base: CFrame, side: number)
	local B = STALL.boiler
	local function at(y: number): CFrame
		return base * CFrame.new(side * B.x, y, B.z)
	end
	local across = 2 * B.radius
	part(parent, "BoilerFoot", at(0.1) * VERTICAL, Vector3.new(0.4, across + 0.3, across + 0.3), IRON, CYLINDER)
	solid(
		part(
			parent,
			"Boiler",
			at((0.2 + B.top) / 2) * VERTICAL,
			Vector3.new(B.top - 0.2, across, across),
			COPPER,
			CYLINDER
		)
	)
	for _, y in { 0.9, 2.6 } do
		light(
			part(parent, "BoilerBand", at(y) * VERTICAL, Vector3.new(0.25, across + 0.1, across + 0.1), IRON, CYLINDER)
		)
	end
	part(parent, "BoilerDome", at(B.top), Vector3.one * (across - 0.04), BRASS, BALL)
	-- The stack, from inside the dome to over the awning, a collar on it and a cap that puffs steam.
	local from = B.top + 0.3
	part(
		parent,
		"BoilerStack",
		at((from + B.stack) / 2) * VERTICAL,
		Vector3.new(B.stack - from, 0.36, 0.36),
		COPPER,
		CYLINDER
	)
	light(part(parent, "StackCollar", at(8.3) * VERTICAL, Vector3.new(0.25, 0.56, 0.56), IRON, CYLINDER))
	local cap = part(parent, "StackCap", at(B.stack + 0.05) * VERTICAL, Vector3.new(0.3, 0.6, 0.6), BRASS, CYLINDER)
	LobbyWorks.steam(cap, Enum.NormalId.Right) -- a VERTICAL cylinder's +X is up
	-- The feed pipe, from inside the boiler into the counter's end through a flange.
	local inner, outer = STALL.counter.X / 2 - 0.1, B.x - B.radius + 0.2
	part(
		parent,
		"FeedPipe",
		base * CFrame.new(side * (inner + outer) / 2, 1.4, B.z),
		Vector3.new(outer - inner, 0.3, 0.3),
		COPPER,
		CYLINDER
	)
	light(
		part(
			parent,
			"FeedFlange",
			base * CFrame.new(side * (STALL.counter.X / 2 + 0.08), 1.4, B.z),
			Vector3.new(0.12, 0.56, 0.56),
			IRON,
			CYLINDER
		)
	)
	gauge(parent, base * CFrame.new(side * B.x, 2, B.z - B.radius + 0.05))
end

-- A stall at `frame` (its -Z toward the players) on a floor whose top is `floor`: returns its counter, named
-- `name`, with everything else as its children. `awning` is its cloth; the boiler stands on its `tank` side (-1 or
-- 1 along the frame's X).
function LobbyFittings.stall(
	parent: Instance,
	name: string,
	frame: CFrame,
	floor: number,
	awning: Look,
	tank: number
): Part
	local base = frame * CFrame.new(0, floor, 0)
	local function S(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	local size = STALL.counter
	local halfX, halfZ, top = size.X / 2, size.Z / 2, size.Y
	local counter = solid(part(parent, name, S(0, top / 2, 0), size, COUNTER))

	-- Round the counter: the kick plate (its foot in the floor), the brass edge (its top just under the counter's)
	-- and a strap on each corner, each proud of the counter by a different amount.
	part(counter, "CounterKick", S(0, 0.2, 0), Vector3.new(size.X + 0.1, 0.6, size.Z + 0.1), IRON)
	part(counter, "CounterEdge", S(0, top - 0.175, 0), Vector3.new(size.X + 0.12, 0.25, size.Z + 0.12), BRASS)
	for _, x in { -halfX, halfX } do
		for _, z in { -halfZ, halfZ } do
			light(part(counter, "CounterStrap", S(x, 1.6, z), Vector3.new(0.3, 2.4, 0.3), IRON))
		end
	end
	-- Its front: a panel either side of the emblem, two meshing gears on pins.
	for _, x in { -2.9, 2.9 } do
		light(part(counter, "CounterPanel", S(x, 1.6, -halfZ - 0.03), Vector3.new(3.4, 1.7, 0.1), PANEL))
	end
	local made = getKit()
	if made then
		-- The gears lie against the front as LobbyWorks's do on its deck: X to the viewer's right, -Z up, Y at them.
		local flat = CFrame.lookAlong(S(0, 0, -halfZ - 0.09).Position, Vector3.yAxis, base.LookVector)
		local gearAt = Vector3.new(-0.3, 0, -1.8)
		local pinionAt = gearAt + dir(math.rad(130)) * (EMBLEM.radius + EMBLEM.pinionRadius)
		local phase = LobbyWorks.meshed(0, EMBLEM.pinionTeeth, LobbyWorks.angleOf(gearAt - pinionAt), EMBLEM.teeth)
		LobbyWorks.gear(
			counter,
			made.emblemPinion,
			flat * CFrame.lookAlong(pinionAt, dir(0)),
			COPPER,
			EMBLEM.rate * EMBLEM.teeth / EMBLEM.pinionTeeth,
			REACH
		)
		LobbyWorks.gear(counter, made.emblem, flat * CFrame.lookAlong(gearAt, dir(phase)), BRASS, -EMBLEM.rate, REACH)
		for _, pin in { gearAt, pinionAt } do
			light(
				part(
					counter,
					"EmblemPin",
					flat * CFrame.new(pin + Vector3.new(0, 0.06, 0)),
					Vector3.one * 0.22,
					IRON,
					BALL
				)
			)
		end
	end

	-- The posts: a copper pipe through an iron flange on the counter, a brass collar, and a brass strut from the
	-- collar out under the awning's front.
	local P, A = STALL.post, STALL.awning
	local front = A.z - A.depth / 2
	for _, side in { -1, 1 } do
		local x = side * P.x
		part(
			counter,
			"Post",
			S(x, (P.from + P.to) / 2, P.z) * VERTICAL,
			Vector3.new(P.to - P.from, P.thick, P.thick),
			COPPER,
			CYLINDER
		)
		light(part(counter, "PostFlange", S(x, top + 0.08, P.z) * VERTICAL, Vector3.new(0.2, 0.9, 0.9), IRON, CYLINDER))
		light(part(counter, "PostCollar", S(x, 6, P.z) * VERTICAL, Vector3.new(0.3, 0.7, 0.7), BRASS, CYLINDER))
		local low, high = S(x, 6, P.z).Position, S(x, A.y - 0.2, front + 0.4).Position
		light(
			part(
				counter,
				"AwningStrut",
				CFrame.lookAt((low + high) / 2, high),
				Vector3.new(0.2, 0.2, (high - low).Magnitude + 0.2),
				BRASS
			)
		)
	end

	-- The awning, and its valance: flaps hung from inside its edge along the front and both sides, the cloth's
	-- colour and cream in turn, the cream ones shorter. The front row runs a little past the awning's sides, so its end
	-- flaps' sides aren't on the awning's.
	part(counter, "Awning", S(0, A.y, A.z), Vector3.new(A.width, A.thick, A.depth), awning)
	local F = STALL.flap
	local hang = A.y - 0.05
	local function flap(index: number, hung: CFrame, width: number)
		local long = index % 2 == 1
		local drop = if long then F.long else F.short
		light(
			part(
				counter,
				"AwningFlap",
				hung * CFrame.new(0, -drop / 2, 0),
				Vector3.new(width, drop, F.thick),
				if long then awning else CREAM
			)
		)
	end
	local across = A.width + 0.12
	local width = across / F.front
	for i = 1, F.front do
		flap(i, S(-across / 2 + (i - 0.5) * width, hang, front - 0.03), width)
	end
	local sideFrom, sideTo = front + 0.04, A.z + A.depth / 2 - 0.02
	local deep = (sideTo - sideFrom) / F.side
	for _, side in { -1, 1 } do
		for i = 1, F.side do
			flap(
				i + 1,
				S(side * (A.width / 2 + 0.03), hang, sideFrom + (i - 0.5) * deep) * CFrame.Angles(0, math.pi / 2, 0),
				deep
			)
		end
		hangingLantern(counter, S(side * 3.6, A.y - 0.2, front + 0.5))
		-- A brass stay behind each end of the sign LobbyMap stands on the awning.
		light(
			part(counter, "SignStay", S(side * 4.2, A.y + A.thick / 2 + 0.4, -0.65), Vector3.new(0.24, 0.8, 0.3), BRASS)
		)
	end
	local lit = Instance.new("Attachment")
	lit.Name = "StallLight"
	lit.CFrame = CFrame.new(0, 3.6, -1.2)
	lit.Parent = counter
	local glow = Instance.new("PointLight")
	glow.Color = LANTERN.color
	glow.Range = 14
	glow.Brightness = 0.8
	glow.Shadows = false
	glow.Parent = lit

	boiler(counter, base, tank)
	return counter
end

-- A wall lantern at `frame` (on the wall's face, -Z into the room): an iron plate a little into the wall, a brass
-- arm, and hanging from its end a brass cap, the glowing lamp (with its light), a foot and a finial.
function LobbyFittings.lamp(parent: Instance, frame: CFrame)
	part(parent, "LampPlate", frame * CFrame.new(0, 0.1, -0.03), Vector3.new(0.8, 1.6, 0.16), IRON)
	part(parent, "LampArm", frame * CFrame.new(0, 0.5, -0.65), Vector3.new(0.22, 0.22, 1.3), BRASS)
	local hung = frame * CFrame.new(0, 0, -1.2)
	light(
		part(parent, "LampCap", hung * CFrame.new(0, 0.42, 0) * VERTICAL, Vector3.new(0.2, 1.1, 1.1), BRASS, CYLINDER)
	)
	local lamp = light(
		part(parent, "Lamp", hung * CFrame.new(0, -0.3, 0) * VERTICAL, Vector3.new(1.3, 0.8, 0.8), LANTERN, CYLINDER)
	)
	light(
		part(parent, "LampFoot", hung * CFrame.new(0, -1, 0) * VERTICAL, Vector3.new(0.14, 0.94, 0.94), BRASS, CYLINDER)
	)
	light(part(parent, "LampFinial", hung * CFrame.new(0, -1.14, 0), Vector3.one * 0.3, BRASS, BALL))
	local glow = Instance.new("PointLight")
	glow.Color = LANTERN.color
	glow.Range = 24
	glow.Brightness = 1.2
	glow.Parent = lamp
end

-- Floor pieces: each kind's top over its floor's, and how deep they reach under their tops.
local TOP = { rim = 0.02, dais = 0.035, walk = 0.04, ring = 0.05, plate = 0.06, brass = 0.07, rail = 0.08, slat = 0.1 }
local SUNK = 0.3
local WALK = { half = 3, rail = 0.3 }

-- A flat piece `width` by `length` (along `ground`'s X and Z) sunk in the floor at `ground` (on the floor's top), its
-- top `top` over it.
local function inlay(
	parent: Instance,
	name: string,
	ground: CFrame,
	top: number,
	width: number,
	length: number,
	style: Look
): Part
	return light(part(parent, name, ground * CFrame.new(0, top - SUNK / 2, 0), Vector3.new(width, SUNK, length), style))
end

local function inlayDisc(parent: Instance, name: string, ground: CFrame, top: number, radius: number, style: Look): Part
	return light(
		part(
			parent,
			name,
			ground * CFrame.new(0, top - SUNK / 2, 0) * VERTICAL,
			Vector3.new(SUNK, 2 * radius, 2 * radius),
			style,
			CYLINDER
		)
	)
end

-- A walk `from` to `to` studs out along `frame` (-Z out), on a floor whose top is `floor`: walnut planks between
-- two brass rails that start a little after it and end a little before (no shared end faces).
local function walk(parent: Instance, frame: CFrame, floor: number, from: number, to: number)
	local middle = frame * CFrame.new(0, floor, -(from + to) / 2)
	inlay(parent, "Walk", middle, TOP.walk, 2 * WALK.half, to - from, FLOOR_WALNUT)
	for _, side in { -1, 1 } do
		inlay(
			parent,
			"WalkRail",
			middle * CFrame.new(side * WALK.half, 0, -0.15),
			TOP.rail,
			WALK.rail,
			to - from - 0.5,
			BRASS
		)
	end
end

-- The hub's floor as LobbyMap built it (its top at 0): the gate pillars' distance out and the archway's width
-- between them, the floor's edge on a spoke's axis, the spokes' and the stations' angles (clockwise, 0 is -Z), how
-- far out the stations stand, and LobbyMap's ring carver.
export type Floor = {
	gate: number,
	arch: number,
	edge: number,
	angles: { number },
	stations: { number },
	stationOut: number,
	ring: (
		parent: Instance,
		name: string,
		inner: number,
		outer: number,
		y0: number,
		y1: number,
		style: Look
	) -> BasePart?,
}
-- The rings: the walnut one round the spawn's gear with its two brass bands, the brass one under the dome's edge.
local RINGS = { walnut = { 13, 15.5 }, bands = { { 12.6, 13.1 }, { 15.4, 15.9 } }, dome = { 35.5, 36.5 } }
local GRATE = { out = 50, width = 4.4, length = 3.4, slats = { -1.1, -0.55, 0, 0.55, 1.1 } }
local DAIS = { radius = 7.5, rim = 0.4 }

-- Builds the hub's floor inlays into `parent` (the lobby model).
function LobbyFittings.hubFloor(parent: Instance, layout: Floor)
	local floor = Instance.new("Model")
	floor.Name = "FloorInlays"
	local function ring(name: string, span: { number }, top: number, style: Look)
		local made = layout.ring(floor, name, span[1], span[2], top - SUNK, top, style)
		if made then
			made.CanCollide, made.CanQuery, made.CanTouch, made.CastShadow = false, false, false, false
		end
	end
	ring("FloorRing", RINGS.walnut, TOP.ring, FLOOR_WALNUT)
	for _, band in RINGS.bands do
		ring("FloorBand", band, TOP.brass, BRASS)
	end
	ring("DomeBand", RINGS.dome, TOP.plate, BRASS)

	for _, degrees in layout.angles do
		local frame = CFrame.lookAlong(Vector3.zero, dir(math.rad(degrees)))
		-- The walk starts under the outer band round the spawn and ends just short of the floor's edge.
		walk(floor, frame, 0, RINGS.walnut[2], layout.edge - 0.5)
		-- The threshold under the arch: an iron plate between two brass strips, their ends in the gate pillars (the
		-- pillars stand square to the world, so a diagonal spoke's are corner on: far enough in for those too), the
		-- strips a little shorter.
		local sill = frame * CFrame.new(0, 0, -layout.gate)
		inlay(floor, "Threshold", sill, TOP.plate, layout.arch + 1, 1.8, PLATE)
		for _, edge in { -0.9, 0.9 } do
			inlay(floor, "ThresholdStrip", sill * CFrame.new(0, 0, edge), TOP.brass, layout.arch + 0.9, 0.24, BRASS)
		end
		-- A furnace grate in the walk: an iron frame, the glow under it, slats across.
		local grate = frame * CFrame.new(0, 0, -GRATE.out)
		inlay(floor, "GrateFrame", grate, TOP.plate, GRATE.width, GRATE.length, IRON)
		inlay(floor, "GrateGlow", grate, TOP.brass, GRATE.width - 0.6, GRATE.length - 0.6, GLOW)
		for _, along in GRATE.slats do
			inlay(floor, "GrateSlat", grate * CFrame.new(0, 0, along), TOP.slat, GRATE.width - 0.5, 0.3, IRON)
		end
	end
	for _, degrees in layout.stations do
		local ground = CFrame.new(dir(math.rad(degrees)) * layout.stationOut)
		inlayDisc(floor, "DaisRim", ground, TOP.rim, DAIS.radius + DAIS.rim, BRASS)
		inlayDisc(floor, "Dais", ground, TOP.dais, DAIS.radius, FLOOR_WALNUT)
	end
	floor.Parent = parent
end

-- A wing's runner: the hub's walk carried on down the middle of wing `frame` (its floor's top at `floor`), from
-- `from` to `to` studs out, with a brass strip across its far end.
function LobbyFittings.wingFloor(wing: Instance, frame: CFrame, floor: number, from: number, to: number)
	walk(wing, frame, floor, from, to)
	inlay(
		wing,
		"WalkEnd",
		frame * CFrame.new(0, floor, -(to - 0.1)),
		TOP.brass,
		2 * WALK.half + WALK.rail + 0.2,
		0.3,
		BRASS
	)
end

-- The leaderboard's crown: behind the top of a board that fills `marker` (its front, -Z, toward the players), a big
-- gear between two small ones, their upper halves showing over it, on axles from an iron bar.
function LobbyFittings.boardCrown(parent: Instance, marker: CFrame, size: Vector3)
	local made = getKit()
	if not made then
		return
	end
	local crown = Instance.new("Model")
	crown.Name = "BoardCrown"
	local behind = size.Z / 2 + 0.6
	-- X to the viewer's right, -Z up from the board's middle, Y toward the viewer.
	local flat = CFrame.lookAlong((marker * CFrame.new(0, 0, behind)).Position, Vector3.yAxis, marker.LookVector)
	local bigAt = Vector3.new(0, 0, -(size.Y / 2 + 0.2))
	LobbyWorks.gear(crown, made.crown, flat * CFrame.lookAlong(bigAt, dir(0)), BRASS, CROWN.rate, REACH)
	local centers = { bigAt }
	for _, side in { -1, 1 } do
		local sideAt = bigAt + dir(side * math.rad(80)) * (CROWN.radius + CROWN.sideRadius)
		local phase = LobbyWorks.meshed(0, CROWN.teeth, LobbyWorks.angleOf(sideAt - bigAt), CROWN.sideTeeth)
		LobbyWorks.gear(
			crown,
			made.crownSide,
			flat * CFrame.lookAlong(sideAt, dir(phase)),
			COPPER,
			-CROWN.rate * CROWN.teeth / CROWN.sideTeeth,
			REACH
		)
		table.insert(centers, sideAt)
	end
	for _, center in centers do
		part(
			crown,
			"CrownAxle",
			flat * CFrame.new(center + Vector3.new(0, -0.25, 0)) * VERTICAL,
			Vector3.new(0.7, 0.4, 0.4),
			IRON,
			CYLINDER
		)
	end
	part(
		crown,
		"CrownBar",
		marker * CFrame.new(0, size.Y / 2 + 0.6, behind + 0.5),
		Vector3.new(size.X + 1.6, 1.6, 0.3),
		IRON
	)
	crown.Parent = parent
end

return LobbyFittings
