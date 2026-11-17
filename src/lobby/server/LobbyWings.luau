--!strict
-- The wings' machinery (DESIGN: Lobby, the Steampunk lobby, part 3), built into each wing by LobbyMap. The two
-- drive shafts the hub's gear train sends into every arch wall (LobbyWorks) come out of its wing face as line
-- shafts under the roof, hung from the roof beams, and leather belts run from their pulleys to what the wing is for:
-- - a map wing: a conveyor along the end wall carrying crates and barrels from one hatch to the other (Slider);
-- - Challenges: a clock on the end wall, its hands turning, a pendulum under it, meshing gears either side;
-- - Style: two paint vats a side between the windows, stirred by paddles off a countershaft on the wall;
-- - Practice: the elevator's hoist on its cabin's roof, a big wheel, two belts and a rope drum;
-- - the VIP lounge: two slow ceiling fans under the skylight;
-- - a closed wing: the shafts run into its shutter's roll box.
-- Everything turns on clients only (the Spinner tag), near the camera. Nothing collides but the vats and a box
-- that keeps players off the conveyor. No two faces share a plane: a belt, its wrap and its pulley differ in width,
-- what stands on a floor or roof is buried in it, and plates that meet differ in size.
local LobbyWorks = require(script.Parent.LobbyWorks)

local LobbyWings = {}

type Look = LobbyWorks.Look
type Template = LobbyWorks.Template

export type Fill = "Vip" | "Style" | "Practice" | "Challenges" | "Closed" | "Map"
-- A wing as LobbyMap built it, in its spoke's frame (-Z out along the spoke, +X to its right), distances out from
-- the hub's centre: the arch wall's middle and thickness, the end wall's inner face, the floor's top, the roof
-- beams (where they cross, their underside), a closed wing's shutter and the elevator cabin's front and roof.
export type Layout = {
	gate: number,
	wall: number,
	back: number,
	floor: number,
	beams: { number },
	beamBottom: number,
	shutter: number,
	cabinFront: number,
	cabinTop: number,
}

local part = LobbyWorks.part
local place = LobbyWorks.place
local look = LobbyWorks.look
local dir = LobbyWorks.dir
local BRASS, COPPER, IRON, WALNUT =
	LobbyWorks.looks.brass, LobbyWorks.looks.copper, LobbyWorks.looks.iron, LobbyWorks.looks.walnut
local DIAL = LobbyWorks.looks.dial
local LEATHER = look("3B2A20", Enum.Material.Leather)
local CRATE = look("A0763F", Enum.Material.WoodPlanks)
local DARK_WOOD = look("5A3A26", Enum.Material.Wood)
local BARREL = look("8A5A32", Enum.Material.WoodPlanks)
local ROPE = look("B89A66", Enum.Material.Fabric)
local HAND = look("2A2622", Enum.Material.Metal)
-- The Style wing's paints, the left wall's two vats then the right wall's.
local PAINTS = { "E0457B", "38B6C8", "F2B632", "7A4EC8" }

-- A line shaft: its height and thickness. They stand DRIVE.side either side of the axis and turn at DRIVE.rate.
local SHAFT = { y = 17.9, thick = 0.5 }
local DRIVE = LobbyWorks.DRIVE
-- Pulleys: a small and a big one's radius, their thickness; a belt's width and thickness, how far two crossed
-- strips stand apart, its wrap's width (a still band round the pulley's rim, a little proud of it).
local PULLEY = { small = 0.8, big = 1.3, thick = 0.6 }
local BELT = { width = 0.3, thick = 0.12, apart = 0.16, wrap = 0.5, proud = 0.1 }
local REACH = 100 -- the machinery stands still further than this from the camera

local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis upright
local ALONG_Z = CFrame.Angles(0, math.pi / 2, 0) -- turns a Cylinder's X axis along -Z (out along the spoke)
local CYLINDER = Enum.PartType.Cylinder

-- The wheels, each a union made once: the two pulleys, the hoist's wheel and the clock's two gears.
type Kit = { small: Template, big: Template, wheel: Template, clockGear: Template, clockPinion: Template }
local CLOCK_GEAR = { teeth = 16, radius = 1.6 }
local CLOCK_PINION = { teeth = 10, radius = 1 }
local kit: Kit? = nil
local kitTried = false
local function getKit(): Kit?
	if not kitTried then
		kitTried = true
		local small = LobbyWorks.makeGear("Pulley", 0, PULLEY.small, PULLEY.thick, 0, 0.52, 4)
		local big = LobbyWorks.makeGear("BigPulley", 0, PULLEY.big, PULLEY.thick, 0, 0.95, 6)
		local wheel = LobbyWorks.makeGear("HoistWheel", 0, 2.3, 0.7, 0, 1.8, 6)
		local clockGear =
			LobbyWorks.makeGear("ClockGear", CLOCK_GEAR.teeth, CLOCK_GEAR.radius, 0.4, 0.5, 0.65 * CLOCK_GEAR.radius, 5)
		local clockPinion =
			LobbyWorks.makeGear("ClockPinion", CLOCK_PINION.teeth, CLOCK_PINION.radius, 0.34, 0.5, nil, 0)
		if small and big and wheel and clockGear and clockPinion then
			kit = { small = small, big = big, wheel = wheel, clockGear = clockGear, clockPinion = clockPinion }
		end
	end
	return kit
end

-- In spoke frame `frame`: `side` studs right, `y` up, `out` studs from the centre.
local function at(frame: CFrame, side: number, y: number, out: number): CFrame
	return frame * CFrame.new(side, y, -out)
end

-- Turns `instance` (a part, or a model round its PrimaryPart) on clients: round the hub's local `axis` at `rate`
-- radians a second, or, with `swing` (radians), that far each way.
local function spin(instance: Instance, axis: Vector3, rate: number, swing: number?)
	instance:SetAttribute("SpinAxis", axis)
	instance:SetAttribute("SpinRate", rate)
	instance:SetAttribute("SpinReach", REACH)
	instance:SetAttribute("SpinSwing", swing)
	instance:AddTag("Spinner")
end

-- A wheel of `made` at `center`, its axle out along the spoke, turning round the way out at `rate`.
local function turning(parent: Instance, made: Template, frame: CFrame, center: Vector3, style: Look, rate: number)
	-- LobbyWorks.gear turns clockwise seen from the axle's tip, here the far end.
	LobbyWorks.gear(parent, made, CFrame.lookAlong(center, Vector3.yAxis, frame.LookVector), style, -rate, REACH)
end

-- A leather belt between two pulleys of radii `ra` and `rb` at `a` and `b`, their axles along `axis` (a unit vector
-- square to the line between them): two straight strips touching both rims and a still wrap round each. `crossed`:
-- the strips cross between the pulleys, side by side (the driven one turns the other way).
local function belt(parent: Instance, a: Vector3, ra: number, b: Vector3, rb: number, axis: Vector3, crossed: boolean?)
	local between = b - a
	local length = between.Magnitude
	local u = between.Unit
	local v = axis:Cross(u).Unit
	local ca, cb = ra + BELT.proud / 2, rb + BELT.proud / 2
	local lean = (if crossed then ca + cb else ca - cb) / length
	local rise = math.sqrt(1 - lean * lean)
	for _, side in { -1, 1 } do
		-- The strip's outward normal, the same at both rims (the far rim's other side when crossed).
		local normal = u * lean + v * (side * rise)
		local shift = if crossed then axis * (side * BELT.apart / 2) else Vector3.zero
		local p1 = a + normal * ca + shift
		local p2 = b + normal * (if crossed then -cb else cb) + shift
		part(
			parent,
			"Belt",
			CFrame.lookAt((p1 + p2) / 2, p2, normal),
			Vector3.new(BELT.width, BELT.thick, (p2 - p1).Magnitude),
			LEATHER
		)
	end
	for _, wrap in { { at = a, radius = ra }, { at = b, radius = rb } } do
		local across = 2 * (wrap.radius + BELT.proud)
		part(
			parent,
			"BeltWrap",
			CFrame.lookAlong(wrap.at, axis) * ALONG_Z,
			Vector3.new(BELT.wrap, across, across),
			LEATHER,
			CYLINDER
		)
	end
end

-- A line shaft on the `side` (-1 left, 1 right) of wing `frame`, from inside the arch wall out to `to`, with
-- pulleys of `made` at `pulleys` (distances out): one Spinner model, hung from every roof beam it passes on an
-- iron strap with a brass bearing, through a brass flange on the arch wall. Returns where a pulley's middle is.
local function lineShaft(
	wing: Instance,
	frame: CFrame,
	layout: Layout,
	side: number,
	to: number,
	made: Template,
	pulleys: { number }
): (out: number) -> Vector3
	local x = side * DRIVE.side
	local wallFace = layout.gate + layout.wall / 2
	local from = wallFace - 0.4
	local model = Instance.new("Model")
	model.Name = "LineShaft"
	local shaft = part(
		model,
		"Shaft",
		at(frame, x, SHAFT.y, (from + to) / 2) * ALONG_Z,
		Vector3.new(to - from, SHAFT.thick, SHAFT.thick),
		BRASS,
		CYLINDER
	)
	model.PrimaryPart = shaft
	local function middle(out: number): Vector3
		return at(frame, x, SHAFT.y, out).Position
	end
	for _, out in pulleys do
		place(model, made, CFrame.lookAlong(middle(out), Vector3.yAxis, frame.LookVector), COPPER)
	end
	spin(model, Vector3.xAxis, side * DRIVE.rate)
	model.Parent = wing
	part(
		wing,
		"ShaftFlange",
		at(frame, x, SHAFT.y, wallFace + 0.1) * ALONG_Z,
		Vector3.new(0.3, 1.1, 1.1),
		BRASS,
		CYLINDER
	)
	local top = layout.beamBottom + 0.2
	for _, beam in layout.beams do
		if beam > from + 2 and beam < to - 0.4 then
			part(
				wing,
				"ShaftHanger",
				at(frame, x, (SHAFT.y + top) / 2, beam),
				Vector3.new(0.3, top - SHAFT.y, 0.6),
				IRON
			)
			part(wing, "ShaftBearing", at(frame, x, SHAFT.y, beam), Vector3.new(0.9, 0.8, 0.44), BRASS)
		end
	end
	return middle
end

-- A crate on `ground` (its bottom's middle) with two dark bands, or a barrel with two hoops, as one
-- model: a conveyor's rider.
local function rider(parent: Instance, ground: CFrame, crate: boolean): Model
	local model = Instance.new("Model")
	model.Name = if crate then "Crate" else "Barrel"
	if crate then
		local size = 1.8
		local middle = ground * CFrame.new(0, size / 2, 0)
		part(model, "Crate", middle, Vector3.one * size, CRATE)
		for _, z in { -1, 1 } do
			part(
				model,
				"CrateBand",
				middle * CFrame.new(0, 0, z * (size / 2 - 0.35)),
				Vector3.new(size + 0.08, size + 0.08, 0.3),
				DARK_WOOD
			)
		end
	else
		local radius, height = 0.8, 2
		part(
			model,
			"Barrel",
			ground * CFrame.new(0, height / 2, 0) * VERTICAL,
			Vector3.new(height, 2 * radius, 2 * radius),
			BARREL,
			CYLINDER
		)
		for _, share in { 0.2, 0.8 } do
			part(
				model,
				"Hoop",
				ground * CFrame.new(0, height * share, 0) * VERTICAL,
				Vector3.new(0.25, 2 * radius + 0.08, 2 * radius + 0.08),
				IRON,
				CYLINDER
			)
		end
	end
	for _, each in model:GetChildren() do
		if each:IsA("BasePart") then
			each.CastShadow = false
		end
	end
	model.Parent = parent
	return model
end

-- A map wing: a conveyor along the end wall, left to right, between two hatches (a wooden hood over each end, a
-- leather flap in its mouth), driven off both line shafts by a belt down to a wheel on its frame (the left one
-- crossed, so both turn the same way).
local CONVEYOR = { half = 12.2, top = 2.6, speed = 1, hide = 13.5 }
local CRATES = { true, false, true, true, false } -- the load in turn: a crate, or a barrel
local function mapWing(wing: Instance, frame: CFrame, layout: Layout, made: Kit)
	local floor = layout.floor
	local middle = layout.back - 2.2 -- the conveyor's middle, out from the centre
	local top = floor + CONVEYOR.top
	local conveyor = Instance.new("Model")
	conveyor.Name = "Conveyor"
	part(conveyor, "ConveyorBelt", at(frame, 0, top - 0.15, middle), Vector3.new(2 * CONVEYOR.half, 0.3, 2.2), LEATHER)
	for _, z in { -1, 1 } do
		part(
			conveyor,
			"ConveyorRail",
			at(frame, 0, top - 0.3, middle + z * 1.2),
			Vector3.new(2 * CONVEYOR.half + 0.6, 0.5, 0.2),
			IRON
		)
		for _, x in { -11, -DRIVE.side, DRIVE.side, 11 } do
			-- From inside the floor to inside the rail.
			local low, high = floor - 0.2, top - 0.4
			part(
				conveyor,
				"ConveyorLeg",
				at(frame, x, (low + high) / 2, middle + z * 1.2),
				Vector3.new(0.3, high - low, 0.34),
				IRON
			)
		end
	end
	for _, side in { -1, 1 } do
		part(
			conveyor,
			"ConveyorRoller",
			at(frame, side * CONVEYOR.half, top - 0.3, middle) * ALONG_Z,
			Vector3.new(2.3, 0.7, 0.7),
			BRASS,
			CYLINDER
		)
		-- The hatch's hood: a top, a front and an end plate against the end wall, each a different size.
		local hoodTop = top + 2.9
		local back = layout.back + 0.1
		part(
			conveyor,
			"HoodTop",
			at(frame, side * 13, hoodTop + 0.15, (middle - 1.6 + back) / 2),
			Vector3.new(3.6, 0.3, back - (middle - 1.6)),
			CRATE
		)
		local low = floor - 0.2
		part(
			conveyor,
			"HoodFront",
			at(frame, side * 13.05, (low + hoodTop + 0.2) / 2, middle - 1.55),
			Vector3.new(3.4, hoodTop + 0.2 - low, 0.3),
			CRATE
		)
		part(
			conveyor,
			"HoodEnd",
			at(frame, side * 14.7, (low + hoodTop + 0.1) / 2, (middle - 1.45 + back) / 2),
			Vector3.new(0.3, hoodTop + 0.1 - low, back - (middle - 1.45) - 0.05),
			CRATE
		)
		part(
			conveyor,
			"HoodBand",
			at(frame, side * 13.05, top + 1.4, middle - 1.72),
			Vector3.new(3.5, 0.4, 0.1),
			DARK_WOOD
		)
		part(
			conveyor,
			"HoodFlap",
			at(frame, side * 11.45, (top + 0.2 + hoodTop + 0.1) / 2, middle),
			Vector3.new(0.12, hoodTop + 0.1 - (top + 0.2), 2.1),
			LEATHER
		)
		-- The drive: a wheel on a stub shaft out of the frame's leg, a belt down to it from the line shaft.
		local wheelOut = middle - 2.8
		local pulley = lineShaft(wing, frame, layout, side, wheelOut + 0.7, made.small, { wheelOut })
		local wheelAt = at(frame, side * DRIVE.side, floor + 1.9, wheelOut).Position
		part(
			conveyor,
			"ConveyorStub",
			at(frame, side * DRIVE.side, floor + 1.9, (wheelOut - 0.4 + middle - 1.2) / 2) * ALONG_Z,
			Vector3.new(middle - 1.2 - (wheelOut - 0.4), 0.3, 0.3),
			IRON,
			CYLINDER
		)
		turning(conveyor, made.big, frame, wheelAt, BRASS, DRIVE.rate * PULLEY.small / PULLEY.big)
		belt(conveyor, pulley(wheelOut), PULLEY.small, wheelAt, PULLEY.big, frame.LookVector, side < 0)
	end
	-- Players can't climb onto it: an unseen box over the conveyor and its hoods, too high to jump onto (nothing
	-- queries it).
	local blocker =
		part(conveyor, "ConveyorBlocker", at(frame, 0, floor + 6, middle + 0.2), Vector3.new(29.8, 12, 4.2), IRON)
	blocker.Transparency, blocker.CastShadow = 1, false
	blocker.CanCollide = true
	-- The load: built where it stands at clock 0, each a share of the way from the left hatch to the right one.
	local load = Instance.new("Model")
	load.Name = "ConveyorLoad"
	local travel = 2 * CONVEYOR.hide
	for i, crate in CRATES do
		local phase = (i - 1) / #CRATES
		local ground = at(frame, -CONVEYOR.hide + travel * phase, top, middle)
		rider(load, ground * CFrame.Angles(0, math.rad(i * 37), 0), crate):SetAttribute("SlidePhase", phase)
	end
	load:SetAttribute("SlideBy", frame.RightVector * travel)
	load:SetAttribute("SlideTime", travel / CONVEYOR.speed)
	load:SetAttribute("SlideReach", REACH)
	load:AddTag("Slider")
	load.Parent = conveyor
	conveyor.Parent = wing
end

-- The Challenges wing: a clock on the end wall (a cream dial in a brass rim, twelve marks, two hands that turn, a
-- pendulum in a walnut case under it) and, either side, a pinion driven by a belt off the line shaft turning a
-- bigger gear.
local CLOCK = { y = 11.9, dial = 4.3, rim = 4.7, minute = 60, hour = 720, swing = 0.3, beat = 2.6 }
local function clockWing(wing: Instance, frame: CFrame, layout: Layout, made: Kit)
	local wall = layout.back
	local clock = Instance.new("Model")
	clock.Name = "Clock"
	local function disc(name: string, y: number, out: number, thick: number, radius: number, style: Look): Part
		return part(
			clock,
			name,
			at(frame, 0, y, out) * ALONG_Z,
			Vector3.new(thick, 2 * radius, 2 * radius),
			style,
			CYLINDER
		)
	end
	disc("ClockRim", CLOCK.y, wall - 0.05, 0.4, CLOCK.rim, BRASS)
	disc("ClockDial", CLOCK.y, wall - 0.15, 0.5, CLOCK.dial, DIAL)
	for k = 0, 11 do
		local big = k % 3 == 0
		part(
			clock,
			"ClockMark",
			at(frame, 0, CLOCK.y, wall - 0.42)
				* CFrame.Angles(0, 0, k * math.pi / 6)
				* CFrame.new(0, CLOCK.dial - 0.75, 0),
			Vector3.new(if big then 0.34 else 0.2, if big then 1 else 0.7, 0.1),
			HAND
		)
	end
	-- A hand: a hub on the dial's middle and a bar from a little behind it, `turn` round at clock 0.
	local function hand(name: string, out: number, hub: number, length: number, period: number, turn: number)
		local model = Instance.new("Model")
		model.Name = name
		model.PrimaryPart = part(
			model,
			"Hub",
			at(frame, 0, CLOCK.y, out - 0.04) * ALONG_Z,
			Vector3.new(0.3, 2 * hub, 2 * hub),
			BRASS,
			CYLINDER
		)
		part(
			model,
			"Hand",
			at(frame, 0, CLOCK.y, out) * CFrame.Angles(0, 0, turn) * CFrame.new(0, length / 2 - 0.4, 0),
			Vector3.new(0.3, length, 0.08),
			HAND
		)
		-- Clockwise seen from the hub: round the way out.
		spin(model, Vector3.xAxis, 2 * math.pi / period)
		model.Parent = clock
	end
	hand("HourHand", wall - 0.52, 0.4, 2.9, CLOCK.hour, math.rad(-60))
	hand("MinuteHand", wall - 0.66, 0.25, 3.9, CLOCK.minute, 0)
	-- The pendulum, its pivot just under the rim, on a walnut board behind the rim's foot.
	local pivot = CLOCK.y - CLOCK.rim - 0.3
	local low = layout.floor + 2
	part(
		clock,
		"PendulumCase",
		at(frame, 0, (low + pivot + 0.5) / 2, wall - 0.05),
		Vector3.new(3.8, pivot + 0.5 - low, 0.2),
		WALNUT
	)
	local pendulum = Instance.new("Model")
	pendulum.Name = "Pendulum"
	pendulum.PrimaryPart =
		part(pendulum, "Pivot", at(frame, 0, pivot, wall - 0.45) * ALONG_Z, Vector3.new(0.3, 0.5, 0.5), BRASS, CYLINDER)
	local rod = 3.4
	part(pendulum, "Rod", at(frame, 0, pivot - rod / 2, wall - 0.42), Vector3.new(0.16, rod, 0.1), HAND)
	part(
		pendulum,
		"Bob",
		at(frame, 0, pivot - rod, wall - 0.45) * ALONG_Z,
		Vector3.new(0.24, 1.4, 1.4),
		BRASS,
		CYLINDER
	)
	spin(pendulum, Vector3.xAxis, 2 * math.pi / CLOCK.beat, CLOCK.swing)
	pendulum.Parent = clock

	-- The gears lie against the wall, their axles toward the hub. In `flat` they lie as LobbyWorks's do on its deck:
	-- X to the spoke's right, -Z up the wall, Y toward the hub.
	local gearOut = wall - 0.45
	local flat = CFrame.lookAlong(at(frame, 0, 0, gearOut).Position, Vector3.yAxis, -frame.LookVector)
	local pulleyOut = wall - 1.4
	local reach = CLOCK_GEAR.radius + CLOCK_PINION.radius
	for _, side in { -1, 1 } do
		local pulley = lineShaft(wing, frame, layout, side, wall + 0.3, made.small, { pulleyOut })
		local gearAt = Vector3.new(side * 6.9, 0, -(CLOCK.y + 1.3))
		local pinionAt = gearAt + dir(side * math.rad(32)) * reach
		local rate = side * DRIVE.rate -- the pinion's, round the way out: its pulley matches the line shaft's
		local phase = LobbyWorks.meshed(0, CLOCK_PINION.teeth, LobbyWorks.angleOf(gearAt - pinionAt), CLOCK_GEAR.teeth)
		LobbyWorks.gear(clock, made.clockPinion, flat * CFrame.lookAlong(pinionAt, dir(0)), COPPER, rate, REACH)
		LobbyWorks.gear(
			clock,
			made.clockGear,
			flat * CFrame.lookAlong(gearAt, dir(phase)),
			BRASS,
			-rate * CLOCK_PINION.teeth / CLOCK_GEAR.teeth,
			REACH
		)
		-- Their axles, out of the wall: the pinion's carries its pulley, the gear's ends in a cap.
		local pinionWorld = at(frame, pinionAt.X, -pinionAt.Z, pulleyOut).Position
		part(
			clock,
			"PinionAxle",
			at(frame, pinionAt.X, -pinionAt.Z, (pulleyOut - 0.45 + wall + 0.1) / 2) * ALONG_Z,
			Vector3.new(wall + 0.1 - (pulleyOut - 0.45), 0.3, 0.3),
			IRON,
			CYLINDER
		)
		part(
			clock,
			"GearAxle",
			at(frame, gearAt.X, -gearAt.Z, (gearOut - 0.4 + wall + 0.1) / 2) * ALONG_Z,
			Vector3.new(wall + 0.1 - (gearOut - 0.4), 0.5, 0.5),
			IRON,
			CYLINDER
		)
		turning(clock, made.small, frame, pinionWorld, BRASS, rate)
		belt(clock, pulley(pulleyOut), PULLEY.small, pinionWorld, PULLEY.small, frame.LookVector)
	end
	clock.Parent = wing
end

-- The Style wing: on each side wall between its windows, two paint vats under a countershaft on two brackets, a
-- gearbox over each vat turning a paddle in the paint; a belt from the line shaft turns the countershaft.
local VATS = { x = 15.2, shaft = 7.6, radius = 1.6, top = 3.2, gap = 5.4 }
local function styleWing(wing: Instance, frame: CFrame, layout: Layout, made: Kit)
	local floor = layout.floor
	local middle = (layout.beams[3] + layout.beams[4]) / 2 -- between the windows, clear of the beams' hangers
	local paints = Instance.new("Model")
	paints.Name = "PaintWorks"
	for index, side in { -1, 1 } do
		local x = side * VATS.x
		local pulley = lineShaft(wing, frame, layout, side, middle + 4.5, made.small, { middle })
		local counter = Instance.new("Model")
		counter.Name = "Countershaft"
		counter.PrimaryPart = part(
			counter,
			"Shaft",
			at(frame, x, VATS.shaft, middle) * ALONG_Z,
			Vector3.new(2 * VATS.gap, 0.4, 0.4),
			IRON,
			CYLINDER
		)
		local wheelAt = at(frame, x, VATS.shaft, middle).Position
		place(counter, made.big, CFrame.lookAlong(wheelAt, Vector3.yAxis, frame.LookVector), BRASS)
		spin(counter, Vector3.xAxis, side * DRIVE.rate * PULLEY.small / PULLEY.big)
		counter.Parent = paints
		belt(paints, pulley(middle), PULLEY.small, wheelAt, PULLEY.big, frame.LookVector)
		for k, along in { -1, 1 } do
			local out = middle + along * VATS.gap / 2
			-- A bracket from inside the wall to past the shaft, by the shaft's end.
			part(
				paints,
				"ShaftBracket",
				at(frame, side * (VATS.x + 1.4), VATS.shaft, middle + along * (VATS.gap - 0.5)),
				Vector3.new(3.4, 0.5, 0.4),
				IRON
			)
			-- The vat stands in the floor; its paint shows a hair over its top, inside the staves.
			local low, top = floor - 0.3, floor + VATS.top
			local vat = part(
				paints,
				"Vat",
				at(frame, x, (low + top) / 2, out) * VERTICAL,
				Vector3.new(top - low, 2 * VATS.radius, 2 * VATS.radius),
				BARREL,
				CYLINDER
			)
			vat.CanCollide, vat.CanQuery = true, true
			for _, y in { 0.7, 2.4 } do
				part(
					paints,
					"VatHoop",
					at(frame, x, floor + y, out) * VERTICAL,
					Vector3.new(0.25, 2 * VATS.radius + 0.1, 2 * VATS.radius + 0.1),
					IRON,
					CYLINDER
				)
			end
			part(
				paints,
				"Paint",
				at(frame, x, top - 0.03, out) * VERTICAL,
				Vector3.new(0.2, 2 * VATS.radius - 0.5, 2 * VATS.radius - 0.5),
				look(PAINTS[2 * (index - 1) + k], Enum.Material.SmoothPlastic),
				CYLINDER
			)
			part(paints, "PaddleGearbox", at(frame, x, VATS.shaft, out), Vector3.new(1.1, 1.1, 1.1), IRON)
			part(paints, "PaddleGearboxBand", at(frame, x, VATS.shaft, out), Vector3.new(1.2, 0.3, 1.2), BRASS)
			-- The paddle: a shaft from inside the gearbox into the paint and two crossed blades half under it.
			local paddle = Instance.new("Model")
			paddle.Name = "Paddle"
			local from, to = top - 0.3, VATS.shaft - 0.5
			paddle.PrimaryPart = part(
				paddle,
				"PaddleShaft",
				at(frame, x, (from + to) / 2, out) * VERTICAL,
				Vector3.new(to - from, 0.3, 0.3),
				BRASS,
				CYLINDER
			)
			for blade = 0, 1 do
				local tall = 0.6 - blade * 0.06
				part(
					paddle,
					"PaddleBlade",
					at(frame, x, top - 0.1 + tall / 2, out) * CFrame.Angles(0, blade * math.pi / 2, 0),
					Vector3.new(2.3 - blade * 0.1, tall, 0.12),
					DARK_WOOD
				)
			end
			spin(paddle, Vector3.xAxis, along * 0.8)
			paddle.Parent = paints
		end
	end
	paints.Parent = wing
end

-- The Practice wing: the elevator's hoist on its cabin's roof. One axle along the spoke on two iron stands: a big
-- spoked wheel over the door, a pulley for each line shaft's belt (the right one crossed, so both turn it the same
-- way) and a rope drum between brass flanges, its cable down through the roof.
local HOIST = { y = 2.6, drum = 1.1, flange = 1.5 }
local function practiceWing(wing: Instance, frame: CFrame, layout: Layout, made: Kit)
	local front, roof = layout.cabinFront, layout.cabinTop
	local y = roof + HOIST.y
	local hoist = Instance.new("Model")
	hoist.Name = "Hoist"
	local from, to = front + 0.5, front + 9.5
	hoist.PrimaryPart = part(
		hoist,
		"Axle",
		at(frame, 0, y, (from + to) / 2) * ALONG_Z,
		Vector3.new(to - from, 0.5, 0.5),
		IRON,
		CYLINDER
	)
	local function onAxle(out: number): Vector3
		return at(frame, 0, y, out).Position
	end
	place(hoist, made.wheel, CFrame.lookAlong(onAxle(front + 1), Vector3.yAxis, frame.LookVector), BRASS)
	local drumFrom, drumTo = front + 6, front + 8.4
	part(
		hoist,
		"RopeDrum",
		at(frame, 0, y, (drumFrom + drumTo) / 2) * ALONG_Z,
		Vector3.new(drumTo - drumFrom, 2 * HOIST.drum, 2 * HOIST.drum),
		ROPE,
		CYLINDER
	)
	for _, out in { drumFrom - 0.05, drumTo + 0.05 } do
		part(
			hoist,
			"DrumFlange",
			at(frame, 0, y, out) * ALONG_Z,
			Vector3.new(0.2, 2 * HOIST.flange, 2 * HOIST.flange),
			BRASS,
			CYLINDER
		)
	end
	spin(hoist, Vector3.xAxis, -DRIVE.rate * PULLEY.small / PULLEY.big)
	hoist.Parent = wing
	-- The stands, from inside the roof to over the axle, a brass cap round each; the cable off the drum's side.
	for _, out in { front + 5.2, front + 9.1 } do
		local low, high = roof - 0.1, y + 0.55
		part(wing, "HoistStand", at(frame, 0, (low + high) / 2, out), Vector3.new(1, high - low, 0.5), IRON)
		part(wing, "HoistStandCap", at(frame, 0, y, out), Vector3.new(1.1, 0.3, 0.6), BRASS)
	end
	part(
		wing,
		"HoistCable",
		at(frame, HOIST.drum + 0.05, (roof - 0.1 + y) / 2, (drumFrom + drumTo) / 2) * VERTICAL,
		Vector3.new(y - (roof - 0.1), 0.2, 0.2),
		LEATHER,
		CYLINDER
	)
	for _, side in { -1, 1 } do
		local out = front + (if side < 0 then 3.4 else 4.4)
		local pulley = lineShaft(wing, frame, layout, side, front + 5.6, made.small, { out })
		place(hoist, made.big, CFrame.lookAlong(onAxle(out), Vector3.yAxis, frame.LookVector), COPPER)
		belt(wing, pulley(out), PULLEY.small, onAxle(out), PULLEY.big, frame.LookVector, side > 0)
	end
end

-- The VIP lounge: two ceiling fans under the skylight, each midway between two roof beams on an iron bar from one
-- to the other, its pulley level with the line shafts; a belt with a quarter turn from the left shaft to the near
-- fan, from the right shaft to the far one.
local FAN = { y = 16.5, blade = 3.4, rate = 1.3 }
local function vipWing(wing: Instance, frame: CFrame, layout: Layout, made: Kit)
	local beams = layout.beams
	local fans = { { side = -1, from = beams[2], to = beams[3] }, { side = 1, from = beams[4], to = beams[5] } }
	local last = (beams[4] + beams[5]) / 2
	local out, up = frame.LookVector, Vector3.yAxis
	for _, spot in fans do
		local middle = (spot.from + spot.to) / 2
		local side = spot.side
		local pulley = lineShaft(wing, frame, layout, side, last + 1.5, made.small, { middle })
		-- The quarter-turn belt: off the drive pulley's top to the fan pulley's near side, off its bottom to the
		-- far side; each strip leans halfway between the two rims' faces.
		local reach = PULLEY.small + BELT.proud / 2
		local fanAt = at(frame, 0, SHAFT.y, middle).Position
		for _, strip in { -1, 1 } do
			local p1 = pulley(middle) - up * (strip * reach)
			local p2 = fanAt + out * (strip * reach)
			part(
				wing,
				"Belt",
				CFrame.lookAt((p1 + p2) / 2, p2, (out - up) * strip),
				Vector3.new(BELT.width, BELT.thick, (p2 - p1).Magnitude),
				LEATHER
			)
		end
		local across = 2 * (PULLEY.small + BELT.proud)
		part(
			wing,
			"BeltWrap",
			CFrame.lookAlong(pulley(middle), out) * ALONG_Z,
			Vector3.new(BELT.wrap, across, across),
			LEATHER,
			CYLINDER
		)
		part(wing, "BeltWrap", CFrame.new(fanAt) * VERTICAL, Vector3.new(BELT.wrap, across, across), LEATHER, CYLINDER)
		-- The bar, its ends inside the beams, and a brass mount under its middle.
		local barY = layout.beamBottom + 0.25
		part(wing, "FanBar", at(frame, 0, barY, middle), Vector3.new(0.36, 0.3, spot.to - spot.from + 0.4), IRON)
		part(wing, "FanMount", at(frame, 0, barY - 0.25, middle), Vector3.new(0.7, 0.5, 0.7), BRASS)
		local fan = Instance.new("Model")
		fan.Name = "CeilingFan"
		local low, high = FAN.y - 0.1, barY - 0.35
		fan.PrimaryPart = part(
			fan,
			"Spindle",
			at(frame, 0, (low + high) / 2, middle) * VERTICAL,
			Vector3.new(high - low, 0.3, 0.3),
			IRON,
			CYLINDER
		)
		place(fan, made.small, at(frame, 0, SHAFT.y, middle), COPPER)
		part(fan, "FanHub", at(frame, 0, FAN.y, middle) * VERTICAL, Vector3.new(0.5, 1.3, 1.3), BRASS, CYLINDER)
		for k = 0, 3 do
			local blade = part(
				fan,
				"FanBlade",
				at(frame, 0, FAN.y, middle)
					* CFrame.Angles(0, k * math.pi / 2, 0)
					* CFrame.new(0.5 + FAN.blade / 2, 0, 0)
					* CFrame.Angles(math.rad(14), 0, 0),
				Vector3.new(FAN.blade, 0.1, 1),
				WALNUT
			)
			blade.CastShadow = false
		end
		spin(fan, Vector3.xAxis, side * FAN.rate)
		fan.Parent = wing
	end
end

-- A closed wing: each shaft turns a small wheel and runs into the shutter's roll box.
local function closedWing(wing: Instance, frame: CFrame, layout: Layout, made: Kit)
	local wallFace = layout.gate + layout.wall / 2
	for _, side in { -1, 1 } do
		lineShaft(wing, frame, layout, side, layout.shutter - 0.3, made.small, { wallFace + 2.2 })
	end
end

-- Builds wing `wing`'s machinery for what it holds (`fill`), in its spoke's `frame`.
function LobbyWings.build(wing: Instance, frame: CFrame, fill: Fill, layout: Layout)
	local made = getKit()
	if not made then
		return
	end
	if fill == "Map" then
		mapWing(wing, frame, layout, made)
	elseif fill == "Challenges" then
		clockWing(wing, frame, layout, made)
	elseif fill == "Style" then
		styleWing(wing, frame, layout, made)
	elseif fill == "Practice" then
		practiceWing(wing, frame, layout, made)
	elseif fill == "Vip" then
		vipWing(wing, frame, layout, made)
	else
		closedWing(wing, frame, layout, made)
	end
end

return LobbyWings
