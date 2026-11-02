--!strict
-- Placeholder look for a defense, used by both the server (placed defenses) and the client (the placement
-- preview): a block in the defense's color with a white arrowhead on top pointing the way it faces (-Z, the
-- body's LookVector). Also the see-through part that shows a defense's zone.
-- Non-colliding, so players walk through and shots pass (weapon rays respect CanCollide), except a Block's
-- body: players stand on Barricades and Thorn Hedges (weapon rays skip the Defenses folder).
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
	if stats.kind == "Block" and stats.hp then
		-- A thorny hedge: a leafy core a little inside the body, leaf tufts on top and pale thorns poking out of
		-- every side. Everything stays inside the body, so hedges in a line never touch, and thorns sit at uneven
		-- spots and tilts, so no faces line up (no z-fighting).
		body.Transparency = 1
		body.CanCollide = true
		local half, inset = size.X / 2, 0.4
		local core = makePart("Leaves", model)
		core.Size = Vector3.new(size.X - 2 * inset, size.Y - 0.6, size.Z - 2 * inset)
		core.CFrame = cframe * CFrame.new(0, -0.3, 0)
		core.Color = stats.color
		core.Material = Enum.Material.Grass
		local tuft = size.X * 0.5
		local top = size.Y / 2 - tuft / 2
		for k, at in { Vector3.new(-0.7, -0.05, -0.6), Vector3.new(0.8, -0.2, 0.1), Vector3.new(0, -0.12, 0.75) } do
			local ball = makePart("Tuft", model)
			ball.Shape = Enum.PartType.Ball
			ball.Size = Vector3.one * tuft
			ball.CFrame = cframe * CFrame.new(at.X * size.X / 4, top + at.Y, at.Z * size.X / 4)
			ball.Color = stats.color:Lerp(Color3.new(1, 1, 1), 0.06 * k)
			ball.Material = Enum.Material.Grass
		end
		local thornLength = 0.8
		local rows = { { -0.3, -1.1, 0.3 }, { 0, -0.4, 0.9 }, { 0.25, -1, 0.5 } }
		for face = 0, 3 do
			local turn = cframe * CFrame.Angles(0, face * math.pi / 2, 0)
			for r, row in rows do
				for c = 2, 3 do
					local thorn = makePart("Thorn", model)
					thorn.Size = Vector3.new(0.14, 0.14, thornLength)
					thorn.CFrame = turn
						* CFrame.new(row[c] * size.X / 4, row[1] * size.Y, half - 0.04 - thornLength / 2)
						* CFrame.Angles(0.12 * (r - 2), 0.15 * (c * 2 - 5), 0)
					thorn.Color = Color3.fromRGB(225, 205, 160)
					thorn.Material = Enum.Material.Wood
				end
			end
		end
		return model
	elseif stats.kind == "Block" then
		-- A wooden crate, the same from every side (blocking has no direction): a plank core inside the body,
		-- dark corner posts, a rim round the top and a diagonal brace across each face. Each layer sits a little
		-- inside the one over it (posts, then rims, then braces, then planks), so no faces z-fight.
		body.Transparency = 1
		body.CanCollide = true
		local dark = stats.color:Lerp(Color3.new(0, 0, 0), 0.35)
		local post, half = 0.6, size.X / 2
		local core = makePart("Plank", model)
		core.Size = size - Vector3.new(0.3, 0.15, 0.3)
		core.CFrame = cframe * CFrame.new(0, -0.075, 0)
		core.Color = stats.color
		core.Material = Enum.Material.WoodPlanks
		for _, corner in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
			local piece = makePart("Post", model)
			piece.Size = Vector3.new(post, size.Y, post)
			piece.CFrame = cframe * CFrame.new(corner * (half - post / 2))
			piece.Color = dark
			piece.Material = Enum.Material.Wood
		end
		local braceLength = math.sqrt((size.X - 2 * post) ^ 2 + (size.Y - post) ^ 2) - post
		local braceAngle = math.atan2(size.Y - post, size.X - 2 * post)
		for face = 0, 3 do
			local turn = cframe * CFrame.Angles(0, face * math.pi / 2, 0)
			local rim = makePart("Rim", model)
			rim.Size = Vector3.new(size.X - 2 * post + 0.1, post, 0.4)
			rim.CFrame = turn * CFrame.new(0, size.Y / 2 - post / 2 - 0.04, half - 0.24)
			rim.Color = dark
			rim.Material = Enum.Material.Wood
			local brace = makePart("Brace", model)
			brace.Size = Vector3.new(braceLength, post * 0.7, 0.3)
			brace.CFrame = turn * CFrame.new(0, -post / 2, half - 0.23) * CFrame.Angles(0, 0, braceAngle)
			brace.Color = dark
			brace.Material = Enum.Material.Wood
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
			part.CanCollide = false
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
