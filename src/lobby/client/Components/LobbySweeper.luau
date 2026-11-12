--!strict
-- A goblin sweeper or wanderer in the hub (LobbyLife, SweeperRules): walks its arc by server time, stepping, bobbing
-- and sweeping its broom side to side, a swish each stroke (a wanderer, with no broom, swings its arms); turns round at
-- the ends. Punted (GoblinService), it's knocked
-- like a match enemy (GoblinKnock): flips through the air with its legs flailing, skids, bounces off or slams into
-- walls, walks back with its broom and sweeps on. Kept clear of the other goblins (GoblinCrowd). Local to this client (the server's parts stay where they were
-- built); idle while far away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local GoblinCrowd = require(script.Parent.Parent.GoblinCrowd)
local GoblinKnock = require(script.Parent.Parent.GoblinKnock)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local SweeperRules = require(ReplicatedStorage.Shared.SweeperRules)

local STAND = 1.03 -- the body's middle over the floor, in radii (LobbyLife.STAND)
local HIP = Vector3.new(0.22, -0.68, 0) -- the +X hip, in radii (EnemyLook's leg pivot)
local STEP = math.rad(30) -- legs swing this far each way
local BOB = 0.05 -- radii up at each step
local TWIST = math.rad(22) -- the arms and broom turn this far each way
local SHOULDER = Vector3.new(0.4, -0.25, 0) -- the +X shoulder, in radii (LobbyDecor.goblin's)
local ARM_SWING = math.rad(28) -- a wanderer's arms swing this far each way
local FLAIL = { angle = math.rad(55), rate = 18 }
local FAR = 160 -- studs from the camera past which it stops
type Group = { parts: { BasePart }, offsets: { CFrame } }

local function group(): Group
	return { parts = {}, offsets = {} }
end

local function number(instance: Instance, name: string): number
	local value = instance:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

return function(instance: Instance): () -> ()
	local root = if instance:IsA("Model") then instance.PrimaryPart else nil
	local goblin = instance:FindFirstChild("Goblin")
	local broom = instance:FindFirstChild("Broom")
	if not root or not goblin then
		warn(`[LobbySweeper] {instance:GetFullName()} needs a Root and a Goblin`)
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
	local arms = { [-1] = group(), [1] = group() }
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
				add(if broom then sweep else arms[if offset.X < 0 then -1 else 1], p)
			else
				add(body, p)
			end
		end
	end
	if broom then
		for _, p in broom:GetDescendants() do
			if p:IsA("BasePart") then
				add(sweep, p)
			end
		end
	end
	local allParts: { BasePart } = {}
	for _, g in { body, sweep, legs[-1], legs[1], arms[-1], arms[1] } do
		table.move(g.parts, 1, #g.parts, #allParts + 1, allParts)
	end
	local cframes: { CFrame } = table.create(#allParts)

	local knocks = GoblinKnock.new(instance, r)
	local line, lineKey = SweeperRules.path({ radius = 1, from = 0, to = 1 }), ""
	local lastStroke = 0
	local function pose()
		local now = workspace:GetServerTimeNow()
		-- A punt moves its arc to where it lands.
		local path: SweeperRules.Path = {
			radius = number(instance, ATTR.Radius),
			from = number(instance, ATTR.From),
			to = number(instance, ATTR.To),
		}
		local camera = workspace.CurrentCamera
		local near = if camera then (camera.CFrame.Position - root.Position).Magnitude < L.soundReach else false
		local key = `{path.radius},{path.from},{path.to}`
		if key ~= lineKey then
			line, lineKey = SweeperRules.path(path), key
		end
		local knocked = knocks.step(line, now, near)
		local step = math.sin(now * L.stride * math.pi)
		local legSwing, twist, lift = 0, 0, 0
		local frame: CFrame
		if knocked then
			knocked.at += GoblinCrowd.place(instance, knocked.at, r)
			frame = GoblinKnock.frame(knocked, r * STAND)
			if knocked.phase == "Air" then
				legSwing = FLAIL.angle * math.sin(now * FLAIL.rate)
			elseif knocked.phase == "Return" then
				legSwing = STEP * step
			end
		else
			local tau = SweeperRules.tau(number(instance, ATTR.WalkFrom), number(instance, ATTR.WalkTau), now)
			local floor, facing, walking = SweeperRules.walk(path, tau)
			floor += GoblinCrowd.place(instance, floor, r)
			if walking then
				legSwing = STEP * step
				lift = BOB * math.abs(step)
				local stroke = if broom then math.sin(now * L.sweepStroke * 2 * math.pi) else 0
				twist = TWIST * stroke
				-- A swish once a stroke, at its right-hand end.
				local side = if stroke > 0.95 then 1 elseif stroke < -0.95 then -1 else 0
				if side ~= 0 and side ~= lastStroke then
					lastStroke = side
					if side == 1 and near then
						Sounds.play("BroomSwish", floor)
					end
				end
			end
			frame = CFrame.new(floor + Vector3.new(0, r * (STAND + lift), 0)) * CFrame.lookAlong(Vector3.zero, facing)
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
		-- A wanderer's arms swing against its legs (flailing with them in the air); in allParts' order.
		for _, side in { -1, 1 } do
			local shoulder = Vector3.new(side * SHOULDER.X, SHOULDER.Y, SHOULDER.Z) * r
			local armSwing = -side * legSwing / STEP * ARM_SWING
			place(arms[side], frame * CFrame.new(shoulder) * CFrame.Angles(armSwing, 0, 0) * CFrame.new(-shoulder))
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
	}

	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end
end
