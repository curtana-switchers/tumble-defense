--!strict
-- A goblin playing at the bounce corner (CourseRules; LobbyLife builds it). Posed on each client from server time, so
-- everyone sees the same routine; its parts don't collide. Punted (GoblinService), it's knocked like a match enemy
-- (GoblinKnock), walks back to its start spot and wanders there until its turn. Kept clear of the other goblins (GoblinCrowd). Idle while far away.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local CourseRules = require(ReplicatedStorage.Shared.CourseRules)
local GoblinCrowd = require(script.Parent.Parent.GoblinCrowd)
local GoblinKnock = require(script.Parent.Parent.GoblinKnock)
local LobbyGoblinRules = require(ReplicatedStorage.Shared.LobbyGoblinRules)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local STAND = 1.03 -- the body's middle over the floor, in radii (LobbyLife.STAND)
local LIE_DROP = 0.55 -- how much lower it is lying on its back, in radii
local HIP = Vector3.new(0.22, -0.68, 0) -- the +X hip, in radii
local STEP = math.rad(35)
local BOB = 0.06
local FLAIL = { angle = math.rad(55), rate = 18 }
local TURN_RATE = 8 -- how quickly it turns to a new way (per second)
local FAR = 160 -- studs from the camera past which it stops

type Group = { parts: { BasePart }, offsets: { CFrame } }

return function(instance: Instance): () -> ()
	local root = if instance:IsA("Model") then instance.PrimaryPart else nil
	local goblin = instance:FindFirstChild("Goblin")
	local frame = instance:GetAttribute("Frame")
	local index = instance:GetAttribute("Index")
	if not root or not goblin or typeof(frame) ~= "CFrame" or type(index) ~= "number" then
		warn(`[LobbyCourseGoblin] {instance:GetFullName()} needs a Root, a Goblin, Frame and Index`)
		return function() end
	end
	local L = Config.LOBBY_LIFE
	local r = L.courseRadius
	local rest = frame * CFrame.new(0, STAND * r, 0)

	local body: Group = { parts = {}, offsets = {} }
	local legs: { [number]: Group } = { [-1] = { parts = {}, offsets = {} }, [1] = { parts = {}, offsets = {} } }
	local arms: Group = { parts = {}, offsets = {} }
	for _, p in goblin:GetChildren() do
		if p:IsA("BasePart") then
			local offset = rest:ToObjectSpace(p.CFrame)
			local into = if p.Name == "Leg"
				then legs[if offset.X < 0 then -1 else 1]
				elseif p.Name == "Arm" or p.Name == "Hand" then arms
				else body
			table.insert(into.parts, p)
			table.insert(into.offsets, offset)
		end
	end
	local all: { BasePart } = {}
	for _, g in { body, arms, legs[-1], legs[1] } do
		table.move(g.parts, 1, #g.parts, #all + 1, all)
	end
	local cframes: { CFrame } = table.create(#all)
	local before: number? = nil
	local knocks = GoblinKnock.new(instance, r)
	local spot = CourseRules.homeOf(index)
	local home = frame * CFrame.new(spot.X, 0, -spot.Y)
	local homeLine = LobbyGoblinRules.spot(home.Position)
	local function place(around: CFrame, legSwing: number, armSwing: number)
		local n = 0
		local function put(g: Group, at: CFrame)
			for _, offset in g.offsets do
				n += 1
				cframes[n] = at * offset
			end
		end
		put(body, around)
		put(arms, around * CFrame.Angles(armSwing, 0, 0))
		for _, side in { -1, 1 } do
			local hip = Vector3.new(side * HIP.X, HIP.Y, HIP.Z) * r
			put(legs[side], around * CFrame.new(hip) * CFrame.Angles(side * legSwing, 0, 0) * CFrame.new(-hip))
		end
		workspace:BulkMoveTo(all, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		root.CFrame = around
	end

	-- Mid-knock: flailing in the air, walking back.
	local function poseKnocked(now: number, knocked: GoblinKnock.Knocked)
		local step = math.sin(now * L.stride * math.pi * 1.4)
		local legSwing, armSwing = 0, 0
		if knocked.phase == "Air" then
			legSwing = FLAIL.angle * math.sin(now * FLAIL.rate)
			armSwing = FLAIL.angle * math.cos(now * FLAIL.rate)
		elseif knocked.phase == "Return" then
			legSwing = STEP * step
		end
		knocked.at += GoblinCrowd.place(instance, knocked.at, r)
		place(GoblinKnock.frame(knocked, STAND * r), legSwing, armSwing)
	end

	local face: Vector3? = nil
	local lastPose: number? = nil
	local function pose(now: number, p: CourseRules.Pose)
		local floor = frame * CFrame.new(p.at.X, 0, -p.at.Y)
		local ground = floor.Position + Vector3.new(0, p.height, 0)
		floor += GoblinCrowd.place(instance, ground, r)
		-- Turns smoothly rather than snapping to each new way.
		local want = frame:VectorToWorldSpace(Vector3.new(p.facing.X, 0, -p.facing.Y))
		local dt = if lastPose then math.clamp(now - lastPose, 0, 0.2) else 1
		lastPose = now
		local turned = if p.flailing or not face then want else face:Lerp(want, 1 - math.exp(-TURN_RATE * dt))
		if turned.Magnitude < 1e-3 then
			turned = want
		end
		turned = turned.Unit
		face = turned
		local knock = frame:VectorToWorldSpace(Vector3.new(p.knock.X, 0, -p.knock.Y))
		local turn = CFrame.lookAlong(Vector3.zero, turned)
		local step = math.sin(now * L.stride * math.pi * 1.4)
		local legSwing, armSwing, lift = 0, 0, 0
		if p.flailing then
			legSwing = FLAIL.angle * math.sin(now * FLAIL.rate)
			armSwing = FLAIL.angle * math.cos(now * FLAIL.rate)
		elseif p.walking then
			legSwing = STEP * step
			lift = BOB * math.abs(step)
		end
		local centre = floor.Position + Vector3.new(0, p.height + r * (STAND + lift - LIE_DROP * p.lie), 0)
		local axis = Vector3.new(0, 1, 0):Cross(knock)
		local spin = if axis.Magnitude > 1e-3 then CFrame.fromAxisAngle(axis.Unit, p.roll) else CFrame.identity
		local around = CFrame.new(centre) * spin * turn
		place(around, legSwing, armSwing)
	end

	local stepped = RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if camera and (camera.CFrame.Position - root.Position).Magnitude > FAR then
			before = nil
			return
		end
		local now = workspace:GetServerTimeNow()
		local near = if camera then (camera.CFrame.Position - root.Position).Magnitude < L.soundReach else false
		local knocked = knocks.step(homeLine, now, near)
		if knocked then
			before = nil
			poseKnocked(now, knocked)
			return
		end
		local resumeAt = instance:GetAttribute(LobbyGoblinRules.ATTR.ResumeAt)
		local plan = knocks.plan()
		if plan and type(resumeAt) == "number" and now < resumeAt then
			before = nil
			pose(now, CourseRules.waiting(index, now, plan.endsAt, resumeAt, plan.knock.at))
			return
		end
		local t = CourseRules.timeOf(index, now)
		pose(now, CourseRules.pose(t))
		local last = before
		before = t
		if last and camera and (camera.CFrame.Position - root.Position).Magnitude < L.soundReach then
			for _, event in CourseRules.EVENTS do
				if CourseRules.crossed(last, t, event.t, CourseRules.CYCLE) then
					Sounds.play(event.sound, root.Position)
				end
			end
		end
	end)

	return function()
		stepped:Disconnect()
	end
end
