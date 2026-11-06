--!strict
-- A shop stall's shopkeeper: a gnome tinker built from Parts in the enemies' cartoony style (EnemyLook), standing
-- on a crate behind the counter. Red pointy hat with goggles on the brim, white beard, floating hands, a little
-- hammer, and a gizmo on the counter he taps at. Every part is welded to an invisible anchored Root at his feet;
-- step turns bones around their pivots (weld C0s, Root space) like EnemyAnimator.
-- Idles: breathing, tinkering (taps that spark and light the gizmo's bulb) and looking at the nearest player.
-- Reactions (react) are for the local player: Wave, Cheer, Shrug and Shake (a head shake). He ducks behind the
-- counter while `up` is false (the shutter is down) and isn't posed once he's down. Presentation only.
-- Used by the match's shop stalls (ShopStall) and behind every lobby stall counter (atCounter).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

export type Reaction = "Wave" | "Cheer" | "Shrug" | "Shake"
export type Shopkeeper = {
	-- His chest, for view checks.
	center: () -> Vector3,
	react: (reaction: Reaction) -> (),
	-- Poses him `dt` seconds on; `up` = stand (the shutter is open), else duck.
	step: (dt: number, up: boolean) -> (),
	-- Call every frame: steps him only while he may be on screen, and less often far away (like enemies).
	tick: (dt: number, up: boolean) -> (),
}

type Bone = "Body" | "Head" | "ArmL" | "ArmR"
type Joint = { weld: Weld, base: CFrame, bone: Bone }
-- Arm turns (X forward and up, Y across, Z out to the side, for the +X arm; mirrored for the other), a hop in
-- studs, a lean back (X), a head roll and a head shake (yaw), all in radians.
type Pose = { armL: Vector3, armR: Vector3, hop: number, lean: number, roll: number, shake: number }

local Shopkeeper = {}

-- Studs per gnome unit (the shape below is in units).
local SCALE = 1.15

local SKIN = Color3.fromRGB(250, 200, 165)
local NOSE = Color3.fromRGB(240, 150, 130)
local TUNIC = Color3.fromRGB(70, 115, 165)
local TROUSERS = Color3.fromRGB(50, 80, 120)
local LEATHER = Color3.fromRGB(120, 80, 50)
local BOOT = Color3.fromRGB(75, 50, 35)
local HAT = Color3.fromRGB(205, 50, 45)
local BEARD = Color3.fromRGB(240, 240, 235)
local BRASS = Color3.fromRGB(215, 170, 75)
local LENS = Color3.fromRGB(130, 215, 245)
local STEEL = Color3.fromRGB(150, 155, 165)
local WOOD = Color3.fromRGB(140, 95, 55)
local CRATE = Color3.fromRGB(165, 115, 65)
local EYE = Color3.new(1, 1, 1)
local PUPIL = Color3.fromRGB(25, 25, 30)
local BULB_OFF = Color3.fromRGB(120, 90, 40)
local BULB_ON = Color3.fromRGB(255, 220, 110)

local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis upright
local FACING = CFrame.Angles(0, math.pi / 2, 0) -- turns a Cylinder's X axis toward -Z

-- Units, feet at the origin, facing -Z. Shoulder is on the +X side and mirrored.
local NECK = Vector3.new(0, 1.3, 0)
local SHOULDER = Vector3.new(0.4, 1.1, 0)
local HAND = Vector3.new(0.58, 0.85, -0.38)
local HANDLE = Vector3.new(0, 0.15, -1).Unit
local HANDLE_LENGTH = 0.55
local HAMMER_HEAD = Vector3.new(0.16, 0.3, 0.16)
local HAMMER_END = HAND + HANDLE * HANDLE_LENGTH
-- Where the hammer head's bottom rests with the arms at rest: the top of the gizmo.
local TAP = HAMMER_END - Vector3.new(0, HAMMER_HEAD.Y / 2, 0)

-- Studs: the gizmo, the crate's width and depth, how far he ducks.
local GIZMO = Vector3.new(0.5, 0.35, 0.4)
local CRATE_SIZE = Vector2.new(1.3, 1.1)
local DUCK_DEPTH = 1.8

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
-- Higher turns the head, eases tinkering in and out, and ducks (down, up) faster.
local HEAD_RATE = 6
local TINKER_RATE = 5
local DUCK_RATE = 30
local RISE_RATE = 8
-- Studs: his size for view checks.
local VIEW_RADIUS = 2.5
-- A lobby counter (atCounter): how far left of its middle and in from its back edge his gizmo stands.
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

-- Turns around `pivot` by `rotation`.
local function around(pivot: Vector3, rotation: CFrame): CFrame
	return CFrame.new(pivot) * rotation * CFrame.new(-pivot)
end

-- A cylinder from `from` along `direction` (unit), `length` long; returns its center frame.
local function along(from: Vector3, direction: Vector3, length: number): CFrame
	local center = from + direction * length / 2
	return CFrame.lookAt(center, center + direction) * CFrame.Angles(0, math.pi / 2, 0)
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

-- The head of `player`'s character, if it has one.
local function headOf(player: Player): BasePart?
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	return if head and head:IsA("BasePart") then head else nil
end

-- Builds him at the counter: `counter` is the point on the counter top where his gizmo stands, facing -Z (the
-- players); `drop` is how many studs below it the floor is (his crate fills the gap).
function Shopkeeper.new(parent: Instance, counter: CFrame, drop: number): Shopkeeper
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

	local function prop(
		name: string,
		shape: Enum.PartType,
		size: Vector3,
		at: CFrame,
		color: Color3,
		material: Enum.Material?
	): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Shape = shape
		part.Size = size
		part.CFrame = at
		part.Color = color
		part.Material = material or Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Parent = model
		return part
	end

	-- A body part in units, welded to Root and turned with `bone`.
	local function add(name: string, bone: Bone, shape: Enum.PartType, size: Vector3, at: CFrame, color: Color3)
		local base = CFrame.new(at.Position * SCALE) * at.Rotation
		local part = prop(name, shape, size * SCALE, feet * base, color)
		part.Anchored = false
		part.Massless = true
		local weld = Instance.new("Weld")
		weld.Part0 = root
		weld.Part1 = part
		weld.C0 = base
		weld.Parent = part
		table.insert(joints, { weld = weld, base = base, bone = bone })
	end

	local function ball(name: string, bone: Bone, diameter: number, at: Vector3, color: Color3)
		add(name, bone, Enum.PartType.Ball, Vector3.one * diameter, CFrame.new(at), color)
	end

	-- Body.
	ball("Torso", "Body", 1.1, Vector3.new(0, 0.85, 0), TUNIC)
	add("Belt", "Body", Enum.PartType.Cylinder, Vector3.new(0.16, 1.1, 1.1), CFrame.new(0, 0.62, 0) * VERTICAL, LEATHER)
	add("Buckle", "Body", Enum.PartType.Block, Vector3.new(0.2, 0.14, 0.06), CFrame.new(0, 0.62, -0.55), BRASS)
	add("Pouch", "Body", Enum.PartType.Block, Vector3.new(0.2, 0.2, 0.14), CFrame.new(-0.36, 0.5, -0.38), LEATHER)
	for _, side in { -1, 1 } do
		add(
			"Leg",
			"Body",
			Enum.PartType.Cylinder,
			Vector3.new(0.3, 0.22, 0.22),
			CFrame.new(side * 0.18, 0.28, 0) * VERTICAL,
			TROUSERS
		)
		ball("Boot", "Body", 0.3, Vector3.new(side * 0.18, 0.13, -0.05), BOOT)
	end

	-- Head: big nose, googly eyes, mustache and beard, a floppy pointy hat with goggles on its brim.
	ball("Head", "Head", 0.95, Vector3.new(0, 1.75, -0.02), SKIN)
	ball("Nose", "Head", 0.32, Vector3.new(0, 1.68, -0.48), NOSE)
	for _, side in { -1, 1 } do
		local eye = Vector3.new(side * 0.17, 1.85, -0.38)
		ball("Eye", "Head", 0.24, eye, EYE)
		ball("Pupil", "Head", 0.11, eye + Vector3.new(0, 0, -0.09), PUPIL)
		ball("Mustache", "Head", 0.24, Vector3.new(side * 0.13, 1.57, -0.42), BEARD)
		local goggle = CFrame.new(side * 0.16, 2.24, -0.45) * CFrame.Angles(0.35, 0, 0) * FACING
		add("GoggleRim", "Head", Enum.PartType.Cylinder, Vector3.new(0.08, 0.28, 0.28), goggle, BRASS)
		add("GoggleLens", "Head", Enum.PartType.Cylinder, Vector3.new(0.1, 0.2, 0.2), goggle, LENS)
	end
	ball("Beard", "Head", 0.6, Vector3.new(0, 1.42, -0.28), BEARD)
	ball("BeardTip", "Head", 0.4, Vector3.new(0, 1.15, -0.36), BEARD)
	add("Brim", "Head", Enum.PartType.Cylinder, Vector3.new(0.1, 1, 1), CFrame.new(0, 2.12, 0.02) * VERTICAL, HAT)
	-- Hat rings, bottom up: diameter, height, back offset, back tilt.
	for _, ring in
		{ { 0.86, 2.33, 0.04, 0.05 }, { 0.66, 2.62, 0.1, 0.2 }, { 0.46, 2.88, 0.2, 0.4 }, { 0.28, 3.08, 0.33, 0.6 } }
	do
		add(
			"Hat",
			"Head",
			Enum.PartType.Cylinder,
			Vector3.new(0.34, ring[1], ring[1]),
			CFrame.new(0, ring[2], ring[3]) * CFrame.Angles(ring[4], 0, 0) * VERTICAL,
			HAT
		)
	end
	ball("HatTip", "Head", 0.18, Vector3.new(0, 3.2, 0.45), HAT)

	-- Floating hands; the right one holds the hammer.
	for _, side in { -1, 1 } do
		ball("Hand", if side == 1 then "ArmR" else "ArmL", 0.3, HAND * Vector3.new(side, 1, 1), SKIN)
	end
	add(
		"Handle",
		"ArmR",
		Enum.PartType.Cylinder,
		Vector3.new(HANDLE_LENGTH, 0.08, 0.08),
		along(HAND, HANDLE, HANDLE_LENGTH),
		WOOD
	)
	add("HammerHead", "ArmR", Enum.PartType.Block, HAMMER_HEAD, CFrame.new(HAMMER_END), STEEL)

	-- Props: the crate he stands on and his gizmo (a brass box with a gear and a bulb that flashes on each tap).
	local crateHeight = drop + GIZMO.Y - TAP.Y * SCALE
	prop(
		"Crate",
		Enum.PartType.Block,
		Vector3.new(CRATE_SIZE.X, crateHeight, CRATE_SIZE.Y),
		feet * CFrame.new(0, -crateHeight / 2, 0),
		CRATE,
		Enum.Material.WoodPlanks
	)
	for _, height in { 0.25, 0.75 } do
		prop(
			"CrateBand",
			Enum.PartType.Block,
			Vector3.new(CRATE_SIZE.X + 0.1, 0.15, CRATE_SIZE.Y + 0.1),
			feet * CFrame.new(0, -crateHeight * height, 0),
			WOOD,
			Enum.Material.Wood
		)
	end
	local gizmo =
		prop("Gizmo", Enum.PartType.Block, GIZMO, counter * CFrame.new(0, GIZMO.Y / 2, 0), BRASS, Enum.Material.Metal)
	prop(
		"Gear",
		Enum.PartType.Cylinder,
		Vector3.new(0.08, 0.28, 0.28),
		counter * CFrame.new(-0.08, GIZMO.Y / 2, -GIZMO.Z / 2 - 0.03) * FACING,
		STEEL,
		Enum.Material.Metal
	)
	local bulb =
		prop("Bulb", Enum.PartType.Ball, Vector3.one * 0.16, counter * CFrame.new(0.17, GIZMO.Y + 0.04, 0.12), BULB_OFF)
	local sparkAt = Instance.new("Attachment")
	sparkAt.CFrame = CFrame.new(0, GIZMO.Y / 2, 0)
	sparkAt.Parent = gizmo
	local sparks = Instance.new("ParticleEmitter")
	sparks.Rate = 0
	sparks.Color = ColorSequence.new(BULB_ON)
	sparks.LightEmission = 1
	sparks.Lifetime = NumberRange.new(0.2, 0.35)
	sparks.Speed = NumberRange.new(4, 8)
	sparks.SpreadAngle = Vector2.new(70, 70)
	sparks.Acceleration = Vector3.new(0, -25, 0)
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0) })
	sparks.Parent = sparkAt
	model.Parent = parent

	local random = Random.new()
	local neck = NECK * SCALE
	local tapYaw, tapPitch = aim(TAP * SCALE - neck)
	local pivots = {
		Body = Vector3.zero,
		Head = neck,
		ArmR = SHOULDER * SCALE,
		ArmL = SHOULDER * Vector3.new(-1, 1, 1) * SCALE,
	}

	local clock = 0
	local mode: "Tinker" | "Look" = "Tinker"
	local modeUntil = 0
	local glance = 0
	local tinker = 1
	local lastTap = 0
	local flashUntil = 0
	local lit = false
	local yaw, pitch = tapYaw, tapPitch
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

	local function pose(body: CFrame, head: CFrame, armL: Vector3, armR: Vector3, breathe: number)
		local bones: { [Bone]: CFrame } = {
			Body = CFrame.identity,
			Head = around(pivots.Head, head),
			ArmR = around(pivots.ArmR, CFrame.Angles(armR.X, armR.Y, armR.Z)),
			ArmL = around(pivots.ArmL, CFrame.Angles(armL.X, -armL.Y, -armL.Z)),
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

		local target = nearest()
		if clock >= modeUntil then
			if mode == "Tinker" then
				mode = "Look"
				modeUntil = clock + if target then random:NextNumber(3, 5) else random:NextNumber(1.5, 2.5)
				glance = random:NextNumber(-0.7, 0.7)
			else
				mode = "Tinker"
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

		-- Tinkering: the hammer lifts slowly and drops fast onto the gizmo, which sparks and flashes.
		tinker = approach(tinker, if mode == "Tinker" then 1 else 0, TINKER_RATE, dt)
		local phase = clock / TAP_TIME % 1
		local lift = if phase < 0.55
			then smooth(phase / 0.55)
			elseif phase < 0.7 then 1 - ((phase - 0.55) / 0.15) ^ 2
			else 0
		local tap = math.floor(clock / TAP_TIME - 0.7)
		if tap ~= lastTap then
			lastTap = tap
			if tinker > 0.8 and weight < 0.2 and duck < 0.1 then
				sparks:Emit(5)
				flashUntil = clock + FLASH_TIME
			end
		end
		if lit ~= (clock < flashUntil) then
			lit = not lit
			bulb.Color = if lit then BULB_ON else BULB_OFF
			bulb.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end

		-- Head: down at the gizmo while tinkering, else at the nearest player (or a glance around); at the local
		-- player during a reaction.
		local lookYaw, lookPitch = glance, 0
		if target then
			lookYaw, lookPitch = aim(root.CFrame:PointToObjectSpace(target.Position) - neck)
		end
		lookYaw += (tapYaw - lookYaw) * tinker
		lookPitch += (tapPitch - lookPitch) * tinker
		if weight > 0 and localHead then
			local localYaw, localPitch = aim(root.CFrame:PointToObjectSpace(localHead.Position) - neck)
			lookYaw += (localYaw - lookYaw) * weight
			lookPitch += (localPitch - lookPitch) * weight
		end
		yaw = approach(yaw, lookYaw, HEAD_RATE, dt)
		pitch = approach(pitch, lookPitch, HEAD_RATE, dt)

		-- The body takes a quarter of the head's turn.
		local armR = Vector3.new(lift * TAP_LIFT * tinker, 0, 0):Lerp(act.armR, weight)
		local armL = Vector3.new(0.1 * tinker, 0, -0.15 * tinker):Lerp(act.armL, weight)
		local breathe = 1 + math.sin(clock * 2.4) * 0.03
		local body = CFrame.new(0, act.hop * weight - duck * DUCK_DEPTH, 0)
			* CFrame.Angles(act.lean * weight, yaw * 0.25, 0)
		local head = CFrame.Angles(0, yaw * 0.75 + act.shake * weight, 0) * CFrame.Angles(pitch, 0, act.roll * weight)
		pose(body, head, armL, armR, breathe)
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
function Shopkeeper.atCounter(counter: BasePart): (Shopkeeper, () -> ())
	local top = counter.CFrame * CFrame.new(COUNTER_X, counter.Size.Y / 2, counter.Size.Z / 2 - COUNTER_BACK)
	local keeper = Shopkeeper.new(counter, top, counter.Size.Y)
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
