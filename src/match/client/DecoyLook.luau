--!strict
-- A Decoy Dummy's thread looks (BuildRules.ATTR DecoyLook), local to this client, built onto its server model:
-- Spiked: iron spikes out of its torso, shoulders and head that jab out on each pulse (PulseAt), with a red ring
-- out to the pulse's reach. Jinxed: a voodoo doll, pins stuck in its torso and head, button eyes, a pink glow and
-- wisps; each pulse rings out in Exposed's colour. A dummy with both wears both. Boom: a powder keg strapped to its back with a sparking fuse;
-- when it breaks (BlastAt) a fireball fills the blast's reach with a bang, and the keg is gone until it is repaired.
-- When a wave is cleared (WaveClear) it wobbles on its post, rocking on the foot plate and settling.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Detail = require(ReplicatedStorage.Shared.Detail)
local Effects = require(ReplicatedStorage.Shared.Effects)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local WaveClear = require(script.Parent.WaveClear)

local ATTR = BuildRules.ATTR
local DecoyLook = {}

local IRON = Color3.fromRGB(85, 88, 98)
local SPIKE_RED = Color3.fromRGB(210, 60, 50)
local JINX = Config.STATUSES.Exposed.color
local PIN_HEADS = { JINX, Color3.fromRGB(150, 80, 220), Color3.fromRGB(250, 210, 70) }
local BUTTON = Color3.fromRGB(30, 25, 35)
local KEG = Color3.fromRGB(105, 65, 35)
local FUSE = Color3.fromRGB(60, 50, 40)
local FIRE = Color3.fromRGB(255, 140, 40)
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
-- Spiked: how far the spikes jab and for how long; every pulse ring's life, lift off the floor (varied per ring so
-- two never share a plane) and see-through start.
local JAB = 0.3
local JAB_TIME = 0.2
local RING_TIME = 0.4
local RING_LIFT = 0.12
local RING_HEIGHT = 0.05
local RING_START = 0.55
local BLAST_TIME = 0.5
-- As faded as the rest of a Broken defense (Components/Defense).
local BROKEN_TRANSPARENCY = 0.55
local CYLINDER_UP = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis up
-- Wave clear: how far it rocks (radians) and how many swings a second.
local WOBBLE = 0.22
local WOBBLE_RATE = 2.4

type Extra = { part: BasePart, offset: CFrame, jab: Vector3? }

local function newPart(size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local part = Instance.new("Part")
	part.Name = "ThreadLook"
	part.Size = size
	part.Color = color
	part.Material = material
	part.Shape = shape or Enum.PartType.Block
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- A frame at `at` whose -Z points along `dir` (any direction, straight up included).
local function facing(at: Vector3, dir: Vector3): CFrame
	local up = if math.abs(dir.Unit.Y) > 0.9 then Vector3.zAxis else Vector3.yAxis
	return CFrame.lookAt(at, at + dir, up)
end

-- A flat ring on the floor under `center` growing out to `radius` and fading.
local function ring(center: Vector3, radius: number, color: Color3, parent: Instance)
	local lift = RING_LIFT + math.random() * 0.08
	local part = newPart(Vector3.new(RING_HEIGHT, 1, 1), color, Enum.Material.Neon, Enum.PartType.Cylinder)
	part.Transparency = RING_START
	part.CFrame = CFrame.new(center.X, center.Y + lift, center.Z) * CYLINDER_UP
	part.Parent = parent
	local tween = TweenService:Create(
		part,
		TweenInfo.new(RING_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(RING_HEIGHT, radius * 2, radius * 2), Transparency = 1 }
	)
	tween.Completed:Once(function()
		part:Destroy()
	end)
	tween:Play()
end

-- Dresses `model` (a Decoy Dummy, its invisible Body `body`) for its threads; returns its cleanup.
function DecoyLook.attach(instance: Instance, model: Model, body: BasePart): () -> ()
	local torso = model:FindFirstChild("Torso")
	local head = model:FindFirstChild("Head")
	if not torso or not torso:IsA("BasePart") or not head or not head:IsA("BasePart") then
		return function() end
	end
	local effects = workspace:FindFirstChild("EnemyVisuals") or workspace
	local extras: { Extra } = {}
	local holders: { Instance } = {}
	-- Each look shown, with its pulse's reach (0 for Boom).
	local looks: { [string]: number } = {}
	local jabAt = -math.huge

	-- A part placed by `cframe` in the torso's frame (or `on`'s), kept there.
	local function add(part: BasePart, cframe: CFrame, on: BasePart?, jab: Vector3?)
		local base = on or torso
		part.CFrame = base.CFrame * cframe
		if instance:GetAttribute(ATTR.Broken) == true then
			part.Transparency = BROKEN_TRANSPARENCY
		end
		part.Parent = model
		table.insert(extras, { part = part, offset = torso.CFrame:ToObjectSpace(part.CFrame), jab = jab })
	end

	-- A tapered iron spike, its base `sink` studs inside `on` at `at` (in `on`'s frame), pointing along `dir`.
	local function spike(at: Vector3, dir: Vector3, length: number, on: BasePart?)
		local unit = dir.Unit
		local root = facing(at, unit) * CFrame.Angles(0, 0, math.pi / 4)
		local jab = (on or torso).CFrame:VectorToWorldSpace(unit)
		jab = torso.CFrame:VectorToObjectSpace(jab)
		add(
			newPart(Vector3.new(0.16, 0.16, length), IRON, Enum.Material.Metal),
			root * CFrame.new(0, 0, -length / 2 + 0.15),
			on,
			jab
		)
		add(
			newPart(Vector3.new(0.08, 0.08, 0.3), SPIKE_RED, Enum.Material.Metal),
			root * CFrame.new(0, 0, -length + 0.05),
			on,
			jab
		)
	end

	local function clear()
		for _, extra in extras do
			extra.part:Destroy()
		end
		table.clear(extras)
		for _, holder in holders do
			holder:Destroy()
		end
		table.clear(holders)
	end

	local function build()
		clear()
		table.clear(looks)
		local text = instance:GetAttribute(ATTR.DecoyLook)
		if typeof(text) == "string" then
			for _, entry in string.split(text, ",") do
				local name, reach = string.match(entry, "^(%a+):?([%d%.]*)$")
				if name then
					looks[name] = tonumber(reach) or 0
				end
			end
		end
		local size = torso.Size / 2
		local headRadius = head.Size.X / 2
		if looks.Spiked then
			for _, side in { -1, 1 } do
				-- Under the arms' crossbar.
				for _, y in { -0.5, 0 } do
					spike(Vector3.new(side * (size.X - 0.1), size.Y * y, 0), Vector3.new(side, 0.15, 0), 0.75)
				end
				spike(Vector3.new(side * size.X * 0.55, size.Y - 0.1, 0), Vector3.new(side * 0.6, 1, 0), 0.7)
				spike(
					Vector3.new(side * size.X * 0.72, -size.Y * 0.6, -size.Z + 0.1),
					Vector3.new(side * 0.3, 0, -1),
					0.65
				)
			end
			for _, dir in { Vector3.new(0, 1, 0), Vector3.new(-0.8, 0.6, 0), Vector3.new(0.8, 0.6, 0) } do
				spike(dir.Unit * (headRadius - 0.1), dir, 0.55, head)
			end
		end
		if looks.Jinxed then
			-- Pins pushed in at a slant, their coloured heads out.
			local pins = {
				{
					on = torso,
					at = Vector3.new(-size.X * 0.75, size.Y * 0.7, -size.Z),
					dir = Vector3.new(-0.4, 0.3, -1),
				},
				-- Off to the side of the Boom keg on its back.
				{ on = torso, at = Vector3.new(size.X * 0.8, size.Y * 0.55, size.Z), dir = Vector3.new(0.3, 0.4, 1) },
				-- Between the Spiked head spikes.
				{ on = head, at = Vector3.new(-0.4, 0.6, -0.7).Unit * headRadius, dir = Vector3.new(-0.4, 0.6, -0.7) },
				{ on = head, at = Vector3.new(0.7, -0.1, 0.7).Unit * headRadius, dir = Vector3.new(0.7, -0.1, 0.7) },
			}
			-- Where Spiked's front spikes aren't.
			if not looks.Spiked then
				table.insert(pins, {
					on = torso,
					at = Vector3.new(size.X * 0.75, -size.Y * 0.65, -size.Z),
					dir = Vector3.new(0.5, -0.2, -1),
				})
			end
			for index, pin in pins do
				local unit = pin.dir.Unit
				local root = facing(pin.at, unit)
				add(
					newPart(
						Vector3.new(0.9, 0.08, 0.08),
						Color3.fromRGB(200, 200, 210),
						Enum.Material.Metal,
						Enum.PartType.Cylinder
					),
					root * CFrame.new(0, 0, -0.2) * CFrame.Angles(0, math.pi / 2, 0),
					pin.on
				)
				add(
					newPart(
						Vector3.new(0.3, 0.3, 0.3),
						PIN_HEADS[(index - 1) % #PIN_HEADS + 1],
						Enum.Material.SmoothPlastic,
						Enum.PartType.Ball
					),
					root * CFrame.new(0, 0, -0.65),
					pin.on
				)
			end
			-- Button eyes on the front of the head.
			for _, side in { -1, 1 } do
				local at = Vector3.new(side * 0.35, 0.2, -1).Unit * (headRadius - 0.04)
				add(
					newPart(Vector3.new(0.16, 0.16, 0.16), BUTTON, Enum.Material.SmoothPlastic, Enum.PartType.Ball),
					CFrame.new(at),
					head
				)
			end
			local attachment = Instance.new("Attachment")
			attachment.Parent = torso
			table.insert(holders, attachment)
			local wisps = Instance.new("ParticleEmitter")
			wisps.Texture = SPARKLE
			wisps.Color = ColorSequence.new(JINX, Color3.fromRGB(150, 80, 220))
			wisps.LightEmission = 1
			wisps.LightInfluence = 0
			wisps.Rate = 4
			wisps.Lifetime = NumberRange.new(1, 1.6)
			wisps.Speed = NumberRange.new(0.8, 1.6)
			wisps.SpreadAngle = Vector2.new(40, 40)
			wisps.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
			wisps.Parent = attachment
			if not Detail.low() then
				local light = Instance.new("PointLight")
				light.Color = JINX
				light.Range = 8
				light.Brightness = 1.5
				light.Parent = torso
				table.insert(holders, light)
			end
		end
		if looks.Boom and instance:GetAttribute(ATTR.Broken) ~= true then
			-- The keg, strapped upright against its back, with two iron hoops and a fuse out of the lid.
			local kegAt = CFrame.new(0, -size.Y * 0.25, size.Z + 0.33)
			add(
				newPart(Vector3.new(0.8, 0.7, 0.7), KEG, Enum.Material.Wood, Enum.PartType.Cylinder),
				kegAt * CYLINDER_UP
			)
			for _, y in { -0.25, 0.25 } do
				add(
					newPart(Vector3.new(0.07, 0.76, 0.76), IRON, Enum.Material.Metal, Enum.PartType.Cylinder),
					kegAt * CFrame.new(0, y, 0) * CYLINDER_UP
				)
			end
			local fuseAt = kegAt * CFrame.new(0.1, 0.55, 0.05) * CFrame.Angles(0.35, 0, -0.3)
			local fuse = newPart(Vector3.new(0.4, 0.07, 0.07), FUSE, Enum.Material.Fabric, Enum.PartType.Cylinder)
			add(fuse, fuseAt * CYLINDER_UP)
			local tip = Instance.new("Attachment")
			tip.Position = Vector3.new(0.2, 0, 0)
			tip.Parent = fuse
			local sparks = Instance.new("ParticleEmitter")
			sparks.Texture = SPARKLE
			sparks.Color = ColorSequence.new(Color3.fromRGB(255, 230, 120), FIRE)
			sparks.LightEmission = 1
			sparks.LightInfluence = 0
			sparks.Rate = 14
			sparks.Lifetime = NumberRange.new(0.2, 0.4)
			sparks.Speed = NumberRange.new(2, 4)
			sparks.SpreadAngle = Vector2.new(60, 60)
			sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0) })
			sparks.Parent = tip
		end
	end

	local function pulsed()
		local floor = body.Position - Vector3.new(0, body.Size.Y / 2, 0)
		local spiked, jinxed = looks.Spiked, looks.Jinxed
		if spiked then
			jabAt = os.clock()
			ring(floor, spiked, SPIKE_RED, effects)
		end
		if jinxed then
			ring(floor, jinxed, JINX, effects)
			Effects.burst(torso.Position, JINX, 6, 6, 0.25)
		end
	end

	local function blasted()
		local radius = instance:GetAttribute(ATTR.BlastRadius)
		if typeof(radius) ~= "number" then
			return
		end
		local center = torso.Position
		Sounds.play("BombBlast", center)
		Effects.burst(center, FIRE, 40, 40, 0.8)
		local ball = newPart(Vector3.new(1, 1, 1), FIRE, Enum.Material.Neon, Enum.PartType.Ball)
		ball.Transparency = 0.3
		ball.Position = center
		ball.Parent = effects
		local tween = TweenService:Create(
			ball,
			TweenInfo.new(BLAST_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(radius * 2, radius * 2, radius * 2), Transparency = 1 }
		)
		tween.Completed:Once(function()
			ball:Destroy()
		end)
		tween:Play()
		ring(body.Position - Vector3.new(0, body.Size.Y / 2, 0), radius, FIRE, effects)
		if not Detail.low() then
			local flash = Instance.new("PointLight")
			flash.Color = FIRE
			flash.Range = radius * 1.5
			flash.Brightness = 6
			flash.Parent = body
			TweenService:Create(flash, TweenInfo.new(BLAST_TIME), { Brightness = 0 }):Play()
			task.delay(BLAST_TIME, function()
				flash:Destroy()
			end)
		end
	end

	-- Wave clear: everything above the foot plate rocks about the plate's top, fading out. Applied as a change from
	-- the last frame's tilt, so a hop (TrapJuice) moving the whole model meanwhile still adds up.
	local wobble: RBXScriptConnection? = nil
	local function wobbled()
		local plate = model:FindFirstChild("Plate")
		if wobble or not plate or not plate:IsA("BasePart") or instance:GetAttribute(ATTR.Broken) == true then
			return
		end
		local at = WaveClear.start(body.Position)
		if not at then
			return
		end
		local parts: { BasePart } = {}
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part ~= body and part.Name ~= "Plate" and part.Name ~= "Rivet" then
				table.insert(parts, part)
			end
		end
		local plateTop = CFrame.new(0, plate.Size.Y / 2, 0)
		local shown = CFrame.identity
		local connection: RBXScriptConnection
		connection = RunService.RenderStepped:Connect(function()
			local t = (os.clock() - at) / WaveClear.TIME
			if t < 0 then
				return
			end
			local done = t >= 1 or model.Parent == nil
			local goal = CFrame.identity
			if not done then
				local fade = (1 - t) ^ 1.5
				local swing = t * WaveClear.TIME * WOBBLE_RATE * 2 * math.pi
				goal = CFrame.Angles(WOBBLE * fade * math.sin(swing), 0, WOBBLE * 0.5 * fade * math.sin(swing * 1.3))
			end
			local pivot = plate.CFrame * plateTop
			local change = pivot * goal * shown:Inverse() * pivot:Inverse()
			for _, part in parts do
				part.CFrame = change * part.CFrame
			end
			shown = goal
			if done then
				connection:Disconnect()
				wobble = nil
			end
		end)
		wobble = connection
	end

	build()
	local stopWobble = WaveClear.listen(wobbled)
	local connections = {
		instance:GetAttributeChangedSignal(ATTR.DecoyLook):Connect(build),
		-- The keg goes with the blast and comes back once repaired.
		instance:GetAttributeChangedSignal(ATTR.Broken):Connect(build),
		instance:GetAttributeChangedSignal(ATTR.PulseAt):Connect(pulsed),
		instance:GetAttributeChangedSignal(ATTR.BlastAt):Connect(blasted),
		RunService.RenderStepped:Connect(function()
			local alpha = (os.clock() - jabAt) / JAB_TIME
			if alpha > 1.5 then
				return
			end
			local out = if alpha < 1 then math.sin(alpha * math.pi) * JAB else 0
			for _, extra in extras do
				local jab = extra.jab
				if jab then
					extra.part.CFrame = torso.CFrame * CFrame.new(jab * out) * extra.offset
				end
			end
		end),
	}

	return function()
		stopWobble()
		if wobble then
			wobble:Disconnect()
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		clear()
	end
end

return DecoyLook
