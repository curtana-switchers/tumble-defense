--!strict
-- Client-side debris: flings a chunk of welded parts away from a point. It spins, bounces on the floor (only its
-- main part collides, so it stays cheap), fades (not in low detail, Detail: see-through parts cost phones) and is
-- cleaned up. Used for broken armor and enemies that pop. Low detail keeps at most Config.LOW_DETAIL_CHUNKS in the
-- air (`room`); past that a chunk is dropped.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Detail = require(ReplicatedStorage.Shared.Detail)

local FADE = 0.6 -- seconds of fading at the end of a chunk's life
local SPIN = 12 -- radians per second, at most

local Scatter = {}

local folder = Instance.new("Folder")
folder.Name = "Scatter"
folder.Parent = workspace
-- Chunks in the air.
local flying = 0

-- False when low detail has its most chunks in the air.
function Scatter.room(): boolean
	return flying < Config.LOW_DETAIL_CHUNKS or not Detail.low()
end

-- Flings `parts` (already welded to `parts[1]`, the main part) away from `center` at `out` studs per second
-- sideways and `up` upward, plus `push`. Gone after `life` seconds. Without `room`, the parts are destroyed instead.
function Scatter.fling(
	name: string,
	parts: { BasePart },
	center: Vector3,
	push: Vector3,
	out: number,
	up: number,
	life: number
)
	if not Scatter.room() then
		for _, part in parts do
			part:Destroy()
		end
		return
	end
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
	flying += 1
	model.Destroying:Once(function()
		flying -= 1
	end)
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
