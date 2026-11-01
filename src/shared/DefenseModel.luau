--!strict
-- Placeholder look for a defense, used by both the server (placed defenses) and the client (the placement
-- preview): a block in the defense's color with a white arrowhead on top pointing the way it faces (-Z, the
-- body's LookVector). Also the see-through part that shows a defense's zone.
-- Non-colliding, so players walk through and shots pass (weapon rays respect CanCollide).
local Types = require(script.Parent.Types)

local DefenseModel = {}

local function makePart(name: string, parent: Instance?): Part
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
	model.PrimaryPart = body
	if stats.kind == "Block" then
		-- A fence across its X axis: a post at each end and planks between, inside the see-through body.
		body.Transparency = 1
		for _, side in { -1, 1 } do
			local post = makePart("Post", model)
			post.Size = Vector3.new(0.6, size.Y, 0.6)
			post.CFrame = cframe * CFrame.new(side * (size.X / 2 - 0.3), 0, 0)
			post.Color = stats.color:Lerp(Color3.new(0, 0, 0), 0.3)
			post.Material = Enum.Material.Wood
		end
		for k = 1, 3 do
			local plank = makePart("Plank", model)
			plank.Size = Vector3.new(size.X - 0.2, size.Y / 5, 0.35)
			plank.CFrame = cframe
				* CFrame.new(0, -size.Y / 2 + k * size.Y / 4, if k % 2 == 0 then 0.15 else -0.15)
				* CFrame.Angles(0, 0, if k == 2 then 0.06 else -0.04)
			plank.Color = stats.color
			plank.Material = Enum.Material.WoodPlanks
		end
		return model
	end
	-- Two wedges laid on their sides, mirrored, make a triangle whose point is at -Z.
	local halfWidth, length = size.X * 0.2, size.Z * 0.5
	for _, side in { -1, 1 } do
		local half = makePart("Arrow", model)
		half.Shape = Enum.PartType.Wedge
		half.Size = Vector3.new(0.2, halfWidth, length)
		half.CFrame = cframe
			* CFrame.new(side * halfWidth / 2, size.Y / 2 + 0.1, 0)
			* CFrame.Angles(0, 0, -side * math.pi / 2)
		half.Color = Color3.new(1, 1, 1)
	end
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

-- A see-through, non-colliding part showing `zone` (place it with `placeZone`).
function DefenseModel.zonePart(): Part
	local part = makePart("Zone", nil)
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.ForceField
	part.Transparency = 0.2
	return part
end

-- Moves and shapes a zonePart to show `zone`, in `color`. Drawn ZONE_INSET smaller on every side, so its faces
-- don't z-fight the floor, wall or ceiling it starts from.
local ZONE_INSET = 0.08
function DefenseModel.placeZone(part: Part, zone: Types.Zone, color: Color3)
	local size = zone.size - Vector3.one * (ZONE_INSET * 2)
	part.Color = color
	if zone.round then
		-- Cylinders stand along their X axis.
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(size.Y, size.X, size.Z)
		part.CFrame = zone.cframe * CFrame.Angles(0, 0, math.pi / 2)
	else
		part.Shape = Enum.PartType.Block
		part.Size = size
		part.CFrame = zone.cframe
	end
end

return DefenseModel
