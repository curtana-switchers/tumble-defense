--!strict
-- The daily box's chest (LobbyVip; attribute Box "Free"): its prompt (E, or a tap) opens the box menu there
-- (LobbyHud.openBox). While the local player's box is ready it gives off gold sparkles.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BoxMenu = require(script.Parent.Parent.BoxMenu)
local DailyBoxRules = require(ReplicatedStorage.Shared.DailyBoxRules)
local LobbyHud = require(script.Parent.Parent.LobbyHud)

local PROMPT_DISTANCE = 10
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

return function(chest: Instance): () -> ()
	local box = chest:GetAttribute("Box")
	local body = if chest:IsA("Model") then chest.PrimaryPart else nil
	if not body or box ~= "Free" then
		warn(`[DailyChest] {chest:GetFullName()} needs a Model with a PrimaryPart and a Box attribute`)
		return function() end
	end
	local player = Players.LocalPlayer
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = "Daily Box"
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
		local state, today = BoxMenu.state()
		local ready = state ~= nil and DailyBoxRules.ready(state, "Free", today)
		sparkles.Rate = if ready then 14 else 0
	end
	refresh()
	local connections = {
		player:GetAttributeChangedSignal(DailyBoxRules.ATTR.State):Connect(refresh),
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
