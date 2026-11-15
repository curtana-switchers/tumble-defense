--!strict
-- A daily box chest (LobbyVip; attribute Box "Free" or "Vip"): its prompt (E, or a tap) opens the box menu there
-- (LobbyHud.openBox). While the local player's box there is ready it gives off gold sparkles. The VIP chest floats:
-- it bobs and turns while the camera is within NEAR studs (phones).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BoxMenu = require(script.Parent.Parent.BoxMenu)
local DailyBoxRules = require(ReplicatedStorage.Shared.DailyBoxRules)
local LobbyHud = require(script.Parent.Parent.LobbyHud)
local Products = require(ReplicatedStorage.Shared.Products)

local PROMPT_DISTANCE = 10
local NEAR = 90
local BOB = 0.35
local BOB_SPEED = 1.6
local TURN_SPEED = 0.5
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

return function(chest: Instance): () -> ()
	local box = chest:GetAttribute("Box")
	local body = if chest:IsA("Model") then chest.PrimaryPart else nil
	if not body or (box ~= "Free" and box ~= "Vip") then
		warn(`[DailyChest] {chest:GetFullName()} needs a Model with a PrimaryPart and a Box attribute`)
		return function() end
	end
	local model = chest :: Model
	local player = Players.LocalPlayer
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = if box == "Vip" then "VIP Chest" else "Daily Box"
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	local triggered = prompt.Triggered:Connect(function()
		LobbyHud.openBox(box :: string)
	end)

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Texture = SPARKLE
	sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 225, 120))
	sparkles.LightEmission = 1
	sparkles.Size = NumberSequence.new(0.5, 0)
	sparkles.Lifetime = NumberRange.new(0.8, 1.4)
	sparkles.Speed = NumberRange.new(1.5, 3)
	sparkles.SpreadAngle = Vector2.new(60, 60)
	sparkles.EmissionDirection = Enum.NormalId.Top
	sparkles.Rate = 0
	sparkles.Parent = body
	local function refresh()
		local state, today, vip = BoxMenu.state()
		local ready = state ~= nil and DailyBoxRules.ready(state, box :: DailyBoxRules.Box, today)
		sparkles.Rate = if ready and (box == "Free" or vip) then 14 else 0
	end
	refresh()
	local connections = {
		player:GetAttributeChangedSignal(DailyBoxRules.ATTR.State):Connect(refresh),
		player:GetAttributeChangedSignal(Products.passAttr("Vip")):Connect(refresh),
	}
	-- A new UTC day readies the box: look again now and then.
	local alive = true
	task.spawn(function()
		while alive do
			task.wait(30)
			if alive then
				refresh()
			end
		end
	end)

	if box == "Vip" then
		local rest = model:GetPivot()
		local clock = 0
		table.insert(
			connections,
			RunService.RenderStepped:Connect(function(dt)
				local camera = workspace.CurrentCamera
				if (camera.CFrame.Position - rest.Position).Magnitude > NEAR then
					return
				end
				clock += dt
				model:PivotTo(
					rest * CFrame.new(0, BOB * math.sin(clock * BOB_SPEED), 0) * CFrame.Angles(0, clock * TURN_SPEED, 0)
				)
			end)
		)
	end

	return function()
		alive = false
		triggered:Disconnect()
		for _, connection in connections do
			connection:Disconnect()
		end
		prompt:Destroy()
		sparkles:Destroy()
	end
end
