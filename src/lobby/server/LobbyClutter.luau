--!strict
-- The hub's workshop clutter (DESIGN: Lobby, 0.5.4.5), built into the lobby model by LobbyMap: a workbench corner
-- right of the spawn, where the Unlocks kiosk stood (a half-built Spring Pad on the floor, its loose pad on the bench with a hammer and
-- gears, a barrel), a log on sawhorses with gears and a barrel behind the leaderboard, and a crate or barrel at a back corner
-- of the Loadout, Daily and Pass counters. Its gears are LobbyWorks's (the Steampunk lobby: one spoked gear, made
-- once and scaled), and copper pipe lengths lie by the log. Everything stays inside a slot's wall stretch (the gate pillars stand
-- about 4.5 either side of its middle by the wall) or by a counter's back, under the windows' sills, clear of the
-- walks to the gates. Crates, barrels, the bench and sawhorses collide (all low); small things on them don't.
-- No two faces share a plane: bands and hoops stand 0.04 proud, teeth sit inside a gear's faces, and pieces
-- standing on something only touch it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DefenseModel = require(ReplicatedStorage.Shared.DefenseModel)

local LobbyWorks = require(script.Parent.LobbyWorks)

local LobbyClutter = {}

local WALL_FACE = 64.6 -- the rim wall's inner face on a slot's middle
local WORKSHOP_ANGLE = 22.5 -- where the Unlocks kiosk stood (0.8.3.0)
local LOG_ANGLE = 157.5 -- behind the leaderboard
-- A counter's back corner: its slot, which side of the counter (+ right, seen from the centre) and what stands there.
local COUNTER_BACKS: { { angle: number, side: number, kind: "Crate" | "Barrel" | "Stack" } } = {
	{ angle = 337.5, side = 6.3, kind = "Barrel" }, -- Loadout
	{ angle = 202.5, side = -6.3, kind = "Stack" }, -- Daily
	{ angle = 247.5, side = 6.3, kind = "Crate" }, -- Pass
}
local COUNTER_BACK = 44.8 -- studs out from the centre: just behind a counter's shopkeeper
local BENCH = { width = 6, depth = 4, top = 3, slab = 0.4, leg = 0.4, shelf = 0.9 }

type Look = { color: Color3, material: Enum.Material }
local function look(hex: string, material: Enum.Material): Look
	return { color = Color3.fromHex(hex), material = material }
end
local CRATE = look("A0763F", Enum.Material.WoodPlanks)
local DARK_WOOD = look("5A3A26", Enum.Material.Wood)
local BENCH_WOOD = look("8C5F37", Enum.Material.Wood)
local BARREL = look("8A5A32", Enum.Material.WoodPlanks)
local IRON = look("4A4A52", Enum.Material.Metal)
local BRASS = look("CE9C42", Enum.Material.Metal)
local COPPER = LobbyWorks.looks.copper
local LOG = look("6E4B2D", Enum.Material.Wood)
local LOG_END = look("D7B482", Enum.Material.Wood)

local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis upright

local function part(parent: Instance, name: string, cframe: CFrame, size: Vector3, style: Look, solid: boolean?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cframe
	p.Color, p.Material = style.color, style.material
	p.CanCollide = solid == true
	p.CanTouch, p.CanQuery = false, solid == true
	p.Parent = parent
	return p
end

local function cylinder(
	parent: Instance,
	name: string,
	cframe: CFrame,
	size: Vector3,
	style: Look,
	solid: boolean?
): Part
	local p = part(parent, name, cframe, size, style, solid)
	p.Shape = Enum.PartType.Cylinder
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

-- A beam from `a` to `b`, `thick` square, running `bury` past `a` (into what it stands on).
local function beam(parent: Instance, name: string, a: Vector3, b: Vector3, thick: number, style: Look, bury: number)
	local dir = (b - a).Unit
	local from = a - dir * bury
	part(parent, name, CFrame.lookAt((from + b) / 2, b), Vector3.new(thick, thick, (b - from).Magnitude), style, true)
end

-- A crate of `size` standing on `ground` (its bottom's middle): planks with two dark bands round it.
local function crate(parent: Instance, ground: CFrame, size: number)
	local middle = ground * CFrame.new(0, size / 2, 0)
	part(parent, "Crate", middle, Vector3.one * size, CRATE, true)
	for _, z in { -1, 1 } do
		part(
			parent,
			"CrateBand",
			middle * CFrame.new(0, 0, z * (size / 2 - 0.35)),
			Vector3.new(size + 0.08, size + 0.08, 0.3),
			DARK_WOOD
		)
	end
end

-- A barrel of `radius` and `height` standing on `ground`, with two iron hoops.
local function barrel(parent: Instance, ground: CFrame, radius: number, height: number)
	cylinder(
		parent,
		"Barrel",
		ground * CFrame.new(0, height / 2, 0) * VERTICAL,
		Vector3.new(height, 2 * radius, 2 * radius),
		BARREL,
		true
	)
	for _, share in { 0.2, 0.8 } do
		cylinder(
			parent,
			"Hoop",
			ground * CFrame.new(0, height * share, 0) * VERTICAL,
			Vector3.new(0.25, 2 * radius + 0.08, 2 * radius + 0.08),
			IRON
		)
	end
end

-- A spoked gear lying on `ground`, its pitch circle `radius`: LobbyWorks's, made once at radius 1 and scaled.
-- Returns how thick it is.
local GEAR = { teeth = 12, thick = 0.26, depth = 0.36, hole = 0.62, spokes = 5 }
local gearMade: LobbyWorks.Template? = nil
local gearTried = false
local function gear(parent: Instance, ground: CFrame, radius: number, style: Look): number
	if not gearTried then
		gearTried = true
		gearMade = LobbyWorks.makeGear("Gear", GEAR.teeth, 1, GEAR.thick, GEAR.depth, GEAR.hole, GEAR.spokes)
	end
	local thick = GEAR.thick * radius
	if gearMade then
		local placed = LobbyWorks.place(parent, gearMade, ground * CFrame.new(0, thick / 2, 0), style)
		placed.Size = gearMade.union.Size * radius
	end
	return thick
end

-- A hammer lying on `ground`, its handle along X.
local function hammer(parent: Instance, ground: CFrame)
	part(parent, "HammerHandle", ground * CFrame.new(0, 0.12, 0), Vector3.new(1.8, 0.24, 0.24), DARK_WOOD)
	part(parent, "HammerHead", ground * CFrame.new(0.8, 0.22, 0), Vector3.new(0.42, 0.44, 1), IRON)
end

-- A Spring Pad still being built, on `ground`: the match trap's model with its corner caps off and its pad and
-- badge lifted off, laid at `padAt` (the pad's bottom).
local function halfBuiltPad(parent: Instance, ground: CFrame, size: number, padAt: CFrame)
	local stats = Config.DEFENSES.SpringPad
	local model = DefenseModel.build(
		"SpringPad",
		stats,
		ground * CFrame.new(0, stats.height / 2, 0),
		Vector3.new(size, stats.height, size)
	)
	model.Name = "HalfBuiltPad"
	for _, child in model:GetChildren() do
		if child.Name == "Cap" then
			child:Destroy()
		end
	end
	local pad, badge = model:FindFirstChild("Pad"), model:FindFirstChild("Badge")
	if pad and pad:IsA("BasePart") and badge and badge:IsA("BasePart") then
		local laid = padAt * CFrame.new(0, pad.Size.Y / 2, 0)
		-- The badge and what rides on the pad (its clockwork cog and rivets) go with it.
		for _, child in model:GetChildren() do
			if
				child:IsA("BasePart") and (child == badge or child:GetAttribute("StrikeAxle") or child.Name == "Rivet")
			then
				child.CFrame = laid * pad.CFrame:ToObjectSpace(child.CFrame)
				child.Parent = parent
			end
		end
		pad.CFrame = laid
		pad.Parent = parent
	end
	model.Parent = parent
end

local function workshop(parent: Instance)
	local at = frameAt(WORKSHOP_ANGLE)
	local back = WALL_FACE - 0.1
	local out = back - BENCH.depth / 2
	local slabMiddle = BENCH.top - BENCH.slab / 2
	part(
		parent,
		"BenchTop",
		at(0, slabMiddle, out),
		Vector3.new(BENCH.width, BENCH.slab, BENCH.depth),
		BENCH_WOOD,
		true
	)
	local legHeight = BENCH.top - BENCH.slab
	for _, side in { -1, 1 } do
		for _, depth in { -1, 1 } do
			part(
				parent,
				"BenchLeg",
				at(side * (BENCH.width / 2 - 0.4), legHeight / 2, out + depth * (BENCH.depth / 2 - 0.35)),
				Vector3.new(BENCH.leg, legHeight, BENCH.leg),
				BENCH_WOOD,
				true
			)
		end
	end
	part(
		parent,
		"BenchShelf",
		at(0, BENCH.shelf, out),
		Vector3.new(BENCH.width - 0.6, 0.2, BENCH.depth - 0.5),
		BENCH_WOOD,
		true
	)
	-- In front: the half-built pad, its loose pad on the bench by a hammer and two gears; spare gears on the shelf.
	local front = out - BENCH.depth / 2
	halfBuiltPad(parent, at(-0.6, 0, front - 2.6), 4.4, at(-1.1, BENCH.top, out) * CFrame.Angles(0, math.rad(4), 0))
	hammer(parent, at(1.9, BENCH.top, out - 0.9) * CFrame.Angles(0, math.rad(25), 0))
	local under = gear(parent, at(2.1, BENCH.top, out + 0.9), 0.6, BRASS)
	gear(parent, at(2.1, BENCH.top + under, out + 0.9) * CFrame.Angles(0, math.rad(20), 0), 0.4, IRON)
	gear(parent, at(-1.2, BENCH.shelf + 0.1, out), 0.7, IRON)
	barrel(parent, at(3.7, 0, front - 2.2), 1.1, 3)
end

-- A sawhorse on `ground`: a top bar along Z and two splayed legs at each end.
local function sawhorse(parent: Instance, ground: CFrame, height: number, length: number)
	local bar = 0.4
	part(
		parent,
		"SawhorseBar",
		ground * CFrame.new(0, height - bar / 2, 0),
		Vector3.new(bar, bar, length),
		DARK_WOOD,
		true
	)
	for _, z in { -1, 1 } do
		local top = (ground * CFrame.new(0, height - bar, z * (length / 2 - 0.3))).Position
		for _, x in { -1, 1 } do
			beam(
				parent,
				"SawhorseLeg",
				(ground * CFrame.new(x * 0.7, 0, z * (length / 2 - 0.1))).Position,
				top,
				0.3,
				DARK_WOOD,
				0.1
			)
		end
	end
end

local function logPile(parent: Instance)
	local at = frameAt(LOG_ANGLE)
	local out = WALL_FACE - 3
	local horse, logRadius = 2.2, 0.9
	for _, side in { -2.2, 2.2 } do
		sawhorse(parent, at(side, 0, out), horse, 1.8)
	end
	-- A log for a Swinging Log, lying across both with its ends cut and one band on.
	local logAt = at(0, horse + logRadius, out)
	cylinder(parent, "Log", logAt, Vector3.new(6, 2 * logRadius, 2 * logRadius), LOG, true)
	for _, side in { -1, 1 } do
		cylinder(parent, "LogEnd", logAt * CFrame.new(side * 3.02, 0, 0), Vector3.new(0.1, 1.5, 1.5), LOG_END)
	end
	cylinder(
		parent,
		"LogBand",
		logAt * CFrame.new(-1.6, 0, 0),
		Vector3.new(0.3, 2 * logRadius + 0.08, 2 * logRadius + 0.08),
		IRON
	)
	local under = gear(parent, at(-3.2, 0, out - 3.6), 1.5, IRON)
	gear(parent, at(-3.1, under, out - 3.6) * CFrame.Angles(0, math.rad(22), 0), 1, BRASS)
	barrel(parent, at(3.5, 0, out - 3.4), 1, 2.8)
	-- Three copper pipe lengths between them: two on the floor, one in the dip, each a different length.
	local pipe = 0.5
	for i, spot in { { y = pipe / 2, out = -3.05 }, { y = pipe / 2, out = -3.55 }, { y = pipe * 1.36, out = -3.3 } } do
		cylinder(parent, "PipeLength", at(0.6, spot.y, out + spot.out), Vector3.new(3.8 - i * 0.3, pipe, pipe), COPPER)
	end
end

local function counterBacks(parent: Instance)
	for _, spot in COUNTER_BACKS do
		local ground = frameAt(spot.angle)(spot.side, 0, COUNTER_BACK) * CFrame.Angles(0, math.rad(spot.side * 2), 0)
		if spot.kind == "Barrel" then
			barrel(parent, ground, 1, 2.8)
		elseif spot.kind == "Crate" then
			crate(parent, ground, 2)
		else
			crate(parent, ground, 2)
			crate(parent, ground * CFrame.new(0, 2, 0) * CFrame.Angles(0, math.rad(15), 0), 1.5)
		end
	end
end

-- Builds the hub's clutter into `parent`.
function LobbyClutter.build(parent: Instance)
	local model = Instance.new("Model")
	model.Name = "Clutter"
	workshop(model)
	logPile(model)
	counterBacks(model)
	model.Parent = parent
end

return LobbyClutter
