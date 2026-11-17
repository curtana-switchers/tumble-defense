--!strict
-- The lobby hub's toys (DESIGN: Lobby, 0.5.4.0), built into the lobby model by LobbyMap. The bounce corner and
-- Goblin Bowling went in 0.5.71.0 (user 2026-11-12: kicking the goblins is the fun; LobbyLife).
-- The dome climb (0.5.4.2): in the slot between the Practice Yard and Style gates, stacks of crates by the wall, then
-- planks hung from the ceiling on brass rods, each a short easy jump up and in, to a railed perch at the dome's edge.
-- Every jump rises CLIMB.rise with a small gap; the perch sits low enough under the ceiling that no jump from it
-- reaches the dome's ring (the only way onto the roof).
-- Seats (0.5.4.3, user 2026-11-06: spread out, press E to sit): a campfire ring in front of the leaderboard, benches
-- under the windows behind the Daily and Pass counters and a window bar with stools behind the Loadout counter.
-- Each place to sit is an unseen `LobbySeat` (a Seat, no touch, its top on the visible seat, -Z the way the sitter
-- faces); its client component adds the Sit prompt.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local LobbyPlay = {}

local CLIMB_ANGLE = 112.5 -- the free slot between the Practice Yard and Style gates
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
	-- The gantry the rods hang from (0.10.2.0: the gear train turns between it and the ceiling, LobbyWorks): its
	-- cross bars' middle height and the two girders' distance either side of the slot's middle, from the dome's
	-- edge into the rim wall.
	hang = 22.3,
	girder = 6.2,
	girderSpan = { 35.6, 65.2 },
}
LobbyPlay.CLIMB = CLIMB

-- Outside (0.5.14.7, user 2026-11-07: keep the climb onto the roof): stone steps up the Range wing's end wall to its
-- roof, low end toward the free slot by the Map1 gate, and a hidden pad behind that slot's yard tree that puts you on the spawn.
-- The grass's top is at GROUND; the wing's end wall's outer face at `wall` out, its roof's top at `roof`. Each step's
-- top rises `rise` over the last, the first `rise` over the grass; `sides` are their middles across the wall.
local GROUND = -0.6
local STEPS_ANGLE = 270 -- the Range wing
LobbyPlay.STEPS = {
	wall = 118,
	roof = 21,
	rise = 2.8,
	size = 3.6,
	gap = 0.7, -- off the wall
	sides = { 15, 10, 5, 0, -5, -10, -15 },
}
local HOME_ANGLE = 292.5 -- the slot by the Map1 gate; its yard tree stands 98 out
LobbyPlay.HOME = { out = 113, radius = 2.6, trigger = 4 }

-- The seats, in studs out from the centre along their slot (`out`). The rim wall's inner face is at WALL_FACE on a
-- slot's middle, the gate pillars' corners from about 4.5 to either side near it.
local WALL_FACE = 64.6
local FIRE_ANGLE = 157.5 -- the leaderboard's slot (the board at 40, its posts beside it)
-- The ring: its middle, the logs' distance from it and their angles round it (gaps toward the centre and the board),
-- the logs' length and thickness, and the gap between a log's two seats.
local FIRE = { out = 28, logRing = 4.2, logAngles = { 45, 135, 225, 315 }, log = 4.6, thick = 1.4, seatGap = 2.3 }
local BENCH_ANGLES = { 202.5, 247.5 } -- behind the Daily and Pass counters
local BENCH = { out = 61.6, length = 7, depth = 1.8, top = 1.7, plank = 0.3, seats = { -2.3, 0, 2.3 } }
local BAR_ANGLE = 337.5 -- behind the Loadout counter
local BAR = { length = 7, depth = 1.6, top = 3.4, stoolOut = 61.3, stoolTop = 2.5, stools = { -2.3, 0, 2.3 } }

type Look = { color: Color3, material: Enum.Material }
local WOOD: Look = { color = Color3.fromHex("6E4A2E"), material = Enum.Material.Wood }
local PLANK_LOOK: Look = { color = Color3.fromHex("C9955A"), material = Enum.Material.WoodPlanks }
local BRASS: Look = { color = Color3.fromHex("CE9C42"), material = Enum.Material.Metal }
local IRON: Look = { color = Color3.fromHex("3A3A40"), material = Enum.Material.Metal }
local STONE: Look = { color = Color3.fromHex("7D7A74"), material = Enum.Material.Slate }
local ASH: Look = { color = Color3.fromHex("3A3330"), material = Enum.Material.Sand }
local STEP_LOOK: Look = { color = Color3.fromHex("948F86"), material = Enum.Material.Slate }
local MOSS: Look = { color = Color3.fromHex("6F7F5A"), material = Enum.Material.Slate }
local EMBER: Look = { color = Color3.fromHex("FF8A3D"), material = Enum.Material.Neon }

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

-- The dome climb (0.5.4.2). Crates stand on the floor, each turned a little (no two stacked sides share a plane);
-- planks and the perch hang on brass rods from an iron gantry under the gear train: each rod ends inside a cross bar
-- between two girders, which run from hangers at the dome's edge into the rim wall. The perch's rail is a bar
-- between its corner rods on every side but the one the last plank comes from.
local function domeClimb(parent: Instance, at: (number, number, number) -> CFrame)
	local climb = Instance.new("Model")
	climb.Name = "DomeClimb"
	local C = CLIMB
	local barred: { [number]: boolean } = {}
	local function rod(side: number, out: number, bottom: number, thick: number)
		local top = C.hang
		part(climb, "ClimbRod", at(side, (bottom + top) / 2, out), Vector3.new(thick, top - bottom, thick), BRASS)
		if not barred[out] then
			barred[out] = true
			-- Its cross bar: thinner than the girders it runs into, thicker than the rod.
			local bar = part(climb, "GantryBar", at(0, C.hang, out), Vector3.new(2 * C.girder, 0.5, 0.5), IRON)
			bar.CanCollide = false
		end
	end
	local spanFrom, spanTo = C.girderSpan[1], C.girderSpan[2]
	for _, side in { -C.girder, C.girder } do
		local girder = part(
			climb,
			"GantryGirder",
			at(side, C.hang, (spanFrom + spanTo) / 2),
			Vector3.new(0.6, 0.7, spanTo - spanFrom),
			IRON
		)
		girder.CanCollide = false
		-- A hanger from the ceiling holds its end by the dome.
		local low, high = C.hang, C.ceiling + 0.2
		local hanger = part(
			climb,
			"GantryHanger",
			at(side, (low + high) / 2, spanFrom + 0.25),
			Vector3.new(0.3, high - low, 0.3),
			IRON
		)
		hanger.CanCollide = false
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
					if i % 2 == 0 then PLANK_LOOK else WOOD
				)
			end
		else
			part(
				climb,
				"ClimbPlank",
				at(spec.side, top - C.plank / 2, spec.out),
				Vector3.new(C.step, C.plank, C.step),
				PLANK_LOOK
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
		PLANK_LOOK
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

-- The roof steps: stone blocks sunk a little into the grass (no face on its plane), a gap between each.
local function roofSteps(parent: Instance, at: (number, number, number) -> CFrame)
	local steps = Instance.new("Model")
	steps.Name = "RoofSteps"
	local S = LobbyPlay.STEPS
	local bottom = GROUND - 0.4
	local out = S.wall + S.gap + S.size / 2
	for i, side in S.sides do
		local top = GROUND + i * S.rise
		part(
			steps,
			"RoofStep",
			at(side, (bottom + top) / 2, out),
			Vector3.new(S.size, top - bottom, S.size),
			if i % 2 == 0 then STONE else STEP_LOOK
		)
	end
	steps.Parent = parent
end

-- The way home: a mossy stone just over the grass with a little brass cog on it (the spawn's inlay), and an unseen
-- `HomePad` box over it (its client component moves the local player onto the spawn).
local function homePad(parent: Instance, at: (number, number, number) -> CFrame)
	local pad = Instance.new("Model")
	pad.Name = "HomePad"
	local H = LobbyPlay.HOME
	local function disc(name: string, radius: number, from: number, to: number, look: Look)
		local p = part(
			pad,
			name,
			at(0, (from + to) / 2, H.out) * CFrame.Angles(0, 0, math.pi / 2),
			Vector3.new(to - from, 2 * radius, 2 * radius),
			look
		)
		p.Shape = Enum.PartType.Cylinder
	end
	disc("Stone", H.radius, GROUND - 0.3, GROUND + 0.12, MOSS)
	disc("Cog", 0.8, GROUND + 0.1, GROUND + 0.18, BRASS)
	local trigger = part(
		pad,
		"Trigger",
		at(0, GROUND + H.trigger / 2, H.out),
		Vector3.new(2 * H.radius, H.trigger, 2 * H.radius),
		MOSS
	)
	trigger.Transparency = 1
	trigger.CanCollide, trigger.CanTouch, trigger.CanQuery, trigger.CastShadow = false, false, false, false
	trigger:AddTag("HomePad")
	pad.Parent = parent
end

-- A place to sit: `top` is the middle of the seat's top surface, its -Z the way the sitter faces.
local function seatAt(parent: Instance, kind: string, top: CFrame)
	local seat = Instance.new("Seat")
	seat.Name = "LobbySeat"
	seat.Anchored = true
	seat.Size = Vector3.new(2, 0.2, 2)
	seat.CFrame = top * CFrame.new(0, -0.1, 0)
	seat.Transparency = 1
	seat.CanCollide, seat.CanTouch, seat.CanQuery, seat.CastShadow = false, false, false, false
	seat:SetAttribute("Kind", kind)
	seat:AddTag("LobbySeat")
	seat.Parent = parent
end

-- A cylinder `length` long and `thick` across, its axis along `cframe`'s X.
local function round(parent: Instance, name: string, cframe: CFrame, length: number, thick: number, look: Look): Part
	local p = part(parent, name, cframe, Vector3.new(length, thick, thick), look)
	p.Shape = Enum.PartType.Cylinder
	return p
end

-- The campfire ring: a bed of ash in a ring of stones, sticks leaning together over embers, a fire and its glow;
-- four logs round it, each a bench for two facing the fire.
local function campfire(parent: Instance, at: (number, number, number) -> CFrame)
	local ring = Instance.new("Model")
	ring.Name = "Campfire"
	local F = FIRE
	local middle = at(0, 0, F.out)
	local upright = CFrame.Angles(0, 0, math.pi / 2)
	round(ring, "Ash", middle * CFrame.new(0, 0.03, 0) * upright, 0.1, 3.4, ASH)
	for i = 0, 8 do
		local turn = CFrame.Angles(0, math.rad(i * 40), 0)
		local tilt = CFrame.Angles(math.rad(8 + i % 3 * 5), math.rad(i * 17), 0)
		local stone = part(
			ring,
			"FireStone",
			middle * turn * CFrame.new(0, 0.25, -2) * tilt,
			Vector3.new(1.1 + i % 2 * 0.2, 0.7, 0.9),
			STONE
		)
		stone.CastShadow = false
	end
	part(ring, "Embers", middle * CFrame.new(0, 0.15, 0) * CFrame.Angles(0, 0.4, 0), Vector3.new(1.3, 0.3, 1.1), EMBER)
	for i = 0, 3 do
		local turn = CFrame.Angles(0, math.rad(i * 90 + 20), 0)
		local foot = (middle * turn * CFrame.new(0, 0, -1.1)).Position
		local tip = (middle * CFrame.new(0, 1.9, 0)).Position + (foot - middle.Position) * 0.12
		local along = CFrame.lookAt((foot + tip) / 2, tip) * CFrame.Angles(0, math.pi / 2, 0)
		local stick = round(ring, "FireStick", along, (tip - foot).Magnitude + 0.2, 0.36, WOOD)
		stick.CastShadow = false
	end
	local flame = part(ring, "Flame", middle * CFrame.new(0, 1, 0), Vector3.one, EMBER)
	flame.Transparency = 1
	flame.CanCollide, flame.CanTouch, flame.CanQuery, flame.CastShadow = false, false, false, false
	local fire = Instance.new("Fire")
	fire.Size = Config.LOBBY_PLAY.fireSize
	fire.Heat = 6
	fire.Parent = flame
	-- Silent: its crackle on loop was annoying (user 2026-11-07).
	local light = Instance.new("PointLight")
	light.Color = EMBER.color
	light.Range = 16
	light.Brightness = 1.5
	light.Parent = flame
	for _, degrees in F.logAngles do
		-- On the ring, turned to face the fire; the log's axis runs across.
		local facing = middle
			* CFrame.Angles(0, -math.rad(degrees), 0)
			* CFrame.new(0, 0, -F.logRing)
			* CFrame.Angles(0, math.pi, 0)
		round(ring, "SeatLog", facing * CFrame.new(0, F.thick / 2 - 0.05, 0), F.log, F.thick, WOOD)
		for _, side in { -F.seatGap / 2, F.seatGap / 2 } do
			seatAt(ring, "Campfire", facing * CFrame.new(side, F.thick - 0.05, 0))
		end
	end
	ring.Parent = parent
end

-- A bench under the window at the end of a slot: a plank seat for three on four legs, a two-slat back on posts,
-- facing the hub.
local function bench(parent: Instance, at: (number, number, number) -> CFrame)
	local model = Instance.new("Model")
	model.Name = "Bench"
	local B = BENCH
	-- Turned to face the centre: -Z in, +X to the sitter's right.
	local function bat(side: number, y: number, out: number): CFrame
		return at(-side, y, out) * CFrame.Angles(0, math.pi, 0)
	end
	part(model, "BenchSeat", bat(0, B.top - B.plank / 2, B.out), Vector3.new(B.length, B.plank, B.depth), PLANK_LOOK)
	local legY = (B.top - B.plank + 0.05) / 2
	local backOut = B.out + B.depth / 2 + 0.25
	for _, side in { -B.length / 2 + 0.5, B.length / 2 - 0.5 } do
		for _, along in { -B.depth / 2 + 0.4, B.depth / 2 - 0.4 } do
			part(model, "BenchLeg", bat(side, legY, B.out + along), Vector3.new(0.4, 2 * legY, 0.4), WOOD)
		end
		part(model, "BenchPost", bat(side * 1.05, 1.75, backOut), Vector3.new(0.4, 3.5, 0.4), WOOD)
	end
	for _, y in { 2.3, 3.05 } do
		part(model, "BenchSlat", bat(0, y, backOut), Vector3.new(B.length + 0.2, 0.5, 0.25), PLANK_LOOK)
	end
	-- A brass knob on each post.
	for _, side in { -1, 1 } do
		local knob =
			part(model, "BenchKnob", bat(side * (B.length / 2 - 0.5) * 1.05, 3.55, backOut), Vector3.one * 0.5, BRASS)
		knob.Shape = Enum.PartType.Ball
		knob.CanCollide = false
	end
	for _, side in B.seats do
		seatAt(model, "Bench", bat(side, B.top, B.out))
	end
	model.Parent = parent
end

-- The window bar: a counter under the window (clear of its sill) on two side panels, three stools facing out at it.
local function windowBar(parent: Instance, at: (number, number, number) -> CFrame)
	local model = Instance.new("Model")
	model.Name = "WindowBar"
	local B = BAR
	local back = WALL_FACE - 0.4
	local front = back - B.depth
	part(model, "BarTop", at(0, B.top - 0.15, (front + back) / 2), Vector3.new(B.length, 0.3, B.depth), PLANK_LOOK)
	for _, side in { -1, 1 } do
		part(
			model,
			"BarPanel",
			at(side * (B.length / 2 - 0.4), (B.top - 0.3 + 0.05) / 2, (front + back) / 2 + 0.1),
			Vector3.new(0.4, B.top - 0.25, B.depth - 0.4),
			WOOD
		)
	end
	-- A brass foot rail along its front, on a bracket out of each panel.
	local rail = round(model, "FootRail", at(0, 0.7, front - 0.2), B.length - 0.4, 0.24, BRASS)
	rail.CanCollide = false
	for _, side in { -1, 1 } do
		local bracket = part(
			model,
			"RailBracket",
			at(side * (B.length / 2 - 0.4), 0.7, front + 0.1),
			Vector3.new(0.2, 0.2, 0.7),
			IRON
		)
		bracket.CanCollide = false
	end
	local upright = CFrame.Angles(0, 0, math.pi / 2)
	for i, side in B.stools do
		local ground = at(side, 0, B.stoolOut) * CFrame.Angles(0, math.rad(i * 25), 0)
		round(model, "StoolFoot", ground * CFrame.new(0, 0.05, 0) * upright, 0.16, 1.3, BRASS)
		round(model, "StoolLeg", ground * CFrame.new(0, B.stoolTop / 2, 0) * upright, B.stoolTop - 0.2, 0.36, BRASS)
		round(model, "StoolRing", ground * CFrame.new(0, 0.9, 0) * upright, 0.12, 1.0, BRASS)
		round(model, "StoolSeat", ground * CFrame.new(0, B.stoolTop - 0.18, 0) * upright, 0.36, 1.6, WOOD)
		-- Facing the window.
		seatAt(model, "Stool", at(side, B.stoolTop, B.stoolOut))
	end
	model.Parent = parent
end

-- Builds the hub's toys into `parent`.
function LobbyPlay.build(parent: Instance)
	domeClimb(parent, frameAt(CLIMB_ANGLE))
	roofSteps(parent, frameAt(STEPS_ANGLE))
	homePad(parent, frameAt(HOME_ANGLE))

	local seats = Instance.new("Model")
	seats.Name = "Seats"
	campfire(seats, frameAt(FIRE_ANGLE))
	for _, degrees in BENCH_ANGLES do
		bench(seats, frameAt(degrees))
	end
	windowBar(seats, frameAt(BAR_ANGLE))
	seats.Parent = parent
end

return LobbyPlay
