--!strict
-- Draws Ranged enemies' arrows (EnemyBow) and Casters' bolts (SpellStats): each flies straight from where it was
-- loosed, along the same line the server runs it on, until it meets a wall (an arrow sticks there a moment, with
-- a thunk; a bolt bursts), a player's character (a puff) or its reach (a bolt bursts there too). A bolt glows,
-- except in low detail (Detail). Presentation only; the server decides hits.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Detail = require(ReplicatedStorage.Shared.Detail)
local Effects = require(ReplicatedStorage.Shared.Effects)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)

local LENGTH = 2.4
local THICKNESS = 0.14
local WOOD = Color3.fromRGB(140, 95, 55)
local IRON = Color3.fromRGB(150, 155, 165)
local FLETCH = Color3.fromRGB(215, 70, 60)
local HIT_COLOR = Color3.fromRGB(230, 60, 50)
-- A bolt's glow diameter.
local BOLT_SIZE = 1.1
-- Seconds an arrow stays stuck in a wall.
local STUCK_TIME = 1.5

-- How a shot flies: studs per second, how far, how close it passes a character to stop there (0 = never), and
-- a glowing bolt's color (nil = an arrow).
export type Shot = { speed: number, reach: number, radius: number, color: Color3? }

type Flying = { model: Model, from: Vector3, direction: Vector3, at: number, shot: Shot, travelled: number }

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

-- A glowing bolt: a bright core in a halo of its color.
local function buildBolt(color: Color3): Model
	local model = Instance.new("Model")
	model.Name = "Bolt"
	local core = piece(model, Vector3.one * BOLT_SIZE * 0.55, 0, Color3.new(1, 1, 1), Enum.PartType.Ball)
	core.Material = Enum.Material.Neon
	local halo = piece(model, Vector3.one * BOLT_SIZE, 0, color, Enum.PartType.Ball)
	halo.Material = Enum.Material.Neon
	halo.Transparency = 0.4
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 8
	light.Brightness = 2
	light.Enabled = not Detail.low()
	light.Parent = core
	model.WorldPivot = CFrame.identity
	model.Parent = folder
	return model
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

-- Shows a shot loosed at server time `at` from `from` along `direction` (unit).
function EnemyArrows.fire(from: Vector3, direction: Vector3, at: number, shot: Shot)
	local color = shot.color
	local model = if color then buildBolt(color) else build()
	model:PivotTo(CFrame.lookAt(from, from + direction))
	table.insert(flying, { model = model, from = from, direction = direction, at = at, shot = shot, travelled = 0 })
end

-- The flight of a bow's arrows.
function EnemyArrows.arrow(bow: Types.EnemyBow): Shot
	return { speed = bow.arrowSpeed, reach = bow.reach, radius = bow.arrowRadius }
end

RunService.RenderStepped:Connect(function()
	if #flying == 0 then
		return
	end
	local time = MatchClock.now()
	local ignore: { Instance } = { folder }
	local bodies = roots()
	for _, root in bodies do
		table.insert(ignore, root.Parent :: Instance)
	end
	params.FilterDescendantsInstances = ignore
	for i = #flying, 1, -1 do
		local arrow = flying[i]
		local after = math.min(arrow.shot.reach, math.max(0, (time - arrow.at) * arrow.shot.speed))
		local a = arrow.from + arrow.direction * arrow.travelled
		local b = arrow.from + arrow.direction * after
		arrow.travelled = after
		local wall = if (b - a).Magnitude > 0 then workspace:Raycast(a, b - a, params) else nil
		if wall then
			b = wall.Position
		end
		local struck = false
		for _, root in bodies do
			if arrow.shot.radius > 0 and EnemyRules.segmentGap(a, b, root.Position) <= arrow.shot.radius then
				struck = true
				b = root.Position
				break
			end
		end
		-- The tip leads: the model's middle sits half a length behind it.
		arrow.model:PivotTo(CFrame.lookAt(b, b + arrow.direction) * CFrame.new(0, 0, LENGTH / 2))
		local color = arrow.shot.color
		if color and (struck or wall or after >= arrow.shot.reach) then
			table.remove(flying, i)
			Effects.burst(b, color, 16, 20, 0.5)
			Sounds.play("SpellLand", b)
			arrow.model:Destroy()
		elseif struck then
			table.remove(flying, i)
			Effects.burst(b, HIT_COLOR, 10, 18, 0.4)
			arrow.model:Destroy()
		elseif wall then
			table.remove(flying, i)
			Sounds.play("ArrowThunk", b)
			MatchClock.delay(STUCK_TIME, arrow.model.Destroy, arrow.model)
		elseif after >= arrow.shot.reach then
			table.remove(flying, i)
			arrow.model:Destroy()
		end
	end
end)

return EnemyArrows
