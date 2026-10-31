--!strict
-- Placeholder look for a defense, used by both the server (placed defenses) and the client (the placement
-- preview): a block in the defense's color with a white arrow on top showing which way it faces.
-- Non-colliding, so players walk through and shots pass (weapon rays respect CanCollide).
local Types = require(script.Parent.Types)

local DefenseModel = {}

local function makePart(name: string, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- A model of `stats` whose body has `cframe` and `size` (BuildRules.bodyOf). Its PrimaryPart is "Body".
function DefenseModel.build(stats: Types.DefenseStats, cframe: CFrame, size: Vector3): Model
	local model = Instance.new("Model")
	model.Name = stats.displayName
	local body = makePart("Body", model)
	body.Size = size
	body.CFrame = cframe
	body.Color = stats.color
	body.Material = Enum.Material.SmoothPlastic
	local arrow = makePart("Arrow", model)
	arrow.Shape = Enum.PartType.Wedge
	arrow.Size = Vector3.new(size.X * 0.4, 0.2, size.Z * 0.4)
	arrow.CFrame = cframe * CFrame.new(0, size.Y / 2 + 0.1, -size.Z * 0.1)
	arrow.Color = Color3.new(1, 1, 1)
	model.PrimaryPart = body
	return model
end

-- Tints every part of a preview model and makes it see-through.
function DefenseModel.tint(model: Model, color: Color3, transparency: number)
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Color = color
			part.Transparency = transparency
			part.CanQuery = false
		end
	end
end

return DefenseModel
