--!strict
-- Draws one enemy and moves it every frame from its motion attributes (EnemyRules.ATTR), tumbling while knocked.
-- It flashes white when hurt (with a damage number colored by HitElement and a burst), lunges forward when it
-- attacks, pops at 0 HP and poofs when it goes another way (a pit or the Core). Its statuses tint it, change its
-- material, give off particles and show as labels above it; combos pop their name.
-- The visual is local to this client; the server only has the tagged Folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Effects = require(script.Parent.Parent.Effects)
local Sounds = require(script.Parent.Parent.Sounds)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local StatusRules = require(ReplicatedStorage.Shared.StatusRules)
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
-- How far the body color leans toward its strongest status's color.
local STATUS_TINT = 0.6
local STATUS_PARTICLES = 8 -- per second
local JUGGLE_COLOR = Color3.fromRGB(255, 120, 220)

type Shown = { stats: Types.StatusStats, stacks: number }

-- The statuses in `attributes`, strongest look first.
local function readStatuses(attributes: { [string]: unknown }): { Shown }
	local shown = {}
	for status, stats in Config.STATUSES do
		local stacks = attributes[StatusRules.attr(status)]
		if typeof(stacks) == "number" and not stats.hidden then
			table.insert(shown, { stats = stats, stacks = stacks })
		end
	end
	table.sort(shown, function(a, b)
		return a.stats.order < b.stats.order
	end)
	return shown
end

local function comboColor(name: unknown): Color3
	for _, combo in Config.STATUS_COMBOS do
		if combo.displayName == name then
			return Config.ELEMENT_COLORS[combo.element]
		end
	end
	return Color3.new(1, 1, 1)
end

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

-- Labels above the body and a particle emitter in it, both empty until it has statuses.
local function buildStatusLook(body: Part, radius: number): (BillboardGui, ParticleEmitter)
	local tags = Instance.new("BillboardGui")
	tags.Name = "Statuses"
	tags.Adornee = body
	tags.Size = UDim2.fromOffset(240, 20)
	tags.StudsOffsetWorldSpace = Vector3.new(0, radius + 1.5, 0)
	tags.LightInfluence = 0
	tags.MaxDistance = 150
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 4)
	layout.Parent = tags
	tags.Parent = body

	local attachment = Instance.new("Attachment")
	attachment.Parent = body
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Rate = STATUS_PARTICLES
	emitter.LightEmission = 0.5
	emitter.Lifetime = NumberRange.new(0.5, 0.8)
	emitter.Speed = NumberRange.new(2, 4)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, 4, 0)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, radius * 0.3),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Parent = attachment
	return tags, emitter
end

local function statusTag(entry: Shown, index: number): TextLabel
	local tag = Instance.new("TextLabel")
	tag.LayoutOrder = index
	tag.AutomaticSize = Enum.AutomaticSize.X
	tag.Size = UDim2.fromScale(0, 1)
	tag.BackgroundColor3 = entry.stats.color
	tag.TextColor3 = Color3.fromRGB(30, 30, 40)
	tag.Font = Enum.Font.FredokaOne
	tag.TextSize = 14
	tag.Text = if entry.stacks > 1 then `{entry.stats.displayName} x{entry.stacks}` else entry.stats.displayName
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = tag
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.Parent = tag
	return tag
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
	local path = EnemyRules.route(field, instance:GetAttribute(ATTR.Route), instance:GetAttribute(ATTR.Lane))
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
	local tags, emitter = buildStatusLook(body, radius)
	local baseColor = stats.color

	local function showStatuses()
		local shown = readStatuses(instance:GetAttributes())
		for _, child in tags:GetChildren() do
			if child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		for i, entry in shown do
			statusTag(entry, i).Parent = tags
		end
		local top = shown[1]
		baseColor = if top then stats.color:Lerp(top.stats.color, STATUS_TINT) else stats.color
		body.Material = if top and top.stats.material then top.stats.material else Enum.Material.SmoothPlastic
		emitter.Enabled = top ~= nil
		if top then
			emitter.Color = ColorSequence.new(top.stats.color)
		end
	end
	showStatuses()
	local attributeChanged = instance.AttributeChanged:Connect(function(name)
		if string.sub(name, 1, 6) == "Status" then
			showStatuses()
		elseif name == ATTR.ComboAt and lastCenter then
			local combo = instance:GetAttribute(ATTR.Combo)
			local color = comboColor(combo)
			Effects.popText(lastCenter + Vector3.new(0, radius * 2, 0), `{combo}!`, color, true)
			Effects.burst(lastCenter, color, 30, 40, radius * 0.5)
		elseif name == ATTR.JuggleAt and lastCenter then
			local count = instance:GetAttribute(ATTR.Juggle)
			Effects.popText(lastCenter + Vector3.new(0, radius * 2.6, 0), `Juggle x{count}!`, JUGGLE_COLOR, true)
		end
	end)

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
				attributeChanged:Disconnect()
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
		body.Color = baseColor:Lerp(Color3.new(1, 1, 1), hurt)
	end)
	model.Parent = visuals

	return function()
		connection:Disconnect()
		attributeChanged:Disconnect()
		model:Destroy()
		if not defeated and lastCenter then
			Effects.burst(lastCenter, stats.color, 16, 25, radius * 0.4)
		end
	end
end
