--!strict
-- A part that makes a sound now and then (0.5.4.7; the hub's campfire crackling): plays its `Sound` (a
-- Config.SOUNDS name) at itself every `GapMin` to `GapMax` seconds while the camera is within `Reach` studs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sounds = require(ReplicatedStorage.Shared.Sounds)

return function(instance: Instance): () -> ()
	local name = instance:GetAttribute("Sound")
	local gapMin, gapMax = instance:GetAttribute("GapMin"), instance:GetAttribute("GapMax")
	local reach = instance:GetAttribute("Reach")
	if
		not instance:IsA("BasePart")
		or type(name) ~= "string"
		or type(gapMin) ~= "number"
		or type(gapMax) ~= "number"
		or type(reach) ~= "number"
	then
		warn(`[AmbientSound] {instance:GetFullName()} needs a part with Sound, GapMin, GapMax and Reach`)
		return function() end
	end
	local part = instance
	local running = true
	task.spawn(function()
		while running do
			task.wait(gapMin + math.random() * (gapMax - gapMin))
			local camera = workspace.CurrentCamera
			if running and camera and (camera.CFrame.Position - part.Position).Magnitude < reach then
				Sounds.play(name, part.Position)
			end
		end
	end)
	return function()
		running = false
	end
end
