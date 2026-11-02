--!strict
-- Draws Ranged enemies' arrows (EnemyBow): each flies straight from where it was loosed at the bow's arrow speed,
-- along the same line the server runs it on, until it meets a wall (it sticks there a moment, with a thunk), a
-- player's character (a red puff) or its reach. Presentation only; the server decides hits.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Effects = require(script.Parent.Effects)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local Sounds = require(script.Parent.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)

local LENGTH = 2.4
local THICKNESS = 0.14
local WOOD = Color3.fromRGB(140, 95, 55)
local IRON = Color3.fromRGB(150, 155, 165)
local FLETCH = Color3.fromRGB(215, 70, 60)
local HIT_COLOR = Color3.fromRGB(230, 60, 50)
-- Seconds an arrow stays stuck in a wall.
local STUCK_TIME = 1.5

type Flying = { model: Model, from: Vector3, direction: Vector3, at: number, bow: Types.EnemyBow, travelled: number }

local EnemyArrows = {}

local folder = Instance.new("Folder")
folder.Name = "EnemyArrows"
folder.Parent = workspace

local flying: { Flying } = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

local function piece(model: Model, size: Vector3, offset: number, color: Color3, shape: Enum.PartType)
	local part = Instance.new("Part")
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	-- Arrows point along -Z; a Cylinder's length is its X axis.
	part.CFrame = CFrame.new(0, 0, offset)
		* (if shape == Enum.PartType.Cylinder then CFrame.Angles(0, math.pi / 2, 0) else CFrame.identity)
	part.Parent = model
	return part
end

local function build(): Model
	local model = Instance.new("Model")
	model.Name = "Arrow"
	piece(model, Vector3.new(LENGTH, THICKNESS, THICKNESS), 0, WOOD, Enum.PartType.Cylinder)
	piece(model, Vector3.new(0.3, 0.3, 0.3), -LENGTH / 2, IRON, Enum.PartType.Ball)
	piece(model, Vector3.new(0.05, 0.35, 0.45), LENGTH / 2 - 0.25, FLETCH, Enum.PartType.Block)
	piece(model, Vector3.new(0.35, 0.05, 0.45), LENGTH / 2 - 0.25, FLETCH, Enum.PartType.Block)
	-- The pivot is the arrow's middle, pointing along it (the shaft part itself is turned, being a Cylinder).
	model.WorldPivot = CFrame.identity
	model.Parent = folder
	return model
end

-- The root parts of the living characters, for arrows to stop at.
local function roots(): { BasePart }
	local list = {}
	for _, player in Players:GetPlayers() do
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(list, root)
		end
	end
	return list
end

-- Shows an arrow loosed at server time `at` from `from` along `direction` (unit) by a bow.
function EnemyArrows.fire(from: Vector3, direction: Vector3, at: number, bow: Types.EnemyBow)
	local model = build()
	model:PivotTo(CFrame.lookAt(from, from + direction))
	table.insert(flying, { model = model, from = from, direction = direction, at = at, bow = bow, travelled = 0 })
	Sounds.play("ArcherLoose", from)
end

RunService.RenderStepped:Connect(function()
	if #flying == 0 then
		return
	end
	local time = workspace:GetServerTimeNow()
	local ignore: { Instance } = { folder }
	local bodies = roots()
	for _, root in bodies do
		table.insert(ignore, root.Parent :: Instance)
	end
	params.FilterDescendantsInstances = ignore
	for i = #flying, 1, -1 do
		local arrow = flying[i]
		local after = math.min(arrow.bow.reach, math.max(0, (time - arrow.at) * arrow.bow.arrowSpeed))
		local a = arrow.from + arrow.direction * arrow.travelled
		local b = arrow.from + arrow.direction * after
		arrow.travelled = after
		local wall = if (b - a).Magnitude > 0 then workspace:Raycast(a, b - a, params) else nil
		if wall then
			b = wall.Position
		end
		local struck = false
		for _, root in bodies do
			if EnemyRules.segmentGap(a, b, root.Position) <= arrow.bow.arrowRadius then
				struck = true
				b = root.Position
				break
			end
		end
		-- The tip leads: the model's middle sits half a length behind it.
		arrow.model:PivotTo(CFrame.lookAt(b, b + arrow.direction) * CFrame.new(0, 0, LENGTH / 2))
		if struck then
			table.remove(flying, i)
			Effects.burst(b, HIT_COLOR, 10, 18, 0.4)
			arrow.model:Destroy()
		elseif wall then
			table.remove(flying, i)
			Sounds.play("ArrowThunk", b)
			task.delay(STUCK_TIME, arrow.model.Destroy, arrow.model)
		elseif after >= arrow.bow.reach then
			table.remove(flying, i)
			arrow.model:Destroy()
		end
	end
end)

return EnemyArrows
