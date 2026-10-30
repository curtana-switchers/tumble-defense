--!strict
-- Draws one enemy and moves it every frame from its motion attributes (EnemyRules.ATTR).
-- The visual is local to this client; the server only has the tagged Folder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = EnemyRules.ATTR
-- Higher turns faster toward the direction of travel.
local TURN_RATE = 10
local BOB_HEIGHT = 0.4
local BOB_SPEED = 0.6 -- bobs per stud walked

local visuals = Instance.new("Folder")
visuals.Name = "EnemyVisuals"
visuals.Parent = workspace

local function readPath(folder: Instance): Types.EnemyPath
	local points = {}
	while true do
		local point = folder:GetAttribute(EnemyRules.waypointAttr(#points + 1))
		if typeof(point) ~= "Vector3" then
			break
		end
		table.insert(points, point)
	end
	return EnemyRules.newPath(points)
end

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

	local path = readPath(folder)
	local model, body = build(instance.Name, stats)
	local radius = stats.size / 2
	local facing: Vector3? = nil

	local connection = RunService.RenderStepped:Connect(function(dt)
		local distance = EnemyRules.distanceAt(
			path,
			instance:GetAttribute(ATTR.Distance) :: number? or 0,
			instance:GetAttribute(ATTR.Speed) :: number? or 0,
			instance:GetAttribute(ATTR.StartedAt) :: number? or 0,
			workspace:GetServerTimeNow()
		)
		local position, direction = EnemyRules.sample(path, distance)
		facing = if facing then facing:Lerp(direction, 1 - math.exp(-TURN_RATE * dt)).Unit else direction
		local bob = math.abs(math.sin(distance * BOB_SPEED * math.pi)) * BOB_HEIGHT
		local center = position + Vector3.new(0, radius + bob, 0)
		body.CFrame = CFrame.lookAt(center, center + (facing :: Vector3))
	end)
	model.Parent = visuals

	return function()
		connection:Disconnect()
		model:Destroy()
	end
end
