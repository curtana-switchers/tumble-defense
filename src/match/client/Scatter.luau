--!strict
-- Client-side debris: flings a chunk of welded parts away from a point. It spins, bounces on the floor (only its
-- main part collides, so it stays cheap), fades (not in low detail, Detail: see-through parts cost phones) and is
-- cleaned up. Used for broken armor and enemies that pop.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Detail = require(ReplicatedStorage.Shared.Detail)

local FADE = 0.6 -- seconds of fading at the end of a chunk's life
local SPIN = 12 -- radians per second, at most

local Scatter = {}

local folder = Instance.new("Folder")
folder.Name = "Scatter"
folder.Parent = workspace

-- Flings `parts` (already welded to `parts[1]`, the main part) away from `center` at `out` studs per second
-- sideways and `up` upward, plus `push`. Gone after `life` seconds.
function Scatter.fling(
	name: string,
	parts: { BasePart },
	center: Vector3,
	push: Vector3,
	out: number,
	up: number,
	life: number
)
	local main = parts[1]
	local offset = main.Position - center
	local away = Vector3.new(offset.X, 0, offset.Z)
	away = if away.Magnitude > 0.01 then away.Unit else Vector3.new(math.random() - 0.5, 0, math.random() - 0.5).Unit
	local model = Instance.new("Model")
	model.Name = name
	for _, part in parts do
		part.Anchored = false
		part.Massless = part ~= main
		part.CanCollide = part == main
		part.Parent = model
	end
	model.Parent = folder
	main.AssemblyLinearVelocity = away * out + Vector3.new(0, up, 0) + push
	main.AssemblyAngularVelocity = Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1)
		* SPIN
	local fade = TweenInfo.new(FADE)
	task.delay(life - FADE, function()
		if Detail.low() then
			return
		end
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				TweenService:Create(part, fade, { Transparency = 1 }):Play()
			end
		end
	end)
	Debris:AddItem(model, life)
end

return Scatter
