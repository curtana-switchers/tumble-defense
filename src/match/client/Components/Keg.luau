--!strict
-- Shows a keg a Keg Goblin dropped (EnemyRules.ATTR Keg*): it falls from where the goblin died to where it lands,
-- its fuse sparks and it blinks red faster and faster over a red ring the size of its blast, then it blows up at
-- KegBlowAt: a fireball swells to the ring's size and fades, with a burst of fire and smoke. Local to this client;
-- the server does the damage at the same moment.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local Effects = require(script.Parent.Parent.Effects)
local Sounds = require(script.Parent.Parent.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = EnemyRules.ATTR
local KEG_SIZE = Vector3.new(1.7, 1.4, 1.4) -- along the barrel, then across
local WOOD = Color3.fromRGB(150, 95, 50)
local HOOP = Color3.fromRGB(60, 60, 65)
local SPARK = Color3.fromRGB(255, 170, 40)
local WARN = Color3.fromRGB(255, 50, 30)
local FIRE = Color3.fromRGB(255, 120, 30)
local SOOT = Color3.fromRGB(50, 45, 40)
local DROP_TIME = 0.3
-- Blinks per second at the start of the fuse and at its end.
local BLINK_FROM, BLINK_TO = 2, 10
local RING_HEIGHT = 0.1
-- Over the floor (clear of path strips and surfaces); each keg a hair higher than the last so rings never share a plane.
local RING_LIFT = 0.25
local RING_STEP = 0.01
local RING_STEPS = 10
local BLAST_TIME = 0.4
-- Too late to show: it blew this long ago.
local STALE = 0.5

local ringTurn = 0

local function makePart(name: string, shape: Enum.PartType, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

return function(instance: Instance): Types.Cleanup
	local from, at = instance:GetAttribute(ATTR.KegFrom), instance:GetAttribute(ATTR.KegAt)
	local blowAt, radius = instance:GetAttribute(ATTR.KegBlowAt), instance:GetAttribute(ATTR.KegRadius)
	if
		typeof(from) ~= "Vector3"
		or typeof(at) ~= "Vector3"
		or typeof(blowAt) ~= "number"
		or typeof(radius) ~= "number"
		or workspace:GetServerTimeNow() > blowAt + STALE
	then
		return function() end
	end
	local landAt = workspace:GetServerTimeNow()
	local fuse = math.max(blowAt - landAt, 0.01)

	local model = Instance.new("Model")
	model.Name = "Keg"
	-- Upright: the barrel's length along Y.
	local upright = CFrame.Angles(0, 0, math.pi / 2)
	local barrel = makePart("Barrel", Enum.PartType.Cylinder, KEG_SIZE, WOOD, model)
	local hoops: { { part: Part, y: number } } = {}
	for _, y in { -0.4, 0.4 } do
		local hoop = makePart(
			"Hoop",
			Enum.PartType.Cylinder,
			Vector3.new(0.15, KEG_SIZE.Y + 0.08, KEG_SIZE.Z + 0.08),
			HOOP,
			model
		)
		table.insert(hoops, { part = hoop, y = y })
	end
	local spark = makePart("Spark", Enum.PartType.Ball, Vector3.one * 0.35, SPARK, model)
	spark.Material = Enum.Material.Neon
	local light = Instance.new("PointLight")
	light.Color = SPARK
	light.Range = 8
	light.Brightness = 2
	light.Parent = spark
	local sparks = Instance.new("ParticleEmitter")
	sparks.Color = ColorSequence.new(SPARK)
	sparks.LightEmission = 1
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0) })
	sparks.Lifetime = NumberRange.new(0.2, 0.4)
	sparks.Speed = NumberRange.new(4, 8)
	sparks.SpreadAngle = Vector2.new(60, 60)
	sparks.Acceleration = Vector3.new(0, -20, 0)
	sparks.Rate = 40
	sparks.Parent = spark
	ringTurn = ringTurn % RING_STEPS + 1
	local ringY = at.Y + RING_LIFT + ringTurn * RING_STEP
	local ring =
		makePart("BlastRing", Enum.PartType.Cylinder, Vector3.new(RING_HEIGHT, radius * 2, radius * 2), WARN, model)
	ring.Material = Enum.Material.Neon
	ring.CFrame = CFrame.new(at.X, ringY, at.Z) * upright
	model.Parent = workspace
	Sounds.play("KegFizz", at)

	local rest = at + Vector3.new(0, KEG_SIZE.X / 2, 0)
	local function place(center: CFrame)
		barrel.CFrame = center * upright
		for _, entry in hoops do
			entry.part.CFrame = center * CFrame.new(0, entry.y, 0) * upright
		end
		spark.CFrame = center * CFrame.new(0.2, KEG_SIZE.X / 2 + 0.25, 0)
	end
	place(CFrame.new(from))

	local blown = false
	local connection = RunService.RenderStepped:Connect(function()
		if blown then
			return
		end
		local time = workspace:GetServerTimeNow()
		local fall = math.clamp((time - landAt) / DROP_TIME, 0, 1)
		place(CFrame.new(from:Lerp(rest, fall * fall)) * CFrame.Angles(0, (1 - fall) * 2, (1 - fall) * 0.8))
		local share = math.clamp((time - landAt) / fuse, 0, 1)
		local phase = (time - landAt) * (BLINK_FROM + (BLINK_TO - BLINK_FROM) * share / 2)
		local on = phase % 1 < 0.5
		barrel.Color = if on then WARN else WOOD
		ring.Transparency = if on then 0.6 else 0.8
		if time < blowAt then
			return
		end
		blown = true
		model:Destroy()
		Sounds.play("KegBlast", at)
		Effects.burst(at + Vector3.new(0, 1, 0), FIRE, 40, radius * 4, 1.2)
		Effects.burst(at + Vector3.new(0, 1, 0), SOOT, 24, radius * 2.5, 1.6)
		local ball = makePart("Blast", Enum.PartType.Ball, Vector3.one, FIRE, workspace)
		ball.Material = Enum.Material.Neon
		ball.CFrame = CFrame.new(at)
		local started = os.clock()
		local swell: RBXScriptConnection
		swell = RunService.RenderStepped:Connect(function()
			local alpha = math.min((os.clock() - started) / BLAST_TIME, 1)
			ball.Size = Vector3.one * radius * 2 * (0.4 + 0.6 * math.sqrt(alpha))
			ball.Transparency = 0.2 + 0.8 * alpha
			if alpha >= 1 then
				swell:Disconnect()
				ball:Destroy()
			end
		end)
	end)

	return function()
		connection:Disconnect()
		if not blown then
			model:Destroy()
		end
	end
end
