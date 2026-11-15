--!strict
-- The VIP lounge's DJ booth (LobbyVip): its prompt (E, or a tap) opens the DJ menu (LobbyHud.openDj). Its disco
-- ball (`DiscoBall` beside the desk) throws coloured glints and turns while the camera is within NEAR studs.
local RunService = game:GetService("RunService")

local LobbyHud = require(script.Parent.Parent.LobbyHud)

local PROMPT_DISTANCE = 10
local NEAR = 90
local BALL_TURN = 0.6

return function(desk: Instance): () -> ()
	if not desk:IsA("BasePart") then
		warn(`[DjBooth] {desk:GetFullName()} is not a part`)
		return function() end
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "DJ"
	prompt.ObjectText = "DJ Booth"
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = desk
	local triggered = prompt.Triggered:Connect(function()
		LobbyHud.openDj()
	end)
	local ball = desk.Parent and desk.Parent:FindFirstChild("DiscoBall")
	local rest = if ball and ball:IsA("BasePart") then ball.CFrame else nil
	local glints: ParticleEmitter? = nil
	if ball and ball:IsA("BasePart") then
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 79, 163)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(79, 227, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 210, 74)),
		})
		emitter.LightEmission = 1
		emitter.Size = NumberSequence.new(0.6, 0)
		emitter.Lifetime = NumberRange.new(1, 1.6)
		emitter.Speed = NumberRange.new(6, 10)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Rate = 10
		emitter.Parent = ball
		glints = emitter
	end
	local clock = 0
	local stepped = RunService.RenderStepped:Connect(function(dt)
		if not rest or not ball then
			return
		end
		if (workspace.CurrentCamera.CFrame.Position - rest.Position).Magnitude > NEAR then
			return
		end
		clock += dt
		local spun = ball :: BasePart
		spun.CFrame = rest * CFrame.Angles(0, clock * BALL_TURN, 0)
	end)
	return function()
		triggered:Disconnect()
		stepped:Disconnect()
		prompt:Destroy()
		if glints then
			glints:Destroy()
		end
	end
end
