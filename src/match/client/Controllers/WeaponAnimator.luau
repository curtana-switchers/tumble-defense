--!strict
-- Code-driven weapon animations for every player's character, layered on Roblox's own animations each frame.
-- Melee: the right arm rests low, slams overhead on each attack and both arms pound for the special.
-- Ranged: the right arm pitches with the aim (the user's own camera; other players' AimPitch, held for
-- AIM_HOLD seconds after a shot), kicks up on each shot, and the left arm throws for the grenade special.
-- Attack moments come from WeaponRules.ATTR.AttackAt/SpecialAt; the user's own attacks start at once via
-- `attacked`. Poses are keyframes of joint angles in degrees, eased between. Each swing, pound and throw
-- lands at its weapon's `windup`, when the server applies the hit.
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

local POUND_REST: Pose = { right = MELEE_REST.right, elbow = 20, left = Vector3.zero, lean = 0 }
local POUND_RAISED: Pose = { right = Vector3.new(175, 0, 0), elbow = 10, left = Vector3.new(175, 0, 0), lean = -15 }
local POUND_SLAM: Pose = { right = Vector3.new(40, 0, 0), elbow = 0, left = Vector3.new(40, 0, 0), lean = 30 }

local THROW_REST: Pose = { left = Vector3.zero, lean = 0 }
local THROW_BACK: Pose = { left = Vector3.new(160, 0, -25), lean = -10 }
local THROW_RELEASE: Pose = { left = Vector3.new(70, 0, 0), lean = 12 }

-- Seconds each motion takes to settle back after it lands.
local SWING_RECOVER = 0.45
local POUND_HOLD = 0.25
local POUND_RECOVER = 0.4
local THROW_RECOVER = 0.3

-- Raises over most of the windup, then comes down fast to land at `windup`.
local function swing(windup: number): { Key }
	return {
		{ at = 0, pose = MELEE_REST },
		{ at = windup * 0.6, pose = MELEE_RAISED },
		{ at = windup, pose = MELEE_SLAM },
		{ at = windup + SWING_RECOVER, pose = MELEE_REST },
	}
end

local function pound(windup: number): { Key }
	return {
		{ at = 0, pose = POUND_REST },
		{ at = windup * 0.6, pose = POUND_RAISED },
		{ at = windup, pose = POUND_SLAM },
		{ at = windup + POUND_HOLD, pose = POUND_SLAM },
		{ at = windup + POUND_HOLD + POUND_RECOVER, pose = POUND_REST },
	}
end

local function throw(windup: number): { Key }
	return {
		{ at = 0, pose = THROW_REST },
		{ at = windup * 0.5, pose = THROW_BACK },
		{ at = windup, pose = THROW_RELEASE },
		{ at = windup + THROW_RECOVER, pose = THROW_REST },
	}
end

-- Ranged recoil: the arm kicks up this many degrees and settles over RECOIL_TIME seconds.
local RECOIL_ANGLE = 10
local RECOIL_TIME = 0.12
-- Seconds another player's arm keeps their last shot's pitch before lowering back to level.
local AIM_HOLD = 1.5
-- Higher turns the arm to a new pitch faster.
local AIM_EASE = 15

local WeaponAnimator = {}

local localAttackAt = -math.huge
-- Each player's current arm pitch in degrees, eased toward their aim.
local pitches: { [Player]: number } = {}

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

-- Degrees a player's right arm should pitch: the user's own camera, or another player's last shot.
local function aimPitch(player: Player, sinceAttack: number, sinceSpecial: number): number
	if player == Players.LocalPlayer then
		return WeaponRules.pitch(workspace.CurrentCamera.CFrame.LookVector)
	end
	local pitch = player:GetAttribute(WeaponRules.ATTR.AimPitch)
	local recent = math.min(sinceAttack, sinceSpecial) < AIM_HOLD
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
	local sinceSpecial = age(player:GetAttribute(WeaponRules.ATTR.SpecialAt), now)

	local pose: Pose?
	if stats.kind == "Melee" then
		pose = sample(pound(stats.special.windup), sinceSpecial)
			or sample(swing(stats.windup), sinceAttack)
			or MELEE_REST
	else
		pose = sample(throw(stats.special.windup), sinceSpecial)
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
	if stats.kind == "Ranged" and right then
		local current = pitches[player] or 0
		current += (aimPitch(player, sinceAttack, sinceSpecial) - current) * (1 - math.exp(-AIM_EASE * dt))
		pitches[player] = current
		local kick = if sinceAttack < RECOIL_TIME then RECOIL_ANGLE * (1 - sinceAttack / RECOIL_TIME) else 0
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
