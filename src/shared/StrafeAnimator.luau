--!strict
-- Code-driven sidestep and backpedal for every player's character (the shoulder camera keeps them facing ahead, so
-- they often move sideways or back). Roblox's walk only steps forward, so while a player on the ground moves off
-- their facing, this takes over the legs and hips with its own walk cycle in the direction they move: the legs
-- swing along it, the heel kicks up as each foot leaves the floor and the lifted foot bends at the knee, sideways steps shuffle (lead foot out, the other closes in,
-- never crossing), diagonals take longer steps with the hips turned into them and the chest held ahead, and the
-- body bobs.
-- Walking straight ahead stays Roblox's walk; it fades between the two by how far off ahead the player moves.
-- WeaponAnimator runs it each frame before the weapon's poses, which leave a moving player's legs to it.
local StrafeAnimator = {}

-- Studs travelled per full cycle (two steps).
local STRIDE = 6
-- Degrees a leg swings out along the move: ahead or back, and to the side.
local SWING = 30
local SIDE_SWING = 22
-- Degrees a leg may swing in past straight down when stepping sideways (more would cross the legs).
local SIDE_INWARD = 4
-- Degrees the lifted leg's thigh rises and its knee bends at the top of the step.
local LIFT_HIP = 35
local KNEE = 60
-- Degrees the hips turn into a diagonal step.
local TWIST = 28
-- Share longer each step is on a diagonal (most at 45 degrees), stepped at the same pace as any other direction.
local DIAGONAL_REACH = 0.45
-- Degrees more the lifted leg's knee bends and its thigh rises on a diagonal (most at 45 degrees).
local DIAGONAL_KNEE = 30
local DIAGONAL_LIFT = 15
-- Degrees the knee bends to kick the heel up as the foot leaves the floor at the back of the step (like Roblox's
-- run), and how far ahead of the lift that peaks (radians of the cycle). The knee bends at most KNEE_MAX.
local KICK = 50
local KICK_LEAD = math.pi / 4
local KNEE_MAX = 130
-- Studs the body drops with the legs spread.
local BOB = 0.15
-- Studs per second of ground speed above which the player counts as moving.
local MOVING_SPEED = 2
-- How far off straight ahead the move is (dot with the facing) where the strafe starts and where it is all of it.
local START_DOT = math.cos(math.rad(20))
local FULL_DOT = math.cos(math.rad(50))
-- Higher fades between Roblox's walk and the strafe faster.
local EASE = 12

-- Each player's cycle (radians) and share of the legs taken over (0 to 1).
local phases: { [Player]: number } = {}
local weights: { [Player]: number } = {}

type Joint = { Transform: CFrame }

local function joint(character: Model, part: string, name: string): Joint?
	local holder = character:FindFirstChild(part)
	local found = holder and holder:FindFirstChild(name)
	if found and (found:IsA("Motor6D") or found:IsA("AnimationConstraint")) then
		return found :: any
	end
	return nil
end

local function blend(target: Joint?, pose: CFrame, weight: number)
	if target then
		target.Transform = if weight >= 1 then pose else target.Transform:Lerp(pose, weight)
	end
end

-- One leg `phase` into the cycle swinging along (side, ahead) (unit, in the hips' space). `outward` is +1 for the
-- right leg and -1 for the left; `diagonal` (0 to 1, 1 at 45 degrees) lengthens the step and lifts it higher.
-- Returns the hip, knee and ankle poses.
local function leg(
	phase: number,
	side: number,
	ahead: number,
	outward: number,
	diagonal: number
): (CFrame, CFrame, CFrame)
	local swing = math.sin(phase) * (1 + DIAGONAL_REACH * diagonal)
	local lift = math.max(0, math.cos(phase))
	local pitch = SWING * swing * ahead + (LIFT_HIP * math.abs(side) + DIAGONAL_LIFT * diagonal) * lift
	-- Positive roll puts the foot to the right; never far in past the middle.
	local roll = SIDE_SWING * swing * side
	roll = if outward > 0 then math.max(roll, -SIDE_INWARD) else math.min(roll, SIDE_INWARD)
	local bend = (KNEE + DIAGONAL_KNEE * diagonal) * lift
	local kick = KICK * math.max(0, math.cos(phase + KICK_LEAD))
	local knee = -math.min(bend + kick, KNEE_MAX)
	-- The foot kept level through the step, but left pointing down along the shin through the kick.
	local ankle = -(pitch - bend) * 0.7
	return CFrame.Angles(math.rad(pitch), 0, math.rad(roll)),
		CFrame.Angles(math.rad(knee), 0, 0),
		CFrame.Angles(math.rad(ankle), 0, math.rad(-roll))
end

-- Poses `player`'s legs and hips for this frame (on top of Roblox's animation).
function StrafeAnimator.animate(player: Player, character: Model, dt: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not rootPart or not rootPart:IsA("BasePart") then
		return
	end
	local velocity = rootPart.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local speed = flat.Magnitude
	local state = humanoid:GetState()
	local grounded = state == Enum.HumanoidStateType.Running or state == Enum.HumanoidStateType.RunningNoPhysics
	local side, ahead = 0, 1
	if speed > MOVING_SPEED then
		local localMove = rootPart.CFrame:VectorToObjectSpace(flat / speed)
		side, ahead = localMove.X, -localMove.Z
	end
	local want = if grounded
			and humanoid.Health > 0
			and speed > MOVING_SPEED
		then math.clamp((START_DOT - ahead) / (START_DOT - FULL_DOT), 0, 1)
		else 0
	local weight = weights[player] or 0
	weight += (want - weight) * (1 - math.exp(-EASE * dt))
	weights[player] = weight
	local diagonal = 4 * side * side * ahead * ahead
	local phase = ((phases[player] or 0) + speed * dt / STRIDE * 2 * math.pi) % (2 * math.pi)
	phases[player] = phase
	if weight < 0.01 then
		return
	end

	-- Hips turned into a diagonal (right when ahead-right or back-left), the legs' swing turned back to match.
	local yaw = -math.rad(TWIST) * 2 * side * ahead
	local hipSide = side * math.cos(yaw) + ahead * math.sin(yaw)
	local hipAhead = ahead * math.cos(yaw) - side * math.sin(yaw)
	local drop = BOB * math.abs(math.sin(phase))

	local rightHip, rightKnee, rightAnkle = leg(phase, hipSide, hipAhead, 1, diagonal)
	local leftHip, leftKnee, leftAnkle = leg(phase + math.pi, hipSide, hipAhead, -1, diagonal)
	blend(joint(character, "RightUpperLeg", "RightHip"), rightHip, weight)
	blend(joint(character, "RightLowerLeg", "RightKnee"), rightKnee, weight)
	blend(joint(character, "RightFoot", "RightAnkle"), rightAnkle, weight)
	blend(joint(character, "LeftUpperLeg", "LeftHip"), leftHip, weight)
	blend(joint(character, "LeftLowerLeg", "LeftKnee"), leftKnee, weight)
	blend(joint(character, "LeftFoot", "LeftAnkle"), leftAnkle, weight)
	blend(joint(character, "LowerTorso", "Root"), CFrame.new(0, -drop, 0) * CFrame.Angles(0, yaw, 0), weight)
	-- The chest stays ahead.
	local waist = joint(character, "UpperTorso", "Waist")
	if waist then
		waist.Transform = CFrame.Angles(0, -yaw * weight, 0) * waist.Transform
	end
end

-- Drops `player`'s state (they left).
function StrafeAnimator.forget(player: Player)
	phases[player] = nil
	weights[player] = nil
end

return StrafeAnimator
