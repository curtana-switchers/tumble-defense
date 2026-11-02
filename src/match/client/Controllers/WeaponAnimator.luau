--!strict
-- Code-driven weapon animations for every player's character, layered on Roblox's own animations each frame,
-- by the framework's motion. Melee moves are cartoony: a quick anticipation, a snap into the hit, an overshoot
-- past it and a settle. Overhead: the hammer dips, flies up behind the head on a little hop and slams down into
-- a squash. Slash: the sword sweeps right to left, back left to right with the whole body wound around it, then
-- chops overhead off a hop (one per chain step). Throw: the arm cocks back over the shoulder and whips forward.
-- Shoot: the right arm pitches with the aim (the user's own camera; other players' AimPitch, held for AIM_HOLD
-- seconds after a shot) and kicks up on each strike of a burst. Punch: a boxer's guard with both fists by the
-- chin, and each attack in the chain (WeaponRules.ATTR.AttackStep) is the next of a left jab, a right hook and a
-- low right sweep kick that spins the body around the left foot with the arms flung out. Attack moments come
-- from WeaponRules.ATTR.AttackAt; the user's own attacks start at once via `attacked`. Poses are keyframes of
-- joint angles in degrees, eased between; a joint one pose leaves to Roblox fades in and out of the others.
-- Each swing, punch and kick lands at the form's first strike, when the server applies the hit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

-- Joint angles. Shoulders: x raises the arm forward, y turns a raised arm inward (right) or outward (left), z
-- swings it out to the side (right; negative for the left). Elbows: bend the forearm forward. Lean: tips the
-- upper body forward (negative leans back); twist turns it to the left (negative brings the left shoulder
-- forward). Hip: x raises the right leg forward, z swings it out; knee: bends it (negative); ankle: tips the
-- foot up. The left leg's hip, knee and ankle bend the same way. Spin turns the whole body to the left around
-- the left foot, `drop` studs lower (negative lifts it: a hop). Nil leaves that joint to Roblox.
type Pose = {
	right: Vector3?,
	elbow: number?,
	left: Vector3?,
	leftElbow: number?,
	lean: number?,
	twist: number?,
	hip: Vector3?,
	knee: number?,
	ankle: number?,
	leftHip: number?,
	leftKnee: number?,
	leftAnkle: number?,
	spin: number?,
	drop: number?,
}
-- `curve` shapes the ease into this key: "in" speeds up into it (a strike), "out" slows into it (a follow-through).
type Key = { at: number, pose: Pose, curve: ("in" | "out")? }
-- A sampled pose and how much of each joint it takes from Roblox's animation (0) or the pose (1).
type Sampled = { pose: Pose, weight: { [string]: number } }

-- Both legs bent `degrees` at the hip and ankle and twice that at the knee, the body lowered to keep the feet
-- down; `lift` raises it off the floor instead (a hop with straight legs at 0 degrees).
local function crouch(pose: Pose, degrees: number, lift: number?): Pose
	pose.hip, pose.knee, pose.ankle = Vector3.new(degrees, 0, 0), -2 * degrees, degrees
	pose.leftHip, pose.leftKnee, pose.leftAnkle = degrees, -2 * degrees, degrees
	pose.drop = 2 * (1 - math.cos(math.rad(degrees))) - (lift or 0)
	return pose
end

local MELEE_REST: Pose = { right = Vector3.new(15, 0, 10), elbow = 20, lean = 0, twist = 0 }
-- Dips with the hammer back, flings it up behind the head on a hop with the other arm up for balance, slams it
-- into a squash with that arm thrown back, and bounces it back up off the floor.
local HAMMER_DIP: Pose = crouch({
	right = Vector3.new(-25, 0, 20),
	elbow = 40,
	left = Vector3.new(35, 0, -15),
	leftElbow = 30,
	lean = 15,
	twist = 10,
}, 20)
local HAMMER_RAISED: Pose = crouch({
	right = Vector3.new(200, 0, 5),
	elbow = 75,
	left = Vector3.new(150, 0, -35),
	leftElbow = 20,
	lean = -25,
	twist = 0,
}, 0, 0.35)
local HAMMER_SLAM: Pose = crouch({
	right = Vector3.new(25, 0, 0),
	elbow = 0,
	left = Vector3.new(-30, 0, -50),
	leftElbow = 15,
	lean = 40,
	twist = -5,
}, 35)
local HAMMER_BOUNCE: Pose = crouch({
	right = Vector3.new(70, 0, 10),
	elbow = 35,
	left = Vector3.new(10, 0, -25),
	leftElbow = 20,
	lean = 15,
	twist = 5,
}, 10)

-- Fists by the chin, elbows tucked in front of the ribs.
local GUARD_RIGHT = Vector3.new(50, 30, -45)
local GUARD_LEFT = Vector3.new(50, -30, 45)
local GUARD: Pose = { right = GUARD_RIGHT, elbow = 105, left = GUARD_LEFT, leftElbow = 105, lean = 5, twist = 0 }

-- Each punch winds the body the other way, snaps out past the guard and bounces back a little too far.
local JAB_SET: Pose = table.clone(GUARD)
JAB_SET.left, JAB_SET.leftElbow, JAB_SET.lean, JAB_SET.twist = Vector3.new(35, -30, 50), 130, -8, 25
local JAB: Pose = table.clone(GUARD)
JAB.left, JAB.leftElbow, JAB.lean, JAB.twist = Vector3.new(95, -10, 0), 0, 15, -40
local JAB_BACK: Pose = table.clone(GUARD)
JAB_BACK.left, JAB_BACK.leftElbow, JAB_BACK.lean, JAB_BACK.twist = Vector3.new(60, -30, 35), 90, 0, 8

local HOOK_SET: Pose = table.clone(GUARD)
HOOK_SET.right, HOOK_SET.elbow, HOOK_SET.lean, HOOK_SET.twist = Vector3.new(0, 15, 45), 125, -5, -35
local HOOK: Pose = table.clone(GUARD)
HOOK.right, HOOK.elbow, HOOK.lean, HOOK.twist = Vector3.new(35, 95, 70), 50, 12, 45
local HOOK_THROUGH: Pose = table.clone(GUARD)
HOOK_THROUGH.right, HOOK_THROUGH.elbow, HOOK_THROUGH.lean, HOOK_THROUGH.twist = Vector3.new(30, 115, 55), 60, 10, 60

-- Wound up turned right, then swept around the left foot with the right leg out low and both arms flung out,
-- carrying on around past the hit.
local SWEEP_SET: Pose = table.clone(GUARD)
SWEEP_SET.hip, SWEEP_SET.knee, SWEEP_SET.spin, SWEEP_SET.drop = Vector3.new(-20, 0, 30), 0, -45, 0.2
SWEEP_SET.leftHip, SWEEP_SET.leftKnee, SWEEP_SET.leftAnkle = 20, -40, 20
local SWEEP: Pose = table.clone(GUARD)
SWEEP.right, SWEEP.elbow, SWEEP.left, SWEEP.leftElbow = Vector3.new(20, 0, 85), 10, Vector3.new(20, 0, -85), 10
SWEEP.hip, SWEEP.knee, SWEEP.spin, SWEEP.drop, SWEEP.lean = Vector3.new(10, 0, 45), -5, 80, 0.3, 15
SWEEP.leftHip, SWEEP.leftKnee, SWEEP.leftAnkle = 35, -70, 35
local SWEEP_THROUGH: Pose = table.clone(SWEEP)
SWEEP_THROUGH.hip, SWEEP_THROUGH.spin, SWEEP_THROUGH.lean = Vector3.new(0, 0, 25), 120, 5
-- The left foot's offset from the root joint, which the spin turns around.
local PIVOT = CFrame.new(-0.5, 0, 0)

-- Sword out in front; slashes wind the body around with the arm out to one side, sweep across to the other
-- with the free arm thrown back, and carry on past it.
local SWORD_REST: Pose = { right = Vector3.new(40, 0, 15), elbow = 30, lean = 0, twist = 0 }
local SLASH_RIGHT: Pose = {
	right = Vector3.new(90, -10, 95),
	elbow = 30,
	left = Vector3.new(60, 0, 25),
	leftElbow = 40,
	lean = 0,
	twist = -45,
}
local SLASH_LEFT: Pose = {
	right = Vector3.new(90, 80, -20),
	elbow = 10,
	left = Vector3.new(-30, 0, -50),
	leftElbow = 15,
	lean = 12,
	twist = 45,
}
local SLASH_LEFT_THROUGH: Pose = {
	right = Vector3.new(80, 100, -25),
	elbow = 20,
	left = Vector3.new(-35, 0, -55),
	leftElbow = 20,
	lean = 15,
	twist = 55,
}
local SLASH_RIGHT_WIDE: Pose = {
	right = Vector3.new(90, -15, 100),
	elbow = 10,
	left = Vector3.new(45, 0, 30),
	leftElbow = 30,
	lean = 12,
	twist = -50,
}
local SLASH_RIGHT_THROUGH: Pose = {
	right = Vector3.new(80, -20, 110),
	elbow = 20,
	left = Vector3.new(50, 0, 25),
	leftElbow = 35,
	lean = 15,
	twist = -60,
}
-- The chop reuses the hammer's hop and squash, a little deeper.
local CHOP_SLAM: Pose = crouch(table.clone(HAMMER_SLAM), 40)
CHOP_SLAM.lean = 45

local THROW_REST: Pose = { right = Vector3.new(15, 0, 10), elbow = 20, lean = 0, twist = 0 }
local THROW_COCKED: Pose = { right = Vector3.new(160, 0, 15), elbow = 100, lean = -10, twist = -20 }
local THROW_RELEASE: Pose = { right = Vector3.new(80, 0, 0), elbow = 0, lean = 15, twist = 15 }

-- One attack: an optional anticipation, the set-up pose, where it lands, an optional follow-through past it, the
-- pose it starts from and returns to, and the seconds it takes to get back.
type Move = { wind: Pose?, set: Pose, land: Pose, over: Pose?, rest: Pose, recover: number }
-- Each motion's moves, one per chain step in turn; idle holds the first one's rest.
local MOVES: { [string]: { Move } } = {
	Overhead = {
		{
			wind = HAMMER_DIP,
			set = HAMMER_RAISED,
			land = HAMMER_SLAM,
			over = HAMMER_BOUNCE,
			rest = MELEE_REST,
			recover = 0.45,
		},
	},
	Punch = {
		{ set = JAB_SET, land = JAB, over = JAB_BACK, rest = GUARD, recover = 0.25 },
		{ set = HOOK_SET, land = HOOK, over = HOOK_THROUGH, rest = GUARD, recover = 0.3 },
		{ set = SWEEP_SET, land = SWEEP, over = SWEEP_THROUGH, rest = GUARD, recover = 0.4 },
	},
	Slash = {
		{ set = SLASH_RIGHT, land = SLASH_LEFT, over = SLASH_LEFT_THROUGH, rest = SWORD_REST, recover = 0.25 },
		{ set = SLASH_LEFT, land = SLASH_RIGHT_WIDE, over = SLASH_RIGHT_THROUGH, rest = SWORD_REST, recover = 0.25 },
		{
			wind = HAMMER_DIP,
			set = HAMMER_RAISED,
			land = CHOP_SLAM,
			over = HAMMER_BOUNCE,
			rest = SWORD_REST,
			recover = 0.4,
		},
	},
	Throw = { { set = THROW_COCKED, land = THROW_RELEASE, rest = THROW_REST, recover = 0.3 } },
}
for id, stats in Config.WEAPONS do
	local moves = MOVES[Config.WEAPON_FRAMEWORKS[stats.framework].motion]
	local steps = if stats.chain then #stats.chain else 1
	assert(moves == nil or #moves == 1 or #moves == steps, `{id}: needs a chain of {moves and #moves}`)
end

-- Dips early in the windup (if the move has a wind), sets up over most of the rest, then snaps out to land at
-- `windup`; overshoots early in the recovery and settles back.
local function keysOf(move: Move, windup: number): { Key }
	local keys: { Key } = { { at = 0, pose = move.rest } }
	if move.wind then
		table.insert(keys, { at = windup * 0.3, pose = move.wind })
	end
	table.insert(keys, { at = windup * (if move.wind then 0.7 else 0.6), pose = move.set })
	table.insert(keys, { at = windup, pose = move.land, curve = "in" })
	if move.over then
		table.insert(keys, { at = windup + move.recover * 0.35, pose = move.over, curve = "out" })
	end
	table.insert(keys, { at = windup + move.recover, pose = move.rest })
	return keys
end

-- Shoot recoil: the arm kicks up this many degrees and settles over RECOIL_TIME seconds.
local RECOIL_ANGLE = 10
local RECOIL_TIME = 0.12
-- Seconds another player's arm keeps their last shot's pitch before lowering back to level.
local AIM_HOLD = 1.5
-- Higher turns the arm to a new pitch faster.
local AIM_EASE = 15

local WeaponAnimator = {}

local localAttackAt = -math.huge
local localStep: number? = nil
-- Each player's current arm pitch in degrees, eased toward their aim.
local pitches: { [Player]: number } = {}
-- Each weapon's move keys by chain step, built on first use, and each motion's idle pose, so idle frames
-- allocate nothing.
local motionKeys: { [Types.WeaponId]: { [number]: { Key } } } = {}
local idles: { [string]: Sampled } = {}

-- Starts the user's own attack animation now, before the server confirms it, as the next in its chain for a
-- weapon attacking every `interval` seconds.
function WeaponAnimator.attacked(interval: number): number
	local now = workspace:GetServerTimeNow()
	local step = WeaponRules.chainStep(localStep, now - localAttackAt, interval)
	localStep, localAttackAt = step, now
	return step
end

local function ease(alpha: number, curve: ("in" | "out")?): number
	if curve == "in" then
		return alpha * alpha
	elseif curve == "out" then
		return 1 - (1 - alpha) * (1 - alpha)
	end
	return alpha * alpha * (3 - 2 * alpha)
end

-- `alpha` of the way from `a` to `b`. A joint only one of them sets keeps that one's angle and fades between it
-- and Roblox's; lean and twist count nil as 0.
local function mix(a: Pose, b: Pose, alpha: number): Sampled
	local weight: { [string]: number } = {}
	local function fade(name: string, x: boolean, y: boolean)
		weight[name] = if x and y then 1 elseif x then 1 - alpha elseif y then alpha else 0
	end
	local function vector(name: string, x: Vector3?, y: Vector3?): Vector3?
		fade(name, x ~= nil, y ~= nil)
		return if x and y then x:Lerp(y, alpha) else x or y
	end
	local function number(name: string, x: number?, y: number?): number?
		fade(name, x ~= nil, y ~= nil)
		return if x and y then x + (y - x) * alpha else x or y
	end
	local function zeroed(x: number?, y: number?): number
		return (x or 0) + ((y or 0) - (x or 0)) * alpha
	end
	fade("root", a.spin ~= nil or a.drop ~= nil, b.spin ~= nil or b.drop ~= nil)
	return {
		pose = {
			right = vector("right", a.right, b.right),
			elbow = number("elbow", a.elbow, b.elbow),
			left = vector("left", a.left, b.left),
			leftElbow = number("leftElbow", a.leftElbow, b.leftElbow),
			lean = zeroed(a.lean, b.lean),
			twist = zeroed(a.twist, b.twist),
			hip = vector("hip", a.hip, b.hip),
			knee = number("knee", a.knee, b.knee),
			ankle = number("ankle", a.ankle, b.ankle),
			leftHip = number("leftHip", a.leftHip, b.leftHip),
			leftKnee = number("leftKnee", a.leftKnee, b.leftKnee),
			leftAnkle = number("leftAnkle", a.leftAnkle, b.leftAnkle),
			spin = zeroed(a.spin, b.spin),
			drop = zeroed(a.drop, b.drop),
		},
		weight = weight,
	}
end

-- The pose `age` seconds into `keys`, or nil before it starts or after it ends.
local function sample(keys: { Key }, age: number): Sampled?
	if age < 0 or age > keys[#keys].at then
		return nil
	end
	for i = 2, #keys do
		local from, to = keys[i - 1], keys[i]
		if age <= to.at then
			return mix(from.pose, to.pose, ease((age - from.at) / (to.at - from.at), to.curve))
		end
	end
	return nil
end

local function angles(degrees: Vector3): CFrame
	return CFrame.Angles(math.rad(degrees.X), math.rad(degrees.Y), math.rad(degrees.Z))
end

local function bend(degrees: number): CFrame
	return CFrame.Angles(math.rad(degrees), 0, 0)
end

-- A rig joint with a Transform: a Motor6D, or an AnimationConstraint on avatars with the newer joints.
type Joint = { Transform: CFrame }

local function motor(character: Model, part: string, name: string): Joint?
	local holder = character:FindFirstChild(part)
	local joint = holder and holder:FindFirstChild(name)
	if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
		return joint :: any
	end
	return nil
end

-- Sets `joint` to `target`, `weight` of the way from Roblox's animation.
local function put(joint: Joint?, target: CFrame, weight: number?)
	if joint and weight and weight > 0 then
		joint.Transform = if weight >= 1 then target else joint.Transform:Lerp(target, weight)
	end
end

local function age(at: unknown, now: number): number
	return if typeof(at) == "number" then now - at else math.huge
end

-- Degrees a player's right arm should pitch: the user's own camera, or another player's last shot.
local function aimPitch(player: Player, sinceAttack: number): number
	if player == Players.LocalPlayer then
		return WeaponRules.pitch(workspace.CurrentCamera.CFrame.LookVector)
	end
	local pitch = player:GetAttribute(WeaponRules.ATTR.AimPitch)
	local recent = sinceAttack < AIM_HOLD
	return if recent and typeof(pitch) == "number" then pitch else 0
end

local function animate(player: Player, now: number, dt: number)
	local character = player.Character
	local weapon = WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon))
	if not character or not weapon then
		return
	end
	local stats = Config.WEAPONS[weapon]
	local attackAt = if player == Players.LocalPlayer
		then localAttackAt
		else player:GetAttribute(WeaponRules.ATTR.AttackAt)
	local sinceAttack = age(attackAt, now)
	local motion = WeaponRules.framework(stats).motion
	local stepValue = if player == Players.LocalPlayer
		then localStep
		else player:GetAttribute(WeaponRules.ATTR.AttackStep)
	local step: number = if typeof(stepValue) == "number" then stepValue else 1

	local sampled: Sampled?
	local moves = MOVES[motion]
	if moves then
		local byStep = motionKeys[weapon]
		if not byStep then
			byStep = {}
			motionKeys[weapon] = byStep
		end
		local keys = byStep[step]
		if not keys then
			local windup = WeaponRules.link(stats, step).strikes[1].at
			keys = keysOf(moves[(step - 1) % #moves + 1], windup)
			byStep[step] = keys
		end
		sampled = sample(keys, sinceAttack)
		if not sampled then
			sampled = idles[motion] or mix(moves[1].rest, moves[1].rest, 0)
			idles[motion] = sampled
		end
	end

	local right = motor(character, "RightUpperArm", "RightShoulder")
	if sampled then
		local pose, weight = sampled.pose, sampled.weight
		if pose.right then
			put(right, angles(pose.right), weight.right)
		end
		if pose.elbow then
			put(motor(character, "RightLowerArm", "RightElbow"), bend(pose.elbow), weight.elbow)
		end
		if pose.left then
			put(motor(character, "LeftUpperArm", "LeftShoulder"), angles(pose.left), weight.left)
		end
		if pose.leftElbow then
			put(motor(character, "LeftLowerArm", "LeftElbow"), bend(pose.leftElbow), weight.leftElbow)
		end
		local waist = motor(character, "UpperTorso", "Waist")
		if waist then
			waist.Transform *= CFrame.Angles(math.rad(-(pose.lean or 0)), math.rad(pose.twist or 0), 0)
		end
		if pose.hip then
			put(motor(character, "RightUpperLeg", "RightHip"), angles(pose.hip), weight.hip)
		end
		if pose.knee then
			put(motor(character, "RightLowerLeg", "RightKnee"), bend(pose.knee), weight.knee)
		end
		if pose.ankle then
			put(motor(character, "RightFoot", "RightAnkle"), bend(pose.ankle), weight.ankle)
		end
		if pose.leftHip then
			put(motor(character, "LeftUpperLeg", "LeftHip"), bend(pose.leftHip), weight.leftHip)
		end
		if pose.leftKnee then
			put(motor(character, "LeftLowerLeg", "LeftKnee"), bend(pose.leftKnee), weight.leftKnee)
		end
		if pose.leftAnkle then
			put(motor(character, "LeftFoot", "LeftAnkle"), bend(pose.leftAnkle), weight.leftAnkle)
		end
		local turn = CFrame.Angles(0, math.rad(pose.spin or 0), 0)
		local root = CFrame.new(0, -(pose.drop or 0), 0) * PIVOT * turn * PIVOT:Inverse()
		put(motor(character, "LowerTorso", "Root"), root, weight.root)
	end
	if motion == "Shoot" and right then
		local current = pitches[player] or 0
		current += (aimPitch(player, sinceAttack) - current) * (1 - math.exp(-AIM_EASE * dt))
		pitches[player] = current
		local kick = 0
		for _, strike in stats.strikes do
			local since = sinceAttack - strike.at
			if since >= 0 and since < RECOIL_TIME then
				kick = math.max(kick, RECOIL_ANGLE * (1 - since / RECOIL_TIME))
			end
		end
		right.Transform *= CFrame.Angles(math.rad(current + kick), 0, 0)
	end
end

function WeaponAnimator.start()
	-- Stepped runs after Roblox's Animator sets each joint's Transform, so these poses go on top.
	RunService.Stepped:Connect(function(_, dt)
		local now = workspace:GetServerTimeNow()
		for _, player in Players:GetPlayers() do
			animate(player, now, dt)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		pitches[player] = nil
	end)
end

return WeaponAnimator
