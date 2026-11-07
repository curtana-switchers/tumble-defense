--!strict
-- Weather round the camera (0.5.14.2): rain streaks or snowflakes fall from an invisible box that follows the camera,
-- for the match's variant (Workspace MapWeather, VariantRules). Local only and look only; half as many in low detail
-- (Detail). Both use the built-in soft smoke puff: rain stretched along its fall into streaks, snow as flakes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Detail = require(ReplicatedStorage.Shared.Detail)
local VariantRules = require(ReplicatedStorage.Shared.VariantRules)

local V = Config.MAP_VARIANTS

local WeatherView = {}

local box: BasePart? = nil
local emitter: ParticleEmitter? = nil
local rate = 0
local current = ""

local function clear()
	if box then
		box:Destroy()
	end
	box, emitter, current = nil, nil, ""
end

local function make(weather: string)
	if weather == current then
		return
	end
	clear()
	current = weather
	local fall = if weather == "Rain" then V.rain elseif weather == "Snow" then V.snowfall else nil
	if not fall then
		return
	end
	local part = Instance.new("Part")
	part.Name = "Weather"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(fall.area, 1, fall.area)
	local p = Instance.new("ParticleEmitter")
	p.EmissionDirection = Enum.NormalId.Bottom
	p.Shape = Enum.ParticleEmitterShape.Box
	p.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	p.Speed = NumberRange.new(fall.speed * 0.9, fall.speed * 1.1)
	p.Lifetime = NumberRange.new(fall.height / fall.speed * 1.15)
	p.LightInfluence = 1
	if weather == "Rain" then
		p.Texture = "rbxasset://textures/particles/smoke_main.dds"
		p.Orientation = Enum.ParticleOrientation.VelocityParallel
		p.Size = NumberSequence.new(0.32)
		p.Squash = NumberSequence.new(-3) -- stretched along the fall into a streak
		p.Color = ColorSequence.new(Color3.fromRGB(170, 186, 208))
		p.Transparency = NumberSequence.new(0.2)
		p.Acceleration = Vector3.new(4, 0, 2)
	else
		p.Texture = "rbxasset://textures/particles/smoke_main.dds"
		p.Size = NumberSequence.new(0.35)
		p.Color = ColorSequence.new(Color3.new(1, 1, 1))
		p.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.1, 0.15),
			NumberSequenceKeypoint.new(0.9, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		p.SpreadAngle = Vector2.new(25, 25)
		p.Acceleration = Vector3.new(1.2, 0, 0.6)
		p.RotSpeed = NumberRange.new(-40, 40)
	end
	rate = fall.rate
	p.Rate = if Detail.low() then rate / 2 else rate
	p.Parent = part
	part.Parent = workspace
	box, emitter = part, p
end

function WeatherView.start()
	local function update()
		make(VariantRules.read(workspace).weather)
	end
	workspace:GetAttributeChangedSignal(VariantRules.ATTR.weather):Connect(update)
	update()
	RunService.RenderStepped:Connect(function()
		local camera = workspace.CurrentCamera
		if box and emitter and camera then
			local fall = if current == "Rain" then V.rain else V.snowfall
			local at = camera.CFrame.Position
			box.CFrame = CFrame.new(at.X, at.Y + fall.height * 0.6, at.Z)
			emitter.Rate = if Detail.low() then rate / 2 else rate
		end
	end)
end

return WeatherView
