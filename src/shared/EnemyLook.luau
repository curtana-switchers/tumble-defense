--!strict
-- Builds an enemy's cartoony model from Parts (a Goblin, Orc, Ogre, the Siege Troll boss...), sized to its `size`
-- and facing -Z.
-- Every part hangs off an invisible anchored Root at the body's center by a Motor6D; moving Root moves the whole
-- model. Each joint belongs to a bone (head, an arm, a leg, the weapon) that EnemyAnimator turns around its pivot
-- by setting the joint's Transform (Roblox applies those once a frame; a Weld C0 write re-solves the model each time).
-- The mount points (Attachments named in MOUNTS) that armor attaches to sit on the animated parts: Head on the
-- Head part, Chest and Front on the torso, so armor welded to them follows every pose.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Scatter = require(script.Parent.Scatter)
local Types = require(ReplicatedStorage.Shared.Types)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

-- `material` = its own material when no status overrides it (default SmoothPlastic).
export type Tinted = { part: Part, color: Color3, material: Enum.Material? }
export type Bone = "Body" | "Head" | "ArmL" | "ArmR" | "LegL" | "LegR" | "Weapon" | "Glider"
-- `Glider` = where a flyer's glider hinges (spread overhead in flight, folded onto its back on the ground).
export type Pivots = {
	Body: Vector3,
	Head: Vector3,
	ArmL: Vector3,
	ArmR: Vector3,
	LegL: Vector3,
	LegR: Vector3,
	Weapon: Vector3,
	Glider: Vector3,
}
-- `base` = the part's rest frame in Root space (the motor's Transform at rest; its C0 and C1 stay identity).
export type Joint = { motor: Motor6D, part: Part, base: CFrame, bone: Bone }
-- `tinted` = the parts that take the hurt flash and status looks (all but eyes and teeth), with their own colors.
-- `pivots` = where each bone turns, in Root space (the Weapon turns around the hand that holds it).
export type Look = {
	model: Model,
	root: Part,
	tinted: { Tinted },
	joints: { Joint },
	pivots: Pivots,
	-- The mount points by name (EnemyLook.MOUNTS).
	mounts: { [string]: Attachment },
	-- A Ranged enemy's bow (EnemyAnimator draws it), if it carries one.
	bow: BowParts?,
}

-- In Root space at rest (studs): the bow's limb tips and the string's middle (on the Weapon bone), both hands,
-- where the bow hand holds it up to shoot and where the string hand nocks and draws to. `strings` = the two
-- string halves (posed from the tips to the nock each frame), `arrow` = the nocked arrow's parts in the
-- string hand (shown only while drawing).
export type BowParts = {
	top: Vector3,
	bottom: Vector3,
	rest: Vector3,
	handR: Vector3,
	handL: Vector3,
	aimR: Vector3,
	nock: Vector3,
	drawn: Vector3,
	strings: { Joint },
	arrow: { BasePart },
}

local EnemyLook = {}

-- Popping: each bone flies off as one chunk (Scatter), this fast sideways and up, for this many seconds.
local POP_OUT = 22
local POP_UP = 30
local POP_LIFE = 2

-- Head = top of the head (helmets), Chest = front of the torso (breastplates), Front = held out in front (shields).
EnemyLook.MOUNTS = { "Head", "Chest", "Front" }
-- Attribute on the built model: its body radius in studs (the Root part is only a tiny pivot).
EnemyLook.RADIUS_ATTR = WeaponRules.RADIUS_ATTR

local EYE = Color3.new(1, 1, 1)
local PUPIL = Color3.fromRGB(25, 25, 30)
local TOOTH = Color3.fromRGB(245, 240, 220)
local HAIR = Color3.fromRGB(50, 40, 35)
local GOLD = Color3.fromRGB(230, 190, 70)
local WOOD = Color3.fromRGB(140, 95, 55)
local STRING = Color3.fromRGB(235, 225, 200)
local IRON = Color3.fromRGB(150, 155, 165)

local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis upright

local NO_PIVOTS: Pivots = {
	Body = Vector3.zero,
	Head = Vector3.zero,
	ArmL = Vector3.zero,
	ArmR = Vector3.zero,
	LegL = Vector3.zero,
	LegR = Vector3.zero,
	Weapon = Vector3.zero,
	Glider = Vector3.zero,
}

-- Part names that move with a bone other than Body; arms and legs pick a side by X.
local BONE_OF: { [string]: string } = {
	Head = "Head",
	Eye = "Head",
	Pupil = "Head",
	Ear = "Head",
	Nose = "Head",
	Mouth = "Head",
	Brow = "Head",
	Tusk = "Head",
	Topknot = "Head",
	Jaw = "Head",
	Tooth = "Head",
	Hand = "Arm",
	Fist = "Arm",
	Leg = "Leg",
	Club = "Weapon",
	ClubHead = "Weapon",
	Hood = "Head",
	Bow = "Weapon",
	String = "Weapon",
	Arrow = "Arm",
	ArrowTip = "Arm",
	Staff = "Weapon",
	Orb = "Weapon",
	Horn = "Head",
	Leaves = "Weapon",
	Branch = "Weapon",
	Sprout = "Head",
	Spike = "Weapon",
	Cap = "Head",
	Goggle = "Head",
	Lens = "Head",
	Wing = "Glider",
	Patch = "Glider",
	Spar = "Glider",
	Strap = "Glider",
}

-- A cylinder from `from` along `direction` (unit), `length` long; returns its center frame.
local function along(from: Vector3, direction: Vector3, length: number): CFrame
	local center = from + direction * length / 2
	return CFrame.lookAt(center, center + direction) * CFrame.Angles(0, math.pi / 2, 0)
end

type Builder = {
	part: (name: string, shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3) -> (),
	ball: (name: string, diameter: number, at: Vector3, color: Color3) -> (),
	eyes: (at: Vector3, apart: number, size: number) -> (),
	mounts: (head: Vector3, chest: Vector3, front: Vector3) -> (),
	-- Shoulder and hip are on the +X side and mirrored; `weapon` = the hand holding a weapon, if any.
	pivots: (neck: Vector3, shoulder: Vector3, hip: Vector3, weapon: Vector3?) -> (),
	-- A bow held upright in the +X hand at `handR`, with a nocked arrow in the -X hand at `handL`; the bow is
	-- raised to `aimR` and drawn from `nock` back to `drawn` (EnemyLook.BowParts).
	bow: (handR: Vector3, handL: Vector3, aimR: Vector3, drawn: Vector3) -> (),
	-- Makes the last part built glow (Neon, kept through status looks) with sparkles of its color.
	glow: () -> (),
	-- Where the glider (parts named in BONE_OF as "Glider") hinges; call after `pivots`.
	gliderPivot: (at: Vector3) -> (),
}

-- Positions and sizes passed to the builder are in units of the body radius.
local function newBuilder(look: Look, radius: number): Builder
	local builder = {} :: Builder

	function builder.part(name: string, shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3)
		local part = Instance.new("Part")
		part.Name = name
		part.Shape = shape
		part.Size = size * radius
		local base = CFrame.new(at.Position * radius) * at.Rotation
		part.CFrame = base
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		-- Many small moving parts: shadows cost a lot on phones and barely show.
		part.CastShadow = false
		local motor = Instance.new("Motor6D")
		motor.Part0 = look.root
		motor.Part1 = part
		motor.Transform = base
		motor.Parent = part
		local group = BONE_OF[name] or "Body"
		local side = if at.Position.X > 0 then "R" else "L"
		local bone = if group == "Arm" or group == "Leg" then group .. side else group
		table.insert(look.joints, { motor = motor, part = part, base = base, bone = bone :: Bone })
		part.Parent = look.model
		if color ~= EYE and color ~= PUPIL and color ~= TOOTH then
			table.insert(look.tinted, { part = part, color = color })
		end
	end

	function builder.ball(name: string, diameter: number, at: Vector3, color: Color3)
		builder.part(name, Enum.PartType.Ball, Vector3.one * diameter, CFrame.new(at), color)
	end

	-- Two googly eyes centered on `at`, `apart` from the middle, pupils toward -Z.
	function builder.eyes(at, apart, size)
		for _, side in { -1, 1 } do
			local eye = at + Vector3.new(side * apart, 0, 0)
			builder.ball("Eye", size, eye, EYE)
			builder.ball("Pupil", size * 0.45, eye + Vector3.new(0, 0, -size * 0.38), PUPIL)
		end
	end

	-- Call after the parts. The first part built is the torso.
	function builder.mounts(head, chest, front)
		local torso = look.joints[1]
		local headPart = look.model:FindFirstChild("Head") :: BasePart
		local body = torso.part
		local holders = { headPart, body, body }
		for i, at in { head, chest, front } do
			local holder = holders[i]
			local attachment = Instance.new("Attachment")
			attachment.Name = EnemyLook.MOUNTS[i]
			attachment.CFrame = CFrame.new(holder.CFrame:PointToObjectSpace(at * radius))
			attachment.Parent = holder
			look.mounts[attachment.Name] = attachment
		end
	end

	function builder.pivots(neck, shoulder, hip, weapon)
		local mirror = Vector3.new(-1, 1, 1)
		look.pivots = {
			Body = Vector3.new(0, -radius, 0),
			Head = neck * radius,
			ArmR = shoulder * radius,
			ArmL = shoulder * mirror * radius,
			LegR = hip * radius,
			LegL = hip * mirror * radius,
			Weapon = (weapon or Vector3.zero) * radius,
			Glider = Vector3.zero,
		}
	end

	function builder.gliderPivot(at)
		look.pivots.Glider = at * radius
	end

	function builder.glow()
		local part = look.joints[#look.joints].part
		part.Material = Enum.Material.Neon
		for _, entry in look.tinted do
			if entry.part == part then
				entry.material = Enum.Material.Neon
			end
		end
		local attachment = Instance.new("Attachment")
		attachment.Parent = part
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Color = ColorSequence.new(part.Color)
		sparkles.LightEmission = 1
		sparkles.Rate = 10
		sparkles.Lifetime = NumberRange.new(0.4, 0.8)
		sparkles.Speed = NumberRange.new(1, 2.5)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, part.Size.X * 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkles.Parent = attachment
	end

	function builder.bow(handR, handL, aimR, drawn)
		local limb = 0.62
		local back = 0.2
		local top, bottom = handR + Vector3.new(0, limb, back), handR + Vector3.new(0, -limb, back)
		local rest = handR + Vector3.new(0, 0, back)
		builder.part("Bow", Enum.PartType.Cylinder, Vector3.new(0.3, 0.1, 0.1), CFrame.new(handR) * VERTICAL, WOOD)
		for _, tip in { top, bottom } do
			local from = handR + Vector3.new(0, if tip.Y > handR.Y then 0.12 else -0.12, 0)
			local offset = tip - from
			builder.part(
				"Bow",
				Enum.PartType.Cylinder,
				Vector3.new(offset.Magnitude, 0.08, 0.08),
				along(from, offset.Unit, offset.Magnitude),
				WOOD
			)
			builder.ball("Bow", 0.1, tip, WOOD)
		end
		local strings = {}
		for _, half in { { top, rest }, { rest, bottom } } do
			local center = (half[1] + half[2]) / 2
			builder.part(
				"String",
				Enum.PartType.Block,
				Vector3.new(0.025, 0.025, (half[2] - half[1]).Magnitude),
				CFrame.lookAt(center, half[2]),
				STRING
			)
			table.insert(strings, look.joints[#look.joints])
		end
		local arrow: { BasePart } = {}
		local pieces = {
			{ name = "Arrow", start = 0, length = 0.95, width = 0.05, color = WOOD },
			{ name = "ArrowTip", start = 0.95, length = 0.12, width = 0.1, color = IRON },
		}
		for _, piece in pieces do
			builder.part(
				piece.name,
				Enum.PartType.Cylinder,
				Vector3.new(piece.length, piece.width, piece.width),
				along(handL - Vector3.new(0, 0, piece.start), Vector3.new(0, 0, -1), piece.length),
				piece.color
			)
			local part = look.joints[#look.joints].part
			part.Transparency = 1
			table.insert(arrow, part)
		end
		look.bow = {
			top = top * radius,
			bottom = bottom * radius,
			rest = rest * radius,
			handR = handR * radius,
			handL = handL * radius,
			aimR = aimR * radius,
			nock = (aimR + Vector3.new(0, 0, back)) * radius,
			drawn = drawn * radius,
			strings = strings,
			arrow = arrow,
		}
	end

	return builder
end

-- A wedge ear on `side` (-1 or 1) of a head, its point sticking out and up.
local function ear(side: number, at: Vector3, tilt: number): CFrame
	return CFrame.new(at)
		* CFrame.Angles(0, 0, side * tilt)
		* CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, side), Vector3.yAxis)
end

-- `accent` = the enemy's own accent color, if any (a Caster's school, a boss's Mini color).
local BUILDERS: { [Types.EnemyKind]: (b: Builder, skin: Color3, accent: Color3?) -> () } = {
	-- Small: big head, long pointy ears, little body in a tunic.
	Goblin = function(b, skin)
		local cloth = Color3.fromRGB(150, 85, 50)
		b.ball("Torso", 0.95, Vector3.new(0, -0.4, 0), skin)
		b.part("Belt", Enum.PartType.Cylinder, Vector3.new(0.14, 0.98, 0.98), CFrame.new(0, -0.55, 0) * VERTICAL, cloth)
		for _, side in { -1, 1 } do
			b.part(
				"Leg",
				Enum.PartType.Cylinder,
				Vector3.new(0.35, 0.22, 0.22),
				CFrame.new(side * 0.22, -0.85, 0) * VERTICAL,
				cloth
			)
			b.ball("Hand", 0.28, Vector3.new(side * 0.5, -0.45, -0.15), skin)
			b.part(
				"Ear",
				Enum.PartType.Wedge,
				Vector3.new(0.08, 0.32, 0.6),
				ear(side, Vector3.new(side * 0.72, 0.5, 0), 0.35),
				skin
			)
		end
		b.ball("Head", 1.05, Vector3.new(0, 0.38, -0.05), skin)
		b.ball("Nose", 0.24, Vector3.new(0, 0.32, -0.6), skin)
		b.part("Mouth", Enum.PartType.Block, Vector3.new(0.3, 0.05, 0.05), CFrame.new(0, 0.12, -0.5), HAIR)
		b.eyes(Vector3.new(0, 0.52, -0.47), 0.2, 0.3)
		b.mounts(Vector3.new(0, 0.9, -0.05), Vector3.new(0, -0.35, -0.47), Vector3.new(0, -0.35, -0.8))
		b.pivots(Vector3.new(0, -0.05, -0.05), Vector3.new(0.4, -0.25, 0), Vector3.new(0.22, -0.68, 0))
	end,

	-- Small and Ranged: a Goblin in a red hood and tunic with a quiver on its back and a bow in its right hand.
	GoblinArcher = function(b, skin)
		local cloth = Color3.fromRGB(180, 45, 40)
		local leather = Color3.fromRGB(120, 75, 45)
		local fletch = Color3.fromRGB(240, 230, 205)
		b.ball("Torso", 0.95, Vector3.new(0, -0.4, 0), cloth)
		b.part(
			"Belt",
			Enum.PartType.Cylinder,
			Vector3.new(0.14, 0.98, 0.98),
			CFrame.new(0, -0.55, 0) * VERTICAL,
			leather
		)
		local handR = Vector3.new(0.55, -0.25, -0.25)
		local handL = Vector3.new(-0.5, -0.45, -0.15)
		for _, side in { -1, 1 } do
			b.part(
				"Leg",
				Enum.PartType.Cylinder,
				Vector3.new(0.35, 0.22, 0.22),
				CFrame.new(side * 0.22, -0.85, 0) * VERTICAL,
				leather
			)
			b.ball("Hand", 0.28, if side > 0 then handR else handL, skin)
			b.part(
				"Ear",
				Enum.PartType.Wedge,
				Vector3.new(0.08, 0.32, 0.6),
				ear(side, Vector3.new(side * 0.72, 0.5, 0), 0.35),
				skin
			)
		end
		b.ball("Head", 1.05, Vector3.new(0, 0.38, -0.05), skin)
		-- The hood sits over the back of the head, leaving the face (and ears) out.
		b.ball("Hood", 1.1, Vector3.new(0, 0.5, 0.18), cloth)
		b.part(
			"Hood",
			Enum.PartType.Wedge,
			Vector3.new(0.2, 0.45, 0.4),
			CFrame.new(0, 0.98, 0.45) * CFrame.Angles(-0.6, 0, 0),
			cloth
		)
		b.ball("Nose", 0.24, Vector3.new(0, 0.32, -0.6), skin)
		b.part("Mouth", Enum.PartType.Block, Vector3.new(0.3, 0.05, 0.05), CFrame.new(0, 0.12, -0.5), HAIR)
		b.eyes(Vector3.new(0, 0.52, -0.47), 0.2, 0.3)
		-- Quiver across the back, arrows' fletchings poking out over the left shoulder.
		local slant = Vector3.new(-0.35, 1, 0).Unit
		local quiverBase = Vector3.new(0.18, -0.75, 0.5)
		b.part("Quiver", Enum.PartType.Cylinder, Vector3.new(0.85, 0.26, 0.26), along(quiverBase, slant, 0.85), leather)
		for i, shift in { Vector3.new(-0.05, 0, -0.04), Vector3.new(0.05, 0, 0.04), Vector3.new(0, 0.02, 0.07) } do
			b.ball("Fletch", if i == 3 then 0.12 else 0.14, quiverBase + slant * 0.92 + shift, fletch)
		end
		b.bow(handR, handL, Vector3.new(0.6, 0.15, -0.85), Vector3.new(0.6, 0.22, -0.1))
		b.mounts(Vector3.new(0, 0.95, -0.05), Vector3.new(0, -0.35, -0.47), Vector3.new(0, -0.35, -0.8))
		b.pivots(Vector3.new(0, -0.05, -0.05), Vector3.new(0.4, -0.25, 0), Vector3.new(0.22, -0.68, 0), handR)
	end,

	-- Small and Flying: a Goblin in a leather cap and goggles with a red scarf, under a patched canvas hang-glider
	-- (the Glider bone: spread overhead in flight, folded up on its back on the ground; EnemyAnimator).
	GliderGoblin = function(b, skin)
		local cloth = Color3.fromRGB(95, 120, 60)
		local leather = Color3.fromRGB(110, 70, 40)
		local canvas = Color3.fromRGB(230, 215, 175)
		local scarf = Color3.fromRGB(200, 55, 45)
		local patches = { Color3.fromRGB(120, 160, 200), Color3.fromRGB(200, 120, 60), Color3.fromRGB(150, 110, 170) }
		b.ball("Torso", 0.95, Vector3.new(0, -0.4, 0), cloth)
		b.part(
			"Belt",
			Enum.PartType.Cylinder,
			Vector3.new(0.14, 0.98, 0.98),
			CFrame.new(0, -0.55, 0) * VERTICAL,
			leather
		)
		for _, side in { -1, 1 } do
			b.part(
				"Leg",
				Enum.PartType.Cylinder,
				Vector3.new(0.35, 0.22, 0.22),
				CFrame.new(side * 0.22, -0.85, 0) * VERTICAL,
				leather
			)
			b.ball("Hand", 0.28, Vector3.new(side * 0.5, -0.45, -0.15), skin)
			b.part(
				"Ear",
				Enum.PartType.Wedge,
				Vector3.new(0.08, 0.32, 0.6),
				ear(side, Vector3.new(side * 0.72, 0.5, 0), 0.35),
				skin
			)
		end
		b.ball("Head", 1.05, Vector3.new(0, 0.38, -0.05), skin)
		-- A leather cap over the top of the head, goggles pushed up on its brow.
		b.ball("Cap", 1.0, Vector3.new(0, 0.62, 0.06), leather)
		b.part("Goggle", Enum.PartType.Block, Vector3.new(0.92, 0.1, 0.12), CFrame.new(0, 0.74, -0.38), leather)
		for _, side in { -1, 1 } do
			b.part(
				"Goggle",
				Enum.PartType.Cylinder,
				Vector3.new(0.12, 0.26, 0.26),
				CFrame.new(side * 0.17, 0.76, -0.45) * CFrame.Angles(0, math.pi / 2, 0),
				leather
			)
			b.part(
				"Lens",
				Enum.PartType.Cylinder,
				Vector3.new(0.04, 0.19, 0.19),
				CFrame.new(side * 0.17, 0.76, -0.52) * CFrame.Angles(0, math.pi / 2, 0),
				Color3.fromRGB(150, 210, 230)
			)
		end
		b.ball("Nose", 0.24, Vector3.new(0, 0.32, -0.6), skin)
		b.part("Mouth", Enum.PartType.Block, Vector3.new(0.3, 0.05, 0.05), CFrame.new(0, 0.12, -0.5), HAIR)
		b.eyes(Vector3.new(0, 0.5, -0.47), 0.2, 0.3)
		-- Scarf round the neck, its tail streaming back.
		b.part("Scarf", Enum.PartType.Cylinder, Vector3.new(0.16, 0.8, 0.8), CFrame.new(0, -0.08, 0) * VERTICAL, scarf)
		b.part(
			"Scarf",
			Enum.PartType.Block,
			Vector3.new(0.2, 0.06, 0.55),
			CFrame.new(0.12, -0.1, 0.6) * CFrame.Angles(0.25, 0.2, 0),
			scarf
		)
		-- The glider: two canvas wings swept back in a shallow V, wooden spars along their front edges and the keel,
		-- patches sewn on, and straps down to the harness on its back.
		local top = 1.55
		for _, side in { -1, 1 } do
			b.part(
				"Wing",
				Enum.PartType.Block,
				Vector3.new(1.75, 0.05, 0.95),
				CFrame.new(side * 0.85, top - 0.06, 0.32) * CFrame.Angles(0, side * 0.32, side * 0.07),
				canvas
			)
			b.part(
				"Spar",
				Enum.PartType.Cylinder,
				Vector3.new(1.95, 0.09, 0.09),
				CFrame.new(side * 0.88, top, -0.02) * CFrame.Angles(0, side * 0.32, side * 0.07),
				WOOD
			)
			b.part(
				"Strap",
				Enum.PartType.Block,
				Vector3.new(0.06, 0.95, 0.06),
				CFrame.new(side * 0.32, 1.02, 0.25) * CFrame.Angles(0, 0, side * 0.35),
				leather
			)
		end
		b.part(
			"Spar",
			Enum.PartType.Cylinder,
			Vector3.new(1.2, 0.1, 0.1),
			CFrame.new(0, top + 0.02, 0.3) * CFrame.Angles(0, math.pi / 2, 0),
			WOOD
		)
		for i, at in { Vector3.new(-1.05, 0, 0.42), Vector3.new(0.6, 0, 0.5), Vector3.new(1.3, 0, 0.28) } do
			b.part(
				"Patch",
				Enum.PartType.Block,
				Vector3.new(0.34, 0.07, 0.3),
				CFrame.new(at.X, top - 0.04 + math.abs(at.X) * 0.07, at.Z) * CFrame.Angles(0, i * 0.4, 0),
				patches[i]
			)
		end
		b.mounts(Vector3.new(0, 0.95, -0.05), Vector3.new(0, -0.35, -0.47), Vector3.new(0, -0.35, -0.8))
		b.pivots(Vector3.new(0, -0.05, -0.05), Vector3.new(0.4, -0.25, 0), Vector3.new(0.22, -0.68, 0))
		b.gliderPivot(Vector3.new(0, 0.6, 0.45))
	end,

	-- Medium Caster: an Orc in a hooded robe of its school's color, holding a staff topped with a glowing orb.
	OrcShaman = function(b, skin, accent)
		local robe = accent or Color3.fromRGB(150, 150, 160)
		local trim = Color3.fromRGB(60, 45, 35)
		local handR = Vector3.new(0.72, -0.3, -0.25)
		b.ball("Torso", 1.25, Vector3.new(0, -0.25, 0), robe)
		b.part("Skirt", Enum.PartType.Cylinder, Vector3.new(0.5, 1.3, 1.3), CFrame.new(0, -0.7, 0) * VERTICAL, robe)
		b.part("Belt", Enum.PartType.Cylinder, Vector3.new(0.12, 1.32, 1.32), CFrame.new(0, -0.42, 0) * VERTICAL, trim)
		for _, side in { -1, 1 } do
			b.part(
				"Leg",
				Enum.PartType.Cylinder,
				Vector3.new(0.3, 0.3, 0.3),
				CFrame.new(side * 0.28, -0.85, 0) * VERTICAL,
				trim
			)
			b.ball("Shoulder", 0.46, Vector3.new(side * 0.62, 0.05, 0), robe)
			b.ball("Hand", 0.36, if side > 0 then handR else Vector3.new(-0.72, -0.4, -0.2), skin)
			b.part(
				"Tusk",
				Enum.PartType.Wedge,
				Vector3.new(0.07, 0.18, 0.08),
				CFrame.new(side * 0.13, 0.32, -0.52),
				TOOTH
			)
			b.part(
				"Brow",
				Enum.PartType.Block,
				Vector3.new(0.22, 0.05, 0.06),
				CFrame.new(side * 0.15, 0.7, -0.5) * CFrame.Angles(0, 0, side * 0.35),
				HAIR
			)
			-- Little bone horns poking out of the hood.
			b.part(
				"Horn",
				Enum.PartType.Wedge,
				Vector3.new(0.08, 0.3, 0.16),
				CFrame.new(side * 0.28, 1.0, 0) * CFrame.Angles(0, 0, -side * 0.4),
				TOOTH
			)
		end
		b.ball("Head", 0.75, Vector3.new(0, 0.5, -0.2), skin)
		b.ball("Hood", 0.86, Vector3.new(0, 0.6, -0.04), robe)
		b.eyes(Vector3.new(0, 0.58, -0.5), 0.15, 0.2)
		local up = Vector3.yAxis
		b.part("Staff", Enum.PartType.Cylinder, Vector3.new(2.1, 0.12, 0.12), along(handR - up * 0.7, up, 2.1), WOOD)
		b.ball("Orb", 0.36, handR + up * 1.55, robe)
		b.glow()
		b.mounts(Vector3.new(0, 1.0, -0.1), Vector3.new(0, -0.15, -0.62), Vector3.new(0, -0.2, -0.95))
		b.pivots(Vector3.new(0, 0.2, -0.15), Vector3.new(0.62, 0.05, 0), Vector3.new(0.28, -0.7, 0), handR)
	end,

	-- Medium: broad and chunky, tusks, angry brows and a topknot.
	Orc = function(b, skin)
		local cloth = Color3.fromRGB(95, 65, 45)
		b.ball("Torso", 1.25, Vector3.new(0, -0.25, 0), skin)
		b.part("Belt", Enum.PartType.Cylinder, Vector3.new(0.18, 1.22, 1.22), CFrame.new(0, -0.45, 0) * VERTICAL, cloth)
		b.part("Buckle", Enum.PartType.Block, Vector3.new(0.22, 0.16, 0.06), CFrame.new(0, -0.45, -0.61), GOLD)
		for _, side in { -1, 1 } do
			b.part(
				"Leg",
				Enum.PartType.Cylinder,
				Vector3.new(0.3, 0.32, 0.32),
				CFrame.new(side * 0.28, -0.85, 0) * VERTICAL,
				cloth
			)
			b.ball("Shoulder", 0.48, Vector3.new(side * 0.62, 0.05, 0), skin)
			b.ball("Hand", 0.38, Vector3.new(side * 0.72, -0.4, -0.2), skin)
			b.part(
				"Brow",
				Enum.PartType.Block,
				Vector3.new(0.22, 0.05, 0.06),
				CFrame.new(side * 0.15, 0.7, -0.5) * CFrame.Angles(0, 0, side * 0.35),
				HAIR
			)
			b.part(
				"Tusk",
				Enum.PartType.Wedge,
				Vector3.new(0.07, 0.18, 0.08),
				CFrame.new(side * 0.13, 0.32, -0.52),
				TOOTH
			)
		end
		b.ball("Head", 0.75, Vector3.new(0, 0.5, -0.2), skin)
		b.ball("Topknot", 0.25, Vector3.new(0, 0.9, -0.15), HAIR)
		b.eyes(Vector3.new(0, 0.58, -0.5), 0.15, 0.2)
		b.mounts(Vector3.new(0, 0.88, -0.2), Vector3.new(0, -0.15, -0.62), Vector3.new(0, -0.2, -0.95))
		b.pivots(Vector3.new(0, 0.2, -0.15), Vector3.new(0.62, 0.05, 0), Vector3.new(0.28, -0.7, 0))
	end,

	-- Large: huge belly, tiny head with an underbite, big fists and a club.
	Ogre = function(b, skin)
		local cloth = Color3.fromRGB(110, 90, 60)
		b.ball("Belly", 1.4, Vector3.new(0, -0.3, 0), skin)
		b.part(
			"Loincloth",
			Enum.PartType.Cylinder,
			Vector3.new(0.2, 1.3, 1.3),
			CFrame.new(0, -0.6, 0) * VERTICAL,
			cloth
		)
		for _, side in { -1, 1 } do
			b.part(
				"Leg",
				Enum.PartType.Cylinder,
				Vector3.new(0.25, 0.4, 0.4),
				CFrame.new(side * 0.3, -0.9, 0) * VERTICAL,
				skin
			)
			b.ball("Shoulder", 0.55, Vector3.new(side * 0.7, 0.15, 0), skin)
			b.ball("Fist", 0.48, Vector3.new(side * 0.82, -0.35, -0.15), skin)
			b.ball("Ear", 0.2, Vector3.new(side * 0.3, 0.6, -0.2), skin)
		end
		b.ball("Head", 0.6, Vector3.new(0, 0.55, -0.25), skin)
		b.part("Jaw", Enum.PartType.Block, Vector3.new(0.4, 0.14, 0.16), CFrame.new(0, 0.38, -0.47), skin)
		b.part("Tooth", Enum.PartType.Wedge, Vector3.new(0.06, 0.1, 0.06), CFrame.new(0.08, 0.48, -0.54), TOOTH)
		b.part("Brow", Enum.PartType.Block, Vector3.new(0.32, 0.06, 0.06), CFrame.new(0, 0.72, -0.48), HAIR)
		b.eyes(Vector3.new(0, 0.62, -0.5), 0.11, 0.14)
		local fist = Vector3.new(0.82, -0.35, -0.15)
		-- Held up and leaning forward, ready to swing.
		local up = Vector3.new(0.1, 0.85, -0.5).Unit
		b.part("Club", Enum.PartType.Cylinder, Vector3.new(1.1, 0.24, 0.24), along(fist, up, 1.1), WOOD)
		b.ball("ClubHead", 0.42, fist + up * 1.05, WOOD)
		b.mounts(Vector3.new(0, 0.85, -0.25), Vector3.new(0, -0.1, -0.68), Vector3.new(0, -0.2, -1))
		b.pivots(Vector3.new(0, 0.3, -0.2), Vector3.new(0.7, 0.15, 0), Vector3.new(0.3, -0.78, 0), fist)
	end,

	-- Boss: a huge hunched troll, moss and mushrooms growing on its back, knuckles near the ground, a tusked
	-- underbite and a whole tree trunk for a club. Its Mini (`accent`) is a young one: autumn moss, a sprout on its
	-- head instead of mushrooms, and a leafless branch for a club.
	SiegeTroll = function(b, skin, accent)
		local young = accent ~= nil
		local moss = if young then Color3.fromRGB(200, 120, 50) else Color3.fromRGB(60, 105, 45)
		local bark = Color3.fromRGB(95, 65, 40)
		local hide = Color3.fromRGB(85, 70, 55)
		b.ball("Torso", 1.5, Vector3.new(0, -0.15, 0.08), skin)
		b.ball("Belly", 1.05, Vector3.new(0, -0.38, -0.3), skin)
		b.part(
			"Loincloth",
			Enum.PartType.Cylinder,
			Vector3.new(0.22, 1.36, 1.36),
			CFrame.new(0, -0.66, 0.02) * VERTICAL,
			hide
		)
		for _, side in { -1, 1 } do
			b.part(
				"Leg",
				Enum.PartType.Cylinder,
				Vector3.new(0.28, 0.44, 0.44),
				CFrame.new(side * 0.34, -0.86, 0) * VERTICAL,
				skin
			)
			b.ball("Shoulder", 0.62, Vector3.new(side * 0.74, 0.22, 0.04), skin)
			b.ball("Fist", 0.52, Vector3.new(side * 0.9, -0.5, -0.22), skin)
			b.ball("Ear", 0.18, Vector3.new(side * 0.3, 0.62, -0.42), skin)
			b.part(
				"Tusk",
				Enum.PartType.Wedge,
				Vector3.new(0.07, 0.2, 0.08),
				CFrame.new(side * 0.13, 0.47, -0.74),
				TOOTH
			)
			-- Moss on each shoulder.
			b.ball("Moss", 0.38, Vector3.new(side * 0.6, 0.48, 0.18), moss)
		end
		-- Moss down its back.
		b.ball("Moss", 0.52, Vector3.new(0.12, 0.42, 0.42), moss)
		b.ball("Moss", 0.42, Vector3.new(-0.25, 0.05, 0.66), moss)
		b.ball("Head", 0.56, Vector3.new(0, 0.56, -0.46), skin)
		b.ball("Nose", 0.22, Vector3.new(0, 0.52, -0.76), skin)
		b.part("Jaw", Enum.PartType.Block, Vector3.new(0.42, 0.14, 0.18), CFrame.new(0, 0.37, -0.62), skin)
		b.part("Brow", Enum.PartType.Block, Vector3.new(0.38, 0.07, 0.07), CFrame.new(0, 0.7, -0.68), HAIR)
		b.eyes(Vector3.new(0, 0.62, -0.69), 0.12, 0.13)
		if young then
			-- A sprout on its head: a stem with two leaves.
			b.part(
				"Sprout",
				Enum.PartType.Cylinder,
				Vector3.new(0.22, 0.04, 0.04),
				CFrame.new(0, 0.92, -0.46) * VERTICAL,
				bark
			)
			for _, side in { -1, 1 } do
				b.ball("Sprout", 0.12, Vector3.new(side * 0.08, 1.04, -0.46), moss)
			end
		else
			-- Red-capped mushrooms growing out of the back moss.
			for _, at in { Vector3.new(0.12, 0.72, 0.42), Vector3.new(-0.32, 0.3, 0.7) } do
				b.part(
					"Mushroom",
					Enum.PartType.Cylinder,
					Vector3.new(0.16, 0.07, 0.07),
					CFrame.new(at) * VERTICAL,
					TOOTH
				)
				b.ball("Mushroom", 0.18, at + Vector3.new(0, 0.1, 0), Color3.fromRGB(200, 55, 45))
			end
		end
		local fist = Vector3.new(0.9, -0.5, -0.22)
		-- Held up and leaning forward like the Ogre's club, much longer: a trunk with a knot, branch stubs and,
		-- on the grown one, a leafy top.
		local up = Vector3.new(0.1, 0.85, -0.5).Unit
		local length = if young then 1.3 else 1.8
		local thick = if young then 0.22 else 0.34
		b.part(
			"Club",
			Enum.PartType.Cylinder,
			Vector3.new(length, thick, thick),
			along(fist - up * 0.15, up, length),
			bark
		)
		b.ball("ClubHead", thick * 1.5, fist + up * (length - 0.2), bark)
		local across = Vector3.new(1, 0, 0)
		b.part(
			"Branch",
			Enum.PartType.Cylinder,
			Vector3.new(0.4, thick * 0.35, thick * 0.35),
			along(fist + up * (length * 0.55), (up + across).Unit, 0.4),
			bark
		)
		b.part(
			"Branch",
			Enum.PartType.Cylinder,
			Vector3.new(0.3, thick * 0.3, thick * 0.3),
			along(fist + up * (length * 0.8), (up - across).Unit, 0.3),
			bark
		)
		if not young then
			b.ball("Leaves", 0.6, fist + up * (length + 0.05), moss)
			b.ball("Leaves", 0.4, fist + up * (length * 0.55) + (up + across).Unit * 0.42, moss)
		end
		b.mounts(Vector3.new(0, 0.86, -0.46), Vector3.new(0, -0.1, -0.78), Vector3.new(0, -0.2, -1.05))
		b.pivots(Vector3.new(0, 0.38, -0.38), Vector3.new(0.74, 0.22, 0.04), Vector3.new(0.34, -0.76, 0), fist)
	end,

	-- Boss, first phase: a huge bristly war boar (front legs on the arm bones, back legs on the leg bones, so it
	-- trots) with the Goblin Warchief riding it in a saddle, club raised. The Mini (`accent`): a brown boar, its
	-- rider in a red bandana instead of a horned helmet and without the banner.
	WarBoar = function(b, skin, accent)
		local young = accent ~= nil
		local goblin = Color3.fromRGB(130, 190, 70)
		local bristle = Color3.fromRGB(45, 38, 38)
		local leather = Color3.fromRGB(120, 75, 45)
		local hoof = Color3.fromRGB(40, 35, 35)
		b.ball("Torso", 1.4, Vector3.new(0, -0.2, 0.2), skin)
		b.ball("Hump", 1.2, Vector3.new(0, -0.12, -0.32), skin)
		-- Bristles along the spine.
		for i, z in { -0.55, -0.25, 0.05 } do
			b.part(
				"Mane",
				Enum.PartType.Wedge,
				Vector3.new(0.08, 0.3 - i * 0.04, 0.3),
				CFrame.new(0, 0.5 - i * 0.02, z) * CFrame.Angles(0, math.pi, 0),
				bristle
			)
		end
		b.ball("Head", 0.78, Vector3.new(0, -0.15, -0.95), skin)
		b.part(
			"Nose",
			Enum.PartType.Cylinder,
			Vector3.new(0.32, 0.38, 0.38),
			along(Vector3.new(0, -0.26, -1.18), Vector3.new(0, 0, -1), 0.32),
			skin
		)
		b.ball("Nose", 0.22, Vector3.new(0, -0.26, -1.47), Color3.fromRGB(205, 130, 130))
		b.eyes(Vector3.new(0, 0.02, -1.24), 0.17, 0.14)
		b.part("Brow", Enum.PartType.Block, Vector3.new(0.4, 0.06, 0.07), CFrame.new(0, 0.12, -1.27), bristle)
		for _, side in { -1, 1 } do
			b.part(
				"Tusk",
				Enum.PartType.Wedge,
				Vector3.new(0.08, 0.3, 0.1),
				CFrame.new(side * 0.17, -0.3, -1.33) * CFrame.Angles(0.3, 0, side * 0.2),
				TOOTH
			)
			b.part(
				"Ear",
				Enum.PartType.Wedge,
				Vector3.new(0.06, 0.26, 0.22),
				ear(side, Vector3.new(side * 0.3, 0.15, -0.85), 0.5),
				skin
			)
			-- Front legs (arm bones) and back legs (leg bones), each with a dark hoof.
			for _, leg in { { name = "Hand", z = -0.5 }, { name = "Leg", z = 0.62 } } do
				b.part(
					leg.name,
					Enum.PartType.Cylinder,
					Vector3.new(0.5, 0.27, 0.27),
					CFrame.new(side * 0.42, -0.72, leg.z) * VERTICAL,
					skin
				)
				b.part(
					leg.name,
					Enum.PartType.Cylinder,
					Vector3.new(0.1, 0.3, 0.3),
					CFrame.new(side * 0.42, -0.95, leg.z) * VERTICAL,
					hoof
				)
			end
		end
		b.part(
			"Tail",
			Enum.PartType.Cylinder,
			Vector3.new(0.3, 0.06, 0.06),
			along(Vector3.new(0, 0.05, 0.85), Vector3.new(0, 0.6, 0.8).Unit, 0.3),
			bristle
		)
		-- Saddle and rider.
		b.part("Saddle", Enum.PartType.Block, Vector3.new(0.85, 0.12, 0.6), CFrame.new(0, 0.5, 0.12), leather)
		b.ball("Rider", 0.6, Vector3.new(0, 0.82, 0.12), leather)
		for _, side in { -1, 1 } do
			b.part(
				"Rider",
				Enum.PartType.Cylinder,
				Vector3.new(0.3, 0.14, 0.14),
				CFrame.new(side * 0.36, 0.5, 0.0) * VERTICAL,
				goblin
			)
			b.part(
				"Rider",
				Enum.PartType.Wedge,
				Vector3.new(0.05, 0.2, 0.35),
				ear(side, Vector3.new(side * 0.32, 1.25, 0.06), 0.35),
				goblin
			)
		end
		b.ball("Rider", 0.5, Vector3.new(0, 1.2, 0.06), goblin)
		b.ball("Rider", 0.14, Vector3.new(0, 1.15, -0.2), goblin)
		for _, side in { -1, 1 } do
			local eye = Vector3.new(side * 0.1, 1.24, -0.16)
			b.ball("RiderEye", 0.14, eye, EYE)
			b.ball("RiderEye", 0.065, eye + Vector3.new(0, 0, -0.055), PUPIL)
		end
		if young then
			b.part(
				"Rider",
				Enum.PartType.Cylinder,
				Vector3.new(0.08, 0.52, 0.52),
				CFrame.new(0, 1.33, 0.06) * VERTICAL,
				Color3.fromRGB(200, 50, 45)
			)
		else
			b.ball("Rider", 0.42, Vector3.new(0, 1.35, 0.08), IRON)
			for _, side in { -1, 1 } do
				b.part(
					"Rider",
					Enum.PartType.Wedge,
					Vector3.new(0.06, 0.26, 0.12),
					CFrame.new(side * 0.22, 1.52, 0.08) * CFrame.Angles(0, 0, -side * 0.5),
					TOOTH
				)
			end
			-- A banner on its back.
			b.part(
				"Banner",
				Enum.PartType.Cylinder,
				Vector3.new(1.1, 0.05, 0.05),
				along(Vector3.new(0.12, 0.75, 0.38), Vector3.yAxis, 1.1),
				WOOD
			)
			b.part(
				"Banner",
				Enum.PartType.Block,
				Vector3.new(0.02, 0.36, 0.42),
				CFrame.new(0.12, 1.65, 0.6),
				Color3.fromRGB(180, 40, 40)
			)
		end
		-- The rider's club, raised in its right hand.
		local hand = Vector3.new(0.34, 0.95, -0.05)
		b.ball("Rider", 0.16, hand, goblin)
		local up = Vector3.new(0.15, 0.8, -0.5).Unit
		b.part("RiderClub", Enum.PartType.Cylinder, Vector3.new(0.65, 0.08, 0.08), along(hand, up, 0.65), WOOD)
		b.ball("RiderClub", 0.2, hand + up * 0.65, WOOD)
		b.mounts(Vector3.new(0, 0.25, -0.95), Vector3.new(0, -0.2, -1.0), Vector3.new(0, -0.3, -1.4))
		b.pivots(Vector3.new(0, -0.1, -0.65), Vector3.new(0.42, -0.47, -0.5), Vector3.new(0.42, -0.47, 0.62))
	end,

	-- Boss, second phase: the Goblin Warchief on foot: a goblin in iron shoulder pads and a horned helmet (the
	-- Mini's: a red bandana) with a red cape and a spiked club.
	GoblinWarchief = function(b, skin, accent)
		local young = accent ~= nil
		local cloth = Color3.fromRGB(150, 45, 40)
		local leather = Color3.fromRGB(110, 70, 40)
		b.ball("Torso", 0.95, Vector3.new(0, -0.4, 0), cloth)
		b.part(
			"Belt",
			Enum.PartType.Cylinder,
			Vector3.new(0.14, 0.98, 0.98),
			CFrame.new(0, -0.55, 0) * VERTICAL,
			leather
		)
		b.part("Buckle", Enum.PartType.Block, Vector3.new(0.2, 0.14, 0.06), CFrame.new(0, -0.55, -0.49), GOLD)
		local handR = Vector3.new(0.5, -0.45, -0.15)
		for _, side in { -1, 1 } do
			b.part(
				"Leg",
				Enum.PartType.Cylinder,
				Vector3.new(0.35, 0.22, 0.22),
				CFrame.new(side * 0.22, -0.85, 0) * VERTICAL,
				leather
			)
			b.ball("Hand", 0.28, Vector3.new(side * 0.5, -0.45, -0.15), skin)
			b.ball("Shoulder", 0.36, Vector3.new(side * 0.42, -0.12, 0.02), IRON)
			b.part(
				"Ear",
				Enum.PartType.Wedge,
				Vector3.new(0.08, 0.32, 0.6),
				ear(side, Vector3.new(side * 0.72, 0.5, 0), 0.35),
				skin
			)
		end
		b.part(
			"Cape",
			Enum.PartType.Wedge,
			Vector3.new(0.8, 0.85, 0.12),
			CFrame.new(0, -0.35, 0.5) * CFrame.Angles(0, math.pi, 0),
			cloth
		)
		b.ball("Head", 1.05, Vector3.new(0, 0.38, -0.05), skin)
		b.ball("Nose", 0.24, Vector3.new(0, 0.32, -0.6), skin)
		b.part("Mouth", Enum.PartType.Block, Vector3.new(0.3, 0.05, 0.05), CFrame.new(0, 0.12, -0.5), HAIR)
		b.eyes(Vector3.new(0, 0.52, -0.47), 0.2, 0.3)
		if young then
			b.part(
				"Hood",
				Enum.PartType.Cylinder,
				Vector3.new(0.14, 1.07, 1.07),
				CFrame.new(0, 0.66, -0.04) * VERTICAL,
				Color3.fromRGB(200, 50, 45)
			)
		else
			b.ball("Hood", 0.9, Vector3.new(0, 0.74, 0.02), IRON)
			for _, side in { -1, 1 } do
				b.part(
					"Horn",
					Enum.PartType.Wedge,
					Vector3.new(0.1, 0.4, 0.16),
					CFrame.new(side * 0.4, 1.02, 0.02) * CFrame.Angles(0, 0, -side * 0.5),
					TOOTH
				)
			end
		end
		-- A spiked club, held up like the Ogre's.
		local up = Vector3.new(0.1, 0.85, -0.5).Unit
		b.part("Club", Enum.PartType.Cylinder, Vector3.new(1.1, 0.14, 0.14), along(handR, up, 1.1), WOOD)
		b.ball("ClubHead", 0.36, handR + up * 1.05, WOOD)
		for _, spike in { Vector3.new(0.2, 0, 0), Vector3.new(-0.2, 0, 0), Vector3.new(0, 0.12, -0.17) } do
			b.ball("Spike", 0.1, handR + up * 1.05 + spike, IRON)
		end
		b.mounts(Vector3.new(0, 0.9, -0.05), Vector3.new(0, -0.35, -0.47), Vector3.new(0, -0.35, -0.8))
		b.pivots(Vector3.new(0, -0.05, -0.05), Vector3.new(0.4, -0.25, 0), Vector3.new(0.22, -0.68, 0), handR)
	end,

	-- Boss: a wheeled battering ram under a plank roof with a mortar on top, two Ogres pushing from behind (their
	-- fists and legs on the arm and leg bones, so the pair takes turns stepping). The ram's iron head is its
	-- Head. The Mini (`accent`): an open frame without the roof, a small mortar on the back of the deck and one
	-- Ogre pushing.
	SiegeEngine = function(b, skin, accent)
		local young = accent ~= nil
		local log = Color3.fromRGB(110, 75, 45)
		local dark = Color3.fromRGB(80, 55, 35)
		local blackIron = Color3.fromRGB(60, 60, 65)
		local ogre = Color3.fromRGB(175, 125, 200)
		b.part("Torso", Enum.PartType.Block, Vector3.new(1.3, 0.22, 1.6), CFrame.new(0, -0.5, -0.1), skin)
		for _, side in { -1, 1 } do
			for _, z in { -0.65, 0.45 } do
				-- Clear of the deck's side, so the wheel's face never shares its plane.
				b.part(
					"Wheel",
					Enum.PartType.Cylinder,
					Vector3.new(0.14, 0.56, 0.56),
					CFrame.new(side * 0.74, -0.72, z),
					dark
				)
				b.ball("Hub", 0.14, Vector3.new(side * 0.82, -0.72, z), IRON)
			end
			for _, z in { -0.75, 0.45 } do
				b.part("Post", Enum.PartType.Block, Vector3.new(0.1, 0.7, 0.1), CFrame.new(side * 0.55, -0.05, z), dark)
			end
		end
		if young then
			-- An open frame: beams along the top and across it.
			for _, side in { -1, 1 } do
				b.part(
					"Beam",
					Enum.PartType.Block,
					Vector3.new(0.1, 0.1, 1.3),
					CFrame.new(side * 0.55, 0.33, -0.15),
					dark
				)
			end
			for _, z in { -0.6, 0.3 } do
				b.part("Beam", Enum.PartType.Block, Vector3.new(1.0, 0.08, 0.08), CFrame.new(0, 0.33, z), dark)
			end
		else
			b.part("Roof", Enum.PartType.Block, Vector3.new(1.3, 0.1, 1.45), CFrame.new(0, 0.33, -0.15), dark)
		end
		-- The ram hangs from the roof on two ropes.
		for _, z in { -0.6, 0.3 } do
			b.part("Rope", Enum.PartType.Block, Vector3.new(0.04, 0.45, 0.04), CFrame.new(0, 0.08, z), STRING)
		end
		b.part(
			"Ram",
			Enum.PartType.Cylinder,
			Vector3.new(1.75, 0.34, 0.34),
			along(Vector3.new(0, -0.15, 0.55), Vector3.new(0, 0, -1), 1.75),
			log
		)
		b.part(
			"Head",
			Enum.PartType.Cylinder,
			Vector3.new(0.25, 0.46, 0.46),
			along(Vector3.new(0, -0.15, -1.15), Vector3.new(0, 0, -1), 0.25),
			IRON
		)
		-- The mortar: on the roof, or small on the back of the Mini's deck.
		local base = if young then Vector3.new(0, -0.33, 0.45) else Vector3.new(0, 0.44, 0.2)
		local barrel = if young then 0.22 else 0.3
		b.part("MortarBase", Enum.PartType.Block, Vector3.new(0.3, 0.1, 0.34), CFrame.new(base), blackIron)
		-- A short, fat barrel leaning well forward, with a lip at its muzzle.
		local aim = Vector3.new(0, 0.7, -0.7).Unit
		local length = barrel * 1.4
		b.part(
			"Mortar",
			Enum.PartType.Cylinder,
			Vector3.new(length, barrel, barrel),
			along(base, aim, length),
			blackIron
		)
		b.part(
			"Mortar",
			Enum.PartType.Cylinder,
			Vector3.new(barrel * 0.25, barrel * 1.3, barrel * 1.3),
			along(base + aim * length * 0.9, aim, barrel * 0.25),
			blackIron
		)
		-- The Ogres pushing from behind.
		local pushers: { number } = if young then { 0.38 } else { -0.38, 0.38 }
		for _, x in pushers do
			b.ball("Belly", 0.62, Vector3.new(x, -0.42, 1.05), ogre)
			b.ball("OgreHead", 0.3, Vector3.new(x, -0.02, 0.92), ogre)
			b.part("OgreBrow", Enum.PartType.Block, Vector3.new(0.18, 0.04, 0.04), CFrame.new(x, 0.06, 0.78), HAIR)
			for _, side in { -1, 1 } do
				local eye = Vector3.new(x + side * 0.06, 0.0, 0.79)
				b.ball("OgreEye", 0.09, eye, EYE)
				b.ball("OgreEye", 0.04, eye + Vector3.new(0, 0, -0.035), PUPIL)
				b.ball("Fist", 0.2, Vector3.new(x + side * 0.15, -0.35, 0.72), ogre)
				b.part(
					"Leg",
					Enum.PartType.Cylinder,
					Vector3.new(0.32, 0.16, 0.16),
					CFrame.new(x + side * 0.13, -0.84, 1.08) * VERTICAL,
					ogre
				)
			end
		end
		b.mounts(Vector3.new(0, 0.1, -1.28), Vector3.new(0, -0.15, -1.4), Vector3.new(0, -0.15, -1.5))
		b.pivots(Vector3.new(0, -0.15, -1.0), Vector3.new(0.38, -0.3, 0.85), Vector3.new(0.38, -0.68, 1.08))
	end,
}

-- `accent` colors a Caster's robe and staff orb by its school.
function EnemyLook.build(name: string, kind: Types.EnemyKind, stats: Types.EnemyStats, accent: Color3?): Look
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one * 0.2
	root.CFrame = CFrame.identity
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Parent = model
	model.PrimaryPart = root
	model:SetAttribute(EnemyLook.RADIUS_ATTR, stats.size / 2)
	local look: Look = { model = model, root = root, tinted = {}, joints = {}, pivots = NO_PIVOTS, mounts = {} }
	BUILDERS[kind](newBuilder(look, stats.size / 2), stats.color, accent)
	return look
end

-- Breaks the model apart where it stands: each bone (head, each arm and leg, the weapon, the body) flies away
-- from `center`, plus `push`, as one chunk welded to its biggest part. Anything else welded to a part (armor)
-- goes with it. The model is destroyed. False (nothing flies) when low detail has no room for debris (Scatter.room).
function EnemyLook.pop(look: Look, center: Vector3, push: Vector3): boolean
	if not Scatter.room() then
		look.model:Destroy()
		return false
	end
	local groups: { [Bone]: { BasePart } } = {}
	for _, joint in look.joints do
		local group = groups[joint.bone] or {}
		groups[joint.bone] = group
		table.insert(group, joint.part)
		joint.motor:Destroy()
	end
	for bone, parts in groups do
		table.sort(parts, function(a, b)
			return a.Size.Magnitude > b.Size.Magnitude
		end)
		local main = parts[1]
		for i = 2, #parts do
			local weld = Instance.new("Weld")
			weld.Part0 = main
			weld.Part1 = parts[i]
			weld.C0 = main.CFrame:ToObjectSpace(parts[i].CFrame)
			weld.Parent = parts[i]
		end
		Scatter.fling(bone, parts, center, push, POP_OUT, POP_UP, POP_LIFE)
	end
	look.model:Destroy()
	return true
end

return EnemyLook
