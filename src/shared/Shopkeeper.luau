--!strict
-- A stall's shopkeeper: a gnome built from Parts in the enemies' cartoony style (EnemyLook), standing on a crate
-- behind the counter: big nose, googly eyes, a beard, floating hands. Each Variant has its own colours, hat, beard
-- and job (Work), with its tools and counter props:
--   Tinker (the match shop and the lobby Shop): red floppy hat with goggles; taps a gizmo that sparks and lights.
--   Armorer (Loadout): horned steel cap, ginger braids; sharpens a sword on a whetstone, then holds it up to check it.
--   Scholar (Unlocks): tall starry hat, spectacles, long grey beard; reads a book line by line and turns its pages.
--   Clerk (Daily goals): flat cap and a pencil; inks a stamp, stamps a sheet and slides it onto the done pile.
--   Jester (Season pass): two-pronged belled cap, ruff; juggles three balls.
--   Dandy (Style): wide feathered hat, lavender beard; combs his beard in a hand mirror and twirls his mustache.
-- Every part is welded to an invisible anchored Root at his feet; step turns bones around their pivots (weld C0s,
-- Root space) like EnemyAnimator. Shapes are in gnome units (SCALE studs), feet at the origin, facing -Z.
-- Idles: breathing, working, and now and then looking at the nearest player. Reactions (react) are for the local
-- player: Wave, Cheer, Shrug and Shake (a head shake). He ducks behind the counter while `up` is false (the shutter
-- is down) and isn't posed once he's down. Presentation only.
-- Used by the match's shop stalls (ShopStall) and behind every lobby stall counter (atCounter).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

export type Reaction = "Wave" | "Cheer" | "Shrug" | "Shake"
export type Variant = "Tinker" | "Armorer" | "Scholar" | "Clerk" | "Jester" | "Dandy"
export type Shopkeeper = {
	-- His chest, for view checks.
	center: () -> Vector3,
	react: (reaction: Reaction) -> (),
	-- Poses him `dt` seconds on; `up` = stand (the shutter is open), else duck.
	step: (dt: number, up: boolean) -> (),
	-- Call every frame: steps him only while he may be on screen, and less often far away (like enemies).
	tick: (dt: number, up: boolean) -> (),
}

-- "Free" parts are placed each step by their Work (Kit.move), in Root space before the body's lean and hop.
type Bone = "Body" | "Head" | "ArmL" | "ArmR" | "Free"
type Joint = { weld: Weld, base: CFrame, bone: Bone }
-- Arm turns (X forward and up, Y across, Z out to the side, for the +X arm; mirrored for the other), a hop in
-- studs, a lean back (X), a head roll and a head shake (yaw), all in radians.
type Pose = { armL: Vector3, armR: Vector3, hop: number, lean: number, roll: number, shake: number }

-- What a variant's builders get, all in units: body parts at rest (welded to a bone), free parts, and counter
-- props (anchored, in Root space; moved with `place`).
type Kit = {
	add: (
		name: string,
		bone: Bone,
		shape: Enum.PartType,
		size: Vector3,
		at: CFrame,
		color: Color3,
		material: Enum.Material?
	) -> Part,
	ball: (name: string, bone: Bone, diameter: number, at: Vector3, color: Color3, material: Enum.Material?) -> Part,
	move: (part: Part, at: CFrame) -> (),
	prop: (
		name: string,
		shape: Enum.PartType,
		size: Vector3,
		at: CFrame,
		color: Color3,
		material: Enum.Material?
	) -> Part,
	place: (part: Part, at: CFrame) -> (),
}
-- A job. step: the arms' transforms (units, Root space; CFrame.identity = at rest) and where he looks, `clock`
-- seconds into working; `active` = he is fully at it, so effects may fire. place: called after blending with the
-- final arm transforms and how much he is working (0-1), for parts that follow the hands. pausable: whether he
-- may look up from his work now (default yes).
type Work = {
	step: (clock: number, active: boolean) -> (CFrame, CFrame, Vector3),
	place: ((armL: CFrame, armR: CFrame, amount: number) -> ())?,
	pausable: ((clock: number) -> boolean)?,
}
type Look = { tunic: Color3, trousers: Color3, hat: Color3, beard: Color3, tufts: boolean }
type Spec = { look: Look, dress: (kit: Kit, look: Look) -> (), work: (kit: Kit) -> Work }
type Key = { t: number, at: Vector3, slam: boolean? }

local Shopkeeper = {}

-- Studs per gnome unit.
local SCALE = 1.15

local SKIN = Color3.fromRGB(250, 200, 165)
local NOSE = Color3.fromRGB(240, 150, 130)
local LEATHER = Color3.fromRGB(120, 80, 50)
local BOOT = Color3.fromRGB(75, 50, 35)
local BRASS = Color3.fromRGB(215, 170, 75)
local GOLD = Color3.fromRGB(235, 190, 70)
local LENS = Color3.fromRGB(130, 215, 245)
local STEEL = Color3.fromRGB(150, 155, 165)
local WOOD = Color3.fromRGB(140, 95, 55)
local DARK_WOOD = Color3.fromRGB(95, 60, 35)
local CRATE = Color3.fromRGB(165, 115, 65)
local EYE = Color3.new(1, 1, 1)
local PUPIL = Color3.fromRGB(25, 25, 30)
local BULB_OFF = Color3.fromRGB(120, 90, 40)
local BULB_ON = Color3.fromRGB(255, 220, 110)
local IVORY = Color3.fromRGB(235, 225, 200)
local WHETSTONE = Color3.fromRGB(115, 120, 128)
local PAPER = Color3.fromRGB(240, 230, 205)
local BOOK = Color3.fromRGB(55, 75, 145)
local INK_PAD = Color3.fromRGB(55, 50, 55)
local INK = Color3.fromRGB(85, 45, 120)
local STAMP_RED = Color3.fromRGB(200, 45, 50)
local PENCIL = Color3.fromRGB(245, 200, 60)
local GRAPHITE = Color3.fromRGB(60, 60, 65)
local CHEEK = Color3.fromRGB(240, 140, 150)
local RUFF = { Color3.fromRGB(110, 50, 150), Color3.fromRGB(235, 190, 70) }
local JUGGLE = { Color3.fromRGB(220, 60, 60), Color3.fromRGB(60, 120, 220), Color3.fromRGB(70, 180, 80) }
local MIRROR = Color3.fromRGB(205, 225, 235)
local COMB = Color3.fromRGB(230, 120, 170)
local COMB_TEETH = Color3.fromRGB(245, 170, 200)
local FEATHERS = { Color3.fromRGB(120, 220, 215), Color3.fromRGB(245, 150, 200) }
local PUFF = Color3.fromRGB(230, 225, 215)

local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis upright
local FACING = CFrame.Angles(0, math.pi / 2, 0) -- turns a Cylinder's X axis toward -Z
local IDENTITY = CFrame.new()

-- Units. Shoulder and hand are on the +X side and mirrored.
local NECK = Vector3.new(0, 1.3, 0)
local SHOULDER = Vector3.new(0.4, 1.1, 0)
local HAND = Vector3.new(0.58, 0.85, -0.38)
-- The Tinker's hammer and where its head taps the gizmo with his arms at rest; the gizmo's spot on the counter
-- fixes where every variant stands.
local HANDLE = Vector3.new(0, 0.15, -1).Unit
local HANDLE_LENGTH = 0.55
local HAMMER_HEAD = Vector3.new(0.16, 0.3, 0.16)
local HAMMER_END = HAND + HANDLE * HANDLE_LENGTH
local TAP = HAMMER_END - Vector3.new(0, HAMMER_HEAD.Y / 2, 0)

-- Studs: the gizmo, the crate's width and depth, how far he ducks.
local GIZMO = Vector3.new(0.5, 0.35, 0.4)
local CRATE_SIZE = Vector2.new(1.3, 1.1)
local DUCK_DEPTH = 1.8
-- Units: the counter top's height (it reaches back to about z -0.58).
local TOP = TAP.Y - GIZMO.Y / SCALE

-- Seconds: one hammer tap, the bulb's flash, each reaction.
local TAP_TIME = 0.6
local FLASH_TIME = 0.15
local REACTION_TIME: { [Reaction]: number } = { Wave = 1.6, Cheer = 1.2, Shrug = 1.1, Shake = 1 }
-- Radians the hammer lifts before a tap; how far the head turns and tilts.
local TAP_LIFT = 0.6
local MAX_YAW = 1.2
local MAX_PITCH = 0.6
-- Studs: he looks at players this close.
local LOOK_RANGE = 18
-- Higher turns the head, eases working in and out, and ducks (down, up) faster.
local HEAD_RATE = 6
local WORK_RATE = 5
local DUCK_RATE = 30
local RISE_RATE = 8
-- Studs: his size for view checks.
local VIEW_RADIUS = 2.5
-- A lobby counter (atCounter): how far left of its middle and in from its back edge his gizmo spot is.
local COUNTER_X = -1.2
local COUNTER_BACK = 0.4

local REST: Pose = { armL = Vector3.zero, armR = Vector3.zero, hop = 0, lean = 0, roll = 0, shake = 0 }

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function approach(current: number, target: number, rate: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-rate * dt))
end

-- 1 inside [from, to] of `t`, easing in and out over `edge` seconds at each end.
local function window(t: number, from: number, to: number, edge: number): number
	return smooth((t - from) / edge) * smooth((to - t) / edge)
end

-- Turns around `pivot` by `rotation`.
local function around(pivot: Vector3, rotation: CFrame): CFrame
	return CFrame.new(pivot) * rotation * CFrame.new(-pivot)
end

-- A units frame in studs.
local function scaled(frame: CFrame): CFrame
	return CFrame.new(frame.Position * SCALE) * frame.Rotation
end

local function mirror(v: Vector3, side: number): Vector3
	return Vector3.new(v.X * side, v.Y, v.Z)
end

-- An arm (side 1 = right) turned about its shoulder, as in a Pose.
local function swing(side: number, turn: Vector3): CFrame
	return around(mirror(SHOULDER, side), CFrame.Angles(turn.X, side * turn.Y, side * turn.Z))
end

-- An arm's hand moved to `at` and turned by `rotation` about itself (floating hands reach anywhere).
local function grip(side: number, at: Vector3, rotation: CFrame?): CFrame
	return CFrame.new(at) * (rotation or CFrame.identity) * CFrame.new(-mirror(HAND, side))
end

-- A cylinder from `from` along `direction` (unit), `length` long; returns its center frame.
local function along(from: Vector3, direction: Vector3, length: number): CFrame
	local center = from + direction * length / 2
	return CFrame.lookAt(center, center + direction) * CFrame.Angles(0, math.pi / 2, 0)
end

-- Where `keys` are at `t`: eased between keys, quick into a `slam` key.
local function track(keys: { Key }, t: number): Vector3
	for index = 2, #keys do
		local key = keys[index]
		if t <= key.t then
			local previous = keys[index - 1]
			local u = math.clamp((t - previous.t) / (key.t - previous.t), 0, 1)
			return previous.at:Lerp(key.at, if key.slam then u * u else smooth(u))
		end
	end
	return keys[#keys].at
end

-- Yaw and pitch that turn the head from facing -Z toward `offset` (from the neck).
local function aim(offset: Vector3): (number, number)
	local flat = math.sqrt(offset.X * offset.X + offset.Z * offset.Z)
	return math.clamp(math.atan2(-offset.X, -offset.Z), -MAX_YAW, MAX_YAW),
		math.clamp(math.atan2(offset.Y, flat), -MAX_PITCH, MAX_PITCH)
end

local function reactionPose(reaction: Reaction, age: number): Pose
	if reaction == "Wave" then
		local wave = math.sin(age * 14)
		return {
			armL = Vector3.new(0.4, 0, 2.4 + wave * 0.4),
			armR = Vector3.zero,
			hop = 0,
			lean = -0.05,
			roll = wave * 0.06,
			shake = 0,
		}
	elseif reaction == "Cheer" then
		local up = Vector3.new(0.5, 0, 2.7)
		local hop = math.abs(math.sin(age / REACTION_TIME[reaction] * math.pi * 2)) * 0.6
		return { armL = up, armR = up, hop = hop, lean = -0.15, roll = 0, shake = 0 }
	elseif reaction == "Shrug" then
		local out = Vector3.new(0.6, 0, 1.1)
		return { armL = out, armR = out, hop = 0, lean = -0.08, roll = 0.25, shake = 0 }
	end
	local low = Vector3.new(0.2, 0, 0.25)
	return { armL = low, armR = low, hop = 0, lean = -0.08, roll = 0, shake = math.sin(age * 16) * 0.5 }
end

-- True when a body of `radius` around `center` may be in view (the same test as the match's Components/Enemy).
local function inView(camera: Camera, center: Vector3, radius: number): boolean
	local point = camera:WorldToViewportPoint(center)
	if point.Z < -radius * 2 then
		return false
	end
	local size = camera.ViewportSize
	local scale = size.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2) * math.max(point.Z, 1))
	local margin = radius * 2 * scale
	return point.X > -margin and point.X < size.X + margin and point.Y > -margin and point.Y < size.Y + margin
end

-- A burst emitter at `offset` (studs) on `part`: hot sparks, a dusty puff or a glint.
local function emitter(
	part: BasePart,
	offset: Vector3,
	color: Color3,
	kind: "Sparks" | "Puff" | "Glint"
): ParticleEmitter
	local attachment = Instance.new("Attachment")
	attachment.Position = offset
	attachment.Parent = part
	local burst = Instance.new("ParticleEmitter")
	burst.Rate = 0
	burst.Color = ColorSequence.new(color)
	if kind == "Sparks" then
		burst.LightEmission = 1
		burst.Lifetime = NumberRange.new(0.2, 0.35)
		burst.Speed = NumberRange.new(4, 8)
		burst.SpreadAngle = Vector2.new(70, 70)
		burst.Acceleration = Vector3.new(0, -25, 0)
		burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0) })
	elseif kind == "Puff" then
		burst.Lifetime = NumberRange.new(0.4, 0.7)
		burst.Speed = NumberRange.new(1, 2.5)
		burst.SpreadAngle = Vector2.new(80, 80)
		burst.Drag = 4
		burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0.35) })
		burst.Transparency =
			NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	else
		burst.LightEmission = 1
		burst.Lifetime = NumberRange.new(0.35)
		burst.Speed = NumberRange.new(0)
		burst.RotSpeed = NumberRange.new(200)
		burst.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.4, 0.45),
			NumberSequenceKeypoint.new(1, 0),
		})
	end
	burst.Parent = attachment
	return burst
end

-- A cylinder between two points (units) on the head.
local function segment(kit: Kit, name: string, from: Vector3, to: Vector3, diameter: number, color: Color3)
	local length = (to - from).Magnitude
	kit.add(
		name,
		"Head",
		Enum.PartType.Cylinder,
		Vector3.new(length, diameter, diameter),
		along(from, (to - from).Unit, length),
		color
	)
end

-- Tinker ------------------------------------------------------------------------------------------------------

local function dressTinker(kit: Kit, look: Look)
	for _, side in { -1, 1 } do
		local goggle = CFrame.new(side * 0.16, 2.24, -0.45) * CFrame.Angles(0.35, 0, 0) * FACING
		kit.add("GoggleRim", "Head", Enum.PartType.Cylinder, Vector3.new(0.08, 0.28, 0.28), goggle, BRASS)
		kit.add("GoggleLens", "Head", Enum.PartType.Cylinder, Vector3.new(0.1, 0.2, 0.2), goggle, LENS)
	end
	kit.add(
		"Brim",
		"Head",
		Enum.PartType.Cylinder,
		Vector3.new(0.1, 1, 1),
		CFrame.new(0, 2.12, 0.02) * VERTICAL,
		look.hat
	)
	-- Hat rings, bottom up: diameter, height, back offset, back tilt.
	for _, ring in
		{ { 0.86, 2.33, 0.04, 0.05 }, { 0.66, 2.62, 0.1, 0.2 }, { 0.46, 2.88, 0.2, 0.4 }, { 0.28, 3.08, 0.33, 0.6 } }
	do
		kit.add(
			"Hat",
			"Head",
			Enum.PartType.Cylinder,
			Vector3.new(0.34, ring[1], ring[1]),
			CFrame.new(0, ring[2], ring[3]) * CFrame.Angles(ring[4], 0, 0) * VERTICAL,
			look.hat
		)
	end
	kit.ball("HatTip", "Head", 0.18, Vector3.new(0, 3.2, 0.45), look.hat)
end

-- Taps the gizmo: the hammer lifts slowly and drops fast; each tap sparks and flashes the bulb.
local function tinkerWork(kit: Kit): Work
	kit.add(
		"Handle",
		"ArmR",
		Enum.PartType.Cylinder,
		Vector3.new(HANDLE_LENGTH, 0.08, 0.08),
		along(HAND, HANDLE, HANDLE_LENGTH),
		WOOD
	)
	kit.add("HammerHead", "ArmR", Enum.PartType.Block, HAMMER_HEAD, CFrame.new(HAMMER_END), STEEL)
	local g = 1 / SCALE
	local spot = Vector3.new(TAP.X, TOP, TAP.Z)
	local gizmo = kit.prop(
		"Gizmo",
		Enum.PartType.Block,
		GIZMO * g,
		CFrame.new(spot + Vector3.new(0, GIZMO.Y * g / 2, 0)),
		BRASS,
		Enum.Material.Metal
	)
	kit.prop(
		"Gear",
		Enum.PartType.Cylinder,
		Vector3.new(0.08, 0.28, 0.28) * g,
		CFrame.new(spot + Vector3.new(-0.08, GIZMO.Y / 2, -GIZMO.Z / 2 - 0.03) * g) * FACING,
		STEEL,
		Enum.Material.Metal
	)
	local bulb = kit.prop(
		"Bulb",
		Enum.PartType.Ball,
		Vector3.one * 0.16 * g,
		CFrame.new(spot + Vector3.new(0.17, GIZMO.Y + 0.04, 0.12) * g),
		BULB_OFF
	)
	local sparks = emitter(gizmo, Vector3.new(0, GIZMO.Y / 2, 0), BULB_ON, "Sparks")
	local lastTap = 0
	local flashUntil = 0
	local lit = false

	return {
		step = function(clock, active)
			local phase = clock / TAP_TIME % 1
			local lift = if phase < 0.55
				then smooth(phase / 0.55)
				elseif phase < 0.7 then 1 - ((phase - 0.55) / 0.15) ^ 2
				else 0
			local tap = math.floor(clock / TAP_TIME - 0.7)
			if tap ~= lastTap then
				lastTap = tap
				if active then
					sparks:Emit(5)
					flashUntil = os.clock() + FLASH_TIME
				end
			end
			if lit ~= (os.clock() < flashUntil) then
				lit = not lit
				bulb.Color = if lit then BULB_ON else BULB_OFF
				bulb.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
			end
			return swing(-1, Vector3.new(0.1, 0, -0.15)), swing(1, Vector3.new(lift * TAP_LIFT, 0, 0)), TAP
		end,
	}
end

-- Armorer -----------------------------------------------------------------------------------------------------

local function dressArmorer(kit: Kit, look: Look)
	kit.add(
		"HelmBand",
		"Head",
		Enum.PartType.Cylinder,
		Vector3.new(0.2, 1, 1),
		CFrame.new(0, 2.1, 0) * VERTICAL,
		STEEL,
		Enum.Material.Metal
	)
	kit.ball("Helm", "Head", 0.9, Vector3.new(0, 2.24, 0), STEEL, Enum.Material.Metal)
	kit.add(
		"NoseGuard",
		"Head",
		Enum.PartType.Block,
		Vector3.new(0.08, 0.28, 0.05),
		CFrame.new(0, 1.94, -0.49),
		STEEL,
		Enum.Material.Metal
	)
	for _, side in { -1, 1 } do
		kit.ball("Rivet", "Head", 0.07, Vector3.new(side * 0.3, 2.1, -0.4), BRASS, Enum.Material.Metal)
		local root = Vector3.new(side * 0.46, 2.12, 0.05)
		local bend = root + Vector3.new(side * 0.28, 0.2, 0)
		local tip = bend + Vector3.new(side * 0.06, 0.24, 0)
		segment(kit, "Horn", root, bend, 0.16, IVORY)
		kit.ball("Horn", "Head", 0.16, bend, IVORY)
		segment(kit, "Horn", bend, tip, 0.11, IVORY)
		kit.ball("HornTip", "Head", 0.1, tip, IVORY)
		-- Beard braids with a brass bead.
		kit.ball("Braid", "Head", 0.2, Vector3.new(side * 0.15, 1, -0.38), look.beard)
		kit.add(
			"Bead",
			"Head",
			Enum.PartType.Cylinder,
			Vector3.new(0.06, 0.14, 0.14),
			CFrame.new(side * 0.15, 0.92, -0.38) * VERTICAL,
			BRASS,
			Enum.Material.Metal
		)
		kit.ball("Braid", "Head", 0.15, Vector3.new(side * 0.15, 0.84, -0.38), look.beard)
	end
end

-- Sharpens a sword on a whetstone (strokes along the blade, a few sparks each push), then holds it up and turns it
-- to check the edge (a glint).
local function armorerWork(kit: Kit): Work
	local hand = CFrame.new(HAND)
	kit.add("Grip", "ArmR", Enum.PartType.Cylinder, Vector3.new(0.24, 0.07, 0.07), hand * FACING, LEATHER)
	kit.ball("Pommel", "ArmR", 0.1, (hand * CFrame.new(0, 0, 0.15)).Position, BRASS, Enum.Material.Metal)
	kit.add(
		"Guard",
		"ArmR",
		Enum.PartType.Block,
		Vector3.new(0.32, 0.06, 0.06),
		hand * CFrame.new(0, 0, -0.15),
		BRASS,
		Enum.Material.Metal
	)
	local blade = kit.add(
		"Blade",
		"ArmR",
		Enum.PartType.Block,
		Vector3.new(0.12, 0.03, 0.8),
		hand * CFrame.new(0, 0, -0.58),
		STEEL,
		Enum.Material.Metal
	)
	kit.add(
		"BladeTip",
		"ArmR",
		Enum.PartType.Block,
		Vector3.new(0.085, 0.016, 0.085),
		hand * CFrame.new(0, 0, -0.98) * CFrame.Angles(0, math.pi / 4, 0),
		STEEL,
		Enum.Material.Metal
	)

	-- The blade lies along `slant` through the hand; strokes slide it along itself, so it stays on the stone.
	local slant = CFrame.Angles(0, 0.55, 0) * CFrame.Angles(-0.12, 0, 0)
	local reach = slant.LookVector
	local start = Vector3.new(0.5, 0.86, -0.62)
	local contact = start + reach * 0.75
	local flat = CFrame.Angles(0, 0.55, 0)
	local holderTop = TOP + 0.1
	kit.prop(
		"StoneHolder",
		Enum.PartType.Block,
		Vector3.new(0.3, 0.1, 0.62),
		CFrame.new(contact.X, TOP + 0.05, contact.Z) * flat,
		WOOD,
		Enum.Material.Wood
	)
	-- Tilted with the blade; its high end's bottom rests on the holder, the low end sinks into it.
	local stoneLength = 0.55
	local sink = stoneLength / 2 * math.tan(0.12)
	local height = (contact.Y - 0.015) - (holderTop - sink)
	local stone = kit.prop(
		"Whetstone",
		Enum.PartType.Block,
		Vector3.new(0.2, height, stoneLength),
		CFrame.new(contact - slant.UpVector * (0.015 + height / 2)) * slant,
		WHETSTONE,
		Enum.Material.Slate
	)
	local sparks = emitter(stone, Vector3.new(0, height * SCALE / 2, 0), BULB_ON, "Sparks")
	local glint = emitter(blade, Vector3.new(0, 0, -0.35 * SCALE), Color3.new(1, 1, 1), "Glint")

	local STROKE, STROKES, INSPECT = 0.8, 4, 1.8
	local cycle = STROKE * STROKES + INSPECT
	local inspectAt = Vector3.new(0.42, 1.25, -0.7)
	local leftAt = Vector3.new(-0.42, 0.74, -0.68)
	local lastPush = -1
	local lastGlint = -1

	return {
		step = function(clock, active)
			local round = math.floor(clock / cycle)
			local t = clock % cycle
			local sharpening = math.min(t, STROKE * STROKES)
			local push = 0.5 - 0.5 * math.cos(2 * math.pi * sharpening / STROKE)
			local held = t - STROKE * STROKES
			local checking = if held > 0 then window(held, 0, INSPECT, 0.4) else 0
			-- Sparks as each push is fastest; the glint halfway through the check.
			local pushKey = round * 10 + math.floor((t - STROKE / 4) / STROKE)
			if pushKey ~= lastPush then
				lastPush = pushKey
				if active and t < STROKE * STROKES then
					sparks:Emit(3)
				end
			end
			if held > INSPECT / 2 and lastGlint ~= round then
				lastGlint = round
				if active then
					glint:Emit(1)
				end
			end
			local turnIt = CFrame.Angles(0, math.sin(held * 3) * 0.5, 0) * CFrame.Angles(1.45, 0, 0)
			local at = (start + reach * (push * 0.3)):Lerp(inspectAt, checking)
			local right = grip(1, at, slant:Lerp(turnIt, checking))
			local left = grip(-1, leftAt):Lerp(swing(-1, Vector3.new(0, 0, -0.2)), checking)
			return left, right, contact:Lerp(inspectAt + Vector3.new(0, 0.55, 0), checking)
		end,
	}
end

-- Scholar -----------------------------------------------------------------------------------------------------

local function dressScholar(kit: Kit, look: Look)
	for _, side in { -1, 1 } do
		local lens = kit.add(
			"Spectacle",
			"Head",
			Enum.PartType.Cylinder,
			Vector3.new(0.03, 0.26, 0.26),
			CFrame.new(side * 0.17, 1.85, -0.56) * FACING,
			LENS,
			Enum.Material.Glass
		)
		lens.Transparency = 0.5
		kit.add(
			"Brow",
			"Head",
			Enum.PartType.Block,
			Vector3.new(0.2, 0.06, 0.08),
			CFrame.new(side * 0.17, 2.01, -0.42) * CFrame.Angles(0.3, 0, side * -0.15),
			look.beard
		)
	end
	kit.add(
		"Bridge",
		"Head",
		Enum.PartType.Block,
		Vector3.new(0.1, 0.03, 0.03),
		CFrame.new(0, 1.88, -0.565),
		BRASS,
		Enum.Material.Metal
	)
	-- A longer beard.
	kit.ball("BeardTip", "Head", 0.28, Vector3.new(0, 0.95, -0.38), look.beard)
	kit.ball("BeardTip", "Head", 0.18, Vector3.new(0, 0.8, -0.37), look.beard)
	kit.add(
		"Brim",
		"Head",
		Enum.PartType.Cylinder,
		Vector3.new(0.08, 1.1, 1.1),
		CFrame.new(0, 2.12, 0) * VERTICAL,
		look.hat
	)
	for _, ring in { { 0.86, 2.3 }, { 0.7, 2.58 }, { 0.54, 2.86 }, { 0.38, 3.12 }, { 0.22, 3.36 } } do
		kit.add(
			"Hat",
			"Head",
			Enum.PartType.Cylinder,
			Vector3.new(0.32, ring[1], ring[1]),
			CFrame.new(0, ring[2], 0) * VERTICAL,
			look.hat
		)
	end
	kit.add(
		"HatBand",
		"Head",
		Enum.PartType.Cylinder,
		Vector3.new(0.08, 0.88, 0.88),
		CFrame.new(0, 2.22, 0) * VERTICAL,
		GOLD,
		Enum.Material.Metal
	)
	kit.ball("Star", "Head", 0.12, Vector3.new(0.21, 2.6, -0.28), GOLD, Enum.Material.Neon)
	kit.ball("Star", "Head", 0.1, Vector3.new(-0.15, 2.95, -0.22), GOLD, Enum.Material.Neon)
	kit.ball("HatTip", "Head", 0.16, Vector3.new(0, 3.5, 0), GOLD, Enum.Material.Neon)
end

-- Reads an open book on a lectern, line by line down each page, then turns the page.
local function scholarWork(kit: Kit): Work
	local book = CFrame.new(0, 0.86, -1) * CFrame.Angles(0.5, 0, 0)
	kit.prop(
		"LecternFoot",
		Enum.PartType.Block,
		Vector3.new(0.6, 0.04, 0.4),
		CFrame.new(0, TOP + 0.02, -1),
		WOOD,
		Enum.Material.Wood
	)
	local postTop = (book * CFrame.new(0, -0.02, 0)).Y
	local postHeight = postTop - (TOP + 0.04)
	kit.prop(
		"Lectern",
		Enum.PartType.Block,
		Vector3.new(0.4, postHeight, 0.14),
		CFrame.new(0, TOP + 0.04 + postHeight / 2, -1),
		WOOD,
		Enum.Material.Wood
	)
	kit.prop("Cover", Enum.PartType.Block, Vector3.new(1, 0.04, 0.7), book, BOOK)
	for _, side in { -1, 1 } do
		kit.prop(
			"Pages",
			Enum.PartType.Block,
			Vector3.new(0.46, 0.08, 0.62),
			book * CFrame.new(side * 0.245, 0.06, 0),
			PAPER
		)
	end
	local page = kit.prop("Page", Enum.PartType.Block, Vector3.new(0.46, 0.01, 0.6), book, PAPER)
	page.Transparency = 1
	local hinge = book * CFrame.new(0, 0.11, 0)

	local READ, TURN = 2.8, 1.3
	local cycle = READ * 2 + TURN
	local restL = (book * CFrame.new(-0.56, 0.12, 0.08)).Position
	local restR = (book * CFrame.new(0.56, 0.12, 0.08)).Position

	return {
		step = function(clock)
			local t = clock % cycle
			if t < READ * 2 then
				page.Transparency = 1
				-- Four lines a page, left page first.
				local side = if t < READ then -1 else 1
				local progress = (t % READ) / READ * 4
				local line = math.floor(progress)
				local x = side * 0.245 + (progress % 1 - 0.5) * 0.32
				local focus = (book * CFrame.new(x, 0.1, -0.2 + line * 0.13)).Position
				return grip(-1, restL), grip(1, restR), focus
			end
			local u = (t - READ * 2) / TURN
			local angle = math.pi * smooth((u - 0.25) / 0.5)
			local leaf = hinge * CFrame.Angles(0, 0, angle)
			page.Transparency = if angle > 0.01 and angle < math.pi - 0.01 then 0 else 1
			kit.place(page, leaf * CFrame.new(0.235, 0, 0))
			local edge = (leaf * CFrame.new(0.47, 0.1, 0)).Position
			local reach = window(u, 0, 1, 0.25)
			return grip(-1, restL), grip(1, restR:Lerp(edge, reach)), edge
		end,
		pausable = function(clock)
			return clock % cycle < READ * 2
		end,
	}
end

-- Clerk -------------------------------------------------------------------------------------------------------

local function dressClerk(kit: Kit, look: Look)
	kit.add("Cap", "Head", Enum.PartType.Cylinder, Vector3.new(0.2, 1, 1), CFrame.new(0, 2.14, 0) * VERTICAL, look.hat)
	kit.add(
		"CapTop",
		"Head",
		Enum.PartType.Cylinder,
		Vector3.new(0.12, 1.06, 1.06),
		CFrame.new(0, 2.28, 0.02) * VERTICAL,
		look.hat
	)
	kit.ball("CapButton", "Head", 0.1, Vector3.new(0, 2.36, 0.02), look.hat)
	kit.add(
		"Bill",
		"Head",
		Enum.PartType.Block,
		Vector3.new(0.46, 0.05, 0.24),
		CFrame.new(0, 2.09, -0.56) * CFrame.Angles(-0.05, 0, 0),
		look.hat
	)
	-- A pencil behind his right ear.
	local pencil = CFrame.new(0.46, 1.92, 0.02) * CFrame.Angles(0, 0, 0.3) * FACING
	kit.add("Pencil", "Head", Enum.PartType.Cylinder, Vector3.new(0.4, 0.06, 0.06), pencil, PENCIL)
	kit.ball("PencilTip", "Head", 0.05, (pencil * CFrame.new(0.2, 0, 0)).Position, GRAPHITE)
end

-- Inks a stamp on the pad, stamps the top sheet (a puff) and slides it onto the done pile.
local function clerkWork(kit: Kit): Work
	local hand = HAND
	kit.ball("StampKnob", "ArmR", 0.14, hand + Vector3.new(0, -0.1, 0), DARK_WOOD)
	kit.add(
		"StampHandle",
		"ArmR",
		Enum.PartType.Cylinder,
		Vector3.new(0.14, 0.06, 0.06),
		CFrame.new(hand + Vector3.new(0, -0.22, 0)) * VERTICAL,
		DARK_WOOD
	)
	kit.add(
		"StampBlock",
		"ArmR",
		Enum.PartType.Block,
		Vector3.new(0.24, 0.07, 0.18),
		CFrame.new(hand + Vector3.new(0, -0.325, 0)),
		WOOD,
		Enum.Material.Wood
	)
	kit.add(
		"StampRubber",
		"ArmR",
		Enum.PartType.Block,
		Vector3.new(0.22, 0.03, 0.16),
		CFrame.new(hand + Vector3.new(0, -0.375, 0)),
		STAMP_RED
	)
	local drop = 0.39 -- from the hand to the rubber's face

	-- Off to his right, so his stamping hand isn't in front of his face.
	local stackAt = Vector3.new(0.25, TOP, -1)
	local stack = kit.prop(
		"Papers",
		Enum.PartType.Block,
		Vector3.new(0.4, 0.1, 0.5),
		CFrame.new(stackAt + Vector3.new(0, 0.05, 0)),
		PAPER
	)
	kit.prop("InkPad", Enum.PartType.Block, Vector3.new(0.34, 0.05, 0.26), CFrame.new(0.7, TOP + 0.025, -0.95), INK_PAD)
	kit.prop("Ink", Enum.PartType.Block, Vector3.new(0.28, 0.02, 0.2), CFrame.new(0.7, TOP + 0.06, -0.95), INK)
	local pileTurn = CFrame.Angles(0, 0.2, 0)
	kit.prop(
		"DonePile",
		Enum.PartType.Block,
		Vector3.new(0.4, 0.06, 0.5),
		CFrame.new(-0.42, TOP + 0.03, -1.05) * pileTurn,
		PAPER
	)
	local sheet = kit.prop("Sheet", Enum.PartType.Block, Vector3.new(0.4, 0.012, 0.5), CFrame.identity, PAPER)
	local mark = kit.prop("StampMark", Enum.PartType.Block, Vector3.new(0.18, 0.01, 0.14), CFrame.identity, INK)
	local puff = emitter(stack, Vector3.new(0, 0.05 * SCALE, 0), PUFF, "Puff")

	-- The sheet on the stack (its top is where the stamp lands) and on the pile.
	local onStack = CFrame.new(stackAt + Vector3.new(0, 0.1 + 0.008, 0))
	local onPile = CFrame.new(-0.42, TOP + 0.06 + 0.008, -1.05) * pileTurn
	local stamped = Vector3.new(stackAt.X, onStack.Y + 0.006 + drop, stackAt.Z)
	local inked = Vector3.new(0.7, TOP + 0.07 + drop, -0.95)
	local lifted = stamped + Vector3.new(0, 0.18, 0)
	local CYCLE, THUMP, SLIDE_FROM, SLIDE_TO = 2.6, 1.3, 1.85, 2.45
	local keys: { Key } = {
		{ t = 0, at = lifted },
		{ t = 0.4, at = inked + Vector3.new(0, 0.22, 0) },
		{ t = 0.6, at = inked },
		{ t = 0.8, at = inked + Vector3.new(0, 0.22, 0) },
		{ t = 1.15, at = stamped + Vector3.new(0, 0.35, 0) },
		{ t = THUMP, at = stamped, slam = true },
		{ t = 1.55, at = stamped },
		{ t = SLIDE_FROM, at = lifted },
		{ t = CYCLE, at = lifted },
	}
	local leftRest = Vector3.new(-0.08, 0.73, -0.92)
	-- His left hand holds the sheet's left edge.
	local holding = Vector3.new(-0.2, 0.15, 0)
	local lastThump = 0

	return {
		step = function(clock, active)
			local t = clock % CYCLE
			local thump = math.floor((clock - THUMP) / CYCLE)
			if thump ~= lastThump then
				lastThump = thump
				if active then
					puff:Emit(6)
				end
			end
			local slide = math.clamp((t - SLIDE_FROM) / (SLIDE_TO - SLIDE_FROM), 0, 1)
			local sheetAt = if t < THUMP
				then onPile
				else onStack:Lerp(onPile, smooth(slide)) + Vector3.new(0, math.sin(math.pi * slide) * 0.05, 0)
			kit.place(sheet, sheetAt)
			kit.place(mark, sheetAt * CFrame.new(0, 0.012, 0))
			local leftAt = leftRest
			if t > SLIDE_FROM - 0.25 and t < SLIDE_TO + 0.15 then
				local hold = sheetAt.Position + holding
				leftAt = leftRest:Lerp(hold, window(t, SLIDE_FROM - 0.25, SLIDE_TO + 0.15, 0.25))
			end
			local rightAt = track(keys, t)
			local focus = if slide > 0 and slide < 1 then sheetAt.Position else rightAt - Vector3.new(0, drop, 0)
			return grip(-1, leftAt), grip(1, rightAt), focus
		end,
		pausable = function(clock)
			local t = clock % CYCLE
			return t < 0.15 or t > SLIDE_TO + 0.1
		end,
	}
end

-- Jester ------------------------------------------------------------------------------------------------------

local function dressJester(kit: Kit, look: Look)
	kit.add("CapBand", "Head", Enum.PartType.Cylinder, Vector3.new(0.16, 1, 1), CFrame.new(0, 2.1, 0) * VERTICAL, GOLD)
	kit.ball("Cap", "Head", 0.86, Vector3.new(0, 2.26, 0), look.hat)
	-- Two prongs curling out and down, a bell on each.
	for _, side in { -1, 1 } do
		local color = if side == -1 then look.hat else STAMP_RED
		local points = {
			Vector3.new(side * 0.2, 2.45, 0),
			Vector3.new(side * 0.55, 2.85, 0.05),
			Vector3.new(side * 0.85, 2.9, 0.1),
			Vector3.new(side * 1, 2.6, 0.12),
		}
		for step, diameter in { 0.36, 0.26, 0.18 } do
			segment(kit, "Prong", points[step], points[step + 1], diameter, color)
			if step > 1 then
				kit.ball("Prong", "Head", diameter + 0.02, points[step], color)
			end
		end
		kit.ball("Bell", "Head", 0.18, points[4] + Vector3.new(0, -0.08, 0), GOLD, Enum.Material.Metal)
		kit.ball("Cheek", "Head", 0.14, Vector3.new(side * 0.3, 1.66, -0.34), CHEEK)
	end
	-- A ruff round his neck.
	for index = 0, 7 do
		local angle = index / 8 * math.pi * 2
		kit.ball(
			"Ruff",
			"Body",
			0.24,
			Vector3.new(math.sin(angle) * 0.38, 1.3, math.cos(angle) * 0.38),
			RUFF[index % 2 + 1]
		)
	end
end

-- Juggles three balls in a cascade: each hand catches outside, carries the ball in and throws it across.
local function jesterWork(kit: Kit): Work
	local balls: { Part } = {}
	for index, color in JUGGLE do
		balls[index] = kit.ball("JuggleBall", "Free", 0.24, Vector3.zero, color)
	end
	local BEAT, HEIGHT, HOLD = 0.32, 0.85, Vector3.new(0, 0.2, 0)
	local catchL, throwL = Vector3.new(-0.45, 1, -0.85), Vector3.new(-0.18, 1, -0.85)
	local catchR, throwR = Vector3.new(0.45, 1, -0.85), Vector3.new(0.18, 1, -0.85)
	local flying: { Vector3 } = { Vector3.zero, Vector3.zero, Vector3.zero }

	local function arc(from: Vector3, to: Vector3, u: number): Vector3
		return from:Lerp(to, u) + Vector3.new(0, 4 * HEIGHT * u * (1 - u), 0)
	end
	-- A hand's ball path over a 2-beat cycle: carry it in (dipping) and throw, then reach back out.
	local function carry(catch: Vector3, throw: Vector3, phase: number): Vector3
		if phase < 1 then
			return catch:Lerp(throw, phase) - Vector3.new(0, 0.12 * math.sin(math.pi * phase), 0)
		end
		return throw:Lerp(catch, phase - 1) + Vector3.new(0, 0.05 * math.sin(math.pi * (phase - 1)), 0)
	end

	return {
		step = function(clock)
			local beat = clock / BEAT
			for index = 1, 3 do
				local k = (beat - 2 * (index - 1)) % 6
				flying[index] = if k < 2
					then arc(throwR, catchL, k / 2)
					elseif k < 3 then carry(catchL, throwL, k - 2)
					elseif k < 5 then arc(throwL, catchR, (k - 3) / 2)
					else carry(catchR, throwR, k - 5)
			end
			local left = carry(catchL, throwL, beat % 2) - HOLD
			local right = carry(catchR, throwR, (beat - 1) % 2) - HOLD
			local sway = math.sin(beat * math.pi / 2) * 0.15
			return grip(-1, left), grip(1, right), Vector3.new(sway, 1.75, -1)
		end,
		-- Not juggling (looking up, reacting), the balls sit in his hands: one in the left, two in the right.
		place = function(armL, armR, amount)
			local left = (armL * CFrame.new(mirror(HAND, -1))).Position + HOLD
			local right = (armR * CFrame.new(HAND)).Position + HOLD
			local resting = { left, right + Vector3.new(-0.08, 0, 0), right + Vector3.new(0.1, 0.03, 0.04) }
			for index, ball in balls do
				kit.move(ball, CFrame.new(resting[index]:Lerp(flying[index], amount)))
			end
		end,
	}
end

-- Dandy -------------------------------------------------------------------------------------------------------

local function dressDandy(kit: Kit, look: Look)
	-- A wide hat worn at a tilt, with a plume.
	local hat = CFrame.new(0, 2.14, 0) * CFrame.Angles(0, 0, 0.15)
	kit.add("Brim", "Head", Enum.PartType.Cylinder, Vector3.new(0.07, 1.5, 1.5), hat * VERTICAL, look.hat)
	kit.add(
		"Crown",
		"Head",
		Enum.PartType.Cylinder,
		Vector3.new(0.42, 0.8, 0.8),
		hat * CFrame.new(0, 0.24, 0) * VERTICAL,
		look.hat
	)
	kit.add(
		"HatBand",
		"Head",
		Enum.PartType.Cylinder,
		Vector3.new(0.1, 0.82, 0.82),
		hat * CFrame.new(0, 0.1, 0) * VERTICAL,
		GOLD
	)
	for index, color in FEATHERS do
		kit.add(
			"Feather",
			"Head",
			Enum.PartType.Block,
			Vector3.new(0.05, 0.75 - index * 0.1, 0.16),
			hat * CFrame.new(0.38, 0.5, 0.12 + index * 0.06) * CFrame.Angles(0.5 + index * 0.15, 0, -0.35),
			color
		)
	end
	-- An upturned mustache.
	for _, side in { -1, 1 } do
		kit.ball("Curl", "Head", 0.14, Vector3.new(side * 0.3, 1.63, -0.38), look.beard)
		kit.ball("Curl", "Head", 0.1, Vector3.new(side * 0.36, 1.71, -0.36), look.beard)
	end
end

-- Combs his beard in a hand mirror, then twirls his mustache and admires himself.
local function dandyWork(kit: Kit): Work
	local left = CFrame.new(mirror(HAND, -1))
	kit.add(
		"MirrorHandle",
		"ArmL",
		Enum.PartType.Cylinder,
		Vector3.new(0.3, 0.07, 0.07),
		left * CFrame.new(0, 0.2, 0) * VERTICAL,
		GOLD,
		Enum.Material.Metal
	)
	kit.add(
		"MirrorFrame",
		"ArmL",
		Enum.PartType.Cylinder,
		Vector3.new(0.04, 0.6, 0.6),
		left * CFrame.new(0, 0.58, -0.01) * FACING,
		GOLD,
		Enum.Material.Metal
	)
	local glass = kit.add(
		"Mirror",
		"ArmL",
		Enum.PartType.Cylinder,
		Vector3.new(0.04, 0.5, 0.5),
		left * CFrame.new(0, 0.58, 0.02) * FACING,
		MIRROR,
		Enum.Material.Glass
	)
	glass.Reflectance = 0.4
	kit.add(
		"Comb",
		"ArmR",
		Enum.PartType.Block,
		Vector3.new(0.36, 0.1, 0.04),
		CFrame.new(HAND + Vector3.new(-0.22, 0, -0.06)),
		COMB
	)
	kit.add(
		"CombTeeth",
		"ArmR",
		Enum.PartType.Block,
		Vector3.new(0.32, 0.07, 0.02),
		CFrame.new(HAND + Vector3.new(-0.22, -0.08, -0.06)),
		COMB_TEETH
	)

	local STROKE, STROKES, TWIRL = 1.1, 3, 2.2
	local cycle = STROKE * STROKES + TWIRL
	local top = Vector3.new(0.3, 1.55, -0.62)
	local keys: { Key } = {
		{ t = 0, at = top },
		{ t = 0.55, at = Vector3.new(0.3, 1.02, -0.6) },
		{ t = 0.8, at = Vector3.new(0.36, 1.2, -0.85) },
		{ t = STROKE, at = top },
	}
	-- Held out to his side, low enough not to hide his face from the front, turned to face him; the comb turned to
	-- point forward while he twirls.
	local mirrorAt = Vector3.new(-0.82, 1.15, -0.72)
	local MIRROR_YAW = math.atan2(0.82, 0.72)
	local twirlTurn = CFrame.Angles(0, -1.2, 0)

	return {
		step = function(clock)
			local t = clock % cycle
			local twirling = window(t - STROKE * STROKES, 0, TWIRL, 0.3)
			local combAt = track(keys, math.min(t, STROKE * STROKES) % STROKE)
			local spin = clock * 4 * math.pi
			local twirlAt = Vector3.new(0.42, 1.64, -0.62)
				+ Vector3.new(0, math.cos(spin) * 0.05, math.sin(spin) * 0.05)
			local right = grip(1, combAt:Lerp(twirlAt, twirling), IDENTITY:Lerp(twirlTurn, twirling))
			local yaw = MIRROR_YAW + math.sin(clock * 2) * 0.12 * twirling
			local held = mirrorAt + Vector3.new(0, math.sin(clock * 1.7) * 0.03, 0)
			local mirrorGrip = grip(-1, held, CFrame.Angles(0, yaw, 0))
			return mirrorGrip, right, (mirrorGrip * CFrame.new(mirror(HAND, -1) + Vector3.new(0, 0.58, 0))).Position
		end,
	}
end

local SPECS: { [Variant]: Spec } = {
	Tinker = {
		look = {
			tunic = Color3.fromRGB(70, 115, 165),
			trousers = Color3.fromRGB(50, 80, 120),
			hat = Color3.fromRGB(205, 50, 45),
			beard = Color3.fromRGB(240, 240, 235),
			tufts = false,
		},
		dress = dressTinker,
		work = tinkerWork,
	},
	Armorer = {
		look = {
			tunic = Color3.fromRGB(150, 55, 45),
			trousers = Color3.fromRGB(85, 60, 45),
			hat = STEEL,
			beard = Color3.fromRGB(215, 115, 50),
			tufts = true,
		},
		dress = dressArmorer,
		work = armorerWork,
	},
	Scholar = {
		look = {
			tunic = Color3.fromRGB(85, 65, 150),
			trousers = Color3.fromRGB(55, 45, 95),
			hat = Color3.fromRGB(40, 60, 150),
			beard = Color3.fromRGB(175, 175, 182),
			tufts = true,
		},
		dress = dressScholar,
		work = scholarWork,
	},
	Clerk = {
		look = {
			tunic = Color3.fromRGB(95, 140, 80),
			trousers = Color3.fromRGB(110, 80, 55),
			hat = Color3.fromRGB(55, 105, 60),
			beard = Color3.fromRGB(125, 80, 45),
			tufts = true,
		},
		dress = dressClerk,
		work = clerkWork,
	},
	Jester = {
		look = {
			tunic = Color3.fromRGB(215, 170, 60),
			trousers = Color3.fromRGB(100, 50, 130),
			hat = Color3.fromRGB(110, 50, 150),
			beard = Color3.fromRGB(45, 40, 48),
			tufts = true,
		},
		dress = dressJester,
		work = jesterWork,
	},
	Dandy = {
		look = {
			tunic = Color3.fromRGB(55, 150, 150),
			trousers = Color3.fromRGB(75, 50, 110),
			hat = Color3.fromRGB(125, 50, 150),
			beard = Color3.fromRGB(195, 165, 235),
			tufts = true,
		},
		dress = dressDandy,
		work = dandyWork,
	},
}

-- The head of `player`'s character, if it has one.
local function headOf(player: Player?): BasePart?
	local character = player and player.Character
	local head = character and character:FindFirstChild("Head")
	return if head and head:IsA("BasePart") then head else nil
end

-- Builds `variant` (default Tinker) at the counter: `counter` is the point on the counter top where the Tinker's
-- gizmo stands, facing -Z (the players); `drop` is how many studs below it the floor is (his crate fills the gap).
function Shopkeeper.new(parent: Instance, counter: CFrame, drop: number, variant: Variant?): Shopkeeper
	local spec = SPECS[(variant or "Tinker") :: Variant]
	local look = spec.look
	local feet = counter * CFrame.new(-TAP.X * SCALE, GIZMO.Y - TAP.Y * SCALE, -TAP.Z * SCALE)
	local model = Instance.new("Model")
	model.Name = "Shopkeeper"
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one * 0.2
	root.CFrame = feet
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.Parent = model
	model.PrimaryPart = root
	local joints: { Joint } = {}
	local free: { [Part]: Joint } = {}

	local function part(
		name: string,
		shape: Enum.PartType,
		size: Vector3,
		at: CFrame,
		color: Color3,
		material: Enum.Material?
	): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape
		p.Size = size
		p.CFrame = at
		p.Color = color
		p.Material = material or Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Parent = model
		return p
	end

	local kit = {} :: Kit
	function kit.add(name, bone, shape, size, at, color, material)
		local base = scaled(at)
		local p = part(name, shape, size * SCALE, feet * base, color, material)
		p.Anchored = false
		p.Massless = true
		local weld = Instance.new("Weld")
		weld.Part0 = root
		weld.Part1 = p
		weld.C0 = base
		weld.Parent = p
		local joint = { weld = weld, base = base, bone = bone }
		table.insert(joints, joint)
		if bone == "Free" then
			free[p] = joint
		end
		return p
	end
	function kit.ball(name, bone, diameter, at, color, material)
		return kit.add(name, bone, Enum.PartType.Ball, Vector3.one * diameter, CFrame.new(at), color, material)
	end
	function kit.move(p, at)
		free[p].base = scaled(at)
	end
	function kit.prop(name, shape, size, at, color, material)
		return part(name, shape, size * SCALE, feet * scaled(at), color, material)
	end
	function kit.place(p, at)
		p.CFrame = feet * scaled(at)
	end

	-- Body.
	kit.ball("Torso", "Body", 1.1, Vector3.new(0, 0.85, 0), look.tunic)
	kit.add(
		"Belt",
		"Body",
		Enum.PartType.Cylinder,
		Vector3.new(0.16, 1.1, 1.1),
		CFrame.new(0, 0.62, 0) * VERTICAL,
		LEATHER
	)
	kit.add("Buckle", "Body", Enum.PartType.Block, Vector3.new(0.2, 0.14, 0.06), CFrame.new(0, 0.62, -0.55), BRASS)
	kit.add("Pouch", "Body", Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.14), CFrame.new(-0.36, 0.5, -0.38), LEATHER)
	for _, side in { -1, 1 } do
		kit.add(
			"Leg",
			"Body",
			Enum.PartType.Cylinder,
			Vector3.new(0.3, 0.22, 0.22),
			CFrame.new(side * 0.18, 0.28, 0) * VERTICAL,
			look.trousers
		)
		kit.ball("Boot", "Body", 0.3, Vector3.new(side * 0.18, 0.13, -0.05), BOOT)
	end

	-- Head: big nose, googly eyes, mustache and beard (and hair at the sides, for most).
	kit.ball("Head", "Head", 0.95, Vector3.new(0, 1.75, -0.02), SKIN)
	kit.ball("Nose", "Head", 0.32, Vector3.new(0, 1.68, -0.48), NOSE)
	for _, side in { -1, 1 } do
		local eye = Vector3.new(side * 0.17, 1.85, -0.38)
		kit.ball("Eye", "Head", 0.24, eye, EYE)
		kit.ball("Pupil", "Head", 0.11, eye + Vector3.new(0, 0, -0.09), PUPIL)
		kit.ball("Mustache", "Head", 0.24, Vector3.new(side * 0.13, 1.57, -0.42), look.beard)
		if look.tufts then
			kit.ball("Hair", "Head", 0.28, Vector3.new(side * 0.41, 1.8, 0.12), look.beard)
		end
	end
	kit.ball("Beard", "Head", 0.6, Vector3.new(0, 1.42, -0.28), look.beard)
	kit.ball("BeardTip", "Head", 0.4, Vector3.new(0, 1.15, -0.36), look.beard)
	spec.dress(kit, look)

	-- Floating hands.
	for _, side in { -1, 1 } do
		kit.ball("Hand", if side == 1 then "ArmR" else "ArmL", 0.3, mirror(HAND, side), SKIN)
	end

	-- The crate he stands on.
	local crateHeight = drop + GIZMO.Y - TAP.Y * SCALE
	part(
		"Crate",
		Enum.PartType.Block,
		Vector3.new(CRATE_SIZE.X, crateHeight, CRATE_SIZE.Y),
		feet * CFrame.new(0, -crateHeight / 2, 0),
		CRATE,
		Enum.Material.WoodPlanks
	)
	for _, height in { 0.25, 0.75 } do
		part(
			"CrateBand",
			Enum.PartType.Block,
			Vector3.new(CRATE_SIZE.X + 0.1, 0.15, CRATE_SIZE.Y + 0.1),
			feet * CFrame.new(0, -crateHeight * height, 0),
			WOOD,
			Enum.Material.Wood
		)
	end
	local work = spec.work(kit)
	model.Parent = parent

	local random = Random.new()
	local neck = NECK * SCALE

	local clock = 0
	local workClock = 0
	local mode: "Work" | "Look" = "Work"
	local modeUntil = 0
	local glance = 0
	local working = 1
	local yaw, pitch = aim(TAP * SCALE - neck)
	local duck = 0
	local hiddenPosed = false
	local reaction: Reaction? = nil
	local reactedAt = 0

	-- The nearest player's head within LOOK_RANGE.
	local function nearest(): BasePart?
		local best: BasePart? = nil
		local bestDistance = LOOK_RANGE
		for _, player in Players:GetPlayers() do
			local head = headOf(player)
			local distance = if head then (head.Position - root.Position).Magnitude else math.huge
			if head and distance < bestDistance then
				best, bestDistance = head, distance
			end
		end
		return best
	end

	-- Bones in studs, Root space.
	local function pose(body: CFrame, head: CFrame, armL: CFrame, armR: CFrame, breathe: number)
		local bones: { [Bone]: CFrame } = {
			Body = CFrame.identity,
			Head = around(neck, head),
			ArmR = armR,
			ArmL = armL,
			Free = CFrame.identity,
		}
		local scale = Vector3.new(1, breathe, 1)
		for _, joint in joints do
			local frame = body * bones[joint.bone] * joint.base
			joint.weld.C0 = CFrame.new(frame.Position * scale) * frame.Rotation
		end
	end

	local keeper = {} :: Shopkeeper

	function keeper.center()
		return (root.CFrame * CFrame.new(0, 1.2 * SCALE - duck * DUCK_DEPTH, 0)).Position
	end

	function keeper.react(newReaction)
		if duck < 0.5 then
			reaction = newReaction
			reactedAt = os.clock()
		end
	end

	function keeper.step(dt, up)
		duck = approach(duck, if up then 0 else 1, if up then RISE_RATE else DUCK_RATE, dt)
		if not up and duck > 0.99 then
			reaction = nil
			if hiddenPosed then
				return
			end
			hiddenPosed = true
		else
			hiddenPosed = false
		end
		clock += dt

		-- He looks up from his work only where it can wait (a page mid-turn can't).
		local target = nearest()
		if clock >= modeUntil then
			if mode == "Work" then
				if not work.pausable or work.pausable(workClock) then
					mode = "Look"
					modeUntil = clock + if target then random:NextNumber(3, 5) else random:NextNumber(1.5, 2.5)
					glance = random:NextNumber(-0.7, 0.7)
				end
			else
				mode = "Work"
				modeUntil = clock + if target then random:NextNumber(1.5, 2.5) else random:NextNumber(3, 5)
			end
		end

		-- A reaction blends in and out over its length.
		local now = os.clock()
		local act = REST
		local weight = 0
		local localHead = headOf(Players.LocalPlayer)
		if reaction then
			local age = now - reactedAt
			local length = REACTION_TIME[reaction]
			if age >= length then
				reaction = nil
			else
				act = reactionPose(reaction, age)
				weight = smooth(age / 0.15) * smooth((length - age) / 0.25)
			end
		end

		-- His work runs on its own clock, slowing to a stop as he looks up.
		working = approach(working, if mode == "Work" then 1 else 0, WORK_RATE, dt)
		workClock += dt * working
		local workL, workR, focus = work.step(workClock, working > 0.8 and weight < 0.2 and duck < 0.1)
		local armL = IDENTITY:Lerp(workL, working):Lerp(swing(-1, act.armL), weight)
		local armR = IDENTITY:Lerp(workR, working):Lerp(swing(1, act.armR), weight)
		if work.place then
			work.place(armL, armR, working * (1 - weight))
		end

		-- Head: on his work while working, else at the nearest player (or a glance around); at the local player
		-- during a reaction.
		local workYaw, workPitch = aim(focus * SCALE - neck)
		local lookYaw, lookPitch = glance, 0
		if target then
			lookYaw, lookPitch = aim(root.CFrame:PointToObjectSpace(target.Position) - neck)
		end
		lookYaw += (workYaw - lookYaw) * working
		lookPitch += (workPitch - lookPitch) * working
		if weight > 0 and localHead then
			local localYaw, localPitch = aim(root.CFrame:PointToObjectSpace(localHead.Position) - neck)
			lookYaw += (localYaw - lookYaw) * weight
			lookPitch += (localPitch - lookPitch) * weight
		end
		yaw = approach(yaw, lookYaw, HEAD_RATE, dt)
		pitch = approach(pitch, lookPitch, HEAD_RATE, dt)

		-- The body takes a quarter of the head's turn.
		local breathe = 1 + math.sin(clock * 2.4) * 0.03
		local body = CFrame.new(0, act.hop * weight - duck * DUCK_DEPTH, 0)
			* CFrame.Angles(act.lean * weight, yaw * 0.25, 0)
		local head = CFrame.Angles(0, yaw * 0.75 + act.shake * weight, 0) * CFrame.Angles(pitch, 0, act.roll * weight)
		pose(body, head, scaled(armL), scaled(armR), breathe)
	end

	-- Seconds of animation not yet posed.
	local pending = 0
	function keeper.tick(dt, up)
		local camera = workspace.CurrentCamera
		local center = keeper.center()
		pending += dt
		if not camera or not inView(camera, center, VIEW_RADIUS) then
			pending = 0
		elseif
			pending >= Config.ENEMY_FAR_ANIM_INTERVAL
			or (center - camera.CFrame.Position).Magnitude < Config.ENEMY_FAR_ANIM_DISTANCE
		then
			keeper.step(pending, up)
			pending = 0
		end
	end

	return keeper
end

-- One behind a lobby stall's counter (LobbyMap's stall: a box standing on the floor, its -Z toward the players),
-- always up, on this client. Returns him and a cleanup.
function Shopkeeper.atCounter(counter: BasePart, variant: Variant): (Shopkeeper, () -> ())
	local top = counter.CFrame * CFrame.new(COUNTER_X, counter.Size.Y / 2, counter.Size.Z / 2 - COUNTER_BACK)
	local keeper = Shopkeeper.new(counter, top, counter.Size.Y, variant)
	local model = counter:FindFirstChild("Shopkeeper")
	local heartbeat = RunService.Heartbeat:Connect(function(dt)
		keeper.tick(dt, true)
	end)
	return keeper, function()
		heartbeat:Disconnect()
		if model then
			model:Destroy()
		end
	end
end

return Shopkeeper
