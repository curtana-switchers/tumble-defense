--!strict
-- Code-driven weapon animations for every player's character, layered on Roblox's own animations each frame.
-- Melee: the right arm rests low, slams overhead on each attack and both arms pound for the special.
-- Ranged: the arm kicks up on each shot and the left arm throws for the grenade special.
-- Attack moments come from WeaponRules.ATTR.AttackAt/SpecialAt; the user's own attacks start at once via
-- `attacked`. Poses are keyframes of joint angles in degrees, eased between.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

-- Joint angles. Shoulders: x raises the arm forward, z swings it out to the side. Elbow: bends the forearm
-- forward. Lean: tips the upper body forward (negative leans back). Nil leaves that joint to Roblox.
type Pose = { right: Vector3?, elbow: number?, left: Vector3?, lean: number? }
type Key = { at: number, pose: Pose }

local MELEE_REST: Pose = { right = Vector3.new(15, 0, 10), elbow = 20, lean = 0 }
local MELEE_RAISED: Pose = { right = Vector3.new(165, 0, 5), elbow = 40, lean = -10 }
local MELEE_SLAM: Pose = { right = Vector3.new(35, 0, 0), elbow = 0, lean = 25 }

local SWING: { Key } = {
	{ at = 0, pose = MELEE_REST },
	{ at = 0.05, pose = MELEE_RAISED },
	{ at = 0.11, pose = MELEE_SLAM },
	{ at = 0.4, pose = MELEE_REST },
}

-- When the pound lands, in seconds after it starts. WeaponController shows the blast then.
local POUND_LANDS = 0.16
local POUND: { Key } = {
	{ at = 0, pose = { right = MELEE_REST.right, elbow = 20, left = Vector3.new(0, 0, 0), lean = 0 } },
	{ at = 0.09, pose = { right = Vector3.new(175, 0, 0), elbow = 10, left = Vector3.new(175, 0, 0), lean = -15 } },
	{ at = POUND_LANDS, pose = { right = Vector3.new(40, 0, 0), elbow = 0, left = Vector3.new(40, 0, 0), lean = 30 } },
	{ at = 0.4, pose = { right = Vector3.new(40, 0, 0), elbow = 0, left = Vector3.new(40, 0, 0), lean = 30 } },
	{ at = 0.75, pose = { right = MELEE_REST.right, elbow = 20, left = Vector3.new(0, 0, 0), lean = 0 } },
}

local THROW: { Key } = {
	{ at = 0, pose = { left = Vector3.new(0, 0, 0), lean = 0 } },
	{ at = 0.06, pose = { left = Vector3.new(160, 0, -25), lean = -10 } },
	{ at = 0.14, pose = { left = Vector3.new(70, 0, 0), lean = 12 } },
	{ at = 0.45, pose = { left = Vector3.new(0, 0, 0), lean = 0 } },
}

-- Ranged recoil: the arm kicks up this many degrees and settles over RECOIL_TIME seconds.
local RECOIL_ANGLE = 10
local RECOIL_TIME = 0.12

local WeaponAnimator = {}

WeaponAnimator.POUND_LANDS = POUND_LANDS

local localAttackAt = -math.huge

-- Starts the user's own attack animation now, before the server confirms it.
function WeaponAnimator.attacked()
	localAttackAt = workspace:GetServerTimeNow()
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
		lean = number(a.lean, b.lean),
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

local function animate(player: Player, now: number)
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
	local sinceSpecial = age(player:GetAttribute(WeaponRules.ATTR.SpecialAt), now)

	local pose: Pose?
	if stats.kind == "Melee" then
		pose = sample(POUND, sinceSpecial) or sample(SWING, sinceAttack) or MELEE_REST
	else
		pose = sample(THROW, sinceSpecial)
	end

	local right = motor(character, "RightUpperArm", "RightShoulder")
	local elbow = motor(character, "RightLowerArm", "RightElbow")
	local left = motor(character, "LeftUpperArm", "LeftShoulder")
	local waist = motor(character, "UpperTorso", "Waist")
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
		if waist and pose.lean then
			waist.Transform *= CFrame.Angles(math.rad(-pose.lean), 0, 0)
		end
	end
	if stats.kind == "Ranged" and right and sinceAttack < RECOIL_TIME then
		local kick = RECOIL_ANGLE * (1 - sinceAttack / RECOIL_TIME)
		right.Transform *= CFrame.Angles(math.rad(kick), 0, 0)
	end
end

function WeaponAnimator.start()
	-- Stepped runs after Roblox's Animator sets each joint's Transform, so these poses go on top.
	RunService.Stepped:Connect(function()
		local now = workspace:GetServerTimeNow()
		for _, player in Players:GetPlayers() do
			animate(player, now)
		end
	end)
end

return WeaponAnimator
