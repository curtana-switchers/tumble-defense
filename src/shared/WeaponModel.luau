--!strict
-- A weapon's held Tool, built from Parts by its framework's model. Built on the server; clients pose a model's
-- moving parts locally (WeaponAnimator). Ray weapons' "Muzzle" part is where tracers start. In the Handle's
-- space the weapon points along -Z with +Y up. Every part hangs off the Handle on a Weld (`attach`); the Repeater
-- Crossbow's moving parts (LimbL/LimbR, StringL/StringR, Lever and LeverGrip) are posed by `poseCrossbow`, the
-- bow's (LimbTop/LimbBottom, their nocks, StringTop/StringBottom and the nocked arrow) by `poseBow`. No two parts
-- share a face plane where they overlap.
-- Clockwork (M10, as DefenseModel's): every model wears brass trim (bands, `rivets`); only a weapon with a mechanism
-- wears a `cog` (the crossbows' pump, winch and spool, the bomb's timer; the Sunbeam Staff's rays turn instead), on a
-- +X face (the side the thumbnails and the over-the-shoulder camera see). WeaponAnimator turns them (`turnCogs`): a
-- click per strike, a steady spin while a beam burns; less often in low detail. Blades, hafts and bows have no cog.
local Skins = require(script.Parent.Skins)
local Types = require(script.Parent.Types)
local WeaponRules = require(script.Parent.WeaponRules)

local WeaponModel = {}

-- The held Tool's name in the character.
WeaponModel.TOOL_NAME = "Weapon"

local WOOD = Color3.fromRGB(140, 95, 55)
local DARK_WOOD = Color3.fromRGB(90, 60, 40)
local BRASS = Color3.fromRGB(230, 190, 70)
local STRING = Color3.fromRGB(245, 245, 235)
local LEATHER = Color3.fromRGB(70, 45, 30)
local PALE_WOOD = Color3.fromRGB(220, 200, 170)
local STEEL = Color3.fromRGB(190, 195, 200)
local POLISHED_STEEL = Color3.fromRGB(230, 235, 240)
local GLOW = Color3.fromRGB(255, 225, 150) -- the Greatsword's Momentum (showStreak)
local ALONG_Z = CFrame.Angles(0, math.pi / 2, 0) -- turns a Cylinder's X axis along the Handle's Z
local ALONG_Y = CFrame.Angles(0, 0, math.pi / 2) -- and along its Y
-- Clockwork: cogs darker than the brass trim (DefenseModel's GEAR), a tooth's width as a share of the pitch, how far a
-- tooth reaches into the disc, and a rivet's size.
local GEAR = Color3.fromRGB(170, 125, 45)
local COG_TOOTH = 0.5
local COG_OVERLAP = 0.06
local RIVET = 0.14

-- Crossbow: each limb's hinge (the +X one; the other mirrors), length and how far back it bends drawn; where
-- the string is latched drawn; the lever's hinge, length, and how far it lifts at the top of a pump.
local LIMB_HINGE = Vector3.new(0.25, 0.7, -1.92)
local LIMB = Vector3.new(1.4, 0.22, 0.2)
local LIMB_DRAWN = math.rad(25)
local LATCH = Vector3.new(0, 0.7, -0.2)
local STRING_WIDTH = 0.06
local LEVER_HINGE = Vector3.new(0.33, 0.85, -1.55)
local LEVER_LENGTH = 1.6
local LEVER_LIFT = math.rad(55)

-- Bow: each limb's hinge (the top one; the bottom mirrors), length, sweep back toward the string and how much
-- further a full draw bends it; how far a full draw pulls the string back; the arrow's length; and the yaw of the
-- bow in the hand, so the arm angled in before the chest holds it pointing straight ahead.
local BOW_HINGE = Vector3.new(0, 0.7, -0.3)
local BOW_LIMB = 1.8
local BOW_SWEEP = 0.25
local BOW_BEND = 0.2
local BOW_DRAW = 1.1
local ARROW_LENGTH = 2.8
local FAN_STEP = 0.03
local BOW_GRIP_YAW = math.rad(30)

local function darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

local function makePart(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Parent = parent
	return part
end

-- A part held `at` in the Handle's space by a Weld named "Weld", which posing moves.
local function attach(
	handle: Part,
	name: string,
	size: Vector3,
	color: Color3,
	at: CFrame,
	material: Enum.Material?,
	shape: Enum.PartType?
): Part
	local part = makePart(name, size, color, handle.Parent :: Instance)
	part.Material = material or Enum.Material.SmoothPlastic
	if shape then
		part.Shape = shape
	end
	local weld = Instance.new("Weld")
	weld.Part0 = handle
	weld.Part1 = part
	weld.C0 = at
	weld.Parent = part
	return part
end

-- Marks `part` to turn on `axle` (in its root's space; about the axle's +Y) with `turnCogs`.
local function turns(part: BasePart, axle: CFrame)
	local weld = part:FindFirstChild("Weld") :: Weld
	part:SetAttribute("CogAxle", axle)
	part:SetAttribute("CogRest", axle:Inverse() * weld.C0)
end

-- Clockwork (M10, as DefenseModel's): a cog of `root` with its axle along `axle`'s +Y (in `root`'s space): `teeth`
-- box teeth round pitch circle `radius`, `depth` deep, on a disc `thick` thick, a brass hub cap poking out of both
-- faces. Its parts turn on the axle with `turnCogs`.
local function cog(root: Part, axle: CFrame, teeth: number, radius: number, depth: number, thick: number)
	local inner = radius - depth / 2
	local parts = {
		attach(
			root,
			"Cog",
			Vector3.new(thick, 2 * inner, 2 * inner),
			GEAR,
			axle * ALONG_Y,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		),
	}
	local width = 2 * math.pi * radius / teeth * COG_TOOTH
	for k = 0, teeth - 1 do
		table.insert(
			parts,
			attach(
				root,
				"CogTooth",
				Vector3.new(width, thick - 0.04, depth + COG_OVERLAP),
				GEAR,
				axle * CFrame.Angles(0, k * 2 * math.pi / teeth, 0) * CFrame.new(0, 0, -(radius - COG_OVERLAP / 2)),
				Enum.Material.Metal
			)
		)
	end
	table.insert(
		parts,
		attach(
			root,
			"CogCap",
			Vector3.new(thick + 0.08, 0.8 * inner, 0.8 * inner),
			BRASS,
			axle * ALONG_Y,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
	)
	for _, part in parts do
		turns(part, axle)
	end
end

-- Brass rivets on `root` at `points` (its space).
local function rivets(root: Part, points: { Vector3 }, size: number?)
	for _, at in points do
		attach(
			root,
			"Rivet",
			Vector3.one * (size or RIVET),
			BRASS,
			CFrame.new(at),
			Enum.Material.Metal,
			Enum.PartType.Ball
		)
	end
end

-- `count` rivets round a haft along the Handle's Z at `z`, `radius` out.
local function ringRivets(root: Part, z: number, radius: number, count: number, size: number?)
	local points = {}
	for k = 0, count - 1 do
		local angle = (k + 0.5) * 2 * math.pi / count
		table.insert(points, Vector3.new(math.cos(angle) * radius, math.sin(angle) * radius, z))
	end
	rivets(root, points, size)
end

-- A cog's axle along the Handle's +X (a cog on a +X face), centred at `at`.
local function sideAxle(at: Vector3): CFrame
	return CFrame.new(at) * CFrame.Angles(0, 0, -math.pi / 2)
end

-- A cog's axle along the Handle's Z (a collar round a haft) at `z`.
local function hiltAxle(z: number): CFrame
	return CFrame.new(0, 0, z) * CFrame.Angles(math.pi / 2, 0, 0)
end

-- Every cog part of a tool (cached; tools don't change their parts).
local cogParts: { [Instance]: { BasePart } } = setmetatable({}, { __mode = "k" }) :: any

-- Turns every cog of `tool` to `angle` radians on its axle (WeaponAnimator: a click per strike, a channel's steady
-- spin). Client only; less often in low detail (the caller's check).
function WeaponModel.turnCogs(tool: Instance, angle: number)
	local parts: { BasePart } = cogParts[tool]
	if not parts then
		local found: { BasePart } = {}
		for _, part in tool:GetDescendants() do
			if part:IsA("BasePart") and part:GetAttribute("CogAxle") then
				table.insert(found, part)
			end
		end
		cogParts[tool] = found
		parts = found
	end
	for _, part in parts do
		local weld = part:FindFirstChild("Weld")
		local axle, rest = part:GetAttribute("CogAxle"), part:GetAttribute("CogRest")
		if weld and weld:IsA("Weld") and typeof(axle) == "CFrame" and typeof(rest) == "CFrame" then
			weld.C0 = axle * CFrame.Angles(0, angle, 0) * rest
		end
	end
end

local function place(tool: Tool, name: string, at: CFrame, size: Vector3?)
	local part = tool:FindFirstChild(name)
	local weld = part and part:FindFirstChild("Weld")
	if part and part:IsA("BasePart") and weld and weld:IsA("Weld") then
		weld.C0 = at
		if size then
			part.Size = size
		end
	end
end

-- Poses a crossbow Tool: `draw` 1 = cocked (limbs bent back, string latched, lever down), 0 = just shot (limbs
-- straight, string straight between their tips); the lever lifts and drops again on the way back to 1.
function WeaponModel.poseCrossbow(tool: Tool, draw: number)
	local bend = LIMB_DRAWN * draw
	local tips = {}
	for _, side in { -1, 1 } do
		local hinge = CFrame.new(LIMB_HINGE.X * side, LIMB_HINGE.Y, LIMB_HINGE.Z) * CFrame.Angles(0, -side * bend, 0)
		place(tool, if side < 0 then "LimbL" else "LimbR", hinge * CFrame.new(side * LIMB.X / 2, 0, 0))
		tips[side] = (hinge * CFrame.new(side * LIMB.X, 0, 0)).Position
	end
	local nock = ((tips[-1] + tips[1]) / 2):Lerp(LATCH, draw)
	for _, side in { -1, 1 } do
		local length = (nock - tips[side]).Magnitude
		place(
			tool,
			if side < 0 then "StringL" else "StringR",
			CFrame.lookAt(tips[side], nock) * CFrame.new(0, 0, -length / 2),
			Vector3.new(STRING_WIDTH, STRING_WIDTH, length)
		)
	end
	-- Lifting turns the lever's back end up about its front hinge.
	local lever = CFrame.new(LEVER_HINGE) * CFrame.Angles(-LEVER_LIFT * math.sin(math.pi * draw), 0, 0)
	place(tool, "Lever", lever * CFrame.new(0, 0, LEVER_LENGTH / 2))
	place(tool, "LeverGrip", lever * CFrame.new(-0.36, 0, LEVER_LENGTH))
end

-- A bow limb's tip with `bend` radians of extra sweep, `side` 1 for the top limb and -1 for the bottom.
local function bowHinge(side: number, bend: number): CFrame
	return CFrame.new(0, side * BOW_HINGE.Y, BOW_HINGE.Z) * CFrame.Angles(side * (BOW_SWEEP + bend), 0, 0)
end

-- Where a bow's string is pulled to, in the Handle's space, at `pull` (0 = at rest, 1 = fully drawn).
function WeaponModel.bowNock(pull: number, limb: number?): Vector3
	local rest = (bowHinge(1, 0) * CFrame.new(0, limb or BOW_LIMB, 0)).Position.Z
	return Vector3.new(0, 0, rest + BOW_DRAW * pull)
end

-- The length of a bow Tool's limbs.
function WeaponModel.bowLimb(tool: Tool): number
	local limb = tool:FindFirstChild("LimbTop")
	return if limb and limb:IsA("BasePart") then limb.Size.Y else BOW_LIMB
end

-- Poses a bow Tool: the string pulled back `pull` of a full draw (the limbs bending with it), the arrow on it
-- when `nocked`.
function WeaponModel.poseBow(tool: Tool, pull: number, nocked: boolean)
	local limb = WeaponModel.bowLimb(tool)
	local nock = WeaponModel.bowNock(pull, limb)
	for _, side in { 1, -1 } do
		local hinge = bowHinge(side, BOW_BEND * pull)
		local name = if side > 0 then "Top" else "Bottom"
		place(tool, `Limb{name}`, hinge * CFrame.new(0, side * limb / 2, 0))
		local tip = (hinge * CFrame.new(0, side * limb, 0)).Position
		place(tool, `Nock{name}`, CFrame.new(tip))
		local length = (nock - tip).Magnitude
		place(
			tool,
			`String{name}`,
			CFrame.lookAt(tip, nock) * CFrame.new(0, 0, -length / 2),
			Vector3.new(STRING_WIDTH, STRING_WIDTH, length)
		)
	end
	local arrow = CFrame.new(nock)
	place(tool, "Arrow", arrow * CFrame.new(0, 0, -ARROW_LENGTH / 2))
	place(tool, "ArrowHead", arrow * CFrame.new(0, 0, -ARROW_LENGTH - 0.1) * CFrame.Angles(0, 0, math.pi / 4))
	place(tool, "FletchA", arrow * CFrame.new(0, 0, -0.35))
	place(tool, "FletchB", arrow * CFrame.new(0, 0, -0.35))
	local names = { "Arrow", "ArrowHead", "FletchA", "FletchB" }
	-- A Volley Bow's other arrows, fanned from the nock.
	local i = 1
	local fanned = tool:FindFirstChild(`Fan{i}`)
	while fanned do
		local yaw = fanned:GetAttribute("Yaw") :: number
		-- Each a little higher, so the shafts' flat faces never share a plane.
		local side = arrow * CFrame.new(0, i * FAN_STEP, 0) * CFrame.Angles(0, yaw, 0)
		place(tool, `Fan{i}`, side * CFrame.new(0, 0, -ARROW_LENGTH / 2))
		place(tool, `FanHead{i}`, side * CFrame.new(0, 0, -ARROW_LENGTH - 0.1) * CFrame.Angles(0, 0, math.pi / 4))
		table.insert(names, `Fan{i}`)
		table.insert(names, `FanHead{i}`)
		i += 1
		fanned = tool:FindFirstChild(`Fan{i}`)
	end
	for _, name in names do
		local part = tool:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			part.Transparency = if nocked then 0 else 1
		end
	end
end

-- A wooden stock under the arm, a brass nose (the Muzzle) and a bow across the front, cocked. On top, the form's
-- kit: a magazine of bolts and a pump lever (Repeater), one heavy bolt and a winch (Arbalest), or a line spool
-- and a hook on the nose (Hook).
local function buildCrossbow(tool: Tool, handle: Part, stats: Types.WeaponStats)
	handle.Color = DARK_WOOD
	attach(handle, "Stock", Vector3.new(0.5, 0.45, 3), WOOD, CFrame.new(0, 0.4, -0.5))
	attach(handle, "Butt", Vector3.new(0.6, 0.7, 0.8), DARK_WOOD, CFrame.new(0, 0.35, 1.2))
	attach(handle, "Muzzle", Vector3.new(0.6, 0.55, 0.3), BRASS, CFrame.new(0, 0.62, -1.95))
	attach(handle, "LimbL", LIMB, stats.color, CFrame.identity)
	attach(handle, "LimbR", LIMB, stats.color, CFrame.identity)
	attach(handle, "StringL", Vector3.one * STRING_WIDTH, STRING, CFrame.identity)
	attach(handle, "StringR", Vector3.one * STRING_WIDTH, STRING, CFrame.identity)
	if stats.crossbowKit == "Arbalest" then
		attach(handle, "Bolt", Vector3.new(0.16, 0.16, 2.2), DARK_WOOD, CFrame.new(0, 0.7, -1.1), Enum.Material.Wood)
		attach(
			handle,
			"BoltHead",
			Vector3.new(0.3, 0.3, 0.4),
			STEEL,
			CFrame.new(0, 0.7, -2.35) * CFrame.Angles(0, 0, math.pi / 4),
			Enum.Material.Metal
		)
		attach(handle, "BoltFletch", Vector3.new(0.04, 0.34, 0.4), stats.color, CFrame.new(0, 0.82, -0.15))
		attach(
			handle,
			"Winch",
			Vector3.new(0.9, 0.36, 0.36),
			BRASS,
			CFrame.new(0, 0.78, 0.55),
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
		for _, side in { -1, 1 } do
			attach(handle, "WinchArm", Vector3.new(0.08, 0.55, 0.12), DARK_WOOD, CFrame.new(side * 0.5, 0.95, 0.55))
		end
	elseif stats.crossbowKit == "Hook" then
		attach(
			handle,
			"Spool",
			Vector3.new(0.54, 0.62, 0.62),
			stats.color,
			CFrame.new(0, 0.9, -0.7),
			Enum.Material.Fabric,
			Enum.PartType.Cylinder
		)
		attach(
			handle,
			"HookShank",
			Vector3.new(0.14, 0.14, 0.95),
			STEEL,
			CFrame.new(0, 0.62, -2.5),
			Enum.Material.Metal
		)
		for _, side in { -1, 1 } do
			attach(
				handle,
				"HookBarb",
				Vector3.new(0.12, 0.13 + side * 0.04, 0.55),
				STEEL,
				CFrame.new(side * 0.158, 0.62, -2.75) * CFrame.Angles(0, side * math.rad(35), 0),
				Enum.Material.Metal
			)
		end
	else
		attach(handle, "Magazine", Vector3.new(0.4, 0.6, 1.1), stats.color, CFrame.new(0, 0.875, -1.05))
		for _, x in { -0.08, 0.08 } do
			attach(handle, "Fletching", Vector3.new(0.08, 0.25, 0.3), STRING, CFrame.new(x, 1.2, -0.6))
		end
		attach(handle, "Lever", Vector3.new(0.12, 0.12, LEVER_LENGTH), BRASS, CFrame.identity)
		attach(handle, "LeverGrip", Vector3.new(0.75, 0.14, 0.14), DARK_WOOD, CFrame.identity)
	end
	-- Clockwork: a riveted brass band round the stock's front, and a cog where the kit has a mechanism, clicking round
	-- per shot: the pump's drive on the stock's right side (Repeater), a ratchet on the winch's end (Arbalest) or on
	-- the line spool's (Hook).
	attach(handle, "StockBand", Vector3.new(0.56, 0.51, 0.25), BRASS, CFrame.new(0, 0.4, -1.35), Enum.Material.Metal)
	rivets(handle, {
		Vector3.new(0.28, 0.4, -1.42),
		Vector3.new(0.28, 0.4, -1.28),
		Vector3.new(-0.28, 0.4, -1.42),
		Vector3.new(-0.28, 0.4, -1.28),
	}, 0.1)
	if stats.crossbowKit == "Arbalest" then
		cog(handle, sideAxle(Vector3.new(0.62, 0.78, 0.55)), 8, 0.26, 0.1, 0.12)
	elseif stats.crossbowKit == "Hook" then
		cog(handle, sideAxle(Vector3.new(0.35, 0.9, -0.7)), 10, 0.38, 0.12, 0.12)
	else
		cog(handle, sideAxle(Vector3.new(0.35, 0.4, 0.1)), 8, 0.3, 0.12, 0.16)
	end
	WeaponModel.poseCrossbow(tool, 1)
end

-- A steel blade up out of the fist with a darker fuller and a two-wedge point, a brass crossguard with knobbed
-- ends, a leather grip and a brass pommel; the slash poses swing it.
local function buildSword(tool: Tool, handle: Part, stats: Types.WeaponStats)
	handle.Color = LEATHER
	attach(handle, "Blade", Vector3.new(0.16, 0.8, 3.4), stats.color, CFrame.new(0, 0, -2.3), Enum.Material.Metal)
	attach(
		handle,
		"Fuller",
		Vector3.new(0.2, 0.18, 2.6),
		darken(stats.color, 0.25),
		CFrame.new(0, 0, -2),
		Enum.Material.Metal
	)
	-- A Wedge's square corner is at its bottom back, so the upper half is as built and the lower one turned over.
	for _, side in { 1, -1 } do
		attach(
			handle,
			"Point",
			Vector3.new(0.16, 0.4, 0.6),
			stats.color,
			CFrame.new(0, side * 0.2, -4.3) * CFrame.Angles(0, 0, if side < 0 then math.pi else 0),
			Enum.Material.Metal,
			Enum.PartType.Wedge
		)
		attach(
			handle,
			"Knob",
			Vector3.one * 0.4,
			BRASS,
			CFrame.new(0, side * 0.95, -0.5),
			Enum.Material.Metal,
			Enum.PartType.Ball
		)
	end
	attach(handle, "Guard", Vector3.new(0.5, 1.8, 0.3), BRASS, CFrame.new(0, 0, -0.5), Enum.Material.Metal)
	attach(handle, "Pommel", Vector3.one * 0.5, BRASS, CFrame.new(0, 0, 0.7), Enum.Material.Metal, Enum.PartType.Ball)
	-- Clockwork: rivets on the guard (a plain blade has no mechanism to wear a cog).
	rivets(handle, {
		Vector3.new(0.25, 0.58, -0.5),
		Vector3.new(0.25, -0.58, -0.5),
		Vector3.new(-0.25, 0.58, -0.5),
		Vector3.new(-0.25, -0.58, -0.5),
	})
	tool.Grip = CFrame.new(0, 0, 0.3) * CFrame.Angles(math.rad(-90), 0, 0)
end

-- A pale wooden wand with a leather wrap and brass pommel, a brass ferrule and three prongs holding a glowing
-- crystal (the Muzzle).
local function buildWand(tool: Tool, handle: Part, stats: Types.WeaponStats)
	handle.Size = Vector3.new(0.25, 0.25, 2)
	handle.Color = PALE_WOOD
	handle.Material = Enum.Material.Wood
	attach(
		handle,
		"Wrap",
		Vector3.new(0.6, 0.4, 0.4),
		LEATHER,
		CFrame.new(0, 0, 0.35) * ALONG_Z,
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	attach(handle, "Pommel", Vector3.one * 0.35, BRASS, CFrame.new(0, 0, 1.05), Enum.Material.Metal, Enum.PartType.Ball)
	attach(
		handle,
		"Ferrule",
		Vector3.new(0.25, 0.4, 0.4),
		BRASS,
		CFrame.new(0, 0, -0.9) * ALONG_Z,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	for k = 1, 3 do
		attach(
			handle,
			"Prong",
			Vector3.new(0.08, 0.08, 0.5),
			BRASS,
			CFrame.Angles(0, 0, k * 2 * math.pi / 3) * CFrame.new(0, 0.2, -1.15) * CFrame.Angles(-0.4, 0, 0),
			Enum.Material.Metal
		)
	end
	attach(
		handle,
		"Muzzle",
		Vector3.one * 0.6,
		stats.color,
		CFrame.new(0, 0, -1.3),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	-- Clockwork: rivets round the ferrule.
	ringRivets(handle, -0.9, 0.2, 3, 0.1)
	-- Held at the wrap, upright out of the fist (square to the forearm, the crystal past the knuckles), so
	-- WeaponAnimator's flick tips it forward.
	tool.Grip = CFrame.new(0, 0, 0.35) * CFrame.Angles(math.rad(-90), 0, 0)
end

-- A long dark staff held upright in the fist (WeaponAnimator tilts its head forward to cast), a leather grip, a brass
-- collar and a sunburst of brass rays around a glowing orb at the tip (the Muzzle).
local function buildStaff(tool: Tool, handle: Part, stats: Types.WeaponStats)
	handle.Size = Vector3.new(0.3, 0.3, 5)
	handle.Color = DARK_WOOD
	handle.Material = Enum.Material.Wood
	attach(
		handle,
		"Wrap",
		Vector3.new(0.9, 0.44, 0.44),
		LEATHER,
		CFrame.new(0, 0, 0.8) * ALONG_Z,
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	attach(
		handle,
		"Collar",
		Vector3.new(0.3, 0.5, 0.5),
		BRASS,
		CFrame.new(0, 0, -2.35) * ALONG_Z,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	for k = 1, 8 do
		attach(
			handle,
			"Ray",
			Vector3.new(0.1, 0.65, 0.07),
			BRASS,
			CFrame.new(0, 0, -2.85) * CFrame.Angles(0, 0, k * math.pi / 4 + 0.13) * CFrame.new(0, 0.75, 0),
			Enum.Material.Metal
		)
	end
	attach(
		handle,
		"Muzzle",
		Vector3.one * 0.8,
		stats.color,
		CFrame.new(0, 0, -2.85),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	-- Clockwork: the sunburst of rays turns like a cog while the beam burns (no cog added), rivets round the collar.
	for _, ray in tool:GetChildren() do
		if ray.Name == "Ray" and ray:IsA("BasePart") then
			turns(ray, hiltAxle(-2.85))
		end
	end
	ringRivets(handle, -2.35, 0.25, 4, 0.12)
	tool.Grip = CFrame.new(0, 0, 0.8) * CFrame.Angles(math.rad(-90), 0, 0)
end

-- An open book held level on the palm, leather boards, cream pages fanned up from the spine, a brass clasp, and a
-- glowing rune floating above it (the Muzzle).
local function buildBook(tool: Tool, handle: Part, stats: Types.WeaponStats)
	handle.Size = Vector3.new(0.2, 1.5, 0.2)
	handle.Color = LEATHER
	handle.Material = Enum.Material.Fabric
	for side = -1, 1, 2 do
		local tilt = CFrame.new(side * 0.62, 0, -0.08) * CFrame.Angles(0, side * math.rad(12), 0)
		attach(
			handle,
			"Board",
			Vector3.new(1.2, 1.6, 0.08),
			stats.color:Lerp(LEATHER, 0.65),
			tilt,
			Enum.Material.Fabric
		)
		attach(
			handle,
			"Pages",
			Vector3.new(1.08, 1.42, 0.16),
			Color3.fromRGB(240, 230, 205),
			tilt * CFrame.new(0, 0, -0.12),
			Enum.Material.SmoothPlastic
		)
	end
	attach(handle, "Clasp", Vector3.new(0.3, 0.26, 0.26), BRASS, CFrame.new(0, 0, -0.05), Enum.Material.Metal)
	-- Clockwork: brass studs on the boards' outer corners.
	for side = -1, 1, 2 do
		local tilt = CFrame.new(side * 0.62, 0, -0.08) * CFrame.Angles(0, side * math.rad(12), 0)
		for _, y in { -0.68, 0.68 } do
			rivets(handle, { (tilt * CFrame.new(side * 0.48, y, 0.04)).Position })
		end
	end
	attach(
		handle,
		"Muzzle",
		Vector3.one * 0.55,
		stats.color,
		CFrame.new(0, 0, -1),
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	tool.Grip = CFrame.new(0, 0, 0.3) * CFrame.Angles(math.rad(-90), 0, 0)
end

-- Held upright in the fist, string toward the player: a dark riser (the Muzzle) with a leather grip, limbs swept
-- back toward the player with brass nocks, a string from each tip to where it is drawn, and an arrow on it with a
-- steel head and fletching in the bow's color. Posed fully drawn.
local function buildBow(tool: Tool, handle: Part, stats: Types.WeaponStats)
	handle.Transparency = 1
	attach(handle, "Muzzle", Vector3.new(0.32, 1.4, 0.36), DARK_WOOD, CFrame.new(0, 0, -0.3), Enum.Material.Wood)
	attach(handle, "Wrap", Vector3.new(0.38, 0.6, 0.42), LEATHER, CFrame.new(0, 0, -0.3), Enum.Material.Fabric)
	for _, name in { "Top", "Bottom" } do
		attach(
			handle,
			`Limb{name}`,
			Vector3.new(0.24, stats.bowLimb or BOW_LIMB, 0.24),
			stats.color,
			CFrame.new(),
			Enum.Material.Wood
		)
		attach(handle, `Nock{name}`, Vector3.one * 0.22, BRASS, CFrame.new(), Enum.Material.Metal, Enum.PartType.Ball)
		attach(handle, `String{name}`, Vector3.one * STRING_WIDTH, STRING, CFrame.new())
	end
	attach(handle, "Arrow", Vector3.new(0.1, 0.1, ARROW_LENGTH), WOOD, CFrame.new(), Enum.Material.Wood)
	attach(handle, "ArrowHead", Vector3.new(0.2, 0.2, 0.45), STEEL, CFrame.new(), Enum.Material.Metal)
	attach(handle, "FletchA", Vector3.new(0.03, 0.3, 0.5), stats.color, CFrame.new(), Enum.Material.Fabric)
	attach(handle, "FletchB", Vector3.new(0.3, 0.06, 0.46), stats.color, CFrame.new(), Enum.Material.Fabric)
	local fan = stats.fan
	if fan then
		local made = 0
		for i = 1, fan.count do
			local share = (i - 1) / (fan.count - 1) - 0.5
			if math.abs(share) > 1e-3 then
				made += 1
				local side = attach(
					handle,
					`Fan{made}`,
					Vector3.new(0.1, 0.1, ARROW_LENGTH),
					WOOD,
					CFrame.new(),
					Enum.Material.Wood
				)
				side:SetAttribute("Yaw", math.rad(fan.spread) * share)
				attach(handle, `FanHead{made}`, Vector3.new(0.2, 0.2, 0.45), STEEL, CFrame.new(), Enum.Material.Metal)
			end
		end
	end
	-- Clockwork: rivets on the riser above and below the hand.
	rivets(handle, {
		Vector3.new(0.16, 0.5, -0.3),
		Vector3.new(0.16, -0.5, -0.3),
		Vector3.new(-0.16, 0.5, -0.3),
		Vector3.new(-0.16, -0.5, -0.3),
	}, 0.1)
	WeaponModel.poseBow(tool, 1, true)
	tool.Grip = CFrame.Angles(0, BOW_GRIP_YAW, 0)
end

-- A round flask-bomb held in the palm: a dark glass ball, a coloured band, a cork and a short lit fuse.
local function buildBomb(handle: Part, stats: Types.WeaponStats)
	handle.Transparency = 1
	local dark = Color3.fromRGB(45, 45, 55)
	local ball, ballSize = Enum.PartType.Ball, Vector3.one * 1.5
	attach(handle, "Bomb", ballSize, dark, CFrame.new(0, 0.5, -0.3), Enum.Material.Glass, ball)
	attach(
		handle,
		"Band",
		Vector3.new(0.3, 1.58, 1.58),
		stats.color,
		CFrame.new(0, 0.5, -0.3) * ALONG_Y,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	attach(
		handle,
		"Cork",
		Vector3.new(0.35, 0.5, 0.5),
		Color3.fromRGB(150, 110, 70),
		CFrame.new(0, 1.35, -0.3) * ALONG_Y,
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	attach(
		handle,
		"Fuse",
		Vector3.new(0.45, 0.1, 0.1),
		Color3.fromRGB(210, 200, 170),
		CFrame.new(0, 1.73, -0.3) * ALONG_Y,
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	attach(handle, "Spark", Vector3.one * 0.22, stats.color, CFrame.new(0, 2, -0.3), Enum.Material.Neon, ball)
	-- Clockwork: a wind-up timer cog on the band's side that clicks round per throw, rivets round the band.
	cog(handle, sideAxle(Vector3.new(0.87, 0.5, -0.3)), 8, 0.28, 0.1, 0.12)
	local studs = {}
	for k = 1, 3 do
		local angle = k * math.pi / 2
		table.insert(studs, Vector3.new(math.cos(angle) * 0.79, 0.5, -0.3 + math.sin(angle) * 0.79))
	end
	rivets(handle, studs, 0.12)
end

-- A flat V with rounded tips and painted stripes. Its "Boomerang" part is what flies (WeaponController).
local function buildBoomerang(handle: Part, stats: Types.WeaponStats)
	handle.Transparency = 1
	local stripe = stats.color:Lerp(Color3.new(1, 1, 1), 0.6)
	attach(handle, "Boomerang", Vector3.new(2.4, 0.25, 0.6), stats.color, CFrame.new(0.9, 0, 0), Enum.Material.Wood)
	attach(handle, "Arm", Vector3.new(0.6, 0.25, 1.8), stats.color, CFrame.new(0, 0, -1.2), Enum.Material.Wood)
	attach(
		handle,
		"Tip",
		Vector3.new(0.3, 0.6, 0.6),
		stats.color,
		CFrame.new(2.1, 0, 0) * ALONG_Y,
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	attach(
		handle,
		"Tip",
		Vector3.new(0.3, 0.6, 0.6),
		stats.color,
		CFrame.new(0, 0, -2.1) * ALONG_Y,
		Enum.Material.Wood,
		Enum.PartType.Cylinder
	)
	for _, at in { 1.1, 1.45 } do
		attach(handle, "Stripe", Vector3.new(0.15, 0.29, 0.62), stripe, CFrame.new(at, 0, 0))
		attach(handle, "Stripe", Vector3.new(0.62, 0.29, 0.15), stripe, CFrame.new(0, 0, -at))
	end
	-- Clockwork: a brass stud on each tip.
	rivets(handle, { Vector3.new(2.1, 0.15, 0), Vector3.new(0, 0.15, -2.1) }, 0.18)
end

-- A dark wooden haft with a leather grip and brass pommel; an iron head across the end, faces out along the swing
-- (+-Y) with brass bands and a spike on top.
local function buildHammer(tool: Tool, handle: Part, stats: Types.WeaponStats)
	handle.Size = Vector3.new(0.35, 0.35, 3.2)
	handle.Color = DARK_WOOD
	handle.Material = Enum.Material.Wood
	attach(
		handle,
		"Wrap",
		Vector3.new(1, 0.55, 0.55),
		LEATHER,
		CFrame.new(0, 0, -1) * ALONG_Z,
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	attach(handle, "Pommel", Vector3.one * 0.5, BRASS, CFrame.new(0, 0, -1.65), Enum.Material.Metal, Enum.PartType.Ball)
	attach(
		handle,
		"Head",
		Vector3.new(1.4, 2, 1.4),
		darken(stats.color, 0.2),
		CFrame.new(0, 0, 1.6),
		Enum.Material.Metal
	)
	for _, side in { -1, 1 } do
		attach(
			handle,
			"Face",
			Vector3.new(0.35, 1.7, 1.7),
			stats.color,
			CFrame.new(0, side * 1.05, 1.6) * ALONG_Y,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
		attach(handle, "Band", Vector3.new(1.5, 0.18, 1.5), BRASS, CFrame.new(0, side * 0.55, 1.6), Enum.Material.Metal)
	end
	attach(
		handle,
		"Spike",
		Vector3.new(0.4, 0.4, 0.6),
		BRASS,
		CFrame.new(0, 0, 2.55) * CFrame.Angles(0, 0, math.pi / 4),
		Enum.Material.Metal
	)
	-- Clockwork: rivets on the bands.
	local studs = {}
	for _, side in { -1, 1 } do
		for _, x in { -0.75, 0.75 } do
			for _, z in { 1.2, 2 } do
				table.insert(studs, Vector3.new(x, side * 0.55, z))
			end
		end
	end
	rivets(handle, studs)
	-- Held at the bottom of the handle, which points 60 degrees forward of the arm (down-forward with the arm
	-- hanging), so WeaponAnimator's swing ends head-down in front.
	tool.Grip = CFrame.new(0, 0, -1) * CFrame.fromOrientation(math.rad(-60), math.rad(180), 0)
end

-- Where each two-handed model's left hand holds its haft, along the Handle's Z: its favourite spot, the stretch it may
-- slide along to stay reachable and out of the body, and where the right hand is (WeaponAnimator).
export type LeftGrip = { at: number, low: number, high: number, right: number }
WeaponModel.LEFT_GRIP = table.freeze({
	Spear = { at = 0.8, low = 0, high = 3.6, right = 2 },
	Halberd = { at = 2.5, low = -0.5, high = 3.2, right = 1.5 },
	Greatsword = { at = 0.55, low = 0.1, high = 1, right = -0.45 },
	Maul = { at = -0.6, low = -1.9, high = 0.1, right = -1.4 },
} :: { [string]: LeftGrip })

-- A long haft with a leather wrap along its back half, a brass socket and band, and a leaf-shaped head at -Z. Its
-- line runs under the fist along the forearm, so the arm reaching out drives it straight ahead.
local function buildSpear(tool: Tool, handle: Part, stats: Types.WeaponStats)
	handle.Size = Vector3.new(0.3, 0.3, 9)
	handle.Color = WOOD
	handle.Material = Enum.Material.Wood
	attach(
		handle,
		"Wrap",
		Vector3.new(2.2, 0.42, 0.42),
		LEATHER,
		CFrame.new(0, 0, 2.6) * ALONG_Z,
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	attach(handle, "Butt", Vector3.one * 0.45, BRASS, CFrame.new(0, 0, 4.6), Enum.Material.Metal, Enum.PartType.Ball)
	attach(
		handle,
		"Socket",
		Vector3.new(1, 0.42, 0.42),
		BRASS,
		CFrame.new(0, 0, -4.3) * ALONG_Z,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	attach(
		handle,
		"Band",
		Vector3.new(0.3, 0.52, 0.52),
		stats.color,
		CFrame.new(0, 0, -3.5) * ALONG_Z,
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	attach(handle, "Blade", Vector3.new(0.14, 0.7, 1.6), stats.color, CFrame.new(0, 0, -5.2), Enum.Material.Metal)
	for _, side in { 1, -1 } do
		attach(
			handle,
			"Point",
			Vector3.new(0.14, 0.35, 0.8),
			stats.color,
			CFrame.new(0, side * 0.175, -6.4) * CFrame.Angles(0, 0, if side < 0 then math.pi else 0),
			Enum.Material.Metal,
			Enum.PartType.Wedge
		)
	end
	-- Clockwork: rivets round the socket.
	ringRivets(handle, -4.3, 0.21, 4, 0.12)
	-- The haft runs through the fist, tipped up 30 degrees from the forearm so the butt passes under the arm; the
	-- poses slope the forearm down by as much, which levels the spear.
	tool.Grip = CFrame.new(0, 0, 2) * CFrame.Angles(math.rad(-30), 0, 0)
end

-- A long haft with a steel axe blade on -Y (the side away from the player when held up; its edge polished), a hook on
-- +Y, a spike out the end and a band in the weapon's colour, held like the sword so the sweeps carry it flat.
local function buildHalberd(tool: Tool, handle: Part, stats: Types.WeaponStats)
	handle.Size = Vector3.new(0.3, 0.3, 8)
	handle.Color = DARK_WOOD
	handle.Material = Enum.Material.Wood
	attach(
		handle,
		"Wrap",
		Vector3.new(2, 0.42, 0.42),
		LEATHER,
		CFrame.new(0, 0, 2.1) * ALONG_Z,
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	attach(handle, "Pommel", Vector3.one * 0.5, BRASS, CFrame.new(0, 0, 4.1), Enum.Material.Metal, Enum.PartType.Ball)
	attach(
		handle,
		"Collar",
		Vector3.new(1.9, 0.42, 0.42),
		BRASS,
		CFrame.new(0, 0, -3.1) * ALONG_Z,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	attach(
		handle,
		"Band",
		Vector3.new(0.25, 0.5, 0.5),
		stats.color,
		CFrame.new(0, 0, -1.95) * ALONG_Z,
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	attach(handle, "Axe", Vector3.new(0.18, 1.6, 1.8), STEEL, CFrame.new(0, -0.9, -3.1), Enum.Material.Metal)
	attach(handle, "Edge", Vector3.new(0.24, 0.2, 2), POLISHED_STEEL, CFrame.new(0, -1.75, -3.1), Enum.Material.Metal)
	attach(handle, "Hook", Vector3.new(0.18, 0.6, 0.6), STEEL, CFrame.new(0, 0.35, -3.1), Enum.Material.Metal)
	attach(handle, "Spike", Vector3.new(0.14, 0.4, 1), STEEL, CFrame.new(0, 0, -4.4), Enum.Material.Metal)
	for _, side in { 1, -1 } do
		attach(
			handle,
			"Point",
			Vector3.new(0.14, 0.2, 0.5),
			STEEL,
			CFrame.new(0, side * 0.1, -5.15) * CFrame.Angles(0, 0, if side < 0 then math.pi else 0),
			Enum.Material.Metal,
			Enum.PartType.Wedge
		)
	end
	-- Clockwork: rivets in the axe's corners.
	local studs = {}
	for _, x in { -0.09, 0.09 } do
		for _, z in { -3.8, -2.4 } do
			table.insert(studs, Vector3.new(x, -1.45, z))
		end
	end
	rivets(handle, studs)
	tool.Grip = CFrame.new(0, 0, 1.5) * CFrame.Angles(math.rad(-90), 0, 0)
end

-- A two-handed sword: a long leather grip with a brass pommel, a wide brass guard with knobbed ends and a cog, and a
-- broad steel blade (orange read as wood, M10) with a fuller in the weapon's colour and a two-wedge point. Held like
-- the sword, the right hand by the guard.
local function buildGreatsword(tool: Tool, handle: Part, stats: Types.WeaponStats)
	handle.Size = Vector3.new(0.35, 0.35, 2.2)
	handle.Color = LEATHER
	handle.Material = Enum.Material.Fabric
	attach(handle, "Blade", Vector3.new(0.2, 1.1, 4.8), STEEL, CFrame.new(0, 0, -3.65), Enum.Material.Metal)
	attach(handle, "Fuller", Vector3.new(0.26, 0.24, 3.8), stats.color, CFrame.new(0, 0, -3.4), Enum.Material.Metal)
	-- Momentum's glow (showStreak): a neon strip through the fuller, wider and shorter so no face lines up with it.
	local glow = attach(handle, "Glow", Vector3.new(0.3, 0.14, 3.5), GLOW, CFrame.new(0, 0, -3.4), Enum.Material.Neon)
	glow.Transparency = 1
	for _, side in { 1, -1 } do
		attach(
			handle,
			"Point",
			Vector3.new(0.2, 0.55, 0.8),
			STEEL,
			CFrame.new(0, side * 0.275, -6.45) * CFrame.Angles(0, 0, if side < 0 then math.pi else 0),
			Enum.Material.Metal,
			Enum.PartType.Wedge
		)
		attach(
			handle,
			"Knob",
			Vector3.one * 0.5,
			BRASS,
			CFrame.new(0, side * 1.45, -1.2),
			Enum.Material.Metal,
			Enum.PartType.Ball
		)
	end
	attach(handle, "Guard", Vector3.new(0.6, 2.6, 0.4), BRASS, CFrame.new(0, 0, -1.2), Enum.Material.Metal)
	attach(handle, "Pommel", Vector3.one * 0.55, BRASS, CFrame.new(0, 0, 1.35), Enum.Material.Metal, Enum.PartType.Ball)
	-- Clockwork: rivets on the guard.
	local studs = {}
	for _, x in { -0.3, 0.3 } do
		for _, y in { -0.85, 0.85 } do
			table.insert(studs, Vector3.new(x, y, -1.2))
		end
	end
	rivets(handle, studs, 0.16)
	tool.Grip = CFrame.new(0, 0, -0.45) * CFrame.Angles(math.rad(-90), 0, 0)
end

-- One dagger on `root` (a leather grip): a short guard, a pommel and a pointed blade at -Z.
local function addDagger(root: Part, stats: Types.WeaponStats)
	root.Color = LEATHER
	root.Material = Enum.Material.Fabric
	attach(root, "Blade", Vector3.new(0.12, 0.45, 1.8), stats.color, CFrame.new(0, 0, -1.4), Enum.Material.Metal)
	for _, side in { 1, -1 } do
		attach(
			root,
			"Point",
			Vector3.new(0.12, 0.225, 0.5),
			stats.color,
			CFrame.new(0, side * 0.1125, -2.55) * CFrame.Angles(0, 0, if side < 0 then math.pi else 0),
			Enum.Material.Metal,
			Enum.PartType.Wedge
		)
	end
	attach(root, "Guard", Vector3.new(0.35, 0.9, 0.2), BRASS, CFrame.new(0, 0, -0.5), Enum.Material.Metal)
	attach(root, "Pommel", Vector3.one * 0.3, BRASS, CFrame.new(0, 0, 0.55), Enum.Material.Metal, Enum.PartType.Ball)
	-- Clockwork: a rivet each side of the guard.
	rivets(root, { Vector3.new(0.175, 0, -0.5), Vector3.new(-0.175, 0, -0.5) }, 0.12)
end

local DAGGER_GRIP = Vector3.new(0.3, 0.3, 0.9)

-- A dagger in each hand, the blade pointing up out of the top of the fist with the forearm level; stabs tip it
-- forward at the wrist. The second hangs off "OffHand", which WeaponAnimator keeps in the left hand each frame
-- (`poseOffHand`); until then it sits beside the first.
local function buildDaggers(tool: Tool, handle: Part, stats: Types.WeaponStats)
	handle.Size = DAGGER_GRIP
	addDagger(handle, stats)
	addDagger(attach(handle, "OffHand", DAGGER_GRIP, LEATHER, CFrame.new(-1.5, 0, 0)), stats)
	tool.Grip = CFrame.Angles(math.rad(-90), 0, 0)
end

-- Lights a blade's Momentum glow: 0 = off, 1 = a full streak. Nothing for a weapon without one.
function WeaponModel.showStreak(tool: Instance, share: number)
	local glow = tool:FindFirstChild("Glow")
	if glow and glow:IsA("BasePart") then
		glow.Transparency = if share > 0 then 0.75 - 0.75 * share else 1
	end
end

-- Moves the off-hand dagger to `at`, in the Handle's space.
function WeaponModel.poseOffHand(tool: Tool, at: CFrame)
	place(tool, "OffHand", at)
end

-- A long haft with a long leather wrap (both hands) and a brass pommel; a huge iron block at the end, plated on both
-- striking faces (+-Y, as the hammer). Held at the wrap's lower end at the hammer's angle.
local function buildMaul(tool: Tool, handle: Part, stats: Types.WeaponStats)
	handle.Size = Vector3.new(0.4, 0.4, 4.6)
	handle.Color = DARK_WOOD
	handle.Material = Enum.Material.Wood
	attach(
		handle,
		"Wrap",
		Vector3.new(2, 0.6, 0.6),
		LEATHER,
		CFrame.new(0, 0, -0.9) * ALONG_Z,
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	attach(handle, "Pommel", Vector3.one * 0.6, BRASS, CFrame.new(0, 0, -2.4), Enum.Material.Metal, Enum.PartType.Ball)
	attach(
		handle,
		"Head",
		Vector3.new(1.8, 2.5, 1.8),
		darken(stats.color, 0.2),
		CFrame.new(0, 0, 2),
		Enum.Material.Metal
	)
	for _, side in { -1, 1 } do
		attach(
			handle,
			"Face",
			Vector3.new(2.1, 0.35, 2.1),
			stats.color,
			CFrame.new(0, side * 1.3, 2),
			Enum.Material.Metal
		)
	end
	attach(handle, "Band", Vector3.new(1.95, 0.3, 1.95), BRASS, CFrame.new(0, 0, 2), Enum.Material.Metal)
	-- Clockwork: rivets round the band.
	rivets(handle, {
		Vector3.new(0.975, 0, 1.5),
		Vector3.new(0.975, 0, 2.5),
		Vector3.new(-0.975, 0, 1.5),
		Vector3.new(-0.975, 0, 2.5),
		Vector3.new(-0.5, 0, 0.975 + 2),
		Vector3.new(0.5, 0, 0.975 + 2),
		Vector3.new(-0.5, 0, 2 - 0.975),
		Vector3.new(0.5, 0, 2 - 0.975),
	}, 0.16)
	tool.Grip = CFrame.new(0, 0, -1.4) * CFrame.fromOrientation(math.rad(-60), math.rad(180), 0)
end

-- Where the Flail's chain starts (the top of its handle, in the Handle's space) and how long it is.
WeaponModel.FLAIL_TIP = Vector3.new(0, 0, -1.25)
WeaponModel.FLAIL_LENGTH = 2.4
local FLAIL_LINKS = 4

-- Moves the Flail's ball to `ball` (in the Handle's space) and strings its chain from the handle to it.
function WeaponModel.poseFlail(tool: Tool, ball: Vector3)
	place(tool, "Ball", CFrame.new(ball))
	local tip = WeaponModel.FLAIL_TIP
	for i = 1, FLAIL_LINKS do
		place(tool, `Link{i}`, CFrame.lookAt(tip:Lerp(ball, (i - 0.5) / FLAIL_LINKS), ball))
	end
end

-- A leather handle with a brass pommel and ring, a chain, and a spiked iron ball. Held like the sword; the ball
-- hangs free (WeaponAnimator swings it each frame).
local function buildFlail(tool: Tool, handle: Part, stats: Types.WeaponStats)
	handle.Size = Vector3.new(0.32, 0.32, 2.2)
	handle.Color = LEATHER
	handle.Material = Enum.Material.Fabric
	attach(handle, "Pommel", Vector3.one * 0.5, BRASS, CFrame.new(0, 0, 1.15), Enum.Material.Metal, Enum.PartType.Ball)
	attach(
		handle,
		"Ring",
		Vector3.one * 0.45,
		BRASS,
		CFrame.new(WeaponModel.FLAIL_TIP),
		Enum.Material.Metal,
		Enum.PartType.Ball
	)
	for i = 1, FLAIL_LINKS do
		attach(
			handle,
			`Link{i}`,
			Vector3.new(0.16, 0.16, WeaponModel.FLAIL_LENGTH / FLAIL_LINKS * 0.85),
			STEEL,
			CFrame.identity,
			Enum.Material.Metal
		)
	end
	local ball = attach(
		handle,
		"Ball",
		Vector3.one * 1.3,
		darken(stats.color, 0.3),
		CFrame.identity,
		Enum.Material.Metal,
		Enum.PartType.Ball
	)
	for _, axis in { Vector3.xAxis, -Vector3.xAxis, Vector3.yAxis, -Vector3.yAxis, Vector3.zAxis, -Vector3.zAxis } do
		attach(
			ball,
			"Spike",
			Vector3.one * 0.42,
			stats.color,
			CFrame.new(axis * 0.68) * CFrame.Angles(math.pi / 4, math.pi / 4, 0),
			Enum.Material.Metal
		)
	end
	-- Clockwork: a riveted brass band at the handle's top.
	attach(
		handle,
		"Ferrule",
		Vector3.new(0.2, 0.48, 0.48),
		BRASS,
		CFrame.new(0, 0, -1.02) * ALONG_Z,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	ringRivets(handle, -1.02, 0.24, 4, 0.1)
	WeaponModel.poseFlail(tool, WeaponModel.FLAIL_TIP + Vector3.new(0, 0, -WeaponModel.FLAIL_LENGTH))
	tool.Grip = CFrame.new(0, 0, 0.5) * CFrame.Angles(math.rad(-90), 0, 0)
end

-- The held Tool for `stats`: a hammer, a maul, a flail, a crossbow, a sword, a greatsword, twin daggers, a wand, a
-- staff, a book, a bow, a boomerang, a spear or a halberd, or nothing for fists.
-- `skin`: a weapon skin's CosmeticId (Skins).
function WeaponModel.build(stats: Types.WeaponStats, skin: string?): Tool
	stats = Skins.stats(stats, skin)
	local tool = Instance.new("Tool")
	tool.Name = WeaponModel.TOOL_NAME
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	local model = WeaponRules.modelOf(stats)
	tool.RequiresHandle = model ~= "Fists"
	if model == "Fists" then
		return tool
	end
	local handle = makePart("Handle", Vector3.new(0.4, 0.4, 1.2), Color3.fromRGB(90, 70, 60), tool)
	if model == "Crossbow" then
		buildCrossbow(tool, handle, stats)
	elseif model == "Sword" then
		buildSword(tool, handle, stats)
	elseif model == "Wand" then
		buildWand(tool, handle, stats)
	elseif model == "Bow" then
		buildBow(tool, handle, stats)
	elseif model == "Boomerang" then
		buildBoomerang(handle, stats)
	elseif model == "Bomb" then
		buildBomb(handle, stats)
	elseif model == "Spear" then
		buildSpear(tool, handle, stats)
	elseif model == "Halberd" then
		buildHalberd(tool, handle, stats)
	elseif model == "Greatsword" then
		buildGreatsword(tool, handle, stats)
	elseif model == "Daggers" then
		buildDaggers(tool, handle, stats)
	elseif model == "Maul" then
		buildMaul(tool, handle, stats)
	elseif model == "Flail" then
		buildFlail(tool, handle, stats)
	elseif model == "Staff" then
		buildStaff(tool, handle, stats)
	elseif model == "Book" then
		buildBook(tool, handle, stats)
	else
		buildHammer(tool, handle, stats)
	end
	Skins.paint(tool, skin)
	return tool
end

return WeaponModel
