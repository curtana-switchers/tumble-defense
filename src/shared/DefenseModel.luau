--!strict
-- A defense's look, used by both the server (placed defenses) and the client (the placement preview): a model of
-- Parts per defense, keyed by its look (the defense id), in a skin's colours when given one (Skins). Also the
-- see-through part that shows a defense's zone.
-- Models are built in their body's top frame: +Y out of the surface it mounts on (up off a floor, down off a
-- ceiling, out of a wall), -Z the way it faces. The Body part is invisible; the client finds it by name.
-- Moving parts are posed locally by the client's Defense component through the pose functions here, and the
-- builders leave them at rest: strikers (poseStrike), the Iron Claw (poseClaw), the Swinging Log (poseSwing),
-- head jaws (poseMouth), tower crossbows (poseAim) and the Thornwheel (spinner). Shots start at a part named "Muzzle" or "Mouth" when the
-- model has one.
-- Clockwork (M10, the defenders' default look; the Arrow Tower is the reference): the same chunky shapes and
-- colours, plus brass trim (bands, `rivets`) and at least one cog that moves when it works. `cog` builds one from
-- plain parts (builders never yield: no CSG) and, given a key, marks it to turn on its axle: `turnCog` sets its
-- angle, `ratchet` clicks it forward a tooth per reload (0 -> 1, never back) with its pawl riding over a tooth.
-- A cog under a turret is carried by the aim (AimRest) and a pinion meshed with it turns as it swings (poseAim's
-- AimCog); poseAim's DrawCog clicks round with the reload. Build cogs outside `grow` at the grown scale, so they
-- stay round. In low detail (Detail) cogs keep still; everything turned by the aim still turns.
-- Traps without a cog of their own wear a `gearbox` (a riveted plate, a cog and its pawl) whose cog clicks a tooth
-- each time the look works (workCog, from the client's Defense); a cog on a striking or swinging part turns with
-- it (`strikeTurns`, SwingAxle).
-- Non-colliding, so players walk through and shots pass (weapon rays respect CanCollide), except a Block's
-- body: players stand on Barricades and Thorn Hedges (weapon rays skip the Defenses folder). Parts never share
-- a face plane where they overlap (no z-fighting): nested parts sit a few hundredths of a stud inside or out.
local RunService = game:GetService("RunService")

local Skins = require(script.Parent.Skins)
local Types = require(script.Parent.Types)

local DefenseModel = {}

-- Clockwork: a tooth's width as a share of the pitch between teeth, how far a tooth reaches inside the root circle,
-- and how far a ratchet's pawl lifts riding over a tooth.
local COG_TOOTH = 0.5
local COG_ROOT_OVERLAP = 0.1
local PAWL_LIFT = math.rad(16)

local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis along the body's Y
local BRASS = Color3.fromRGB(230, 190, 70)
local GEAR = Color3.fromRGB(170, 125, 45) -- clockwork cogs: darker than the brass trim, so they stand out
local WOOD = Color3.fromRGB(140, 95, 55)
local DARK_WOOD = Color3.fromRGB(90, 60, 40)
local IRON = Color3.fromRGB(70, 70, 80)
local STONE = Color3.fromRGB(140, 138, 132)
local ROPE = Color3.fromRGB(190, 160, 110)
local IVORY = Color3.fromRGB(235, 225, 200)
local STRING = Color3.fromRGB(245, 245, 235)
local GLOW = Color3.fromRGB(255, 130, 40)

-- Iron Claw (shot "Claw"), out from the body's top face: the housing's length and diameter, the Head knuckle's
-- diameter and how far it rests past the housing, then each jaw and its hooked tip, their bend, and how far each
-- jaw tilts out when open and when shut.
local CLAW_HOUSING = Vector3.new(0.8, 2.4, 2.4)
local CLAW_HEAD = 1.2
local CLAW_HEAD_REST = 0.3
local CLAW_HINGE = Vector3.new(0, 0.15, 0.45) -- each jaw's hinge from the Head: up and out
local CLAW_JAW = Vector3.new(0.35, 1.1, 0.4)
local CLAW_TIP = Vector3.new(0.3, 0.7, 0.35)
local CLAW_BEND = math.rad(45)
local CLAW_OPEN = math.rad(35)
local CLAW_SHUT = math.rad(5)
local CLAW_JAWS = 3
local CLAW_HEAD_Y = CLAW_HOUSING.X + CLAW_HEAD_REST -- over the body's top face, at rest
-- Studs from the body's top face to the shut jaws' tips at rest, so the fire animation reaches the zone's end.
DefenseModel.CLAW_LENGTH = CLAW_HEAD_Y
	+ CLAW_HINGE.Y
	+ CLAW_JAW.Y * math.cos(CLAW_SHUT)
	+ CLAW_TIP.Y * math.cos(CLAW_SHUT - CLAW_BEND)

-- Swinging Log: the shortest rope, the gap between the log's bottom and the floor, and the most it swings back.
local SWING_MIN = 1
local SWING_CLEARANCE = 0.3
local SWING_MAX_ANGLE = 1.1 -- radians from straight down
local ROPE_WIDTH = 0.2
-- Head jaws drop open this far.
local JAW_OPEN = math.rad(35)
-- Snare: the loop's radius at rest, how much it shrinks as it lifts, and how high it lifts.
local SNARE_RADIUS = 1.1
local SNARE_SHRINK = 0.6
local SNARE_LIFT = 1.6
local SNARE_SEGMENTS = 10
-- Spike Tiles: how far the spikes rise.
local SPIKE_RISE = 0.75

-- Thornwheel: the wheel's middle over the body's top face, its radius, and each thorn's base and tip (nested).
local WHEEL_CENTER = 3.2
local WHEEL_RADIUS = 1.3
local WHEEL_THORNS = 8
local THORN_BASE = Vector3.new(0.4, 0.7, 0.4)
local THORN_TIP = Vector3.new(0.2, 0.6, 0.2)
-- Turned a quarter round the wall's normal: the axle runs up the wall, so the rim cuts along the lane.
local WHEEL_TURN = CFrame.Angles(0, math.pi / 2, 0)
-- Studs from the body's top face to the thorns' tips.
DefenseModel.WHEEL_OUT = WHEEL_CENTER + WHEEL_RADIUS + 1

local function makePart(name: string, parent: Instance?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- Looks drawn for a 1x1 footprint (ONE_CELL wide) and grown to a bigger one (every trap but the auras went 2x2 in
-- 0.9.40.0): while `grow` is set, `add` scales each part's place and size about `grow.origin` (the body's top
-- frame) by `grow.scale` (across the face, out of it, across the face). Each one's growth out of the face: 1 keeps a
-- flat tile flat; its Config `height` is its 1x1 height times this, so it's drawn at its old height.
local ONE_CELL = 3.6
local GROWN: { [string]: number } = {
	SpikeTiles = 1,
	IcicleTiles = 1,
	Snare = 1,
	LavaCauldron = 1.5,
	LightningSpire = 1.5,
	ArrowTower = 1.5,
	SunPrism = 1.5,
	ChakramLauncher = 1.5,
}
local grow: { origin: CFrame, scale: Vector3 }? = nil

-- How much the look being built grows across the face (1 outside a grown build).
local function grownBy(): number
	return if grow then grow.scale.X else 1
end

-- A part of `model` at `at` (world space).
local function add(
	model: Model,
	name: string,
	size: Vector3,
	color: Color3,
	at: CFrame,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local part = makePart(name, model)
	if grow then
		local rel = grow.origin:ToObjectSpace(at)
		local scale = grow.scale
		local turn = rel - rel.Position
		at = grow.origin * CFrame.new(rel.Position * scale) * turn
		-- Each of the part's own axes stretches by the scale along the way it points.
		size = Vector3.new(
			size.X * (turn.RightVector * scale).Magnitude,
			size.Y * (turn.UpVector * scale).Magnitude,
			size.Z * (turn.LookVector * scale).Magnitude
		)
	end
	part.Size = size
	part.Color = color
	part.CFrame = at
	part.Material = material or Enum.Material.SmoothPlastic
	if shape then
		part.Shape = shape
	end
	return part
end

local function darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

-- The body's outer face, centered: the frame every look is built in.
local function topOf(model: Model): CFrame?
	local body = model.PrimaryPart
	if not body then
		return nil
	end
	return body.CFrame * CFrame.new(0, body.Size.Y / 2, 0)
end

-- Marks a striker part that moves rigidly out of the face with the strike.
local function moves(part: Part, top: CFrame)
	part:SetAttribute("Rest", top:ToObjectSpace(part.CFrame))
end

-- Marks a part that stretches along the face's normal from `base` (fixed) to `tip` (moves with the strike),
-- placed by `at` (its x, z and turn; y is ignored). With `coil`, it keeps its size and sits that share of the way.
local function stretches(part: Part, base: number, tip: number, at: CFrame, coil: number?)
	part:SetAttribute("Base", base)
	part:SetAttribute("Tip", tip)
	part:SetAttribute("At", at)
	if coil then
		part:SetAttribute("Coil", coil)
	end
end

-- Whether cogs turn here: on clients out of low detail (Detail, required late: the server builds rest poses only).
local detail: typeof(require(script.Parent.Detail))? = nil
local function cogsTurn(): boolean
	if not RunService:IsClient() then
		return false
	end
	detail = detail or require(script.Parent.Detail)
	return not (detail :: typeof(require(script.Parent.Detail))).low()
end

-- A cog of `model` at `axle` (world space: its axle along +Y), `teeth` box teeth round pitch circle `radius`,
-- `depth` deep, on a hub disc `thick` thick; tooth 0 points along the axle frame's -Z turned `phase` radians about
-- +Y. The teeth are a hair thinner than the hub, so no faces meet. With `cap`, a hub cap that colour pokes out of
-- both faces. Never call it inside `grow` (a stretched cog isn't round): build it at the grown scale. With `key`
-- its parts turn on its axle (turnCog, ratchet; `top` is the body's top frame). Returns its parts.
local function cog(
	model: Model,
	top: CFrame,
	key: string?,
	axle: CFrame,
	teeth: number,
	radius: number,
	depth: number,
	thick: number,
	color: Color3,
	phase: number,
	cap: Color3?
): { Part }
	local root = radius - depth / 2
	local parts = {
		add(
			model,
			"Cog",
			Vector3.new(thick, 2 * root, 2 * root),
			color,
			axle * VERTICAL,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		),
	}
	local width = 2 * math.pi * radius / teeth * COG_TOOTH
	for k = 0, teeth - 1 do
		table.insert(
			parts,
			add(
				model,
				"CogTooth",
				Vector3.new(width, thick - 0.04, depth + COG_ROOT_OVERLAP),
				color,
				axle
					* CFrame.Angles(0, phase + k * 2 * math.pi / teeth, 0)
					* CFrame.new(0, 0, -(radius - COG_ROOT_OVERLAP / 2)),
				Enum.Material.Metal
			)
		)
	end
	if cap then
		table.insert(
			parts,
			add(
				model,
				"CogCap",
				Vector3.new(thick + 0.1, 0.7 * root, 0.7 * root),
				cap,
				axle * VERTICAL,
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			)
		)
	end
	if key then
		local axleAt = top:ToObjectSpace(axle)
		for _, part in parts do
			part:SetAttribute("Cog", key)
			part:SetAttribute("CogAxle", axleAt)
			part:SetAttribute("CogRest", axle:ToObjectSpace(part.CFrame))
		end
	end
	return parts
end

-- Brass rivets round a ring: `count` balls `size` across, `radius` out from `center` (world; the ring round its
-- +Y), the first `phase` radians round from -Z. Balls stay round, so call it outside `grow` at the grown scale.
local function rivets(model: Model, center: CFrame, radius: number, count: number, size: number, phase: number)
	for k = 0, count - 1 do
		add(
			model,
			"Rivet",
			Vector3.one * size,
			BRASS,
			center * CFrame.Angles(0, phase + k * 2 * math.pi / count, 0) * CFrame.new(0, 0, -radius),
			Enum.Material.Metal,
			Enum.PartType.Ball
		)
	end
end

-- Turns cog `key` of `model` to `angle` radians about its axle (counterclockwise seen from the axle's tip). Still in
-- low detail and on the server.
function DefenseModel.turnCog(model: Model, key: string, angle: number)
	if not cogsTurn() then
		return
	end
	local top = topOf(model)
	if not top then
		return
	end
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part:GetAttribute("Cog") == key then
			local axle, rest = part:GetAttribute("CogAxle"), part:GetAttribute("CogRest")
			if typeof(axle) == "CFrame" and typeof(rest) == "CFrame" then
				part.CFrame = top * axle * CFrame.Angles(0, angle, 0) * rest
			end
		end
	end
end

-- Makes cog `key` (built with `cog`) a ratchet that clicks `click` of its `teeth` teeth forward (clockwise seen
-- from its axle's tip) per reload; `pawl` (optional) is its pawl, pivoting at `pivot` (world; about its +Y, the
-- cog's axle way), which lifts over each tooth.
local function makeRatchet(
	model: Model,
	top: CFrame,
	key: string,
	teeth: number,
	click: number,
	pawl: Part?,
	pivot: CFrame?
)
	model:SetAttribute(`{key}Teeth`, teeth)
	model:SetAttribute(`{key}Click`, click)
	if pawl and pivot then
		pawl:SetAttribute("Pawl", key)
		pawl:SetAttribute("PawlPivot", top:ToObjectSpace(pivot))
		pawl:SetAttribute("PawlRest", pivot:ToObjectSpace(pawl.CFrame))
	end
end

-- Clicks ratchet cog `key` (makeRatchet) round as a reload runs from `share` 0 to 1: forward only, slow then
-- snapping onto the next tooth, its pawl riding up the tooth and dropping. A share that falls (a shot) only starts
-- the next reload.
function DefenseModel.ratchet(model: Model, key: string, share: number)
	if not cogsTurn() then
		return
	end
	local teeth, click = model:GetAttribute(`{key}Teeth`), model:GetAttribute(`{key}Click`)
	local top = topOf(model)
	if typeof(teeth) ~= "number" or typeof(click) ~= "number" or not top then
		return
	end
	local last, turned = model:GetAttribute(`{key}Share`), model:GetAttribute(`{key}Turned`)
	local total = if typeof(turned) == "number" then turned else 0
	if typeof(last) == "number" and share > last then
		total += share ^ 3 - last ^ 3
		model:SetAttribute(`{key}Turned`, total)
	end
	model:SetAttribute(`{key}Share`, share)
	local teethTurned = total * click
	DefenseModel.turnCog(model, key, -teethTurned * 2 * math.pi / teeth)
	local lift = PAWL_LIFT * math.sin(math.pi * (teethTurned % 1))
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and part:GetAttribute("Pawl") == key then
			local pivot, rest = part:GetAttribute("PawlPivot"), part:GetAttribute("PawlRest")
			if typeof(pivot) == "CFrame" and typeof(rest) == "CFrame" then
				part.CFrame = top * pivot * CFrame.Angles(0, lift, 0) * rest
			end
		end
	end
end

-- Clicks a look's work cog (`gearbox`) round as its strike or shot runs from `share` 0 to 1 (ratchet).
function DefenseModel.workCog(model: Model, share: number)
	local key = model:GetAttribute("WorkCog")
	if typeof(key) == "string" then
		DefenseModel.ratchet(model, key, share)
	end
end

-- A clockwork gearbox, the defenders' shared module (every trap but the ones with a cog of their own): an iron
-- plate `plate` studs square with a brass rivet in each corner, its outer face at `face` (world; +Y out of it), and
-- a GEAR ratchet cog standing off its middle on an iron axle, with an iron hub cap, a pawl riding its top (the
-- face frame's +Z side) on a brass pin, that clicks `click` teeth forward each time the look works
-- (DefenseModel.workCog). `spec` = { teeth, radius, depth, thick, click?, pawlTurn? (radians the pawl sits round
-- the axle from the top), pinBack? (how far the pawl's pin reaches back, if not to the face), noPawl? }; a plate of 0 skips
-- the plate (the cog stands off whatever `face` is on). Call outside `grow` at the grown scale. About teeth + 9 parts.
type CogSpec = {
	teeth: number,
	radius: number,
	depth: number,
	thick: number,
	click: number?,
	pawlTurn: number?,
	pinBack: number?,
	noPawl: boolean?,
}
local GEARBOX_PLATE = 0.12
local GEARBOX_GAP = 0.12 -- from the plate's face to the cog's back
local function gearbox(model: Model, top: CFrame, face: CFrame, spec: CogSpec, plate: number)
	local base = face
	if plate > 0 then
		add(
			model,
			"GearPlate",
			Vector3.new(plate, GEARBOX_PLATE, plate),
			IRON,
			face * CFrame.new(0, -GEARBOX_PLATE / 2, 0),
			Enum.Material.Metal
		)
		local corner = plate / 2 - 0.16
		for _, at in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
			add(
				model,
				"Rivet",
				Vector3.one * 0.2,
				BRASS,
				face * CFrame.new(at * corner),
				Enum.Material.Metal,
				Enum.PartType.Ball
			)
		end
	end
	local out = GEARBOX_GAP + spec.thick / 2
	local axle = base * CFrame.new(0, out, 0)
	cog(model, top, "Work", axle, spec.teeth, spec.radius, spec.depth, spec.thick, GEAR, math.pi / spec.teeth, IRON)
	add(
		model,
		"Axle",
		Vector3.new(out + 0.02, 0.24, 0.24),
		IRON,
		base * CFrame.new(0, (out - 0.02) / 2, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	model:SetAttribute("WorkCog", "Work")
	if spec.noPawl then
		makeRatchet(model, top, "Work", spec.teeth, spec.click or 1)
		return
	end
	local r = spec.radius
	local pawlTurn = CFrame.Angles(0, spec.pawlTurn or 0, 0)
	local pivotAt = pawlTurn * Vector3.new(r, 0, r + 0.2)
	local tipAt = pawlTurn * Vector3.new(0, 0, r - 0.03)
	local pinOut = spec.thick / 2 + 0.12
	local pinBack = spec.pinBack or out
	add(
		model,
		"PawlPin",
		Vector3.new(pinBack + pinOut, 0.18, 0.18),
		BRASS,
		axle * CFrame.new(pivotAt.X, (pinOut - pinBack) / 2, pivotAt.Z) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	local pawl = add(
		model,
		"Pawl",
		Vector3.new(0.16, math.min(0.2, spec.thick - 0.1), (tipAt - pivotAt).Magnitude + 0.08),
		darken(GEAR, 0.3),
		axle * CFrame.lookAt((pivotAt + tipAt) / 2, tipAt, Vector3.yAxis),
		Enum.Material.Metal
	)
	makeRatchet(model, top, "Work", spec.teeth, spec.click or 1, pawl, axle * CFrame.new(pivotAt))
end

-- Brass rivets `size` across, `count` a side, round the edge of a `half`-wide square (half-width along its X and Z)
-- in frame `at` (world; the square in its XZ plane), corners included.
local function squareRivets(model: Model, at: CFrame, halfX: number, halfZ: number, count: number, size: number)
	for k = 0, count - 1 do
		local share = -1 + 2 * k / count
		for _, p in
			{
				Vector3.new(share * halfX, 0, -halfZ),
				Vector3.new(halfX, 0, share * halfZ),
				Vector3.new(-share * halfX, 0, halfZ),
				Vector3.new(-halfX, 0, -share * halfZ),
			}
		do
			add(model, "Rivet", Vector3.one * size, BRASS, at * CFrame.new(p), Enum.Material.Metal, Enum.PartType.Ball)
		end
	end
end

-- Brass rivets `size` across at `points` in frame `at` (world). Returns them.
local function rivetsAt(model: Model, at: CFrame, points: { Vector3 }, size: number): { Part }
	local parts = {}
	for _, p in points do
		table.insert(
			parts,
			add(model, "Rivet", Vector3.one * size, BRASS, at * CFrame.new(p), Enum.Material.Metal, Enum.PartType.Ball)
		)
	end
	return parts
end

-- Clockwork trim for a flat floor look (tiles, pits, plates): a brass cap with a rivet on each corner, `corner`
-- studs out along both axes from the middle, its top at `y` (in `top`'s frame), and a small flat gearbox cog standing
-- on the face `at` (its pawl laid along the face frame's +X). Call outside `grow`, at the grown scale.
local FLOOR_COG = { teeth = 8, radius = 0.5, depth = 0.22, thick = 0.18, pawlTurn = math.atan2(0.7, 0.5) }
local function floorTrim(model: Model, top: CFrame, corner: number, y: number, at: CFrame?)
	for _, c in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		local spot = top * CFrame.new(c * corner + Vector3.new(0, y, 0))
		add(model, "Cap", Vector3.new(0.7, 0.08, 0.7), BRASS, spot * CFrame.new(0, 0.03, 0), Enum.Material.Metal)
		add(
			model,
			"Rivet",
			Vector3.one * 0.24,
			BRASS,
			spot * CFrame.new(0, 0.07, 0),
			Enum.Material.Metal,
			Enum.PartType.Ball
		)
	end
	if at then
		gearbox(model, top, at, FLOOR_COG, 0)
	end
end

-- A riveted brass band round a round slab's edge (`radius`, `height` thick, its middle `y` in `top`'s frame),
-- the slab's top left showing.
local function slabBand(model: Model, top: CFrame, radius: number, height: number, y: number)
	add(
		model,
		"Band",
		Vector3.new(height, 2 * radius, 2 * radius),
		BRASS,
		top * CFrame.new(0, y, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	rivets(model, top * CFrame.new(0, y, 0), radius, 8, math.min(0.22, height + 0.06), math.pi / 8)
end

-- Marks a striker's parts (`moves`) that also turn about `axle` (world; its +Y) `turn` radians per stud out
-- (poseStrike): a cog carried by the strike spins as it goes. Still in low detail.
local function strikeTurns(parts: { Part }, top: CFrame, axle: CFrame, turn: number)
	local axleAt = top:ToObjectSpace(axle)
	for _, part in parts do
		moves(part, top)
		part:SetAttribute("StrikeAxle", axleAt)
		part:SetAttribute("StrikeTurn", turn)
	end
end

-- Poses a striker look's moving parts `out` studs past rest (capped at the look's MaxOut); returns where the
-- strike lands, on the face's normal.
function DefenseModel.poseStrike(model: Model, out: number): Vector3?
	local top = topOf(model)
	if not top then
		return nil
	end
	local maxOut = model:GetAttribute("MaxOut")
	if typeof(maxOut) == "number" then
		out = math.min(out, maxOut)
	end
	local lifted = top * CFrame.new(0, out, 0)
	local spins = cogsTurn()
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local rest, base = part:GetAttribute("Rest"), part:GetAttribute("Base")
		local axle, turn = part:GetAttribute("StrikeAxle"), part:GetAttribute("StrikeTurn")
		if typeof(rest) == "CFrame" and spins and typeof(axle) == "CFrame" and typeof(turn) == "number" then
			part.CFrame = lifted * axle * CFrame.Angles(0, out * turn, 0) * axle:Inverse() * rest
		elseif typeof(rest) == "CFrame" then
			part.CFrame = lifted * rest
		elseif typeof(base) == "number" then
			local tip, at, coil = part:GetAttribute("Tip"), part:GetAttribute("At"), part:GetAttribute("Coil")
			if typeof(tip) ~= "number" or typeof(at) ~= "CFrame" then
				continue
			end
			tip += out
			if typeof(coil) == "number" then
				part.CFrame = top * CFrame.new(0, base + (tip - base) * coil, 0) * at
			else
				part.Size = Vector3.new(part.Size.X, math.max(0.05, tip - base), part.Size.Z)
				part.CFrame = top * CFrame.new(0, (base + tip) / 2, 0) * at
			end
		end
	end
	-- Snare: the rope loop lifts and pulls tight.
	local loopY = model:GetAttribute("LoopY")
	if typeof(loopY) == "number" then
		local share = if typeof(maxOut) == "number" and maxOut > 0 then out / maxOut else 0
		local loopRadius = model:GetAttribute("LoopRadius")
		local radius = (if typeof(loopRadius) == "number" then loopRadius else SNARE_RADIUS)
			* (1 - SNARE_SHRINK * share)
		local length = 2 * math.pi * radius / SNARE_SEGMENTS * 1.15
		for k = 1, SNARE_SEGMENTS do
			local segment = model:FindFirstChild(`Loop{k}`)
			if segment and segment:IsA("BasePart") then
				segment.Size = Vector3.new(segment.Size.X, segment.Size.Y, length)
				segment.CFrame = top
					* CFrame.new(0, loopY + out, 0)
					* CFrame.Angles(0, k * 2 * math.pi / SNARE_SEGMENTS, 0)
					* CFrame.new(radius, 0, 0)
			end
		end
	end
	return lifted.Position
end

-- Poses an Iron Claw's moving parts: its Head pushed `extend` studs past rest, the jaws `grip` of the way shut
-- (0 = open). Moves them locally from the Body's current frame; the Arm stretches from inside the housing.
function DefenseModel.poseClaw(model: Model, extend: number, grip: number)
	local top = topOf(model)
	local arm, head = model:FindFirstChild("Arm"), model:FindFirstChild("Head")
	if not top or not arm or not head or not arm:IsA("BasePart") or not head:IsA("BasePart") then
		return
	end
	local headY = CLAW_HEAD_Y + extend
	local armBase = CLAW_HOUSING.X / 2
	arm.Size = Vector3.new(0.6, headY - armBase, 0.6)
	arm.CFrame = top * CFrame.new(0, (armBase + headY) / 2, 0)
	head.CFrame = top * CFrame.new(0, headY, 0)
	local tilt = CLAW_OPEN + (CLAW_SHUT - CLAW_OPEN) * grip
	for k = 1, CLAW_JAWS do
		local jaw, tip = model:FindFirstChild(`Jaw{k}`), model:FindFirstChild(`Tip{k}`)
		if jaw and tip and jaw:IsA("BasePart") and tip:IsA("BasePart") then
			-- Each jaw's hinge faces out along -Z, turned a third of the way round per jaw; tilting out is about X.
			local hinge = head.CFrame
				* CFrame.Angles(0, k * 2 * math.pi / CLAW_JAWS, 0)
				* CFrame.new(0, CLAW_HINGE.Y, -CLAW_HINGE.Z)
				* CFrame.Angles(-tilt, 0, 0)
			jaw.CFrame = hinge * CFrame.new(0, CLAW_JAW.Y / 2, 0)
			tip.CFrame = hinge
				* CFrame.new(0, CLAW_JAW.Y - CLAW_TIP.Z / 2, 0)
				* CFrame.Angles(CLAW_BEND, 0, 0)
				* CFrame.new(0, CLAW_TIP.Y / 2, 0)
		end
	end
end

-- A function that turns a Thornwheel's thorns to `angle` radians round its axle; nil until they have streamed in.
function DefenseModel.spinner(model: Model): ((angle: number) -> ())?
	local top = topOf(model)
	if not top then
		return nil
	end
	local center = top * WHEEL_TURN * CFrame.new(0, WHEEL_CENTER, 0)
	local parts: { BasePart } = {}
	local rests: { CFrame } = {}
	for _, part in model:GetChildren() do
		local rest = part:GetAttribute("SpinRest")
		if part:IsA("BasePart") and typeof(rest) == "CFrame" then
			table.insert(parts, part)
			table.insert(rests, rest)
		end
	end
	-- All or none: the model's parts can replicate over several frames, and a spinner built early turns only some.
	if #parts < WHEEL_THORNS * 2 then
		return nil
	end
	local frames: { CFrame } = table.create(#parts)
	return function(angle: number)
		local turned = center * CFrame.Angles(angle, 0, 0)
		for i, rest in rests do
			frames[i] = turned * rest
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Sets a Swinging Log's rope so the log's bottom hangs just over the floor of `zone`; returns the angle it rests
-- swung back at (to the zone's edge).
function DefenseModel.fitSwing(model: Model, zone: Types.Zone): number
	local body, log = model.PrimaryPart, model:FindFirstChild("Log")
	if not body or not log or not log:IsA("BasePart") then
		return 0
	end
	local radius = log.Size.Y / 2
	local length = math.max(SWING_MIN + radius, zone.size.Y - body.Size.Y - radius - SWING_CLEARANCE)
	model:SetAttribute("SwingLength", length)
	return math.min(SWING_MAX_ANGLE, math.asin(math.clamp(zone.size.X / 2 / length, 0, 1)))
end

-- Swings a Swinging Log `angle` radians about the face's right axis (positive = back, against its facing);
-- returns the log's middle.
function DefenseModel.poseSwing(model: Model, angle: number): Vector3?
	local top = topOf(model)
	local length = model:GetAttribute("SwingLength")
	if not top or typeof(length) ~= "number" then
		return nil
	end
	local swung = top * CFrame.Angles(angle, 0, 0)
	local hung = swung * CFrame.new(0, length, 0)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			local rest, ropeX = part:GetAttribute("SwingRest"), part:GetAttribute("RopeX")
			local axle = part:GetAttribute("SwingAxle")
			if typeof(rest) == "CFrame" then
				part.CFrame = hung * rest
			elseif typeof(axle) == "CFrame" then
				part.CFrame = swung * axle
			elseif typeof(ropeX) == "number" then
				part.Size = Vector3.new(ROPE_WIDTH, length, ROPE_WIDTH)
				part.CFrame = swung * CFrame.new(ropeX, length / 2, 0)
			end
		end
	end
	return hung.Position
end

-- Opens a head's lower jaw `open` of the way (0 = shut).
function DefenseModel.poseMouth(model: Model, open: number)
	local top = topOf(model)
	local hinge = model:GetAttribute("Hinge")
	if not top or typeof(hinge) ~= "CFrame" then
		return
	end
	local turned = top * hinge * CFrame.Angles(-JAW_OPEN * open, 0, 0)
	for _, part in model:GetChildren() do
		local rest = part:GetAttribute("Hinged")
		if part:IsA("BasePart") and typeof(rest) == "CFrame" then
			part.CFrame = turned * rest
		end
	end
end

-- Hides a shot's bolt or cannonball while it's not `loaded`. Only undoes its own hiding (1), so a camera fade
-- (ViewGhost, under 1) isn't reset every pose.
local function showLoaded(part: BasePart, loaded: boolean)
	if not loaded then
		part.LocalTransparencyModifier = 1
	elseif part.LocalTransparencyModifier >= 1 then
		part.LocalTransparencyModifier = 0
	end
end

-- Turns a tower's crossbow to face `target` (or keeps its last facing when nil) and poses its string: `draw` 1 =
-- cocked with a bolt loaded, 0 = just shot; `kick` pushes the bow (not its AimMount) back that many studs (recoil).
-- Clockwork: its AimCog pinion turns with the turret, its DrawCog ratchet clicks round as it recocks. Returns its
-- Muzzle's position.
function DefenseModel.poseAim(model: Model, target: Vector3?, draw: number, kick: number?): Vector3?
	local top = topOf(model)
	if not top then
		return nil
	end
	local yaw = model:GetAttribute("Yaw")
	if target then
		local at = top:PointToObjectSpace(target)
		if at.X * at.X + at.Z * at.Z > 0.01 then
			yaw = math.atan2(-at.X, -at.Z)
			model:SetAttribute("Yaw", yaw)
		end
	end
	local angle = if typeof(yaw) == "number" then yaw else 0
	local mount = top * CFrame.Angles(0, angle, 0)
	local turned = mount * CFrame.new(0, 0, kick or 0)
	local drive, ratio = model:GetAttribute("AimCog"), model:GetAttribute("AimCogRatio")
	if typeof(drive) == "string" and typeof(ratio) == "number" then
		DefenseModel.turnCog(model, drive, -angle * ratio)
	end
	local drawCog = model:GetAttribute("DrawCog")
	if typeof(drawCog) == "string" then
		DefenseModel.ratchet(model, drawCog, draw)
	end
	local latch = model:GetAttribute("Latch")
	local tipL, tipR = model:GetAttribute("TipL"), model:GetAttribute("TipR")
	local nock = if typeof(latch) == "Vector3"
			and typeof(tipL) == "Vector3"
			and typeof(tipR) == "Vector3"
		then ((tipL + tipR) / 2):Lerp(latch, draw)
		else nil
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		local rest, tip = part:GetAttribute("AimRest"), part:GetAttribute("StringTip")
		if typeof(rest) == "CFrame" then
			part.CFrame = (if part:GetAttribute("AimMount") then mount else turned) * rest
		elseif typeof(tip) == "Vector3" and nock then
			local length = math.max(0.05, (nock - tip).Magnitude)
			part.Size = Vector3.new(part.Size.X, part.Size.Y, length)
			part.CFrame = turned * CFrame.lookAt(tip, nock) * CFrame.new(0, 0, -length / 2)
		end
		if part.Name == "Bolt" then
			showLoaded(part, draw >= 1)
		end
	end
	local muzzle = model:FindFirstChild("Muzzle")
	return if muzzle and muzzle:IsA("BasePart") then muzzle.Position else nil
end

-- An Iron Claw: a dark iron plate on the wall with brass rivets, a housing with a brass collar, and the moving
-- Arm, Head and jaws (poseClaw), resting open. The plate fills the body, so tier pips sit on it.
local CLAW_GEARBOX = { teeth = 8, radius = 0.7, depth = 0.25, thick = 0.22 }
local function buildClaw(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local iron = darken(stats.color, 0.35)
	local steel = stats.color:Lerp(Color3.new(1, 1, 1), 0.25)
	add(model, "Plate", Vector3.new(size.X - 0.3, size.Y, size.Z - 0.3), iron, top * CFrame.new(0, -size.Y / 2, 0))
	local corner = size.X / 2 - 0.9
	for _, at in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		add(model, "Rivet", Vector3.one * 0.6, BRASS, top * CFrame.new(at * corner), nil, Enum.PartType.Ball)
	end
	add(
		model,
		"Housing",
		CLAW_HOUSING,
		stats.color,
		top * CFrame.new(0, CLAW_HOUSING.X / 2 - 0.05, 0) * VERTICAL,
		nil,
		Enum.PartType.Cylinder
	)
	add(
		model,
		"Collar",
		Vector3.new(0.3, CLAW_HOUSING.Y + 0.3, CLAW_HOUSING.Z + 0.3),
		BRASS,
		top * CFrame.new(0, CLAW_HOUSING.X - 0.12, 0) * VERTICAL,
		nil,
		Enum.PartType.Cylinder
	)
	-- Clockwork: rivets round the collar and a gearbox on the plate.
	rivets(model, top * CFrame.new(0, CLAW_HOUSING.X - 0.12, 0), (CLAW_HOUSING.Y + 0.3) / 2, 8, 0.24, 0)
	gearbox(model, top, top * CFrame.new(-2.5, 0.1, 0), CLAW_GEARBOX, 1.6)
	add(model, "Arm", Vector3.one, steel, top)
	add(model, "Head", Vector3.one * CLAW_HEAD, iron, top, nil, Enum.PartType.Ball)
	for k = 1, CLAW_JAWS do
		add(model, `Jaw{k}`, CLAW_JAW, steel, top)
		add(model, `Tip{k}`, CLAW_TIP, BRASS, top)
	end
	DefenseModel.poseClaw(model, 0, 0)
end

-- A thorny hedge: a leafy core a little inside the body, leaf tufts on top and pale thorns poking out of every
-- side. Everything stays inside the body, so hedges in a line never touch, and thorns sit at uneven spots and
-- tilts, so no faces line up.
local HEDGE_COG = { teeth = 8, radius = 0.42, depth = 0.2, thick = 0.16 }
local function buildHedge(model: Model, stats: Types.DefenseStats, cframe: CFrame, size: Vector3)
	local half, inset = size.X / 2, 0.4
	add(
		model,
		"Leaves",
		Vector3.new(size.X - 2 * inset, size.Y - 0.6, size.Z - 2 * inset),
		stats.color,
		cframe * CFrame.new(0, -0.3, 0),
		Enum.Material.Grass
	)
	local tuft = size.X * 0.5
	local top = size.Y / 2 - tuft / 2
	for k, at in { Vector3.new(-0.7, -0.05, -0.6), Vector3.new(0.8, -0.2, 0.1), Vector3.new(0, -0.12, 0.75) } do
		add(
			model,
			"Tuft",
			Vector3.one * tuft,
			stats.color:Lerp(Color3.new(1, 1, 1), 0.06 * k),
			cframe * CFrame.new(at.X * size.X / 4, top + at.Y, at.Z * size.X / 4),
			Enum.Material.Grass,
			Enum.PartType.Ball
		)
	end
	local thornLength = 0.8
	local rows = { { -0.3, -1.1, 0.3 }, { 0, -0.4, 0.9 }, { 0.25, -1, 0.5 } }
	for face = 0, 3 do
		local turn = cframe * CFrame.Angles(0, face * math.pi / 2, 0)
		for r, row in rows do
			for c = 2, 3 do
				add(
					model,
					"Thorn",
					Vector3.new(0.14, 0.14, thornLength),
					Color3.fromRGB(225, 205, 160),
					turn
						* CFrame.new(row[c] * size.X / 4, row[1] * size.Y, half - 0.04 - thornLength / 2)
						* CFrame.Angles(0.12 * (r - 2), 0.15 * (c * 2 - 5), 0),
					Enum.Material.Wood
				)
			end
		end
	end
	-- Clockwork: a riveted brass planter band round its foot and a cog on its front that clicks a tooth each time
	-- its thorns prick; all inside the body.
	local bandHeight = 0.5
	local band = Vector3.new(size.X - 2 * inset + 0.08, bandHeight, size.Z - 2 * inset + 0.08)
	local bandY = -size.Y / 2 + 0.02 + bandHeight / 2
	add(model, "Band", band, BRASS, cframe * CFrame.new(0, bandY, 0), Enum.Material.Metal)
	local bandHalf = band.X / 2
	for face = 0, 3 do
		rivetsAt(model, cframe * CFrame.Angles(0, face * math.pi / 2, 0), {
			Vector3.new(-bandHalf / 2, bandY, bandHalf),
			Vector3.new(bandHalf / 2, bandY, bandHalf),
		}, 0.2)
	end
	gearbox(
		model,
		cframe * CFrame.new(0, size.Y / 2, 0),
		cframe * CFrame.new(-0.7, bandY + 0.15, -bandHalf) * CFrame.Angles(-math.pi / 2, 0, 0),
		HEDGE_COG,
		0
	)
end

-- A wooden crate, the same from every side (blocking has no direction): a plank core inside the body, dark corner
-- posts, a rim round the top and a diagonal brace across each face. Each layer sits a little inside the one over
-- it (posts, then rims, then braces, then planks).
local function buildCrate(model: Model, stats: Types.DefenseStats, cframe: CFrame, size: Vector3)
	local dark = darken(stats.color, 0.35)
	local post, half = 0.6, size.X / 2
	add(
		model,
		"Plank",
		size - Vector3.new(0.3, 0.15, 0.3),
		stats.color,
		cframe * CFrame.new(0, -0.075, 0),
		Enum.Material.WoodPlanks
	)
	for _, corner in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		add(
			model,
			"Post",
			Vector3.new(post, size.Y, post),
			dark,
			cframe * CFrame.new(corner * (half - post / 2)),
			Enum.Material.Wood
		)
	end
	local braceLength = math.sqrt((size.X - 2 * post) ^ 2 + (size.Y - post) ^ 2) - post
	local braceAngle = math.atan2(size.Y - post, size.X - 2 * post)
	for face = 0, 3 do
		local turn = cframe * CFrame.Angles(0, face * math.pi / 2, 0)
		add(
			model,
			"Rim",
			Vector3.new(size.X - 2 * post + 0.1, post, 0.4),
			dark,
			turn * CFrame.new(0, size.Y / 2 - post / 2 - 0.04, half - 0.24),
			Enum.Material.Wood
		)
		add(
			model,
			"Brace",
			Vector3.new(braceLength, post * 0.7, 0.3),
			dark,
			turn * CFrame.new(0, -post / 2, half - 0.23) * CFrame.Angles(0, 0, braceAngle),
			Enum.Material.Wood
		)
		-- Clockwork: a brass rivet where the brace crosses the face's middle, and a brass cap on each post.
		add(
			model,
			"Rivet",
			Vector3.one * 0.3,
			BRASS,
			turn * CFrame.new(0, -post / 2, half - 0.08),
			Enum.Material.Metal,
			Enum.PartType.Ball
		)
	end
	for _, corner in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		add(
			model,
			"PostCap",
			Vector3.new(post - 0.06, 0.1, post - 0.06),
			BRASS,
			cframe * CFrame.new(corner * (half - post / 2) + Vector3.new(0, size.Y / 2 - 0.04, 0)),
			Enum.Material.Metal
		)
	end
end

-- Stone Wall (a Wall mount): a cobbled block under a slate cap, its sides flush with the body's (they are its wall
-- grids, BuildRules.mountFaces), so nothing sticks out where wall traps go.
local WALL_CAP = 0.6
local function buildStoneWall(model: Model, stats: Types.DefenseStats, cframe: CFrame, size: Vector3)
	local inset = Vector3.new(0.04, 0, 0.04)
	add(
		model,
		"Stone",
		Vector3.new(size.X, size.Y - WALL_CAP, size.Z) - inset,
		stats.color,
		cframe * CFrame.new(0, -WALL_CAP / 2, 0),
		Enum.Material.Cobblestone
	)
	add(
		model,
		"Cap",
		Vector3.new(size.X, WALL_CAP, size.Z) - inset,
		darken(stats.color, 0.3),
		cframe * CFrame.new(0, size.Y / 2 - WALL_CAP / 2, 0),
		Enum.Material.Slate
	)
	-- Clockwork: riveted brass corner caps on the top, inside its sides (they are wall grids).
	floorTrim(model, cframe * CFrame.new(0, size.Y / 2, 0), size.X / 2 - 0.45, 0, nil)
end

-- Canopy (a Ceiling mount): its body is the plank roof (BuildRules.bodyOf); a rim of beams on top, and four thin
-- posts down to the floor at the corners. Nothing hangs under the roof, where ceiling traps go.
local CANOPY_POST = 0.5
local CANOPY_RIM = Vector3.new(0, 0.35, 0.4) -- height and width of the rim beams
local function buildCanopy(model: Model, stats: Types.DefenseStats, cframe: CFrame, size: Vector3)
	local dark = darken(stats.color, 0.35)
	add(model, "Roof", size - Vector3.one * 0.04, stats.color, cframe, Enum.Material.WoodPlanks)
	local half = size.X / 2
	for side = 0, 1 do
		local turn = cframe * CFrame.Angles(0, side * math.pi / 2, 0)
		-- The second pair runs between the first, a hair lower, so their tops never meet.
		local length = if side == 0 then size.X else size.X - 2 * CANOPY_RIM.Z
		local height = CANOPY_RIM.Y - side * 0.03
		for _, sign in { -1, 1 } do
			add(
				model,
				"Rim",
				Vector3.new(length, height, CANOPY_RIM.Z),
				dark,
				-- Its bottom a hundredth into the roof.
				turn * CFrame.new(0, size.Y / 2 - 0.03 + height / 2, sign * (half - CANOPY_RIM.Z / 2)),
				Enum.Material.Wood
			)
		end
	end
	local drop = stats.height - size.Y
	for _, corner in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		-- Its top a hundredth into the roof; its outer faces a little proud of the roof's.
		local length = drop + 0.03
		add(
			model,
			"Post",
			Vector3.new(CANOPY_POST, length, CANOPY_POST),
			dark,
			cframe * CFrame.new(corner * (half - CANOPY_POST / 2)) * CFrame.new(0, -size.Y / 2 + 0.03 - length / 2, 0),
			Enum.Material.Wood
		)
		-- Clockwork: a brass collar round each post at hand height and a rivet on each rim corner.
		add(
			model,
			"Collar",
			Vector3.new(CANOPY_POST + 0.08, 0.3, CANOPY_POST + 0.08),
			BRASS,
			cframe * CFrame.new(corner * (half - CANOPY_POST / 2)) * CFrame.new(0, -size.Y / 2 - drop + 1.2, 0),
			Enum.Material.Metal
		)
		add(
			model,
			"Rivet",
			Vector3.one * 0.26,
			BRASS,
			cframe * CFrame.new(corner * (half - CANOPY_RIM.Z / 2)) * CFrame.new(0, size.Y / 2 + CANOPY_RIM.Y - 0.03, 0),
			Enum.Material.Metal,
			Enum.PartType.Ball
		)
	end
end

-- A padded plate on four coil springs over a plank base; the Pad, its brass corner caps and badge hop out
-- (poseStrike) and the springs stretch after it.
local SPRING_COG_TURN = 0.8 -- radians a stud the pad pops
local function buildSpringPad(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	add(
		model,
		"Base",
		Vector3.new(w - 0.3, 0.15, w - 0.3),
		DARK_WOOD,
		top * CFrame.new(0, -h + 0.075, 0),
		Enum.Material.WoodPlanks
	)
	local padWidth = w - 0.6
	moves(add(model, "Pad", Vector3.new(padWidth, 0.2, padWidth), stats.color, top * CFrame.new(0, -0.1, 0)), top)
	moves(
		add(
			model,
			"Badge",
			Vector3.new(0.24, 1.6, 1.6),
			BRASS,
			top * CFrame.new(0, -0.1, 0) * VERTICAL,
			nil,
			Enum.PartType.Cylinder
		),
		top
	)
	-- Clockwork: a cog round the badge that spins as the pad pops, and a rivet mid each edge.
	strikeTurns(
		cog(model, top, nil, top * CFrame.new(0, 0.04, 0), 10, 1.15, 0.3, 0.2, GEAR, 0, IRON),
		top,
		top,
		SPRING_COG_TURN
	)
	local edge = padWidth / 2 - 0.3
	for _, p in
		rivetsAt(model, top, {
			Vector3.new(0, 0, -edge),
			Vector3.new(0, 0, edge),
			Vector3.new(-edge, 0, 0),
			Vector3.new(edge, 0, 0),
		}, 0.3)
	do
		moves(p, top)
	end
	local capAt = padWidth / 2 - 0.3
	local springAt = w / 2 - 1.6
	local baseTop, padBottom = -h + 0.15, -0.2
	for _, corner in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		moves(
			add(
				model,
				"Cap",
				Vector3.new(0.7, 0.24, 0.7),
				BRASS,
				top * CFrame.new(corner * capAt + Vector3.new(0, -0.1, 0))
			),
			top
		)
		local at = CFrame.new(corner * springAt)
		stretches(add(model, "Rod", Vector3.new(0.2, 0.2, 0.2), IRON, top), baseTop - 0.02, padBottom + 0.02, at)
		for k, share in { 0.25, 0.5, 0.75 } do
			local coil = add(
				model,
				`Coil{k}`,
				Vector3.new(0.06, 0.9, 0.9),
				Color3.fromRGB(200, 200, 210),
				top,
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			)
			stretches(coil, baseTop, padBottom, at * VERTICAL, share)
		end
	end
end

-- A stone tile with five dark holes; spikes poke their tips out of them and shoot up (poseStrike). The shafts
-- run down into the floor, so they never show their ends.
local function buildSpikes(
	model: Model,
	stats: Types.DefenseStats,
	top: CFrame,
	size: Vector3,
	tint: number,
	tipColor: Color3,
	shaftColor: Color3,
	material: Enum.Material
)
	local w, h = size.X, size.Y
	local tileTop = -0.12
	add(
		model,
		"Tile",
		Vector3.new(w - 0.2, h + tileTop, w - 0.2),
		STONE:Lerp(stats.color, tint),
		top * CFrame.new(0, (-h + tileTop) / 2, 0),
		Enum.Material.Slate
	)
	local turn = CFrame.Angles(0, math.pi / 4, 0)
	for _, at in { Vector2.zero, Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) } do
		local spot = Vector3.new(at.X * 0.95, 0, at.Y * 0.95)
		add(
			model,
			"Hole",
			Vector3.new(0.55, 0.04, 0.55),
			Color3.fromRGB(30, 30, 35),
			top * CFrame.new(spot + Vector3.new(0, tileTop + 0.01, 0))
		)
		local tipY = tileTop + 0.1 - 0.15
		moves(
			add(
				model,
				"SpikeTip",
				Vector3.new(0.24, 0.3, 0.24),
				tipColor,
				top * CFrame.new(spot + Vector3.new(0, tipY, 0)) * turn,
				material,
				Enum.PartType.Wedge
			),
			top
		)
		moves(
			add(
				model,
				"Spike",
				Vector3.new(0.24, 0.8, 0.24),
				shaftColor,
				top * CFrame.new(spot + Vector3.new(0, tipY - 0.15 - 0.4, 0)) * turn,
				material
			),
			top
		)
	end
	model:SetAttribute("MaxOut", SPIKE_RISE)
	-- Clockwork, at the grown scale: capped corners and a cog by the back edge, clear of the holes.
	local grown = grow
	grow = nil
	local gx = if grown then grown.scale.X else 1
	local edge = (w - 0.2) / 2 * gx
	floorTrim(model, top, edge - 0.45, tileTop, top * CFrame.new(0, tileTop, edge - 0.85))
	grow = grown
end

local function buildSpikeTiles(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	buildSpikes(
		model,
		stats,
		top,
		size,
		0.35,
		Color3.fromRGB(215, 215, 225),
		Color3.fromRGB(180, 180, 190),
		Enum.Material.Metal
	)
end

-- Spike Tiles in a frosted stone with icicles for spikes.
local function buildIcicleTiles(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	buildSpikes(
		model,
		stats,
		top,
		size,
		0.75,
		Color3.fromRGB(225, 245, 255),
		Color3.fromRGB(170, 225, 250),
		Enum.Material.Ice
	)
end

-- A round wooden plate with a brass trigger peg and stakes round its rim, and a rope loop lying on it that lifts
-- and pulls tight (poseStrike).
local SNARE_COG = { teeth = 8, radius = 0.6, depth = 0.24, thick = 0.2 }
local function buildSnare(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	add(
		model,
		"Plate",
		Vector3.new(0.18, w - 0.4, w - 0.4),
		stats.color:Lerp(WOOD, 0.5),
		top * CFrame.new(0, -h + 0.09, 0) * VERTICAL,
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	add(model, "Trigger", Vector3.new(0.35, 0.25, 0.35), BRASS, top * CFrame.new(0, -0.2, 0))
	for k = 1, 4 do
		add(
			model,
			"Stake",
			Vector3.new(0.2, 0.5, 0.2),
			DARK_WOOD,
			top
				* CFrame.Angles(0, (k - 0.5) * math.pi / 2, 0)
				* CFrame.new(0, -0.2, -(w / 2 - 0.45))
				* CFrame.Angles(0.2, 0, 0),
			Enum.Material.Wood
		)
	end
	for k = 1, SNARE_SEGMENTS do
		-- Every other segment a little thicker, so where neighbours overlap their faces never share a plane.
		local thick = if k % 2 == 0 then 0.2 else 0.16
		add(model, `Loop{k}`, Vector3.new(thick, thick, 0.1), ROPE, top, Enum.Material.Fabric)
	end
	-- Clockwork, at the grown scale: rivets round the plate's rim and the trigger set in a cog.
	local grown = grow
	grow = nil
	local gx = if grown then grown.scale.X else 1
	local plateTop = -h + 0.18
	rivets(model, top * CFrame.new(0, plateTop, 0), (w - 0.4) / 2 * gx - 0.25, 8, 0.24, math.pi / 8)
	gearbox(model, top, top * CFrame.new(0, plateTop, 0), SNARE_COG, 0)
	grow = grown
	model:SetAttribute("LoopY", -0.13)
	model:SetAttribute("LoopRadius", SNARE_RADIUS * grownBy())
	model:SetAttribute("MaxOut", SNARE_LIFT)
end

-- A rim of four blocks round the edge of a floor patch, the sides a little lower than the ends.
local function buildRim(model: Model, top: CFrame, size: Vector3, color: Color3, material: Enum.Material)
	local w, h = size.X, size.Y
	for _, side in { -1, 1 } do
		add(
			model,
			"Rim",
			Vector3.new(w - 0.2, h, 0.6),
			color,
			top * CFrame.new(0, -h / 2, side * (w / 2 - 0.4)),
			material
		)
		add(
			model,
			"Rim",
			Vector3.new(0.6, h - 0.04, w - 1.44),
			color,
			top * CFrame.new(side * (w / 2 - 0.4), -h / 2 - 0.02, 0),
			material
		)
	end
end

-- Where a rimmed patch's gearbox cog sits: on the middle of its back rim.
local function rimCog(top: CFrame, size: Vector3): CFrame
	return top * CFrame.new(0, 0, size.X / 2 - 0.6)
end

-- A stone-rimmed pit of glossy black tar with tar bubbles half sunk in it.
local TAR = Color3.fromRGB(32, 27, 24)
local function buildTarPit(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w = size.X
	buildRim(model, top, size, STONE:Lerp(stats.color, 0.15), Enum.Material.Slate)
	local goo = add(
		model,
		"Goo",
		Vector3.new(w - 1.3, 0.12, w - 1.3),
		TAR:Lerp(stats.color, 0.08),
		top * CFrame.new(0, -0.14, 0),
		Enum.Material.SmoothPlastic
	)
	goo.Reflectance = 0.06
	local scale = w / 7.6
	for _, bubble in
		{ { -1.6, 1.2, 0.7 }, { 1.3, -0.9, 0.9 }, { 0.4, 1.9, 0.45 }, { -0.8, -1.7, 0.55 }, { 2.0, 1.4, 0.4 } }
	do
		local ball = add(
			model,
			"Bubble",
			Vector3.one * bubble[3],
			TAR:Lerp(stats.color, 0.15):Lerp(Color3.new(1, 1, 1), 0.08),
			top * CFrame.new(bubble[1] * scale, -0.08, bubble[2] * scale),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
		ball.Reflectance = 0.1
	end
	floorTrim(model, top, w / 2 - 0.4, 0, rimCog(top, size))
end

-- An iron tray of ash heaped with lumps of coal, some glowing.
local function buildHotCoals(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w = size.X
	buildRim(model, top, size, IRON, Enum.Material.Metal)
	local bed = add(
		model,
		"Ash",
		Vector3.new(w - 1.3, 0.1, w - 1.3),
		Color3.fromRGB(70, 60, 55),
		top * CFrame.new(0, -0.17, 0),
		Enum.Material.Slate
	)
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Range = w * 1.3
	light.Brightness = 1.5
	light.Parent = bed
	local gap = (w - 1.8) / 4
	local jitter = { 0.2, -0.25, 0.1, -0.1, 0.3, -0.2, 0.15, -0.3 }
	for i = 0, 3 do
		for j = 0, 3 do
			local k = i * 4 + j
			local color, material = Color3.fromRGB(45, 35, 32), Enum.Material.Slate
			if k % 3 == 0 then
				color, material = GLOW, Enum.Material.Neon
			elseif k % 3 == 1 then
				color, material = stats.color, Enum.Material.Neon
			end
			add(
				model,
				"Coal",
				Vector3.new(0.9 + jitter[k % 8 + 1], 0.35, 0.75 - jitter[(k + 3) % 8 + 1] * 0.5),
				color,
				top
					* CFrame.new(
						(i - 1.5) * gap + jitter[(k + 1) % 8 + 1],
						-0.1,
						(j - 1.5) * gap + jitter[(k + 5) % 8 + 1]
					)
					* CFrame.Angles(0.12 * (k % 2 * 2 - 1), (k * 7 % 10) * 0.3, 0),
				material
			)
		end
	end
	floorTrim(model, top, w / 2 - 0.4, 0, rimCog(top, size))
end

-- A wooden frame of dark soil, overgrown with tilted thorny vines and tufts of leaves.
local function buildBrambleBed(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w = size.X
	local scale = w / 7.6
	buildRim(model, top, size, DARK_WOOD, Enum.Material.Wood)
	add(
		model,
		"Soil",
		Vector3.new(w - 1.3, 0.1, w - 1.3),
		Color3.fromRGB(70, 50, 38),
		top * CFrame.new(0, -0.17, 0),
		Enum.Material.Ground
	)
	local vine, thorn = darken(stats.color, 0.35), Color3.fromRGB(190, 170, 120)
	-- x, z, turn, tilt and length of each vine.
	local vines = {
		{ -1.5, -1.3, 0.4, 0.14, 3.6 },
		{ 1.4, -1.5, 2.1, -0.12, 3.2 },
		{ -1.3, 1.5, 1.2, 0.1, 3.4 },
		{ 1.5, 1.2, 2.8, -0.16, 3.8 },
		{ 0, 0, 0.9, 0.18, 4.2 },
		{ 0.2, -0.3, 2.5, -0.2, 3.9 },
	}
	for i, v in vines do
		local along = top
			* CFrame.new(v[1] * scale, 0.18, v[2] * scale)
			* CFrame.Angles(0, v[3], 0)
			* CFrame.Angles(0, 0, v[4])
		add(
			model,
			"Vine",
			Vector3.new(v[5] * scale, 0.36, 0.36),
			vine,
			along,
			Enum.Material.Wood,
			Enum.PartType.Cylinder
		)
		for k = -1, 1 do
			add(
				model,
				"Thorn",
				Vector3.new(0.12, 0.34, 0.2),
				thorn,
				along * CFrame.new(k * v[5] * scale * 0.3, 0.26, 0) * CFrame.Angles(0, (i + k) * 1.3, 0),
				Enum.Material.Wood,
				Enum.PartType.Wedge
			)
		end
		add(
			model,
			"Leaves",
			Vector3.new(1.3, 0.8, 1.3) * scale,
			stats.color,
			along * CFrame.new(v[5] * scale * 0.5, 0.05, 0),
			Enum.Material.Grass,
			Enum.PartType.Ball
		)
	end
	floorTrim(model, top, w / 2 - 0.4, 0, rimCog(top, size))
end

-- A round slab of stone with a riveted brass band, a ring of glowing glyphs, spokes pointing in, and a dark iron
-- lodestone at its middle on a cog that clicks a tooth a flare.
local RUNE_COG = { teeth = 10, radius = 1.0, depth = 0.25, thick = 0.2, pawlTurn = -math.atan2(1.0, 1.2) }
local function buildLodestoneRune(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	add(
		model,
		"Slab",
		Vector3.new(h, w - 0.4, w - 0.4),
		STONE:Lerp(stats.color, 0.15),
		top * CFrame.new(0, -h / 2, 0) * VERTICAL,
		Enum.Material.Slate,
		Enum.PartType.Cylinder
	)
	local ring = w * 0.36
	for k = 1, 8 do
		add(
			model,
			"Glyph",
			Vector3.new(w * 0.14, 0.08, 0.26),
			stats.color,
			top * CFrame.Angles(0, k * math.pi / 4, 0) * CFrame.new(0, 0.02, -ring),
			Enum.Material.Neon
		)
	end
	for k = 1, 4 do
		add(
			model,
			"Spoke",
			Vector3.new(0.2, 0.06, w * 0.12),
			stats.color,
			top * CFrame.Angles(0, (k - 0.5) * math.pi / 2, 0) * CFrame.new(0, 0.03, -w * 0.21),
			Enum.Material.Neon
		)
	end
	-- Clockwork: a riveted brass band round the slab and a cog round the lodestone's foot, its pawl between spokes.
	slabBand(model, top, (w - 0.4) / 2 + 0.04, h - 0.12, -h / 2)
	gearbox(model, top, top, RUNE_COG, 0)
	local stone = add(
		model,
		"Lodestone",
		Vector3.one * w * 0.24,
		darken(IRON, 0.25),
		top * CFrame.new(0, w * 0.07, 0),
		Enum.Material.Metal,
		Enum.PartType.Ball
	)
	local light = Instance.new("PointLight")
	light.Color = stats.color
	light.Range = w * 1.2
	light.Brightness = 1
	light.Parent = stone
end

-- A dark round plate with a riveted brass band, a ring of glowing glyphs and a glaring eye set in a cog at its middle.
local JINX_COG = { teeth = 12, radius = 1.3, depth = 0.3, thick = 0.2 }
local function buildJinxSigil(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	add(
		model,
		"Plate",
		Vector3.new(h, w - 0.3, w - 0.3),
		darken(stats.color, 0.75),
		top * CFrame.new(0, -h / 2, 0) * VERTICAL,
		Enum.Material.Slate,
		Enum.PartType.Cylinder
	)
	for k = 1, 6 do
		add(
			model,
			"Glyph",
			Vector3.new(w * 0.16, 0.08, 0.22),
			stats.color,
			top * CFrame.Angles(0, k * math.pi / 3, 0) * CFrame.new(0, 0.02, -w * 0.34),
			Enum.Material.Neon
		)
	end
	-- Clockwork: a riveted brass band round the plate, and the eye set in a cog that clicks a tooth a flare.
	slabBand(model, top, (w - 0.3) / 2 + 0.04, h - 0.1, -h / 2)
	local spec = table.clone(JINX_COG)
	spec.radius = w * 0.17
	gearbox(model, top, top * CFrame.new(0, -0.1, 0), spec, 0)
	local eye = add(
		model,
		"Eye",
		Vector3.one * w * 0.18,
		stats.color,
		top * CFrame.new(0, 0.1, 0),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	local light = Instance.new("PointLight")
	light.Color = stats.color
	light.Range = w * 1.5
	light.Brightness = 1
	light.Parent = eye
end

-- A flower in a riveted, brass-banded clay pot: a stem, two leaves and a ring of petals round a glowing heart,
-- sitting on a cog that clicks a tooth a heal. Filling its cell (it read tiny at 1x1).
local FLOWER_COG = { teeth = 12, radius = 0.95, depth = 0.26, thick = 0.18, noPawl = true }
local function buildHealingFlower(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	local foot = top * CFrame.new(0, -h, 0)
	local green = Color3.fromRGB(80, 150, 70)
	local potHeight, potRadius = 1.0, w * 0.27
	add(
		model,
		"Pot",
		Vector3.new(potHeight, 2 * potRadius, 2 * potRadius),
		Color3.fromRGB(170, 95, 60),
		foot * CFrame.new(0, potHeight / 2, 0) * VERTICAL,
		Enum.Material.Slate,
		Enum.PartType.Cylinder
	)
	add(
		model,
		"Band",
		Vector3.new(0.25, 2 * potRadius + 0.08, 2 * potRadius + 0.08),
		BRASS,
		foot * CFrame.new(0, potHeight - 0.2, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	rivets(model, foot * CFrame.new(0, potHeight - 0.2, 0), potRadius + 0.04, 6, 0.2, 0)
	local headY = h - 0.6
	add(
		model,
		"Stem",
		Vector3.new(headY - potHeight + 0.1, 0.24, 0.24),
		green,
		foot * CFrame.new(0, (potHeight - 0.1 + headY) / 2, 0) * VERTICAL,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	for k = -1, 1, 2 do
		add(
			model,
			"Leaf",
			Vector3.new(1.0, 0.1, 0.45),
			green,
			foot * CFrame.new(k * 0.52, 1.55 + k * 0.15, 0) * CFrame.Angles(0, 0, k * 0.5),
			Enum.Material.SmoothPlastic
		)
	end
	local head = foot * CFrame.new(0, headY, 0)
	for k = 1, 6 do
		add(
			model,
			"Petal",
			Vector3.one * 0.75,
			stats.color,
			head * CFrame.Angles(0, k * math.pi / 3, 0) * CFrame.new(0, 0, -0.62),
			Enum.Material.SmoothPlastic,
			Enum.PartType.Ball
		)
	end
	local heart = add(
		model,
		"Heart",
		Vector3.one * 0.75,
		Color3.fromRGB(255, 225, 120),
		head * CFrame.new(0, 0.16, 0),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	local light = Instance.new("PointLight")
	light.Color = stats.color
	light.Range = w * 1.5
	light.Brightness = 0.8
	light.Parent = heart
	gearbox(model, top, head * CFrame.new(0, -0.62, 0), FLOWER_COG, 0)
end

-- A red flag with a cog on it that clicks a tooth a rally, hanging from a crossbar on a pole with brass collars in a
-- riveted, brass-banded stone foot.
local BANNER_COG = { teeth = 8, radius = 0.45, depth = 0.2, thick = 0.14 }
local function buildWarBanner(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	local foot = top * CFrame.new(0, -h, 0)
	local footRadius = w * 0.3
	add(
		model,
		"Foot",
		Vector3.new(0.5, 2 * footRadius, 2 * footRadius),
		STONE,
		foot * CFrame.new(0, 0.25, 0) * VERTICAL,
		Enum.Material.Slate,
		Enum.PartType.Cylinder
	)
	add(
		model,
		"Band",
		Vector3.new(0.22, 2 * footRadius + 0.08, 2 * footRadius + 0.08),
		BRASS,
		foot * CFrame.new(0, 0.25, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	rivets(model, foot * CFrame.new(0, 0.25, 0), footRadius + 0.04, 6, 0.2, 0)
	add(
		model,
		"Pole",
		Vector3.new(h - 0.2, 0.22, 0.22),
		DARK_WOOD,
		foot * CFrame.new(0, 0.1 + (h - 0.2) / 2, 0) * VERTICAL,
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	for _, y in { 0.75, 1.6 } do
		add(
			model,
			"Collar",
			Vector3.new(0.18, 0.34, 0.34),
			BRASS,
			foot * CFrame.new(0, y, 0) * VERTICAL,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
	end
	add(
		model,
		"Crossbar",
		Vector3.new(w * 0.72, 0.14, 0.14),
		DARK_WOOD,
		top * CFrame.new(0, -0.4, 0),
		Enum.Material.Wood
	)
	for _, side in { -1, 1 } do
		add(
			model,
			"Cap",
			Vector3.one * 0.24,
			BRASS,
			top * CFrame.new(side * w * 0.36, -0.4, 0),
			Enum.Material.Metal,
			Enum.PartType.Ball
		)
	end
	local flagY = -0.47 - h * 0.25
	add(
		model,
		"Flag",
		Vector3.new(w * 0.6, h * 0.5, 0.08),
		stats.color,
		top * CFrame.new(0, flagY, -0.17),
		Enum.Material.Fabric
	)
	gearbox(model, top, top * CFrame.new(0, flagY - 0.15, -0.21) * CFrame.Angles(-math.pi / 2, 0, 0), BANNER_COG, 0)
	add(
		model,
		"Finial",
		Vector3.one * 0.36,
		BRASS,
		top * CFrame.new(0, -0.05, 0),
		Enum.Material.Metal,
		Enum.PartType.Ball
	)
end

-- Two posts holding a riveted plank board under a little roof, a wanted poster, a brass coin nailed on and a
-- tally cog.
local BOARD_COG = { teeth = 6, radius = 0.28, depth = 0.15, thick = 0.14, pawlTurn = math.pi }
local function buildBountyBoard(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	for k = -1, 1, 2 do
		add(
			model,
			"Post",
			Vector3.new(0.25, h, 0.25),
			DARK_WOOD,
			top * CFrame.new(k * w * 0.36, -h / 2, 0),
			Enum.Material.Wood
		)
	end
	add(
		model,
		"Board",
		Vector3.new(w * 0.9, h * 0.55, 0.16),
		stats.color,
		top * CFrame.new(0, -h * 0.38, 0),
		Enum.Material.Wood
	)
	add(model, "Roof", Vector3.new(w, 0.14, 0.6), DARK_WOOD, top * CFrame.new(0, -0.02, 0), Enum.Material.Wood)
	add(
		model,
		"Poster",
		Vector3.new(w * 0.42, h * 0.42, 0.04),
		IVORY,
		top * CFrame.new(-w * 0.07, -h * 0.38, -0.11),
		Enum.Material.SmoothPlastic
	)
	add(
		model,
		"Coin",
		Vector3.new(0.06, w * 0.22, w * 0.22),
		BRASS,
		top * CFrame.new(-w * 0.07, -h * 0.36, -0.15) * CFrame.Angles(0, math.pi / 2, 0),
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	-- Clockwork: brass rivets in the board's corners and a tally cog beside the poster that
	-- clicks a tooth each bounty.
	local boardX, boardY = w * 0.45 - 0.2, h * 0.275 - 0.2
	rivetsAt(model, top * CFrame.new(0, -h * 0.38, -0.08), {
		Vector3.new(-boardX, -boardY, 0),
		Vector3.new(boardX, -boardY, 0),
		Vector3.new(-boardX, boardY, 0),
		Vector3.new(boardX, boardY, 0),
	}, 0.2)
	gearbox(
		model,
		top,
		top * CFrame.new(w * 0.235, -h * 0.38 - h * 0.08, -0.08) * CFrame.Angles(-math.pi / 2, 0, 0),
		BOARD_COG,
		0
	)
end

-- A mushroom cottage: a pale stem with a riveted brass band, a door, a lit window and a cog on its side under a
-- tiered red cap.
local HUT_COG = { teeth = 10, radius = 0.75, depth = 0.26, thick = 0.22 }
local function buildGnomeHut(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	local foot = top * CFrame.new(0, -h, 0)
	local cream = Color3.fromRGB(235, 222, 195)
	add(
		model,
		"Stem",
		Vector3.new(h * 0.62, w * 0.56, w * 0.56),
		cream,
		foot * CFrame.new(0, h * 0.31, 0) * VERTICAL,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	add(
		model,
		"Door",
		Vector3.new(w * 0.17, h * 0.3, 0.2),
		Color3.fromRGB(105, 70, 40),
		foot * CFrame.new(0, h * 0.15, -w * 0.27),
		Enum.Material.Wood
	)
	add(
		model,
		"Window",
		Vector3.new(0.18, h * 0.1, w * 0.12),
		Color3.fromRGB(255, 215, 120),
		foot * CFrame.new(w * 0.27, h * 0.38, 0),
		Enum.Material.Neon
	)
	-- Clockwork: a riveted brass band round the stem's foot, a brass door knob and a cog on its side (opposite the
	-- window) that clicks a tooth each time it sends gnomes.
	local stemRadius = w * 0.28
	add(
		model,
		"Band",
		Vector3.new(0.35, 2 * stemRadius + 0.08, 2 * stemRadius + 0.08),
		BRASS,
		foot * CFrame.new(0, 0.3, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	rivets(model, foot * CFrame.new(0, 0.3, 0), stemRadius + 0.04, 8, 0.24, math.pi / 8)
	add(
		model,
		"Knob",
		Vector3.one * 0.22,
		BRASS,
		foot * CFrame.new(w * 0.05, h * 0.15, -w * 0.27 - 0.1),
		Enum.Material.Metal,
		Enum.PartType.Ball
	)
	local spec = table.clone(HUT_COG)
	spec.pinBack = GEARBOX_GAP + spec.thick / 2 + 0.3
	gearbox(model, top, foot * CFrame.new(-stemRadius, h * 0.36, 0) * CFrame.Angles(0, 0, math.pi / 2), spec, 0)
	for index, tier in { { 0.6, 1 }, { 0.76, 0.68 }, { 0.92, 0.34 } } do
		add(
			model,
			`Cap{index}`,
			Vector3.new(h * 0.2, w * tier[2], w * tier[2]),
			stats.color,
			foot * CFrame.new(0, h * tier[1], 0) * VERTICAL,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		)
	end
end

-- A Gnome Hut's roof in its Contract's colour (Config.CONTRACTS), so it shows which gnomes it sends.
function DefenseModel.tintHut(model: Model, color: Color3)
	for index = 1, 3 do
		local cap = model:FindFirstChild(`Cap{index}`, true)
		if cap and cap:IsA("BasePart") then
			cap.Color = color
		end
	end
end

-- A straw man on a post in a riveted iron plate, with a crossbar for arms, a brass belt, a target on its chest and
-- a wind-up key in its back.
local function buildDecoyDummy(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	local foot = top * CFrame.new(0, -h, 0)
	local wood = Color3.fromRGB(110, 78, 48)
	add(
		model,
		"Post",
		Vector3.new(h * 0.75, 0.3, 0.3),
		wood,
		foot * CFrame.new(0, h * 0.375, 0) * VERTICAL,
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	add(
		model,
		"Arms",
		Vector3.new(w * 0.8, 0.22, 0.22),
		wood,
		foot * CFrame.new(0, h * 0.62, 0),
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	add(
		model,
		"Torso",
		Vector3.new(w * 0.34, h * 0.36, w * 0.2),
		stats.color,
		foot * CFrame.new(0, h * 0.56, 0),
		Enum.Material.Fabric
	)
	add(
		model,
		"Target",
		Vector3.new(0.1, w * 0.22, w * 0.22),
		Color3.fromRGB(205, 55, 50),
		foot * CFrame.new(0, h * 0.58, -w * 0.11) * CFrame.Angles(0, math.pi / 2, 0),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	add(
		model,
		"Head",
		Vector3.new(w * 0.24, w * 0.24, w * 0.24),
		stats.color,
		foot * CFrame.new(0, h * 0.86, 0),
		Enum.Material.Fabric,
		Enum.PartType.Ball
	)
	-- Clockwork: a riveted iron foot plate, a brass belt and a wind-up key in its back, its cog and bow turning a
	-- quarter turn each time it taunts (a ratchet of 4).
	add(model, "Plate", Vector3.new(1.6, 0.16, 1.6), IRON, foot * CFrame.new(0, 0.09, 0), Enum.Material.Metal)
	squareRivets(model, foot * CFrame.new(0, 0.17, 0), 0.6, 0.6, 1, 0.2)
	add(
		model,
		"Belt",
		Vector3.new(w * 0.34 + 0.08, 0.3, w * 0.2 + 0.08),
		BRASS,
		foot * CFrame.new(0, h * 0.42, 0),
		Enum.Material.Metal
	)
	-- Its axle out of the back (+Z).
	local back = foot * CFrame.new(0, h * 0.6, w * 0.1) * CFrame.Angles(math.pi / 2, 0, 0)
	local keyParts = cog(model, top, nil, back * CFrame.new(0, 0.2, 0), 6, 0.35, 0.18, 0.16, GEAR, 0)
	table.insert(
		keyParts,
		add(
			model,
			"KeyShaft",
			Vector3.new(0.9, 0.18, 0.18),
			BRASS,
			back * CFrame.new(0, 0.45, 0) * VERTICAL,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
	)
	for _, side in { -1, 1 } do
		table.insert(
			keyParts,
			add(
				model,
				"KeyBow",
				Vector3.new(0.12, 0.6, 0.6),
				BRASS,
				back
					* CFrame.new(side * 0.3, 0.95, 0)
					* CFrame.Angles(0, 0, math.pi / 2)
					* CFrame.Angles(0, math.pi / 2, 0),
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			)
		)
	end
	local axleAt = top:ToObjectSpace(back)
	for _, part in keyParts do
		part:SetAttribute("Cog", "Work")
		part:SetAttribute("CogAxle", axleAt)
		part:SetAttribute("CogRest", back:ToObjectSpace(part.CFrame))
	end
	makeRatchet(model, top, "Work", 4, 1)
	model:SetAttribute("WorkCog", "Work")
end

-- A glowing blue crystal on a cog and two shards growing out of a riveted, brass-banded stone foot.
local CRYSTAL_COG = { teeth = 12, radius = 0.98, depth = 0.24, thick = 0.18, pawlTurn = -math.atan2(0.98, 1.18) }
local function buildManaCrystal(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	local foot = top * CFrame.new(0, -h, 0)
	local footRadius = w * 0.42
	add(
		model,
		"Foot",
		Vector3.new(0.5, 2 * footRadius, 2 * footRadius),
		STONE,
		foot * CFrame.new(0, 0.25, 0) * VERTICAL,
		Enum.Material.Slate,
		Enum.PartType.Cylinder
	)
	-- Clockwork: a riveted brass band round the foot and a cog round the crystal's root that clicks a tooth a pulse.
	add(
		model,
		"Band",
		Vector3.new(0.22, 2 * footRadius + 0.08, 2 * footRadius + 0.08),
		BRASS,
		foot * CFrame.new(0, 0.25, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	rivets(model, foot * CFrame.new(0, 0.25, 0), footRadius + 0.04, 6, 0.2, 0)
	gearbox(model, top, foot * CFrame.new(0, 0.5, 0), CRYSTAL_COG, 0)
	local crystal = add(
		model,
		"Crystal",
		Vector3.new(w * 0.26, h * 0.7, w * 0.26),
		stats.color,
		foot * CFrame.new(0, 0.4 + h * 0.35, 0) * CFrame.Angles(0, math.pi / 4, 0.06),
		Enum.Material.Neon
	)
	add(
		model,
		"Shard",
		Vector3.new(w * 0.13, h * 0.38, w * 0.13),
		stats.color,
		foot * CFrame.new(w * 0.33, 0.62, 0.06) * CFrame.Angles(0.1, 0.5, -0.45),
		Enum.Material.Neon
	)
	add(
		model,
		"Shard",
		Vector3.new(w * 0.11, h * 0.3, w * 0.11),
		stats.color,
		foot * CFrame.new(-w * 0.32, 0.58, -0.08) * CFrame.Angles(-0.15, 1.1, 0.5),
		Enum.Material.Neon
	)
	local light = Instance.new("PointLight")
	light.Color = stats.color
	light.Range = w * 2
	light.Brightness = 1.2
	light.Parent = crystal
end

-- A dark thunderhead: slate puffs heaped toward the ceiling over a charcoal belly toward the floor, with a
-- little neon lightning bolt hanging under it and a Flash light inside (off; the client flickers it).
local CLOUD_COG = { teeth = 8, radius = 0.55, depth = 0.24, thick = 0.2, pawlTurn = math.pi }
local function buildRainCloud(model: Model, _stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local scale = size.X / 3.6
	local slate = Color3.fromRGB(92, 98, 116)
	local dark = Color3.fromRGB(62, 66, 82)
	local belly = Color3.fromRGB(42, 44, 56)
	local h = size.Y
	local puffs: { { at: Vector3, size: number, color: Color3 } } = {
		{ at = Vector3.new(0, -0.6, 0), size = 1.6, color = slate },
		{ at = Vector3.new(-1, -0.62, 0.2), size = 1.15, color = dark },
		{ at = Vector3.new(1, -0.66, -0.15), size = 1.2, color = slate },
		{ at = Vector3.new(0.2, -0.62, 1), size = 1.05, color = dark },
		{ at = Vector3.new(-0.25, -0.6, -1), size = 1.1, color = slate },
		{ at = Vector3.new(0.35, -0.9, -0.2), size = 1.25, color = slate },
		{ at = Vector3.new(-0.5, -0.32, -0.3), size = 0.97, color = belly },
		{ at = Vector3.new(0.5, -0.3, 0.35), size = 0.92, color = belly },
		{ at = Vector3.new(0.1, -0.26, -0.05), size = 1.02, color = belly },
	}
	for _, puff in puffs do
		add(
			model,
			"Puff",
			Vector3.one * puff.size * scale,
			puff.color,
			top * CFrame.new(puff.at.X * scale, puff.at.Y * h / 1.5, puff.at.Z * scale),
			nil,
			Enum.PartType.Ball
		)
	end
	-- The hanging bolt: three thin neon slabs zigzagging out from inside the belly.
	local zig =
		{ Vector3.new(0.05, 0, 0), Vector3.new(0.3, 0.45, 0), Vector3.new(-0.1, 0.75, 0), Vector3.new(0.15, 1.15, 0) }
	for i = 1, #zig - 1 do
		local a = top * CFrame.new((zig[i] + Vector3.new(0, 0.1 * h, 0)) * scale)
		local b = top * CFrame.new((zig[i + 1] + Vector3.new(0, 0.1 * h, 0)) * scale)
		local length = (b.Position - a.Position).Magnitude + 0.08 * scale
		add(
			model,
			"Spark",
			Vector3.new(0.12 + i * 0.01, 0.12 + i * 0.01, length) * Vector3.new(scale, scale, 1),
			Color3.fromRGB(255, 240, 120),
			CFrame.lookAt(a.Position:Lerp(b.Position, 0.5), b.Position, top.ZVector),
			Enum.Material.Neon
		)
	end
	local light = Instance.new("PointLight")
	light.Name = "Flash"
	light.Color = Color3.fromRGB(220, 230, 255)
	-- Capped so the 2x2 cloud's flash lights no wider than about the old 1x1's (its flashing isn't liked).
	light.Range = 14 * math.min(scale, 1.4)
	light.Enabled = false
	local glow = add(model, "Glow", Vector3.one * 0.2, belly, top * CFrame.new(0, -0.3 * h / 1.5, 0))
	glow.Transparency = 1
	light.Parent = glow
	-- Clockwork: a brass pipe out of its belly with a valve cog on it that clicks a tooth a shower.
	local pipeX, pipeTop, pipeEnd = -0.75 * scale, -0.25 * h, 0.3 * h
	add(
		model,
		"Pipe",
		Vector3.new(pipeEnd - pipeTop, 0.3, 0.3),
		BRASS,
		top * CFrame.new(pipeX, (pipeTop + pipeEnd) / 2, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	gearbox(model, top, top * CFrame.new(pipeX, pipeEnd - 0.2, -0.15) * CFrame.Angles(-math.pi / 2, 0, 0), CLOUD_COG, 0)
end

-- An iron mount on the ceiling with chains down to a banded stone block, whose studded face drops to the floor
-- (poseStrike) while the chains pay out.
local CRUSHER_COG_TURN = 0.7 -- radians a stud the stone drops
local function buildStoneCrusher(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	add(
		model,
		"Mount",
		Vector3.new(w - 0.6, 0.25, w - 0.6),
		IRON,
		top * CFrame.new(0, -h + 0.125, 0),
		Enum.Material.Metal
	)
	local stone = w - 1
	moves(
		add(
			model,
			"Stone",
			Vector3.new(stone, 1.2, stone),
			STONE:Lerp(stats.color, 0.3),
			top * CFrame.new(0, -0.6, 0),
			Enum.Material.Slate
		),
		top
	)
	for _, y in { -0.3, -0.9 } do
		moves(
			add(
				model,
				"Band",
				Vector3.new(stone + 0.1, 0.25, stone + 0.1),
				IRON,
				top * CFrame.new(0, y, 0),
				Enum.Material.Metal
			),
			top
		)
	end
	-- Clockwork: a cog off the stone's front and back that spins as it drops, rivets round the mount.
	for _, side in { -1, 1 } do
		local thick = 0.24
		local axle = top
			* CFrame.new(0, -0.6, side * (stone / 2 + 0.05 + 0.02 + thick / 2))
			* CFrame.Angles(side * math.pi / 2, 0, 0)
		strikeTurns(cog(model, top, nil, axle, 8, 0.45, 0.28, thick, GEAR, 0, IRON), top, axle, CRUSHER_COG_TURN)
	end
	squareRivets(model, top * CFrame.new(0, -h + 0.25, 0), (w - 0.6) / 2 - 0.25, (w - 0.6) / 2 - 0.25, 3, 0.24)
	local corner = stone / 2 - 1.2
	for _, at in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		moves(
			add(
				model,
				"Stud",
				Vector3.one * 0.6,
				BRASS,
				top * CFrame.new(at * corner + Vector3.new(0, -0.05, 0)),
				Enum.Material.Metal,
				Enum.PartType.Ball
			),
			top
		)
		stretches(
			add(model, "Chain", Vector3.new(0.25, 0.25, 0.25), darken(IRON, 0.3), top, Enum.Material.Metal),
			-h + 0.23,
			-1.18,
			CFrame.new(at * (corner + 0.4))
		)
	end
end

-- A round iron pot on three stubby legs, a riveted brass lip round its mouth with glowing lava in it and a glowing
-- seam round its belly, hung by three chains from a riveted ceiling plate, a spout between its legs toward the floor
-- that drips lava, and a trunnion cog on its side that clicks a tooth a drip. Built at its grown scale (balls stay
-- round), in studs for a 2x2 footprint scaled by `u`.
local CAULDRON_COG = { teeth = 8, radius = 0.45, depth = 0.22, thick = 0.2, pinBack = 0.6 }
local function buildLavaCauldron(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local grown = grow
	grow = nil
	local gx, gy = if grown then grown.scale.X else 1, if grown then grown.scale.Y else 1
	local u = size.X * gx / 7.6
	local ceiling = -size.Y * gy
	local function at(x: number, y: number, z: number): CFrame
		return top * CFrame.new(x * u, ceiling + y * u, z * u)
	end
	local pot = darken(stats.color, 0.75)
	add(model, "Mount", Vector3.new(3.6, 0.25, 3.6) * u, IRON, at(0, 0.125, 0), Enum.Material.Metal)
	squareRivets(model, at(0, 0.25, 0), 1.5 * u, 1.5 * u, 2, 0.24 * u)
	local center = 1.7 -- the pot's middle, down from the ceiling
	local radius = 1.4
	local lip = center - 1.1
	for k = 1, 3 do
		local turn = CFrame.Angles(0, k * 2 * math.pi / 3 + math.pi / 3, 0)
		add(
			model,
			"Chain",
			Vector3.new(0.15, lip - 0.25 + 0.05, 0.15) * u,
			darken(IRON, 0.3),
			at(0, (0.25 + lip) / 2, 0) * turn * CFrame.new(0, 0, -1.25 * u),
			Enum.Material.Metal
		)
	end
	add(model, "Pot", Vector3.one * 2 * radius * u, pot, at(0, center, 0), Enum.Material.Metal, Enum.PartType.Ball)
	add(
		model,
		"Rim",
		Vector3.new(0.3, 2.6, 2.6) * u,
		BRASS,
		at(0, lip, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	rivets(model, at(0, lip, 0), 1.3 * u, 6, 0.22 * u, 0)
	local lava = add(
		model,
		"Lava",
		Vector3.new(0.06, 2.2, 2.2) * u,
		GLOW,
		at(0, lip - 0.15 - 0.02, 0) * VERTICAL,
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	add(
		model,
		"Seam",
		Vector3.new(0.12, 2 * radius + 0.05, 2 * radius + 0.05) * u,
		GLOW,
		at(0, center, 0) * VERTICAL,
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	for k = 1, 3 do
		local turn = CFrame.Angles(0, k * 2 * math.pi / 3, 0)
		add(
			model,
			"Leg",
			Vector3.new(0.4, 0.7, 0.4) * u,
			pot,
			at(0, center + 1.3, 0) * turn * CFrame.new(0, 0, -0.95 * u) * CFrame.Angles(-0.3, 0, 0),
			Enum.Material.Metal
		)
	end
	add(
		model,
		"Spout",
		Vector3.new(0.35, 0.6, 0.6) * u,
		pot,
		at(0, center + radius + 0.07, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	add(
		model,
		"Drip",
		Vector3.one * 0.4 * u,
		GLOW,
		at(0, center + radius + 0.45, 0),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	local light = Instance.new("PointLight")
	light.Color = GLOW
	light.Range = 10 * u
	light.Brightness = 1.2
	light.Parent = lava
	-- The trunnion cog on its +X side, above the seam, its axle into the pot.
	local side = center - 0.5
	local surface = math.sqrt(radius ^ 2 - 0.5 ^ 2)
	local spec = table.clone(CAULDRON_COG)
	for _, key in { "radius", "depth", "thick", "pinBack" } do
		spec[key] *= u
	end
	gearbox(model, top, at(surface, side, 0) * CFrame.Angles(0, 0, -math.pi / 2), spec, 0)
	grow = grown
end

-- A beast's head looking out of a stone plaque (+Y), its brow toward the facing (-Z): skull, brow, glowing eyes,
-- snout with fangs, a glowing Mouth (where its spray starts) and a lower Jaw that drops open (poseMouth).
-- `kind` dresses it: icicles (Frost), a frill of spikes and nostrils (Dragon), or bolts and a drain spout (Rust).
local HEAD_COG = { teeth = 8, radius = 0.42, depth = 0.22, thick = 0.2 }
local function buildHead(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3, kind: string)
	local u, d = size.X / 7.6, size.Y
	local skull, material, horn, eye, mouth
	if kind == "Frost" then
		skull, material = Color3.fromRGB(150, 160, 175):Lerp(stats.color, 0.35), Enum.Material.Slate
		horn, eye, mouth = Color3.fromRGB(225, 235, 245), stats.color, Color3.fromRGB(200, 240, 255)
	elseif kind == "Dragon" then
		skull, material = stats.color, Enum.Material.Slate
		horn, eye, mouth = IVORY, Color3.fromRGB(255, 220, 60), GLOW
	else
		skull, material = stats.color, Enum.Material.CorrodedMetal
		horn, eye, mouth = darken(stats.color, 0.3), Color3.fromRGB(190, 255, 120), Color3.fromRGB(40, 30, 25)
	end
	add(
		model,
		"Plaque",
		Vector3.new(6.6 * u, 0.2, 6.6 * u),
		darken(STONE, 0.3),
		top * CFrame.new(0, -d + 0.1, 0),
		Enum.Material.Slate
	)
	add(
		model,
		"Skull",
		Vector3.new(4.2 * u, d - 0.25, 4.4 * u),
		skull,
		top * CFrame.new(0, (-d + 0.15 - 0.1) / 2, -0.5 * u),
		material
	)
	add(
		model,
		"Brow",
		Vector3.new(4.6 * u, 0.4, 1.0 * u),
		darken(skull, 0.15),
		top * CFrame.new(0, -0.05, -1.4 * u),
		material
	)
	for _, side in { -1, 1 } do
		add(
			model,
			"Eye",
			Vector3.one * 0.8 * u,
			eye,
			top * CFrame.new(side * 1.1 * u, -0.05, -0.55 * u),
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		add(model, "Fang", Vector3.new(0.3 * u, 0.3, 0.5 * u), IVORY, top * CFrame.new(side * 0.8 * u, 0.15, 1.75 * u))
		add(
			model,
			"Horn",
			Vector3.new(0.5 * u, 0.5 * u, 2.4 * u),
			horn,
			top * CFrame.new(side * 2.0 * u, -0.1, -2.2 * u) * CFrame.Angles(0.35, side * 0.5, 0),
			material
		)
	end
	add(model, "Snout", Vector3.new(2.8 * u, 0.7, 2.2 * u), skull, top * CFrame.new(0, 0.05, 0.5 * u), material)
	add(
		model,
		"Mouth",
		Vector3.new(2.2 * u, 0.2, 0.7 * u),
		mouth,
		top * CFrame.new(0, -0.02, 1.9 * u),
		Enum.Material.Neon
	)
	local hinge = CFrame.new(0, -0.2, 2.2 * u)
	model:SetAttribute("Hinge", hinge)
	local jaw = add(model, "Jaw", Vector3.new(2.6 * u, 0.5, 1.2 * u), darken(skull, 0.1), top, material)
	jaw:SetAttribute("Hinged", CFrame.new(0, 0.25, 0.6 * u))
	-- Clockwork: a cog each side of the jaw on its hinge that turns as it drops open, and brass rivets in the
	-- plaque's corners (the Rust Gargoyle's are its own, bigger).
	for _, side in { -1, 1 } do
		local axle = CFrame.new(side * (1.3 * u + 0.12 + HEAD_COG.thick / 2), 0, 0)
			* CFrame.Angles(0, 0, -side * math.pi / 2)
		for _, part in
			cog(
				model,
				top,
				nil,
				top * hinge * axle,
				HEAD_COG.teeth,
				HEAD_COG.radius * u,
				HEAD_COG.depth,
				HEAD_COG.thick,
				GEAR,
				0,
				IRON
			)
		do
			part:SetAttribute("Hinged", (top * hinge):ToObjectSpace(part.CFrame))
		end
	end
	if kind ~= "Rust" then
		rivetsAt(model, top * CFrame.new(0, -d + 0.2, 0), {
			Vector3.new(-2.9, 0, -2.9) * u,
			Vector3.new(2.9, 0, -2.9) * u,
			Vector3.new(-2.9, 0, 2.9) * u,
			Vector3.new(2.9, 0, 2.9) * u,
		}, 0.4 * u)
	end
	if kind == "Frost" then
		for k, at in { { -2.9, -1.5 }, { -2.7, 1.8 }, { 2.9, -0.6 }, { 2.8, 2.2 }, { -1.2, 3.0 }, { 1.5, -3.0 } } do
			local length = 0.5 + (k % 3) * 0.2
			local icicle = add(
				model,
				"Icicle",
				Vector3.new(0.3 * u, length, 0.3 * u),
				Color3.fromRGB(210, 240, 255),
				top * CFrame.new(at[1] * u, -d + 0.15 + length / 2, at[2] * u) * CFrame.Angles(0, math.pi / 4, 0),
				Enum.Material.Glass
			)
			icicle.Transparency = 0.15
		end
	elseif kind == "Dragon" then
		for _, x in { -1.2, 0, 1.2 } do
			add(
				model,
				"Frill",
				Vector3.new(0.3 * u, 0.9, 0.9 * u),
				horn,
				top * CFrame.new(x * u, -0.25, -2.9 * u),
				material,
				Enum.PartType.Wedge
			)
		end
		for _, side in { -1, 1 } do
			add(
				model,
				"Nostril",
				Vector3.one * 0.35 * u,
				Color3.fromRGB(40, 20, 15),
				top * CFrame.new(side * 0.6 * u, 0.4, 1.0 * u),
				nil,
				Enum.PartType.Ball
			)
		end
	else
		for _, at in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
			add(
				model,
				"Rivet",
				Vector3.one * 0.5 * u,
				BRASS,
				top * CFrame.new(at * 2.9 * u + Vector3.new(0, -d + 0.2, 0)),
				Enum.Material.Metal,
				Enum.PartType.Ball
			)
		end
		add(
			model,
			"Spout",
			Vector3.new(0.5, 0.8 * u, 0.8 * u),
			darken(skull, 0.3),
			-- Its ends a hair past the Mouth's underside and the Snout's top, so they share no face plane.
			top * CFrame.new(0, 0.16, 1.9 * u) * VERTICAL,
			Enum.Material.CorrodedMetal,
			Enum.PartType.Cylinder
		)
	end
	DefenseModel.poseMouth(model, 0)
end

-- A beam on the ceiling with brackets and an axle, two ropes and a spiked, banded log hanging from them, resting
-- swung back (fitSwing, poseSwing).
local function buildSwingingLog(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3, zone: Types.Zone?)
	local w, h = size.X, size.Y
	add(model, "Beam", Vector3.new(w - 0.8, 0.5, 0.8), DARK_WOOD, top * CFrame.new(0, -h + 0.25, 0), Enum.Material.Wood)
	for _, side in { -1, 1 } do
		add(
			model,
			"Bracket",
			Vector3.new(0.4, 0.6, 0.9),
			IRON,
			top * CFrame.new(side * (w / 2 - 1.4), -0.3, 0),
			Enum.Material.Metal
		)
		add(model, "Rope", Vector3.one * ROPE_WIDTH, ROPE, top, Enum.Material.Fabric):SetAttribute(
			"RopeX",
			side * (w / 2 - 1.7)
		)
	end
	add(model, "Axle", Vector3.new(w - 2.2, 0.3, 0.3), IRON, top, Enum.Material.Metal, Enum.PartType.Cylinder)
	local length = w - 1.4
	local log = add(
		model,
		"Log",
		Vector3.new(length, 2, 2),
		Color3.fromRGB(110, 75, 45),
		top,
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	log:SetAttribute("SwingRest", CFrame.identity)
	local function onLog(part: Part, at: CFrame)
		part:SetAttribute("SwingRest", at)
	end
	for _, side in { -1, 1 } do
		onLog(
			add(
				model,
				"LogEnd",
				Vector3.new(0.1, 1.7, 1.7),
				Color3.fromRGB(215, 180, 130),
				top,
				Enum.Material.Wood,
				Enum.PartType.Cylinder
			),
			CFrame.new(side * (length / 2 + 0.03), 0, 0)
		)
		onLog(
			add(
				model,
				"Band",
				Vector3.new(0.3, 2.1, 2.1),
				stats.color,
				top,
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			),
			CFrame.new(side * (w / 2 - 1.7), 0, 0)
		)
	end
	for _, x in { -1, 0, 1 } do
		onLog(
			add(model, "Spike", Vector3.new(0.35, 0.35, 1), Color3.fromRGB(180, 180, 190), top, Enum.Material.Metal),
			CFrame.new(x, 0, -1.2) * CFrame.Angles(0, 0, math.pi / 4)
		)
	end
	-- Clockwork: rivets round the log's bands (clear of the spikes' side), a cog on each end of the axle, outside
	-- its bracket, that turns with the swing, and rivets along the beam.
	for _, side in { -1, 1 } do
		for k = 1, 5 do
			local turn = CFrame.Angles(math.pi / 4 + k * 2 * math.pi / 6, 0, 0)
			onLog(
				add(model, "Rivet", Vector3.one * 0.24, BRASS, top, Enum.Material.Metal, Enum.PartType.Ball),
				CFrame.new(side * (w / 2 - 1.7), 0, 0) * turn * CFrame.new(0, 1.05, 0)
			)
		end
		local axle = top
			* CFrame.new(side * (w / 2 - 1.4 + 0.2 + 0.03 + 0.11), 0, 0)
			* CFrame.Angles(0, 0, -side * math.pi / 2)
		for _, part in cog(model, top, nil, axle, 8, 0.36, 0.22, 0.22, GEAR, 0, IRON) do
			part:SetAttribute("SwingAxle", top:ToObjectSpace(part.CFrame))
		end
	end
	rivetsAt(model, top * CFrame.new(0, -h + 0.5, 0), {
		Vector3.new(-(w / 2 - 0.7), 0, 0),
		Vector3.new(-1.2, 0, 0),
		Vector3.new(1.2, 0, 0),
		Vector3.new(w / 2 - 0.7, 0, 0),
	}, 0.26)
	local rest = 0
	if zone then
		rest = DefenseModel.fitSwing(model, zone)
	else
		model:SetAttribute("SwingLength", SWING_MIN + 1)
	end
	DefenseModel.poseSwing(model, rest)
end

-- A wall plate with brass rivets, a housing and collar, and a wooden beam with a horned iron ram's head on it
-- that shoots out (poseStrike).
local RAM_GEARBOX = { teeth = 8, radius = 0.7, depth = 0.25, thick = 0.22 }
local function buildBatteringRam(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	add(
		model,
		"Plate",
		Vector3.new(w - 0.4, 0.25, w - 0.4),
		IRON,
		top * CFrame.new(0, -h + 0.125, 0),
		Enum.Material.Metal
	)
	local corner = w / 2 - 0.7
	for _, at in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		add(
			model,
			"Rivet",
			Vector3.one * 0.5,
			BRASS,
			top * CFrame.new(at * corner + Vector3.new(0, -h + 0.25, 0)),
			nil,
			Enum.PartType.Ball
		)
	end
	add(
		model,
		"Housing",
		Vector3.new(2.8, 0.55, 2.8),
		darken(stats.color, 0.5),
		top * CFrame.new(0, -1.0, 0),
		Enum.Material.Metal
	)
	add(model, "Collar", Vector3.new(3, 0.15, 3), BRASS, top * CFrame.new(0, -0.78, 0), Enum.Material.Metal)
	stretches(add(model, "Beam", Vector3.new(1.4, 1, 1.4), WOOD, top, Enum.Material.Wood), -1.0, -0.6, CFrame.identity)
	moves(
		add(model, "Ram", Vector3.new(3, 0.7, 3), stats.color, top * CFrame.new(0, -0.35, 0), Enum.Material.Metal),
		top
	)
	-- Clockwork: rivets round the ram's head (clear of the horns) and a gearbox on the plate beside it.
	local ramEdge = 1.5
	local points = {}
	for _, x in { -1, -0.5, 0, 0.5, 1 } do
		table.insert(points, Vector3.new(x * ramEdge, 0, -ramEdge))
		table.insert(points, Vector3.new(x * ramEdge, 0, ramEdge))
	end
	for _, p in rivetsAt(model, top * CFrame.new(0, -0.35, 0), points, 0.22) do
		moves(p, top)
	end
	gearbox(model, top, top * CFrame.new(2.7, -h + 0.25 + 0.1, 0), RAM_GEARBOX, 1.6)
	moves(
		add(model, "Face", Vector3.new(2.2, 0.12, 2.2), BRASS, top * CFrame.new(0, 0.03, 0), Enum.Material.Metal),
		top
	)
	for _, side in { -1, 1 } do
		moves(
			add(
				model,
				"Horn",
				Vector3.new(0.6, 0.6, 1.6),
				IVORY,
				top * CFrame.new(side * 1.75, -0.38, 0.1) * CFrame.Angles(0, side * 0.3, 0)
			),
			top
		)
		moves(
			add(
				model,
				"Curl",
				Vector3.one * 0.8,
				IVORY,
				top * CFrame.new(side * 1.95, -0.2, -0.75),
				nil,
				Enum.PartType.Ball
			),
			top
		)
	end
end

-- A stone plinth and step with a tapering iron spire, copper coils at each joint, brass prongs and a glowing orb
-- on top (the Muzzle, where bolts start).
local SPIRE_COG = { teeth = 12, radius = 1.7, depth = 0.35, thick = 0.26, pawlTurn = math.pi / 4 }
local function buildLightningSpire(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local h = size.Y
	local base = -h
	add(
		model,
		"Plinth",
		Vector3.new(2.8, 0.6, 2.8),
		Color3.fromRGB(120, 120, 130),
		top * CFrame.new(0, base + 0.3, 0),
		Enum.Material.Slate
	)
	add(
		model,
		"Step",
		Vector3.new(2, 0.32, 2),
		Color3.fromRGB(100, 100, 112),
		top * CFrame.new(0, base + 0.74, 0),
		Enum.Material.Slate
	)
	local y = base + 0.88
	local copper = Color3.fromRGB(200, 120, 60)
	for k, seg in { { 0.9, 1.3, 1.4 }, { 0.65, 1.1, 1.1 }, { 0.4, 0.9, 0.8 } } do
		local turn = CFrame.Angles(0, if k % 2 == 1 then math.pi / 4 else 0, 0)
		add(
			model,
			"Spire",
			Vector3.new(seg[1], seg[2], seg[1]),
			IRON,
			top * CFrame.new(0, y + seg[2] / 2 - 0.02, 0) * turn,
			Enum.Material.Metal
		)
		y += seg[2] - 0.02
		add(
			model,
			"Coil",
			Vector3.new(0.14, seg[3], seg[3]),
			copper,
			top * CFrame.new(0, y, 0) * VERTICAL,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
	end
	for k = 1, 3 do
		add(
			model,
			"Prong",
			Vector3.new(0.12, 0.7, 0.12),
			BRASS,
			top * CFrame.Angles(0, k * 2 * math.pi / 3, 0) * CFrame.new(0, y + 0.3, -0.5) * CFrame.Angles(-0.35, 0, 0),
			Enum.Material.Metal
		)
	end
	local orb = add(
		model,
		"Muzzle",
		Vector3.one,
		stats.color,
		top * CFrame.new(0, y + 0.45, 0),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	local light = Instance.new("PointLight")
	light.Color = stats.color
	light.Range = 10
	light.Parent = orb
	-- Clockwork, at the grown scale: rivets round the plinth and a drive cog round the spire's foot on the step
	-- that clicks a tooth a bolt.
	local grown = grow
	grow = nil
	local gx, gy = if grown then grown.scale.X else 1, if grown then grown.scale.Y else 1
	squareRivets(model, top * CFrame.new(0, (base + 0.6) * gy, 0), 1.25 * gx, 1.25 * gx, 2, 0.26)
	gearbox(model, top, top * CFrame.new(0, (base + 0.9) * gy, 0), SPIRE_COG, 0)
	grow = grown
end

-- A crossbow on a turret, scaled by `scale`, `y` over the face: a stock with a brass Muzzle, limbs swept back, a
-- string, a loaded Bolt and a crank. Every part turns with the aim (poseAim).
local function buildTurretBow(model: Model, color: Color3, top: CFrame, scale: number, y: number)
	local function turret(
		name: string,
		size: Vector3,
		partColor: Color3,
		at: CFrame,
		material: Enum.Material?,
		shape: Enum.PartType?
	): Part
		local part = add(model, name, size * scale, partColor, top * at, material, shape)
		part:SetAttribute("AimRest", at)
		return part
	end
	local function at(x: number, dy: number, z: number): CFrame
		return CFrame.new(x * scale, y + dy * scale, z * scale)
	end
	turret("Stock", Vector3.new(0.32, 0.2, 2), WOOD, at(0, 0, 0.2), Enum.Material.Wood)
	turret("Muzzle", Vector3.new(0.4, 0.26, 0.14), BRASS, at(0, 0, -0.87), Enum.Material.Metal)
	turret("Crank", Vector3.new(0.5, 0.16, 0.16), BRASS, at(0, 0, 1.05), Enum.Material.Metal, Enum.PartType.Cylinder)
	turret("Bolt", Vector3.new(0.07, 0.07, 1.1), DARK_WOOD, at(0, 0.21, -0.45), Enum.Material.Wood)
	local limbLength = 1.1
	for _, side in { -1, 1 } do
		local hinge = at(side * 0.18, 0.15, -0.7) * CFrame.Angles(0, side * 0.25, 0)
		turret(
			if side < 0 then "LimbL" else "LimbR",
			Vector3.new(limbLength, 0.12, 0.12),
			color,
			hinge * CFrame.new(side * limbLength * scale / 2, 0, 0)
		)
		local tip = (hinge * CFrame.new(side * limbLength * scale, 0, 0)).Position
		model:SetAttribute(if side < 0 then "TipL" else "TipR", tip)
		add(model, if side < 0 then "StringL" else "StringR", Vector3.new(0.05, 0.05, 0.05), STRING, top):SetAttribute(
			"StringTip",
			tip
		)
	end
	model:SetAttribute("Latch", at(0, 0.15, 0.1).Position)
end

-- Arrow Tower clockwork, at the grown scale: the brass turntable under the crossbow (turns with the aim) and the
-- dark brass pinion meshed with it (AimCog), each one's teeth, the turntable's pitch radius and their tooth depth and
-- thickness; the ratchet cog on the tower's front (DrawCog) with its teeth, teeth clicked per reload, pitch
-- radius, depth and thickness.
local TOWER_TURNTABLE = { teeth = 10, pinion = 5, radius = 1.3, depth = 0.35, thick = 0.3, pinionThick = 0.24 }
local TOWER_RATCHET = { teeth = 8, click = 1, radius = 0.75, depth = 0.3, thick = 0.25 }
local TOWER_TOP_BAND = -0.58 -- the top band's middle under the face, in 1x1 units

-- A round stone turret with two riveted brass bands, arrow slits, merlons and a plank floor, a crossbow on a post
-- and a toothed brass turntable on top (buildTurretBow), a pinion that turns as it swings, a ratchet cog on
-- its front that clicks round as it recocks, and a pennant.
local function buildArrowTower(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local h = size.Y
	local stone = STONE:Lerp(stats.color, 0.1)
	add(
		model,
		"Tower",
		Vector3.new(h - 0.4, 3.2, 3.2),
		stone,
		top * CFrame.new(0, -h / 2 - 0.2, 0) * VERTICAL,
		Enum.Material.Slate,
		Enum.PartType.Cylinder
	)
	local bands = { -h + 0.4, TOWER_TOP_BAND }
	for _, y in bands do
		add(
			model,
			"Band",
			Vector3.new(0.2, 3.3, 3.3),
			BRASS,
			top * CFrame.new(0, y, 0) * VERTICAL,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
	end
	add(
		model,
		"Floor",
		Vector3.new(0.1, 2.9, 2.9),
		WOOD,
		top * CFrame.new(0, -0.36, 0) * VERTICAL,
		Enum.Material.WoodPlanks,
		Enum.PartType.Cylinder
	)
	for k = 0, 3 do
		local turn = top * CFrame.Angles(0, k * math.pi / 2 + math.pi / 4, 0)
		add(model, "Slit", Vector3.new(0.25, 0.6, 0.12), Color3.fromRGB(30, 28, 26), turn * CFrame.new(0, -1, -1.56))
		add(
			model,
			"Merlon",
			Vector3.new(0.9, 0.7, 0.45),
			stone,
			top * CFrame.Angles(0, k * math.pi / 2, 0) * CFrame.new(0, -0.1, -1.35),
			Enum.Material.Slate
		)
	end
	local post =
		add(model, "Post", Vector3.new(0.3, 0.6, 0.3), DARK_WOOD, top * CFrame.new(0, -0.05, 0), Enum.Material.Wood)
	post:SetAttribute("AimRest", top:ToObjectSpace(post.CFrame))
	post:SetAttribute("AimMount", true)
	add(model, "Pole", Vector3.new(0.12, 1.8, 0.12), DARK_WOOD, top * CFrame.new(0.95, 0.5, 0.95), Enum.Material.Wood)
	add(
		model,
		"Pennant",
		Vector3.new(0.06, 0.55, 0.9),
		stats.color,
		top * CFrame.new(0.95, 1.1, 0.48),
		Enum.Material.Fabric
	)
	-- Its aim attributes are in the body's frame and its cogs must stay round: built at its grown scale, outside
	-- `grow`.
	local grown = grow
	grow = nil
	local gx, gy = if grown then grown.scale.X else 1, if grown then grown.scale.Y else 1
	buildTurretBow(model, stats.color, top, 0.8 * gx, 0.3 * gy)
	-- The turntable sits a little into the plank floor, a gap toward the pinion (back left, between merlons).
	local floorTop = (-0.36 + 0.05) * gy
	local tt = TOWER_TURNTABLE
	local toward = 3 * math.pi / 4
	local turntable = cog(
		model,
		top,
		nil,
		top * CFrame.new(0, floorTop + tt.thick / 2 - 0.03, 0),
		tt.teeth,
		tt.radius,
		tt.depth,
		tt.thick,
		GEAR,
		toward + math.pi / tt.teeth
	)
	for _, part in turntable do
		part:SetAttribute("AimRest", top:ToObjectSpace(part.CFrame))
		part:SetAttribute("AimMount", true)
	end
	local pinionRadius = tt.radius * tt.pinion / tt.teeth
	cog(
		model,
		top,
		"Drive",
		top
			* CFrame.Angles(0, toward, 0)
			* CFrame.new(0, floorTop + tt.pinionThick / 2 - 0.05, -(tt.radius + pinionRadius)),
		tt.pinion,
		pinionRadius,
		tt.depth,
		tt.pinionThick,
		darken(GEAR, 0.3),
		math.pi,
		IRON
	)
	model:SetAttribute("AimCog", "Drive")
	model:SetAttribute("AimCogRatio", tt.teeth / tt.pinion)
	-- Rivets round both bands, clear of the ratchet on the front.
	local bandRadius = 1.65 * gx
	for _, y in bands do
		rivets(model, top * CFrame.new(0, y * gy, 0), bandRadius - 0.04, 6, 0.26, math.pi / 6)
	end
	-- The ratchet stands off the front between the bands (over both), a gap up top where its pawl rests; the pawl
	-- hangs from a pin on its left (seen from the front), so the teeth pass under it left to right.
	local rt = TOWER_RATCHET
	local ratchetY = (bands[1] + bands[2]) / 2 * gy
	local ratchetZ = -(bandRadius + 0.02 + rt.thick / 2)
	local outward = CFrame.Angles(-math.pi / 2, 0, 0) -- its axle out of the front (-Z)
	cog(
		model,
		top,
		"Reload",
		top * CFrame.new(0, ratchetY, ratchetZ) * outward,
		rt.teeth,
		rt.radius,
		rt.depth,
		rt.thick,
		GEAR,
		math.pi / rt.teeth,
		IRON
	)
	local wall = -1.6 * gx + 0.1
	add(
		model,
		"Axle",
		Vector3.new(wall - ratchetZ, 0.3, 0.3),
		IRON,
		top * CFrame.new(0, ratchetY, (wall + ratchetZ) / 2) * CFrame.Angles(0, math.pi / 2, 0),
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	local pivotAt = Vector3.new(rt.radius, ratchetY + rt.radius + 0.2, ratchetZ)
	local tipAt = Vector3.new(0, ratchetY + rt.radius - 0.03, ratchetZ)
	local pinFront = ratchetZ - 0.14
	add(
		model,
		"PawlPin",
		Vector3.new(wall - pinFront, 0.2, 0.2),
		BRASS,
		top * CFrame.new(pivotAt.X, pivotAt.Y, (wall + pinFront) / 2) * CFrame.Angles(0, math.pi / 2, 0),
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	local pawlLength = (tipAt - pivotAt).Magnitude + 0.08
	local pawl = add(
		model,
		"Pawl",
		Vector3.new(0.16, 0.17, pawlLength),
		darken(GEAR, 0.3),
		top * CFrame.lookAt((pivotAt + tipAt) / 2, tipAt, Vector3.new(0, 0, -1)),
		Enum.Material.Metal
	)
	makeRatchet(model, top, "Reload", rt.teeth, rt.click, pawl, top * CFrame.new(pivotAt) * outward)
	model:SetAttribute("DrawCog", "Reload")
	grow = grown
end

-- A plank platform with iron corner brackets, a post and a brass turntable, and a big crossbow on it
-- (buildTurretBow).
local BALLISTA_TURNTABLE = { teeth = 12, pinion = 6, radius = 1.25, depth = 0.3, thick = 0.24 }
local BALLISTA_RATCHET = { teeth = 8, radius = 0.6, depth = 0.25, thick = 0.22 }
local function buildBallista(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	add(
		model,
		"Platform",
		Vector3.new(w - 1.2, 0.4, w - 1.2),
		DARK_WOOD,
		top * CFrame.new(0, -h + 0.2, 0),
		Enum.Material.WoodPlanks
	)
	local corner = w / 2 - 1
	for _, at in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		add(
			model,
			"Bracket",
			Vector3.new(0.9, 0.5, 0.9),
			IRON,
			top * CFrame.new(at * corner + Vector3.new(0, -h + 0.35, 0)),
			Enum.Material.Metal
		)
	end
	add(
		model,
		"Post",
		Vector3.new(1.3, 1.2, 1.2),
		WOOD,
		top * CFrame.new(0, -h + 1.0, 0) * VERTICAL,
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	buildTurretBow(model, stats.color, top, 2.5, 0.07)
	-- Clockwork (as the Arrow Tower): a toothed turntable under the bow that turns with the aim, a pinion meshed
	-- with it on an iron post that turns as it swings (AimCog), a riveted band round the post and a ratchet gearbox
	-- on the platform that clicks round as it recocks (DrawCog).
	local tt = BALLISTA_TURNTABLE
	local turntable = cog(
		model,
		top,
		nil,
		top * CFrame.new(0, -0.3, 0),
		tt.teeth,
		tt.radius,
		tt.depth,
		tt.thick,
		GEAR,
		math.pi / tt.teeth
	)
	for _, part in turntable do
		part:SetAttribute("AimRest", top:ToObjectSpace(part.CFrame))
		part:SetAttribute("AimMount", true)
	end
	local pinionRadius = tt.radius * tt.pinion / tt.teeth
	local pinionAt = top * CFrame.new(tt.radius + pinionRadius, -0.3, 0)
	cog(model, top, "Drive", pinionAt, tt.pinion, pinionRadius, tt.depth, tt.thick - 0.04, darken(GEAR, 0.3), 0, IRON)
	local floor = -h + 0.4
	add(
		model,
		"PinionPost",
		Vector3.new(-0.3 - floor, 0.24, 0.24),
		IRON,
		top * CFrame.new(tt.radius + pinionRadius, (floor - 0.3) / 2, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	model:SetAttribute("AimCog", "Drive")
	model:SetAttribute("AimCogRatio", tt.teeth / tt.pinion)
	add(
		model,
		"Band",
		Vector3.new(0.25, 1.35, 1.35),
		BRASS,
		top * CFrame.new(0, -h + 1.0, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	rivets(model, top * CFrame.new(0, -h + 1.0, 0), 0.675, 6, 0.22, 0)
	gearbox(model, top, top * CFrame.new(-1.9, floor + 0.1, 1.2), BALLISTA_RATCHET, 1.5)
	model:SetAttribute("WorkCog", nil)
	model:SetAttribute("DrawCog", "Work")
end

-- A slate plinth and column, a brass collar with three prongs holding a glowing crystal (the Muzzle).
local PRISM_COG = { teeth = 10, radius = 1.5, depth = 0.35, thick = 0.26, pawlTurn = math.pi / 4 }
local function buildSunPrism(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local base = -size.Y
	add(model, "Plinth", Vector3.new(2.6, 0.5, 2.6), STONE, top * CFrame.new(0, base + 0.25, 0), Enum.Material.Slate)
	add(
		model,
		"Column",
		Vector3.new(1.1, 1, 1),
		STONE,
		top * CFrame.new(0, base + 1, 0) * VERTICAL,
		Enum.Material.Slate,
		Enum.PartType.Cylinder
	)
	for k = 1, 3 do
		add(
			model,
			"Prong",
			Vector3.new(0.14, 1, 0.14),
			BRASS,
			top
				* CFrame.Angles(0, k * 2 * math.pi / 3, 0)
				* CFrame.new(0, base + 2.05, -0.58)
				* CFrame.Angles(0.2, 0, 0),
			Enum.Material.Metal
		)
	end
	local crystal = add(
		model,
		"Muzzle",
		Vector3.new(0.85, 1.4, 0.85),
		stats.color,
		top * CFrame.new(0, base + 2.4, 0) * CFrame.Angles(0, math.pi / 4, 0),
		Enum.Material.Neon
	)
	local light = Instance.new("PointLight")
	light.Color = stats.color
	light.Range = 10
	light.Parent = crystal
	-- Clockwork, at the grown scale: rivets round the plinth, a riveted band round the column and a drive cog on
	-- its top under the crystal (its pawl's pin down to the plinth) that clicks a tooth a beam.
	local grown = grow
	grow = nil
	local gx, gy = if grown then grown.scale.X else 1, if grown then grown.scale.Y else 1
	squareRivets(model, top * CFrame.new(0, (base + 0.5) * gy, 0), 1.15 * gx, 1.15 * gx, 2, 0.26)
	local bandRadius = 0.5 * gx + 0.05
	add(
		model,
		"Band",
		Vector3.new(0.25, 2 * bandRadius, 2 * bandRadius),
		BRASS,
		top * CFrame.new(0, (base + 1) * gy, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	rivets(model, top * CFrame.new(0, (base + 1) * gy, 0), bandRadius, 6, 0.24, 0)
	local spec = table.clone(PRISM_COG)
	spec.pinBack = GEARBOX_GAP + spec.thick / 2 + 1.05 * gy
	gearbox(model, top, top * CFrame.new(0, (base + 1.55) * gy, 0), spec, 0)
	grow = grown
end

-- Boulder Cannon: studs from its face's wall side to the pivot ball's middle, and how far (radians) the barrel
-- swings from straight out.
local CANNON_PIVOT = 1.75
local CANNON_SWING = math.rad(70)
-- Its pistons: the housing's length, how far up the barrel (from the pivot) and out from its axis they grip it, and
-- how far the rod reaches back into the housing.
local PISTON_HOUSING = 1.3
local PISTON_BAND = 1.6
local PISTON_GRIP = 1.15
local PISTON_TUCK = 0.4
-- Its piston posts: how far over the pivot's height they reach, and how thick they are.
local PISTON_RISE = 1.4
local PISTON_POST = 0.45
local PISTON_FOOT = 0.15
local STEEL = Color3.fromRGB(185, 190, 200)
local CANNON_COG = { teeth = 12, radius = 1.5, depth = 0.3, thick = 0.24, pawlTurn = -math.atan2(1.5, 1.7) }

-- A slate wall plate with an iron socket holding a wooden ball pivot, and a banded iron barrel set in the ball, a
-- boulder (the Muzzle) loaded in its mouth. The ball, barrel and all on it swing to aim (poseCannon).
local function buildBoulderCannon(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, base = size.X, -size.Y
	add(
		model,
		"Mount",
		Vector3.new(w - 2.4, 0.4, w - 2.4),
		STONE,
		top * CFrame.new(0, base + 0.2, 0),
		Enum.Material.Slate
	)
	-- A dark timber frame round the plate (the side beams fit between the long ones), iron corner brackets with
	-- brass bolts, and four low iron braces from the socket out to the corners, under the barrel's swing.
	local outer, beam, depth = w - 1, 0.6, 0.5
	local edge = outer / 2 - beam / 2
	for _, side in { -1, 1 } do
		add(
			model,
			"Beam",
			Vector3.new(outer, depth, beam),
			DARK_WOOD,
			top * CFrame.new(0, base + depth / 2, side * edge),
			Enum.Material.Wood
		)
		add(
			model,
			"Beam",
			Vector3.new(beam, depth, outer - 2 * beam),
			DARK_WOOD,
			top * CFrame.new(side * edge, base + depth / 2, 0),
			Enum.Material.Wood
		)
	end
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			add(
				model,
				"Bracket",
				Vector3.new(0.9, 0.12, 0.9),
				IRON,
				top * CFrame.new(x * edge, base + depth + 0.06, z * edge),
				Enum.Material.Metal
			)
			add(
				model,
				"Bolt",
				Vector3.one * 0.26,
				BRASS,
				top * CFrame.new(x * edge, base + depth + 0.12, z * edge),
				Enum.Material.Metal,
				Enum.PartType.Ball
			)
			local from = Vector3.new(x * 0.8, base + 0.55, z * 0.8)
			local to = Vector3.new(x * (edge - 0.1), base + 0.4, z * (edge - 0.1))
			local length = (to - from).Magnitude
			add(
				model,
				"Brace",
				Vector3.new(0.26, 0.26, length),
				IRON,
				top * CFrame.lookAt((from + to) / 2, to),
				Enum.Material.Metal
			)
		end
	end
	add(
		model,
		"Socket",
		Vector3.new(0.6, 2.3, 2.3),
		IRON,
		top * CFrame.new(0, base + 0.65, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	-- Clockwork: a cog ring round the socket on the plate that clicks a tooth a shot, its pawl between the braces.
	gearbox(model, top, top * CFrame.new(0, base + 0.4, 0), CANNON_COG, 0)
	local pivotAt = CFrame.new(0, base + CANNON_PIVOT, 0)
	local pivot = top * pivotAt
	model:SetAttribute("CannonPivot", pivotAt)
	local function swings(part: Part, recoils: boolean)
		part:SetAttribute("CannonRest", pivot:ToObjectSpace(part.CFrame))
		part:SetAttribute("Recoils", recoils)
	end
	swings(add(model, "Pivot", Vector3.one * 2.8, WOOD, pivot, Enum.Material.Wood, Enum.PartType.Ball), false)
	swings(
		add(
			model,
			"Barrel",
			Vector3.new(3.3, 2.2, 2.2),
			IRON,
			pivot * CFrame.new(0, 1.95, 0) * VERTICAL,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		),
		true
	)
	for _, y in { 1.6, 3.3 } do
		swings(
			add(
				model,
				"Band",
				Vector3.new(0.25, 2.45, 2.45),
				BRASS,
				pivot * CFrame.new(0, y, 0) * VERTICAL,
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			),
			true
		)
	end
	swings(
		add(
			model,
			"Bore",
			Vector3.new(0.1, 1.75, 1.75),
			Color3.fromRGB(20, 20, 22),
			pivot * CFrame.new(0, 3.6, 0) * VERTICAL,
			Enum.Material.SmoothPlastic,
			Enum.PartType.Cylinder
		),
		true
	)
	swings(
		add(
			model,
			"Muzzle",
			Vector3.one * 1.6,
			stats.color,
			pivot * CFrame.new(0, 3.35, 0),
			Enum.Material.Slate,
			Enum.PartType.Ball
		),
		true
	)
	-- Four pistons from posts on iron feet just outside the frame's corners (clear of the barrel's swing), topped
	-- over the pivot ball so they never cut through it, to the barrel's back band; poseCannon slides their rods in
	-- and out as the barrel swings.
	local postTop = CANNON_PIVOT + PISTON_RISE
	local postBottom = PISTON_FOOT
	local out = outer / 2 + (PISTON_POST + 0.2) / 2 + 0.03
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			local corner = Vector3.new(x * out, 0, z * out)
			add(
				model,
				"PostFoot",
				Vector3.new(PISTON_POST + 0.2, PISTON_FOOT, PISTON_POST + 0.2),
				IRON,
				top * CFrame.new(corner + Vector3.new(0, base + PISTON_FOOT / 2, 0)),
				Enum.Material.Metal
			)
			add(
				model,
				"PistonPost",
				Vector3.new(PISTON_POST, postTop - postBottom, PISTON_POST),
				DARK_WOOD,
				top * CFrame.new(corner + Vector3.new(0, base + (postTop + postBottom) / 2, 0)),
				Enum.Material.Wood
			)
			add(
				model,
				"PostCap",
				Vector3.new(PISTON_POST + 0.1, 0.2, PISTON_POST + 0.1),
				IRON,
				top * CFrame.new(corner + Vector3.new(0, base + postTop - 0.15, 0)),
				Enum.Material.Metal
			)
			local housing = add(
				model,
				"PistonHousing",
				Vector3.new(PISTON_HOUSING, 0.42, 0.42),
				IRON,
				top,
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			)
			local key = `Piston{x}{z}`
			housing:SetAttribute("PistonAnchor", corner + Vector3.new(0, base + postTop - 0.15, 0))
			housing:SetAttribute("PistonEnd", Vector3.new(x, 0, z).Unit * PISTON_GRIP + Vector3.new(0, PISTON_BAND, 0))
			housing:SetAttribute("PistonKey", key)
			local rod = add(
				model,
				"PistonRod",
				Vector3.new(1, 0.22, 0.22),
				STEEL,
				top,
				Enum.Material.Metal,
				Enum.PartType.Cylinder
			)
			rod:SetAttribute("PistonOf", key)
		end
	end
	DefenseModel.poseCannon(model, nil, 0, true)
end

-- Swings a Boulder Cannon's barrel to point at `target` (nil: where it last aimed; at most CANNON_SWING from
-- straight out), pushed back `kick` studs along itself (recoil; the pivot ball stays), with its loaded boulder
-- shown or not. Returns its Muzzle's position.
function DefenseModel.poseCannon(model: Model, target: Vector3?, kick: number, loaded: boolean): Vector3?
	local top = topOf(model)
	local pivotAt = model:GetAttribute("CannonPivot")
	if not top or typeof(pivotAt) ~= "CFrame" then
		return nil
	end
	local pivot = top * pivotAt
	local aim = model:GetAttribute("CannonAim")
	local dir = if typeof(aim) == "Vector3" then aim else Vector3.yAxis
	if target then
		local offset = pivot:PointToObjectSpace(target)
		if offset.Magnitude > 0.1 then
			dir = offset.Unit
			local side = Vector3.new(dir.X, 0, dir.Z)
			if math.acos(math.clamp(dir.Y, -1, 1)) > CANNON_SWING and side.Magnitude > 1e-3 then
				dir = Vector3.yAxis * math.cos(CANNON_SWING) + side.Unit * math.sin(CANNON_SWING)
			end
			model:SetAttribute("CannonAim", dir)
		end
	end
	-- The turn taking straight out (Y) to `dir`: none at rest.
	local turn = CFrame.lookAt(Vector3.zero, dir, Vector3.zAxis) * CFrame.Angles(-math.pi / 2, 0, 0)
	for _, part in model:GetChildren() do
		local rest = part:GetAttribute("CannonRest")
		if part:IsA("BasePart") and typeof(rest) == "CFrame" then
			local back = if part:GetAttribute("Recoils") then CFrame.new(0, -kick, 0) else CFrame.identity
			part.CFrame = pivot * turn * back * rest
			if part.Name == "Muzzle" then
				showLoaded(part, loaded)
			end
		end
	end
	-- Pistons: each housing points from its mount at its grip on the barrel, its rod from the grip back into it.
	local rods: { [string]: BasePart } = {}
	for _, part in model:GetChildren() do
		local key = part:GetAttribute("PistonOf")
		if part:IsA("BasePart") and typeof(key) == "string" then
			rods[key] = part
		end
	end
	local back = CFrame.new(0, -kick, 0)
	for _, housing in model:GetChildren() do
		local anchor, grip = housing:GetAttribute("PistonAnchor"), housing:GetAttribute("PistonEnd")
		local rod = rods[tostring(housing:GetAttribute("PistonKey"))]
		if housing:IsA("BasePart") and typeof(anchor) == "Vector3" and typeof(grip) == "Vector3" and rod then
			local from = top:PointToWorldSpace(anchor)
			local to = (pivot * turn * back):PointToWorldSpace(grip)
			local length = (to - from).Magnitude
			if length > 1e-3 then
				local along = (to - from) / length
				local shell = math.min(PISTON_HOUSING, length - 0.1)
				local reach = math.max(0.1, length - PISTON_TUCK)
				housing.Size = Vector3.new(shell, housing.Size.Y, housing.Size.Z)
				housing.CFrame = CFrame.lookAt(from + along * shell / 2, to) * CFrame.Angles(0, math.pi / 2, 0)
				rod.Size = Vector3.new(reach, rod.Size.Y, rod.Size.Z)
				rod.CFrame = CFrame.lookAt(to - along * reach / 2, to) * CFrame.Angles(0, math.pi / 2, 0)
			end
		end
	end
	local muzzle = model:FindFirstChild("Muzzle")
	return if muzzle and muzzle:IsA("BasePart") then muzzle.Position else nil
end

-- A slate wall plate with a riveted iron drum, a drive cog on the drum that clicks a tooth a shot, a banded iron arm
-- up through it and four brass prongs cupping a glowing orb (the Muzzle) with three little wisps, all scaled to its
-- footprint.
local WISP_COG = { teeth = 10, radius = 0.85, depth = 0.18, thick = 0.13, pawlTurn = math.pi / 4 }
local function buildWispOrb(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local base = -size.Y
	local k = (size.X + 0.4) / 4
	local function at(y: number): CFrame
		return top * CFrame.new(0, base + y * k, 0)
	end
	add(model, "Plate", Vector3.new(2.2, 0.3, 2.2) * k, STONE, at(0.15), Enum.Material.Slate)
	add(
		model,
		"Drum",
		Vector3.new(0.45, 1.1, 1.1) * k,
		IRON,
		at(0.5) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	rivets(model, at(0.5), 0.55 * k, 6, 0.12 * k, 0)
	add(model, "Arm", Vector3.new(0.5, 1, 0.5) * k, IRON, at(0.8), Enum.Material.Metal)
	add(
		model,
		"Band",
		Vector3.new(0.12, 0.62, 0.62) * k,
		BRASS,
		at(1.12) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	local spec = table.clone(WISP_COG)
	for _, key in { "radius", "depth", "thick" } do
		spec[key] *= k
	end
	spec.pinBack = (GEARBOX_GAP + spec.thick / 2) + 0.45 * k
	gearbox(model, top, at(0.725), spec, 0)
	for n = 1, 4 do
		add(
			model,
			"Prong",
			Vector3.new(0.14, 1, 0.14) * k,
			BRASS,
			top
				* CFrame.Angles(0, n * math.pi / 2, 0)
				* CFrame.new(0, base + 1.65 * k, -0.72 * k)
				* CFrame.Angles(-0.25, 0, 0),
			Enum.Material.Metal
		)
	end
	local orb =
		add(model, "Muzzle", Vector3.one * 1.1 * k, stats.color, at(1.8), Enum.Material.Neon, Enum.PartType.Ball)
	for n = 1, 3 do
		add(
			model,
			"Wisp",
			Vector3.one * 0.25 * k,
			stats.color,
			top
				* CFrame.Angles(0, n * 2 * math.pi / 3 + 0.5, 0)
				* CFrame.new(0, base + (2.25 - n * 0.15) * k, -1.05 * k),
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
	end
	local light = Instance.new("PointLight")
	light.Color = stats.color
	light.Range = 8 * k
	light.Parent = orb
end

local function buildArrowhead(model: Model, size: Vector3, top: CFrame)
	local halfWidth, length = size.X * 0.2, size.Z * 0.5
	for _, side in { -1, 1 } do
		add(
			model,
			"Arrow",
			Vector3.new(0.2, halfWidth, length),
			Color3.new(1, 1, 1),
			top * CFrame.new(side * halfWidth / 2, 0.1, 0) * CFrame.Angles(0, 0, -side * math.pi / 2),
			nil,
			Enum.PartType.Wedge
		)
	end
end

-- A thorny wheel held off a wall plate on a fork, its axle up the wall (WHEEL_TURN); its thorns spin (spinner).
local function buildThornwheel(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	top *= WHEEL_TURN
	add(
		model,
		"Plate",
		Vector3.new(w - 0.4, 0.25, w - 0.4),
		IRON,
		top * CFrame.new(0, -h + 0.125, 0),
		Enum.Material.Metal
	)
	local center = top * CFrame.new(0, WHEEL_CENTER, 0)
	for _, side in { -1, 1 } do
		add(model, "Fork", Vector3.new(0.3, 5, 0.7), IRON, top * CFrame.new(side * 0.75, 1.1, 0), Enum.Material.Metal)
	end
	add(model, "Axle", Vector3.new(2.0, 0.35, 0.35), BRASS, center, Enum.Material.Metal, Enum.PartType.Cylinder)
	local diameter = WHEEL_RADIUS * 2
	add(
		model,
		"Wheel",
		Vector3.new(0.8, diameter, diameter),
		stats.color,
		center,
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	add(model, "Hub", Vector3.new(1.1, 1.1, 1.1), BRASS, center, Enum.Material.Metal, Enum.PartType.Cylinder)
	local thorn = darken(stats.color, 0.45)
	for k = 1, WHEEL_THORNS do
		local turn = CFrame.Angles(k * 2 * math.pi / WHEEL_THORNS, 0, 0)
		local base = turn * CFrame.new(0, WHEEL_RADIUS + 0.25, 0)
		local tip = turn * CFrame.new(0, WHEEL_RADIUS + 0.7, 0)
		add(model, `ThornBase{k}`, THORN_BASE, thorn, center * base):SetAttribute("SpinRest", base)
		add(model, `ThornTip{k}`, THORN_TIP, IVORY, center * tip):SetAttribute("SpinRest", tip)
		-- Clockwork: the wheel is a cog, a brass-capped tooth between each pair of thorns.
		local between = CFrame.Angles((k + 0.5) * 2 * math.pi / WHEEL_THORNS, 0, 0)
			* CFrame.new(0, WHEEL_RADIUS + 0.1, 0)
		add(model, "CogTooth", Vector3.new(0.7, 0.4, 0.45), GEAR, center * between, Enum.Material.Metal):SetAttribute(
			"SpinRest",
			between
		)
	end
	squareRivets(model, top * CFrame.new(0, -h + 0.25, 0), (w - 0.4) / 2 - 0.3, (w - 0.4) / 2 - 0.3, 2, 0.26)
	for _, side in { -1, 1 } do
		rivetsAt(model, top * CFrame.new(side * 0.9, 0, 0), {
			Vector3.new(0, -0.6, 0),
			Vector3.new(0, 1.6, 0),
		}, 0.24)
	end
end

-- A riveted drum on a plate with a big drive cog on top (its pawl clicks it round a tooth a throw) and a
-- blade resting on a spindle over it, ready to throw; the thrown blade starts at the Muzzle.
-- The drive cog (its pawl turned toward a corner of the plate, its pin down to it) and the drum, in 1x1 units.
local CHAKRAM_COG = { teeth = 14, radius = 2.65, depth = 0.45, thick = 0.3, pawlTurn = math.pi / 4 }
local CHAKRAM_DRUM = { radius = 1.12, bottom = -0.9, top = -0.25 }
local function buildChakramLauncher(model: Model, stats: Types.DefenseStats, top: CFrame, size: Vector3)
	local w, h = size.X, size.Y
	add(model, "Plate", Vector3.new(w - 0.3, 0.2, w - 0.3), IRON, top * CFrame.new(0, -h + 0.1, 0), Enum.Material.Metal)
	local drum = CHAKRAM_DRUM
	add(
		model,
		"Base",
		Vector3.new(drum.top - drum.bottom, 2 * drum.radius, 2 * drum.radius),
		darken(stats.color, 0.5),
		top * CFrame.new(0, (drum.top + drum.bottom) / 2, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	add(
		model,
		"Spindle",
		Vector3.new(0.75, 0.5, 0.5),
		BRASS,
		top * CFrame.new(0, 0.1, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	local blade = top * CFrame.new(0, 0.3, 0)
	add(
		model,
		"Blade",
		Vector3.new(0.2, 2.4, 2.4),
		stats.color,
		blade * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	add(model, "Tooth1", Vector3.new(3, 0.12, 0.5), stats.color, blade, Enum.Material.Metal)
	add(model, "Tooth2", Vector3.new(0.5, 0.14, 3), stats.color, blade, Enum.Material.Metal)
	add(model, "Muzzle", Vector3.one * 0.2, stats.color, blade).Transparency = 1
	-- Clockwork, at the grown scale: a riveted brass band round the drum and the drive cog on it.
	local grown = grow
	grow = nil
	local gx, gy = if grown then grown.scale.X else 1, if grown then grown.scale.Y else 1
	local bandY = (drum.top + drum.bottom) / 2 * gy
	local bandRadius = drum.radius * gx + 0.05
	add(
		model,
		"Band",
		Vector3.new(0.3, 2 * bandRadius, 2 * bandRadius),
		BRASS,
		top * CFrame.new(0, bandY, 0) * VERTICAL,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	rivets(model, top * CFrame.new(0, bandY, 0), bandRadius, 6, 0.26, 0)
	local spec = table.clone(CHAKRAM_COG)
	spec.pinBack = GEARBOX_GAP + spec.thick / 2 + (drum.top * gy - (-h + 0.2) * gy)
	gearbox(model, top, top * CFrame.new(0, drum.top * gy, 0), spec, 0)
	grow = grown
end

local BUILDERS: { [string]: (Model, Types.DefenseStats, CFrame, Vector3) -> () } = {
	Thornwheel = buildThornwheel,
	ChakramLauncher = buildChakramLauncher,
	SpringPad = buildSpringPad,
	SpikeTiles = buildSpikeTiles,
	IcicleTiles = buildIcicleTiles,
	BrambleBed = buildBrambleBed,
	LodestoneRune = buildLodestoneRune,
	JinxSigil = buildJinxSigil,
	HealingFlower = buildHealingFlower,
	WarBanner = buildWarBanner,
	BountyBoard = buildBountyBoard,
	ManaCrystal = buildManaCrystal,
	GnomeHut = buildGnomeHut,
	DecoyDummy = buildDecoyDummy,
	Snare = buildSnare,
	TarPit = buildTarPit,
	HotCoals = buildHotCoals,
	RainCloud = buildRainCloud,
	StoneCrusher = buildStoneCrusher,
	LavaCauldron = buildLavaCauldron,
	BatteringRam = buildBatteringRam,
	IronClaw = buildClaw,
	LightningSpire = buildLightningSpire,
	ArrowTower = buildArrowTower,
	Ballista = buildBallista,
	SunPrism = buildSunPrism,
	BoulderCannon = buildBoulderCannon,
	WispOrb = buildWispOrb,
	FrostGargoyle = function(model, stats, top, size)
		buildHead(model, stats, top, size, "Frost")
	end,
	DragonHead = function(model, stats, top, size)
		buildHead(model, stats, top, size, "Dragon")
	end,
	RustGargoyle = function(model, stats, top, size)
		buildHead(model, stats, top, size, "Rust")
	end,
}

-- A model of defense `look` (its id) with `stats`, whose body has `cframe` and `size` (BuildRules.bodyOf); `zone`
-- fits parts that reach across it (the Swinging Log's rope). Its PrimaryPart is "Body"; its "Look" attribute
-- holds `look`.
function DefenseModel.build(
	look: string,
	stats: Types.DefenseStats,
	cframe: CFrame,
	size: Vector3,
	zone: Types.Zone?,
	skin: string?
): Model
	grow = nil
	skin = if Skins.fits(skin, look) then skin else nil
	stats = Skins.stats(stats, skin)
	local model = Instance.new("Model")
	model.Name = stats.displayName
	model:SetAttribute("Look", look)
	local body = makePart("Body", model)
	body.Size = size
	body.CFrame = cframe
	body.Color = stats.color
	body.Material = Enum.Material.SmoothPlastic
	body.Transparency = 1
	model.PrimaryPart = body
	local top = cframe * CFrame.new(0, size.Y / 2, 0)
	if stats.kind == "Block" then
		body.CanCollide = true
		if stats.mount == "Wall" then
			buildStoneWall(model, stats, cframe, size)
		elseif stats.mount == "Ceiling" then
			buildCanopy(model, stats, cframe, size)
		elseif stats.smashable then
			buildHedge(model, stats, cframe, size)
		else
			buildCrate(model, stats, cframe, size)
		end
	elseif look == "SwingingLog" then
		buildSwingingLog(model, stats, top, size, zone)
	elseif BUILDERS[look] and GROWN[look] and size.X > ONE_CELL + 0.01 then
		-- Drawn at 1x1 and grown to the footprint (`grow`).
		local across, out = size.X / ONE_CELL, GROWN[look]
		grow = { origin = top, scale = Vector3.new(across, out, across) }
		-- Builders never yield, so no other build sees it.
		BUILDERS[look](model, stats, top, Vector3.new(ONE_CELL, size.Y / out, ONE_CELL))
		grow = nil
		DefenseModel.poseStrike(model, 0)
		DefenseModel.poseAim(model, nil, 1)
	elseif BUILDERS[look] then
		BUILDERS[look](model, stats, top, size)
		DefenseModel.poseStrike(model, 0)
		DefenseModel.poseAim(model, nil, 1)
	else
		body.Transparency = 0
		buildArrowhead(model, size, top)
	end
	Skins.paint(model, skin)
	return model
end

-- Placement previews of a defense that pushes the way it faces (`push` "Facing"): a flat arrow floating
-- FACING_ARROW_GAP studs past the model's farthest part out from the surface (below a hanging log), pointing the
-- way it faces. Call after the model is built. Its parts are
-- "FacingArrow" (shaft) and "FacingArrowHead" (two wedges, kept a hair apart so no faces meet).
local FACING_ARROW_GAP = 1.5
local FACING_ARROW = { shaft = 2.4, shaftWidth = 0.7, head = 1.6, headWidth = 2.4, thick = 0.2, seam = 0.02 }
-- How see-through `tint` leaves the arrow, so it stands out from the preview.
local FACING_ARROW_TRANSPARENCY = 0.1

function DefenseModel.addFacingArrow(model: Model, cframe: CFrame, size: Vector3)
	local a = FACING_ARROW
	local total = a.shaft + a.head
	local out = cframe.UpVector
	local farthest = size.Y / 2
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local half = part.Size / 2
			local reach = math.abs(part.CFrame.RightVector:Dot(out)) * half.X
				+ math.abs(part.CFrame.UpVector:Dot(out)) * half.Y
				+ math.abs(part.CFrame.LookVector:Dot(out)) * half.Z
			farthest = math.max(farthest, (part.Position - cframe.Position):Dot(out) + reach)
		end
	end
	-- Centered over the body, -Z forward; the head's back edge at z = total / 2 - a.head.
	local frame = cframe * CFrame.new(0, farthest + FACING_ARROW_GAP, 0)
	local headBack = total / 2 - a.head
	local shaft = makePart("FacingArrow", model)
	shaft.Material = Enum.Material.Neon
	shaft.Size = Vector3.new(a.shaftWidth, a.thick, a.shaft)
	shaft.CFrame = frame * CFrame.new(0, 0, headBack + a.seam + a.shaft / 2)
	for _, side in { 1, -1 } do
		local wedge = Instance.new("WedgePart")
		wedge.Name = "FacingArrowHead"
		wedge.Anchored = true
		wedge.CanCollide = false
		wedge.CanTouch = false
		wedge.Material = Enum.Material.Neon
		-- The wedge's Y (its tall edge) turned to lie sideways; its point is forward on the center line.
		wedge.Size = Vector3.new(a.thick, a.headWidth / 2, a.head)
		wedge.CFrame = frame
			* CFrame.new(side * (a.headWidth / 4 + a.seam / 2), 0, headBack - a.head / 2)
			* CFrame.Angles(0, 0, -side * math.pi / 2)
		wedge.Parent = model
	end
end

-- Tints every part of a preview model and makes it see-through.
function DefenseModel.tint(model: Model, color: Color3, transparency: number)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Color = color
			part.Transparency = if part == model.PrimaryPart
				then 1
				elseif string.find(part.Name, "^FacingArrow") then FACING_ARROW_TRANSPARENCY
				else transparency
			part.CanQuery = false
			part.CanCollide = false
		elseif part:IsA("Light") then
			part.Enabled = false
		end
	end
end

-- A see-through, non-colliding part showing `zone` (place it with `placeZone`).
function DefenseModel.zonePart(): Part
	local part = makePart("Zone", nil)
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.ForceField
	part.Transparency = 0.2
	return part
end

-- Moves and shapes a zonePart to show `zone`, in `color`. Drawn ZONE_INSET smaller on every side, so its faces
-- don't z-fight the floor, wall or ceiling it starts from.
local ZONE_INSET = 0.08
function DefenseModel.placeZone(part: Part, zone: Types.Zone, color: Color3)
	local size = zone.size - Vector3.one * (ZONE_INSET * 2)
	part.Color = color
	if zone.round then
		-- Cylinders stand along their X axis.
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(size.Y, size.X, size.Z)
		part.CFrame = zone.cframe * CFrame.Angles(0, 0, math.pi / 2)
	else
		part.Shape = Enum.PartType.Block
		part.Size = size
		part.CFrame = zone.cframe
	end
end

return DefenseModel
