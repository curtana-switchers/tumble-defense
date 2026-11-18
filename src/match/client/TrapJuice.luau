--!strict
-- Local "juice" on a placed defense's whole model. `lift` raises a model `offset` studs along its body's outward
-- axis (`up`), moving it by the change since its last lift with PivotTo, so the poses Defense sets from the body's
-- frame stay right while it's raised. `bounce` hops it and lands it again (a placed trap landing, an upgrade).
-- `dustRing` puffs dust outward round a footprint, `sparkleRing` sends a glowing ring up a model, `glow` flashes
-- it (Highlight). Local to this client; nothing here changes what the server sees.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Detail = require(ReplicatedStorage.Shared.Detail)
local Effects = require(ReplicatedStorage.Shared.Effects)

local TrapJuice = {}

-- How far each model is raised now.
local lifted: { [Model]: number } = {}
-- The bounce running on each model (a newer one takes over).
local bouncing: { [Model]: RBXScriptConnection } = {}

local DUST_COLOR = Color3.fromRGB(190, 170, 140)
local DUST_PUFFS = 10
local DUST_PUFFS_LOW = 5
local DUST_TIME = 0.45
local DUST_SIZE = 0.9
local DUST_GROW = 2.2
local DUST_LIFT = 0.25 -- studs over the surface, clear of it
local SPARKLE_TIME = 0.6
local SPARKLES = 14
local SPARKLES_LOW = 7
local SPARKLE_SIZE = 0.45
local GLOW_TIME = 0.45

local folder = Instance.new("Folder")
folder.Name = "TrapJuice"
folder.Parent = workspace

function TrapJuice.lift(model: Model, up: Vector3, offset: number)
	local was = lifted[model] or 0
	if math.abs(offset - was) < 1e-4 then
		return
	end
	if model.Parent == nil then
		lifted[model] = nil
		return
	end
	model:PivotTo(model:GetPivot() + up * (offset - was))
	if offset == 0 then
		lifted[model] = nil
	else
		lifted[model] = offset
	end
end

-- Hops `model` `height` studs along `up` and lands it in `time` seconds, with a small second hop.
function TrapJuice.bounce(model: Model, up: Vector3, height: number, time: number)
	local running = bouncing[model]
	if running then
		running:Disconnect()
	end
	local from = lifted[model] or 0
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - started) / time, 0, 1)
		local offset
		if t < 0.7 then
			-- The hop: up and down (a parabola), from wherever it was.
			local s = t / 0.7
			offset = from * (1 - s) + height * 4 * s * (1 - s)
		else
			-- The little second hop.
			local s = (t - 0.7) / 0.3
			offset = height * 0.25 * 4 * s * (1 - s)
		end
		if t >= 1 or model.Parent == nil then
			connection:Disconnect()
			bouncing[model] = nil
			offset = 0
		end
		TrapJuice.lift(model, up, offset)
	end)
	bouncing[model] = connection
end

local function puff(size: number, cframe: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Shape = shape
	part.Material = material
	part.Color = color
	part.Size = Vector3.one * size
	part.CFrame = cframe
	part.Transparency = 0.25
	part.Parent = folder
	return part
end

-- Dust puffing outward along the surface from round a footprint `half` (x, z) wide at `base` (y out of the surface).
function TrapJuice.dustRing(base: CFrame, half: Vector2)
	local count = if Detail.low() then DUST_PUFFS_LOW else DUST_PUFFS
	local radius = math.max(half.X, half.Y)
	local spin = math.random() * 2 * math.pi
	for i = 1, count do
		local angle = spin + (i - 1) / count * 2 * math.pi
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local start = base * CFrame.new(out.X * radius * 0.8, DUST_LIFT, out.Z * radius * 0.8)
		local finish = base * CFrame.new(out.X * (radius + 2), DUST_LIFT + 0.4, out.Z * (radius + 2))
		local part = puff(DUST_SIZE, start, DUST_COLOR, Enum.Material.SmoothPlastic, Enum.PartType.Ball)
		TweenService:Create(
			part,
			TweenInfo.new(DUST_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ CFrame = finish, Size = Vector3.one * DUST_SIZE * DUST_GROW, Transparency = 1 }
		):Play()
		Debris:AddItem(part, DUST_TIME + 0.1)
	end
end

-- A ring of glowing sparks round a footprint at `base` (y out of the surface), rising `height` studs and opening as
-- they fade.
function TrapJuice.sparkleRing(base: CFrame, half: Vector2, height: number, color: Color3)
	local radius = math.max(half.X, half.Y) + 0.3
	local count = if Detail.low() then SPARKLES_LOW else SPARKLES
	local spin = math.random() * 2 * math.pi
	for i = 1, count do
		local angle = spin + (i - 1) / count * 2 * math.pi
		local x, z = math.cos(angle), math.sin(angle)
		local spark = puff(
			SPARKLE_SIZE,
			base * CFrame.new(x * radius, 0.3, z * radius),
			color,
			Enum.Material.Neon,
			Enum.PartType.Ball
		)
		spark.Transparency = 0
		TweenService:Create(spark, TweenInfo.new(SPARKLE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = base * CFrame.new(x * radius * 1.4, height, z * radius * 1.4),
			Size = Vector3.one * SPARKLE_SIZE * 0.4,
			Transparency = 1,
		}):Play()
		Debris:AddItem(spark, SPARKLE_TIME + 0.1)
	end
	Effects.burst((base * CFrame.new(0, height / 2, 0)).Position, color, 12, 8, 0.35)
end

-- Flashes `model` in `color`, fading out.
function TrapJuice.glow(model: Model, color: Color3)
	local highlight = Instance.new("Highlight")
	highlight.FillColor = color
	highlight.OutlineColor = color
	highlight.FillTransparency = 0.35
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Adornee = model
	highlight.Parent = model
	TweenService:Create(
		highlight,
		TweenInfo.new(GLOW_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ FillTransparency = 1, OutlineTransparency = 1 }
	):Play()
	Debris:AddItem(highlight, GLOW_TIME + 0.1)
end

return TrapJuice
