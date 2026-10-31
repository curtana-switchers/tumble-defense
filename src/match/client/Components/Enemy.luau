--!strict
-- Draws one enemy and moves it every frame from its motion attributes (EnemyRules.ATTR), tumbling while knocked.
-- It flashes white when hurt (with a damage number colored by HitElement and a burst), lunges forward when it
-- attacks, pops at 0 HP and poofs when it goes another way (a pit or the Core).
-- The visual is local to this client; the server only has the tagged Folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Effects = require(script.Parent.Parent.Effects)
local Sounds = require(script.Parent.Parent.Sounds)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = EnemyRules.ATTR
-- Higher turns faster toward the direction of travel.
local TURN_RATE = 10
local BOB_HEIGHT = 0.4
local BOB_SPEED = 0.6 -- bobs per stud walked
local HURT_TIME = 0.15
local LUNGE_TIME = 0.25
-- Lunge distance, as a share of the body size.
local LUNGE_REACH = 0.4
-- Hits of at least this much damage get a big number.
local BIG_HIT = 30

local visuals = Instance.new("Folder")
visuals.Name = "EnemyVisuals"
visuals.Parent = workspace

local function makePart(model: Model, name: string, shape: Enum.PartType, size: number, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = Vector3.one * size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Parent = model
	return part
end

-- A round body with two googly eyes on its -Z (front) face. Only the body is anchored; the rest is welded.
local function build(name: string, stats: Types.EnemyStats): (Model, Part)
	local model = Instance.new("Model")
	model.Name = name
	local radius = stats.size / 2
	local body = makePart(model, "Body", Enum.PartType.Ball, stats.size, stats.color)
	body.Anchored = true
	model.PrimaryPart = body
	for _, side in { -1, 1 } do
		local eyeOffset = CFrame.new(side * radius * 0.35, radius * 0.3, -radius * 0.8)
		local eye = makePart(model, "Eye", Enum.PartType.Ball, radius * 0.5, Color3.new(1, 1, 1))
		eye.CFrame = eyeOffset
		local pupil = makePart(model, "Pupil", Enum.PartType.Ball, radius * 0.22, Color3.new(0.1, 0.1, 0.1))
		pupil.CFrame = eyeOffset * CFrame.new(0, 0, -radius * 0.18)
		for _, part in { eye, pupil } do
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = body
			weld.Part1 = part
			weld.Parent = part
		end
	end
	return model, body
end

return function(instance: Instance): Types.Cleanup
	local kind = instance:GetAttribute(ATTR.Kind)
	local stats = if typeof(kind) == "string" then (Config.ENEMIES :: any)[kind] :: Types.EnemyStats? else nil
	local folder = instance.Parent
	if not stats or not folder then
		warn(`[Enemy] {instance:GetFullName()} has an unknown Kind`)
		return function() end
	end

	local field = EnemyRules.readField(folder:GetAttributes())
	local path = EnemyRules.route(field, instance:GetAttribute(ATTR.Route))
	local model, body = build(instance.Name, stats)
	local radius = stats.size / 2
	local facing: Vector3? = nil
	local walked = 0
	local last: Vector3? = nil
	local plan: Types.KnockPlan? = nil
	local planAt: number? = nil
	local hp = instance:GetAttribute(ATTR.Hp)
	local hurtAt = -math.huge
	local defeated = false
	local lastCenter: Vector3? = nil

	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		local time = workspace:GetServerTimeNow()
		local attributes = instance:GetAttributes()
		local knock = EnemyRules.readKnock(attributes)
		if not knock then
			plan, planAt = nil, nil
		elseif knock.at ~= planAt then
			local speed = attributes[ATTR.Speed]
			plan = EnemyRules.plan(field, path, knock, if typeof(speed) == "number" then speed else 0, radius)
			planAt = knock.at
		end

		local position, direction, phase, spin
		if plan then
			position, direction, phase, spin = EnemyRules.planAt(field, plan, time)
		else
			local distance = EnemyRules.distanceAt(
				path,
				attributes[ATTR.Distance] :: number? or 0,
				attributes[ATTR.Speed] :: number? or 0,
				attributes[ATTR.StartedAt] :: number? or 0,
				time
			)
			position, direction = EnemyRules.sample(path, distance)
			phase, spin = "Walk", 0
		end
		if phase == "Walk" or phase == "Return" then
			walked += if last then (position - last).Magnitude else 0
			facing = if facing then facing:Lerp(direction, 1 - math.exp(-TURN_RATE * dt)).Unit else direction
		end
		last = position
		local look = facing or direction
		local bob = if phase == "Walk" or phase == "Return"
			then math.abs(math.sin(walked * BOB_SPEED * math.pi)) * BOB_HEIGHT
			else 0
		local center = position + Vector3.new(0, radius + bob, 0)
		local tumble = CFrame.identity
		if spin ~= 0 then
			-- Flip forward along the flight, around the axis across it.
			tumble = CFrame.fromAxisAngle(Vector3.new(-direction.Z, 0, direction.X).Unit, -spin)
		end
		local attackAt = attributes[ATTR.AttackAt]
		local sinceAttack = if typeof(attackAt) == "number" then time - attackAt else math.huge
		if sinceAttack >= 0 and sinceAttack < LUNGE_TIME then
			center += look * math.sin(sinceAttack / LUNGE_TIME * math.pi) * stats.size * LUNGE_REACH
		end
		body.CFrame = CFrame.new(center) * tumble * CFrame.lookAt(Vector3.zero, look)
		lastCenter = center

		local newHp = attributes[ATTR.Hp]
		if typeof(newHp) == "number" and typeof(hp) == "number" and newHp < hp then
			hurtAt = os.clock()
			local lost = hp - newHp
			local color = (Config.ELEMENT_COLORS :: any)[attributes[ATTR.HitElement]] or Color3.new(1, 1, 1)
			Effects.damageNumber(center + Vector3.new(0, radius, 0), lost, color, lost >= BIG_HIT)
			Effects.burst(center, stats.color, 6, 20, 0.6)
			if newHp <= 0 then
				defeated = true
				Effects.burst(center, stats.color, 24, 35, radius * 0.5)
				Sounds.play("EnemyPop", center)
				connection:Disconnect()
				model:Destroy()
				return
			end
			Sounds.play("EnemyHit", center)
		end
		hp = newHp
		local hurt = math.clamp(1 - (os.clock() - hurtAt) / HURT_TIME, 0, 1)
		body.Color = stats.color:Lerp(Color3.new(1, 1, 1), hurt)
	end)
	model.Parent = visuals

	return function()
		connection:Disconnect()
		model:Destroy()
		if not defeated and lastCenter then
			Effects.burst(lastCenter, stats.color, 16, 25, radius * 0.4)
		end
	end
end
