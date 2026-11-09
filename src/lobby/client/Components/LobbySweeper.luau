--!strict
-- A goblin sweeper in the hub (LobbyLife, SweeperRules): walks its arc by server time, stepping, bobbing and
-- sweeping its broom side to side, a swish each stroke; turns round at the ends. When the server knocks it over it squeaks,
-- flies head over heels away from the bump with its legs flailing, bounces with a thud each landing (the small last
-- one silent) onto its back, lies dazed, gets up and sweeps on from where it landed. Local to this client (the server's parts stay where they were built); idle while far away.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local SweeperRules = require(ReplicatedStorage.Shared.SweeperRules)

local STAND = 1.03 -- the body's middle over the floor, in radii (LobbyLife.STAND)
local LIE_DROP = 0.55 -- how much lower it is lying on its back, in radii
local HIP = Vector3.new(0.22, -0.68, 0) -- the +X hip, in radii (EnemyLook's leg pivot)
local STEP = math.rad(30) -- legs swing this far each way
local BOB = 0.05 -- radii up at each step
local TWIST = math.rad(22) -- the arms and broom turn this far each way
local FLAIL = { angle = math.rad(55), rate = 18 }
local FAR = 160 -- studs from the camera past which it stops
local FRESH = 0.5 -- a tumble this old when seen is played with its sounds (not one from before joining)
-- The punt: seconds winding back, kicking through and setting the leg down; hip angles back and through, knee bend.
local KICK_BACK = 0.07
local KICK_THROUGH = 0.12
local KICK_DOWN = 0.2
local KICK_WIND = math.rad(-35)
local KICK_BEND = math.rad(-65)
local KICK_LIGHT = math.rad(70)
local KICK_HARD = math.rad(105)

type Group = { parts: { BasePart }, offsets: { CFrame } }

local function group(): Group
	return { parts = {}, offsets = {} }
end

-- A rig joint with a Transform (a Motor6D, or an AnimationConstraint on avatars with the newer joints).
local function joint(character: Model, part: string, name: string): any
	local holder = character:FindFirstChild(part)
	local found = holder and holder:FindFirstChild(name)
	return if found and (found:IsA("Motor6D") or found:IsA("AnimationConstraint")) then found else nil
end

-- `character` swings its right leg back, kicks through and sets it down, over its walk (Stepped runs after the
-- Animator). A positive hip angle swings the leg forward, a negative knee bends it.
local function punt(character: Model, hard: boolean)
	local hip, knee = joint(character, "RightUpperLeg", "RightHip"), joint(character, "RightLowerLeg", "RightKnee")
	if not hip or not knee then
		return
	end
	local kick = if hard then KICK_HARD else KICK_LIGHT
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.Stepped:Connect(function()
		local t = os.clock() - started
		local hipAngle, kneeAngle
		if t < KICK_BACK then
			local u = t / KICK_BACK
			hipAngle, kneeAngle = KICK_WIND * u, KICK_BEND * u
		elseif t < KICK_BACK + KICK_THROUGH then
			local u = (t - KICK_BACK) / KICK_THROUGH
			hipAngle, kneeAngle = KICK_WIND + (kick - KICK_WIND) * u, KICK_BEND * (1 - u)
		elseif t < KICK_BACK + KICK_THROUGH + KICK_DOWN then
			local u = (t - KICK_BACK - KICK_THROUGH) / KICK_DOWN
			hipAngle, kneeAngle = kick * (1 - u), 0
		else
			connection:Disconnect()
			return
		end
		hip.Transform *= CFrame.Angles(hipAngle, 0, 0)
		knee.Transform *= CFrame.Angles(kneeAngle, 0, 0)
	end)
end

local function number(instance: Instance, name: string): number
	local value = instance:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

return function(instance: Instance): () -> ()
	local root = if instance:IsA("Model") then instance.PrimaryPart else nil
	local goblin = instance:FindFirstChild("Goblin")
	local broom = instance:FindFirstChild("Broom")
	if not root or not goblin or not broom then
		warn(`[LobbySweeper] {instance:GetFullName()} needs a Root, a Goblin and a Broom`)
		return function() end
	end
	local ATTR = SweeperRules.ATTR
	local L = Config.LOBBY_LIFE
	local rest = root.CFrame
	-- The goblin's radius, from its torso (0.95 radii across).
	local torso = goblin:FindFirstChild("Torso")
	local r = if torso and torso:IsA("BasePart") then torso.Size.X / 0.95 else 1.3

	local body, sweep = group(), group()
	local legs = { [-1] = group(), [1] = group() }
	local function add(g: Group, p: BasePart)
		table.insert(g.parts, p)
		table.insert(g.offsets, rest:ToObjectSpace(p.CFrame))
	end
	for _, p in goblin:GetChildren() do
		if p:IsA("BasePart") then
			local offset = rest:ToObjectSpace(p.CFrame)
			if p.Name == "Leg" then
				add(legs[if offset.X < 0 then -1 else 1], p)
			elseif p.Name == "Arm" or p.Name == "Hand" then
				add(sweep, p)
			else
				add(body, p)
			end
		end
	end
	for _, p in broom:GetDescendants() do
		if p:IsA("BasePart") then
			add(sweep, p)
		end
	end
	local allParts: { BasePart } = {}
	for _, g in { body, sweep, legs[-1], legs[1] } do
		table.move(g.parts, 1, #g.parts, #allParts + 1, allParts)
	end
	local cframes: { CFrame } = table.create(#allParts)

	local lastStroke = 0
	local function pose()
		local now = workspace:GetServerTimeNow()
		-- A punt moves its arc to where it lands.
		local path: SweeperRules.Path = {
			radius = number(instance, ATTR.Radius),
			from = number(instance, ATTR.From),
			to = number(instance, ATTR.To),
		}
		local tumbleAt = number(instance, ATTR.TumbleAt)
		local walkTau = number(instance, ATTR.WalkTau)
		local t = now - tumbleAt
		local power = number(instance, ATTR.TumblePower)
		power = if power > 0 then power else 1
		local from, to = instance:GetAttribute(ATTR.TumbleFrom), instance:GetAttribute(ATTR.TumbleTo)
		local slamHome = instance:GetAttribute(ATTR.TumbleHome)
		local slam = if typeof(to) == "Vector3" and typeof(slamHome) == "Vector3"
			then SweeperRules.slamOf(number(instance, ATTR.TumbleSlam), to, slamHome)
			else nil
		local tumbling = tumbleAt > 0 and t >= 0 and t < SweeperRules.tumbleTime(power, slam)
		local tau = SweeperRules.tau(number(instance, ATTR.WalkFrom), walkTau, now)
		local floor, facing, walking = SweeperRules.walk(path, if tumbling then walkTau else tau)
		local turn = CFrame.lookAlong(Vector3.zero, facing)
		local step = math.sin(now * L.stride * math.pi)
		local legSwing, twist, lift = 0, 0, 0
		local frame: CFrame
		if tumbling then
			local under, height, roll, lie = SweeperRules.tumble(
				if typeof(from) == "Vector3" then from else floor,
				if typeof(to) == "Vector3" then to else floor,
				t,
				power,
				slam
			)
			local dir = instance:GetAttribute(ATTR.TumbleDir)
			local knock = if typeof(dir) == "Vector3" and dir.Magnitude > 0 then dir.Unit else -facing
			local centre = under + Vector3.new(0, height + r * (STAND - LIE_DROP * lie), 0)
			if slam then
				-- Face first into the wall, then facing the way it walks back.
				local back = slam.home - slam.wall
				local home = SweeperRules.walkingBack(t, slam)
				turn = CFrame.lookAlong(Vector3.zero, if home and back.Magnitude > 0.05 then back.Unit else knock)
				if home then
					legSwing = STEP * step
				end
			end
			frame = CFrame.new(centre) * CFrame.fromAxisAngle(Vector3.new(0, 1, 0):Cross(knock), roll) * turn
			if SweeperRules.flying(t, power, slam) then
				legSwing = FLAIL.angle * math.sin(now * FLAIL.rate)
			end
		else
			if walking then
				legSwing = STEP * step
				lift = BOB * math.abs(step)
				local stroke = math.sin(now * L.sweepStroke * 2 * math.pi)
				twist = TWIST * stroke
				-- A swish once a stroke, at its right-hand end.
				local side = if stroke > 0.95 then 1 elseif stroke < -0.95 then -1 else 0
				if side ~= 0 and side ~= lastStroke then
					lastStroke = side
					local camera = workspace.CurrentCamera
					if side == 1 and camera and (camera.CFrame.Position - floor).Magnitude < L.soundReach then
						Sounds.play("BroomSwish", floor)
					end
				end
			end
			frame = CFrame.new(floor + Vector3.new(0, r * (STAND + lift), 0)) * turn
		end
		local n = 0
		local function place(g: Group, around: CFrame)
			for _, offset in g.offsets do
				n += 1
				cframes[n] = around * offset
			end
		end
		place(body, frame)
		place(sweep, frame * CFrame.Angles(0, twist, 0))
		for _, side in { -1, 1 } do
			local hip = Vector3.new(side * HIP.X, HIP.Y, HIP.Z) * r
			place(legs[side], frame * CFrame.new(hip) * CFrame.Angles(side * legSwing, 0, 0) * CFrame.new(-hip))
		end
		workspace:BulkMoveTo(allParts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		-- The (unseen) root follows, for the distance check.
		root.CFrame = frame
	end

	local connections = {
		RunService.RenderStepped:Connect(function()
			local camera = workspace.CurrentCamera
			if camera and (camera.CFrame.Position - root.Position).Magnitude > FAR then
				return
			end
			pose()
		end),
		instance:GetAttributeChangedSignal(ATTR.TumbleAt):Connect(function()
			local at = number(instance, ATTR.TumbleAt)
			if workspace:GetServerTimeNow() - at > FRESH then
				return
			end
			Sounds.play("GoblinBump", root.Position)
			local puntBy = number(instance, ATTR.PuntBy)
			local kicker = Players:GetPlayerByUserId(puntBy)
			if kicker and kicker.Character then
				punt(kicker.Character, number(instance, ATTR.TumblePower) >= L.puntHard)
			end
			local to, slamHome = instance:GetAttribute(ATTR.TumbleTo), instance:GetAttribute(ATTR.TumbleHome)
			local slam = if typeof(to) == "Vector3" and typeof(slamHome) == "Vector3"
				then SweeperRules.slamOf(number(instance, ATTR.TumbleSlam), to, slamHome)
				else nil
			local landings = SweeperRules.landings(number(instance, ATTR.TumblePower), slam)
			for index = 1, #landings - 1 do
				task.delay(math.max(0, at + landings[index] - workspace:GetServerTimeNow()), function()
					-- Not if bumped again before it landed.
					if instance.Parent and number(instance, ATTR.TumbleAt) == at then
						Sounds.play(if slam and index == 1 then "WallThud" else "GoblinLand", root.Position)
					end
				end)
			end
		end),
	}

	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end
end
