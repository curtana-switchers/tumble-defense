--!strict
-- A walking goblin in the hub (LobbyLife, SweeperRules): walks its arc by server time, stepping (a tiny one quicker,
-- a fat one slower) and bobbing, and works at its job (LobbyGoblinRules.Job): a sweeper sweeps its broom side to
-- side, a swish each stroke; a porter holds its crate; a duster waves its duster overhead; a waiter keeps its tray
-- up, the tray wobbling with its steps. A free arm swings against the legs. Turns round at the ends. Punted (GoblinService), it's knocked
-- like a match enemy (GoblinKnock): flips through the air with its legs flailing, skids, bounces off or slams into
-- walls, walks back and works on. Kept clear of the other goblins (GoblinCrowd). Local to this client (the server's parts stay where they were
-- built); idle while far away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local GoblinCrowd = require(script.Parent.Parent.GoblinCrowd)
local GoblinKnock = require(script.Parent.Parent.GoblinKnock)
local LobbyGoblinRules = require(ReplicatedStorage.Shared.LobbyGoblinRules)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local SweeperRules = require(ReplicatedStorage.Shared.SweeperRules)

local STAND = 1.03 -- the body's middle over the floor, in radii (LobbyLife.STAND)
local HIP = Vector3.new(0.22, -0.68, 0) -- the +X hip, in radii (EnemyLook's leg pivot)
local STEP = math.rad(30) -- legs swing this far each way
local BOB = 0.05 -- radii up at each step
local TWIST = math.rad(22) -- the arms and broom turn this far each way
local SHOULDER = Vector3.new(0.4, -0.25, 0) -- the +X shoulder, in radii (LobbyDecor.goblin's)
local ARM_SWING = math.rad(28) -- a free arm swings this far each way
local DUST = { angle = math.rad(28), rate = 2.6 } -- a duster's wave each way, and waves a second
local TRAY_WOBBLE = math.rad(5) -- a waiter's tray tips this far each way with its steps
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
	local held = instance:FindFirstChild("Held")
	if not root or not goblin then
		warn(`[LobbySweeper] {instance:GetFullName()} needs a Root and a Goblin`)
		return function() end
	end
	local ATTR = SweeperRules.ATTR
	local L = Config.LOBBY_LIFE
	local rest = root.CFrame
	local r = LobbyGoblinRules.kind(instance:GetAttribute(LobbyGoblinRules.ATTR.Kind)).radius
	local job = LobbyGoblinRules.job(instance:GetAttribute(LobbyGoblinRules.ATTR.Job))
	-- A Sweep or Carry job holds its prop in both hands, a Dust or Serve job in the +X hand.
	local bothHands = job == "Sweep" or job == "Carry"
	-- Steps a second: the same walking speed on shorter legs is quicker steps.
	local stride = L.stride * L.kinds.Normal.radius / r

	local body, holding = group(), group()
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
				local side = if offset.X < 0 then -1 else 1
				add(if bothHands or side == 1 then holding else arms[side], p)
			else
				add(body, p)
			end
		end
	end
	if held then
		for _, p in held:GetDescendants() do
			if p:IsA("BasePart") then
				add(holding, p)
			end
		end
	end
	local allParts: { BasePart } = {}
	for _, g in { body, holding, legs[-1], legs[1], arms[-1], arms[1] } do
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
		local step = math.sin(now * stride * math.pi)
		local legSwing, twist, lift, tip = 0, 0, 0, 0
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
				local stroke = if job == "Sweep" then math.sin(now * L.sweepStroke * 2 * math.pi) else 0
				twist = TWIST * stroke
				if job == "Serve" then
					tip = TRAY_WOBBLE * step
				end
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
		if job == "Dust" or job == "Serve" then
			-- About the +X shoulder, round the way it faces: a duster waves all the time, even flying.
			local shoulder = SHOULDER * r
			local angle = if job == "Dust" then DUST.angle * math.sin(now * DUST.rate * 2 * math.pi) else tip
			place(holding, frame * CFrame.new(shoulder) * CFrame.Angles(0, 0, angle) * CFrame.new(-shoulder))
		else
			place(holding, frame * CFrame.Angles(0, twist, 0))
		end
		for _, side in { -1, 1 } do
			local hip = Vector3.new(side * HIP.X, HIP.Y, HIP.Z) * r
			place(legs[side], frame * CFrame.new(hip) * CFrame.Angles(side * legSwing, 0, 0) * CFrame.new(-hip))
		end
		-- A free arm swings against the legs (flailing with them in the air); in allParts' order.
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
