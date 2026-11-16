--!strict
-- On low detail (Detail.low) this client draws no sun shadows, the biggest rendering cost on phones. Lamps stay: they
-- cast no shadows, so they're cheap, and maps like Night Market are lit by them (2026-11-16: turning them off left it
-- flat grey). With the shadows off Roblox lights the outdoors with Ambient, so Ambient takes OutdoorAmbient's value
-- meanwhile and the map keeps its brightness. Both come back when detail does; whatever the server sets over them
-- meanwhile is kept for then.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Detail = require(ReplicatedStorage.Shared.Detail)

local LowLighting = {}

local started = false

function LowLighting.start()
	if started then
		return
	end
	started = true
	local active = false
	-- The server's values, put back when detail returns.
	local shadows = Lighting.GlobalShadows
	local ambient = Lighting.Ambient

	Lighting:GetPropertyChangedSignal("GlobalShadows"):Connect(function()
		if not active then
			shadows = Lighting.GlobalShadows
		elseif Lighting.GlobalShadows then
			shadows = true
			Lighting.GlobalShadows = false
		end
	end)
	Lighting:GetPropertyChangedSignal("Ambient"):Connect(function()
		if not active then
			ambient = Lighting.Ambient
		elseif Lighting.Ambient ~= Lighting.OutdoorAmbient then
			ambient = Lighting.Ambient
			Lighting.Ambient = Lighting.OutdoorAmbient
		end
	end)
	Lighting:GetPropertyChangedSignal("OutdoorAmbient"):Connect(function()
		if active then
			Lighting.Ambient = Lighting.OutdoorAmbient
		end
	end)
	RunService.Heartbeat:Connect(function()
		local low = Detail.low()
		if low == active then
			return
		end
		active = low
		if low then
			Lighting.GlobalShadows = false
			Lighting.Ambient = Lighting.OutdoorAmbient
		else
			Lighting.GlobalShadows = shadows
			Lighting.Ambient = ambient
		end
	end)
end

return LowLighting
