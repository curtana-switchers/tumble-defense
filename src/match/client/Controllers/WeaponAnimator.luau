--!strict
-- Code-driven weapon animations for every player's character, layered on Roblox's own animations each frame,
-- by the framework's motion. Overhead: the right arm rests low and slams overhead on each attack. Slash: the
-- sword sweeps right to left, back left to right, then chops overhead (one per chain step). Throw: the arm
-- cocks back over the shoulder and whips forward. Shoot: the
-- right arm pitches with the aim (the user's own camera; other players' AimPitch, held for AIM_HOLD seconds
-- after a shot) and kicks up on each strike of a burst. Punch: a boxer's guard with both fists by the chin, and
-- each attack in the chain (WeaponRules.ATTR.AttackStep) is the next of a left jab, a right hook and a low
-- right sweep kick that spins the body around the left foot. Attack moments come from WeaponRules.ATTR.AttackAt; the user's own attacks start at once via
-- `attacked`. Poses are keyframes of joint angles in degrees, eased between. Each swing, punch and kick lands
-- at the form's first strike, when the server applies the hit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

-- Joint angles. Shoulders: x raises the arm forward, y turns a raised arm inward (right) or outward (left), z
-- swings it out to the side (right). Elbows: bend the forearm forward. Lean: tips the upper body forward
-- (negative leans back); twist turns it to the left (negative brings the left shoulder forward). Hip: x raises
-- the right leg forward, z swings it out; knee: bends it (negative). The left leg's hip, knee and ankle bend the
-- same way. Spin turns the whole body to the left around the left foot, `drop` studs lower (a crouch on the
-- left leg). Nil leaves that joint to Roblox.
type Pose = {
	right: Vector3?,
	elbow: number?,
	left: Vector3?,
	leftElbow: number?,
	lean: number?,
	twist: number?,
	hip: Vector3?,
	knee: number?,
	leftHip: number?,
	leftKnee: number?,
	leftAnkle: number?,
	spin: number?,
	drop: number?,
}
type Key = { at: number, pose: Pose }

local MELEE_REST: Pose = { right = Vector3.new(15, 0, 10), elbow = 20, lean = 0 }
local MELEE_RAISED: Pose = { right = Vector3.new(165, 0, 5), elbow = 40, lean = -10 }
local MELEE_SLAM: Pose = { right = Vector3.new(35, 0, 0), elbow = 0, lean = 25 }

-- Fists by the chin, elbows tucked in front of the ribs.
local GUARD_RIGHT = Vector3.new(50, 30, -45)
local GUARD_LEFT = Vector3.new(50, -30, 45)
local GUARD: Pose = { right = GUARD_RIGHT, elbow = 105, left = GUARD_LEFT, leftElbow = 105, lean = 5, twist = 0 }
-- The guard standing square, so a kick blends from and back to standing.
local GUARD_STANCE: Pose = table.clone(GUARD)
GUARD_STANCE.hip, GUARD_STANCE.knee, GUARD_STANCE.spin, GUARD_STANCE.drop = Vector3.zero, 0, 0, 0
GUARD_STANCE.leftHip, GUARD_STANCE.leftKnee, GUARD_STANCE.leftAnkle = 0, 0, 0

local JAB_SET: Pose = table.clone(GUARD)
JAB_SET.twist = 8
local JAB: Pose = table.clone(GUARD)
JAB.left, JAB.leftElbow, JAB.lean, JAB.twist = Vector3.new(90, -10, 0), 0, 8, -25

local HOOK_SET: Pose = table.clone(GUARD)
HOOK_SET.right, HOOK_SET.elbow, HOOK_SET.twist = Vector3.new(0, 15, 30), 120, -10
local HOOK: Pose = table.clone(GUARD)
HOOK.right, HOOK.elbow, HOOK.lean, HOOK.twist = Vector3.new(30, 70, 60), 60, 8, 25

-- Wound up turned right, then swept around the left foot with the right leg out low.
local SWEEP_SET: Pose = table.clone(GUARD_STANCE)
SWEEP_SET.hip, SWEEP_SET.spin, SWEEP_SET.drop = Vector3.new(-15, 0, 25), -30, 0.15
SWEEP_SET.leftHip, SWEEP_SET.leftKnee, SWEEP_SET.leftAnkle = 15, -30, 15
local SWEEP: Pose = table.clone(GUARD_STANCE)
SWEEP.hip, SWEEP.knee, SWEEP.spin, SWEEP.drop, SWEEP.lean = Vector3.new(10, 0, 40), -5, 70, 0.25, 10
SWEEP.leftHip, SWEEP.leftKnee, SWEEP.leftAnkle = 30, -60, 30
-- The left foot's offset from the root joint, which the spin turns around.
local PIVOT = CFrame.new(-0.5, 0, 0)

-- Sword out in front; slashes wind up with the arm out to one side and sweep across to the other.
local SWORD_REST: Pose = { right = Vector3.new(40, 0, 15), elbow = 30, lean = 0, twist = 0 }
local SLASH_RIGHT: Pose = { right = Vector3.new(90, 0, 70), elbow = 15, lean = 5, twist = -25 }
local SLASH_LEFT: Pose = { right = Vector3.new(90, 70, -15), elbow = 15, lean = 10, twist = 30 }

local THROW_REST: Pose = { right = Vector3.new(15, 0, 10), elbow = 20, lean = 0, twist = 0 }
local THROW_COCKED: Pose = { right = Vector3.new(160, 0, 15), elbow = 100, lean = -10, twist = -20 }
local THROW_RELEASE: Pose = { right = Vector3.new(80, 0, 0), elbow = 0, lean = 15, twist = 15 }

-- One attack: the set-up pose, where it lands, the pose it starts from and returns to, and the seconds it takes
-- to get back.
type Move = { set: Pose, land: Pose, rest: Pose, recover: number }
-- Each motion's moves, one per chain step in turn; idle holds the first one's rest.
local MOVES: { [string]: { Move } } = {
	Overhead = { { set = MELEE_RAISED, land = MELEE_SLAM, rest = MELEE_REST, recover = 0.45 } },
	Punch = {
		{ set = JAB_SET, land = JAB, rest = GUARD, recover = 0.2 },
		{ set = HOOK_SET, land = HOOK, rest = GUARD, recover = 0.25 },
		{ set = SWEEP_SET, land = SWEEP, rest = GUARD_STANCE, recover = 0.35 },
	},
	Slash = {
		{ set = SLASH_RIGHT, land = SLASH_LEFT, rest = SWORD_REST, recover = 0.25 },
		{ set = SLASH_LEFT, land = SLASH_RIGHT, rest = SWORD_REST, recover = 0.25 },
		{ set = MELEE_RAISED, land = MELEE_SLAM, rest = SWORD_REST, recover = 0.4 },
	},
	Throw = { { set = THROW_COCKED, land = THROW_RELEASE, rest = THROW_REST, recover = 0.3 } },
}
for id, stats in Config.WEAPONS do
	local moves = MOVES[Config.WEAPON_FRAMEWORKS[stats.framework].motion]
	local steps = if stats.chain then #stats.chain else 1
	assert(moves == nil or #moves == 1 or #moves == steps, `{id}: needs a chain of {moves and #moves}`)
end

-- Sets up over most of the windup, then snaps out to land at `windup`.
local function keysOf(move: Move, windup: number): { Key }
	return {
		{ at = 0, pose = move.rest },
		{ at = windup * 0.6, pose = move.set },
		{ at = windup, pose = move.land },
		{ at = windup + move.recover, pose = move.rest },
	}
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
-- Each weapon's move keys by chain step, built on first use so idle frames allocate nothing.
local motionKeys: { [Types.WeaponId]: { [number]: { Key } } } = {}

-- Starts the user's own attack animation now, before the server confirms it, as the next in its chain for a
-- weapon attacking every `interval` seconds.
function WeaponAnimator.attacked(interval: number): number
	local now = workspace:GetServerTimeNow()
	local step = WeaponRules.chainStep(localStep, now - localAttackAt, interval)
	localStep, localAttackAt = step, now
	return step
end

local function ease(alpha: number): number
	return alpha * alpha * (3 - 2 * alpha)
end

local function mix(a: Pose, b: Pose, alpha: number): Pose
	local function vector(x: Vector3?, y: Vector3?): Vector3?
		return if x and y then x:Lerp(y, alpha) else x or y
	end
	local function number(x: number?, y: number?): number?
		return if x and y then x + (y - x) * alpha else x or y
	end
	return {
		right = vector(a.right, b.right),
		elbow = number(a.elbow, b.elbow),
		left = vector(a.left, b.left),
		leftElbow = number(a.leftElbow, b.leftElbow),
		lean = number(a.lean, b.lean),
		twist = number(a.twist, b.twist),
		hip = vector(a.hip, b.hip),
		knee = number(a.knee, b.knee),
		leftHip = number(a.leftHip, b.leftHip),
		leftKnee = number(a.leftKnee, b.leftKnee),
		leftAnkle = number(a.leftAnkle, b.leftAnkle),
		spin = number(a.spin, b.spin),
		drop = number(a.drop, b.drop),
	}
end

-- The pose `age` seconds into `keys`, or nil before it starts or after it ends.
local function sample(keys: { Key }, age: number): Pose?
	if age < 0 or age > keys[#keys].at then
		return nil
	end
	for i = 2, #keys do
		local from, to = keys[i - 1], keys[i]
		if age <= to.at then
			return mix(from.pose, to.pose, ease((age - from.at) / (to.at - from.at)))
		end
	end
	return keys[#keys].pose
end

local function angles(degrees: Vector3): CFrame
	return CFrame.Angles(math.rad(degrees.X), math.rad(degrees.Y), math.rad(degrees.Z))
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

	local pose: Pose?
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
		pose = sample(keys, sinceAttack) or moves[1].rest
	end

	local right = motor(character, "RightUpperArm", "RightShoulder")
	local elbow = motor(character, "RightLowerArm", "RightElbow")
	local left = motor(character, "LeftUpperArm", "LeftShoulder")
	local leftElbow = motor(character, "LeftLowerArm", "LeftElbow")
	local waist = motor(character, "UpperTorso", "Waist")
	local hip = motor(character, "RightUpperLeg", "RightHip")
	local knee = motor(character, "RightLowerLeg", "RightKnee")
	local leftHip = motor(character, "LeftUpperLeg", "LeftHip")
	local leftKnee = motor(character, "LeftLowerLeg", "LeftKnee")
	local leftAnkle = motor(character, "LeftFoot", "LeftAnkle")
	local rootJoint = motor(character, "LowerTorso", "Root")
	if pose then
		if right and pose.right then
			right.Transform = angles(pose.right)
		end
		if elbow and pose.elbow then
			elbow.Transform = CFrame.Angles(math.rad(pose.elbow), 0, 0)
		end
		if left and pose.left then
			left.Transform = angles(pose.left)
		end
		if leftElbow and pose.leftElbow then
			leftElbow.Transform = CFrame.Angles(math.rad(pose.leftElbow), 0, 0)
		end
		if waist and pose.lean then
			waist.Transform *= CFrame.Angles(math.rad(-pose.lean), math.rad(pose.twist or 0), 0)
		end
		if hip and pose.hip then
			hip.Transform = angles(pose.hip)
		end
		if leftHip and pose.leftHip then
			leftHip.Transform = CFrame.Angles(math.rad(pose.leftHip), 0, 0)
		end
		if leftKnee and pose.leftKnee then
			leftKnee.Transform = CFrame.Angles(math.rad(pose.leftKnee), 0, 0)
		end
		if leftAnkle and pose.leftAnkle then
			leftAnkle.Transform = CFrame.Angles(math.rad(pose.leftAnkle), 0, 0)
		end
		if rootJoint and pose.spin then
			local turn = CFrame.Angles(0, math.rad(pose.spin), 0)
			rootJoint.Transform = CFrame.new(0, -(pose.drop or 0), 0) * PIVOT * turn * PIVOT:Inverse()
		end
		if knee and pose.knee then
			knee.Transform = CFrame.Angles(math.rad(pose.knee), 0, 0)
		end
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
