--!strict
-- Placeholder look for a defense, used by both the server (placed defenses) and the client (the placement
-- preview): a block in the defense's color with a white arrowhead on top pointing the way it faces (-Z, the
-- body's LookVector). Also the see-through part that shows a defense's zone.
-- Non-colliding, so players walk through and shots pass (weapon rays respect CanCollide), except a Block's
-- body: players stand on Barricades and Thorn Hedges (weapon rays skip the Defenses folder).
local Types = require(script.Parent.Types)

local DefenseModel = {}

local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis along the body's Y
local BRASS = Color3.fromRGB(230, 190, 70)

-- Iron Claw (shot "Claw"), out from the body's top face: the housing's length and diameter, the Head knuckle's
-- diameter and how far it rests past the housing, then each jaw and its hooked tip, their bend, and how far each
-- jaw tilts out when open and when shut.
local CLAW_HOUSING = Vector3.new(0.8, 2.4, 2.4)
local CLAW_HEAD = 1.2
local CLAW_HEAD_REST = 0.3
local CLAW_HINGE = Vector3.new(0, 0.15, 0.45) -- each jaw's hinge from the Head: up and out
local CLAW_JAW = Vector3.new(0.35, 1.1, 0.4)
local CLAW_TIP = Vector3.new(0.3, 0.7, 0.35)
local CLAW_BEND = math.rad(45)
local CLAW_OPEN = math.rad(35)
local CLAW_SHUT = math.rad(5)
local CLAW_JAWS = 3
local CLAW_HEAD_Y = CLAW_HOUSING.X + CLAW_HEAD_REST -- over the body's top face, at rest
-- Studs from the body's top face to the shut jaws' tips at rest, so the fire animation reaches the zone's end.
DefenseModel.CLAW_LENGTH = CLAW_HEAD_Y
	+ CLAW_HINGE.Y
	+ CLAW_JAW.Y * math.cos(CLAW_SHUT)
	+ CLAW_TIP.Y * math.cos(CLAW_SHUT - CLAW_BEND)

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

-- Poses an Iron Claw's moving parts: its Head pushed `extend` studs past rest, the jaws `grip` of the way shut
-- (0 = open). Moves them locally from the Body's current frame; the Arm stretches from inside the housing.
function DefenseModel.poseClaw(model: Model, extend: number, grip: number)
	local body = model.PrimaryPart
	local arm, head = model:FindFirstChild("Arm"), model:FindFirstChild("Head")
	if not body or not arm or not head or not arm:IsA("BasePart") or not head:IsA("BasePart") then
		return
	end
	local top = body.CFrame * CFrame.new(0, body.Size.Y / 2, 0)
	local headY = CLAW_HEAD_Y + extend
	local armBase = CLAW_HOUSING.X / 2
	arm.Size = Vector3.new(0.6, headY - armBase, 0.6)
	arm.CFrame = top * CFrame.new(0, (armBase + headY) / 2, 0)
	head.CFrame = top * CFrame.new(0, headY, 0)
	local tilt = CLAW_OPEN + (CLAW_SHUT - CLAW_OPEN) * grip
	for k = 1, CLAW_JAWS do
		local jaw, tip = model:FindFirstChild(`Jaw{k}`), model:FindFirstChild(`Tip{k}`)
		if jaw and tip and jaw:IsA("BasePart") and tip:IsA("BasePart") then
			-- Each jaw's hinge faces out along -Z, turned a third of the way round per jaw; tilting out is about X.
			local hinge = head.CFrame
				* CFrame.Angles(0, k * 2 * math.pi / CLAW_JAWS, 0)
				* CFrame.new(0, CLAW_HINGE.Y, -CLAW_HINGE.Z)
				* CFrame.Angles(-tilt, 0, 0)
			jaw.CFrame = hinge * CFrame.new(0, CLAW_JAW.Y / 2, 0)
			tip.CFrame = hinge
				* CFrame.new(0, CLAW_JAW.Y - CLAW_TIP.Z / 2, 0)
				* CFrame.Angles(CLAW_BEND, 0, 0)
				* CFrame.new(0, CLAW_TIP.Y / 2, 0)
		end
	end
end

-- An Iron Claw: a dark iron plate on the wall with brass rivets, a housing with a brass collar, and the moving
-- Arm, Head and jaws (poseClaw), resting open. The plate fills the body, so tier pips sit on it.
local function buildClaw(model: Model, stats: Types.DefenseStats, cframe: CFrame, size: Vector3)
	local iron = stats.color:Lerp(Color3.new(0, 0, 0), 0.35)
	local steel = stats.color:Lerp(Color3.new(1, 1, 1), 0.25)
	local plate = makePart("Plate", model)
	plate.Size = Vector3.new(size.X - 0.3, size.Y, size.Z - 0.3)
	plate.CFrame = cframe
	plate.Color = iron
	plate.Material = Enum.Material.SmoothPlastic
	local top = cframe * CFrame.new(0, size.Y / 2, 0)
	local corner = size.X / 2 - 0.9
	for _, at in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		local rivet = makePart("Rivet", model)
		rivet.Shape = Enum.PartType.Ball
		rivet.Size = Vector3.one * 0.6
		rivet.CFrame = top * CFrame.new(at * corner)
		rivet.Color = BRASS
	end
	local housing = makePart("Housing", model)
	housing.Shape = Enum.PartType.Cylinder
	housing.Size = CLAW_HOUSING
	housing.CFrame = top * CFrame.new(0, CLAW_HOUSING.X / 2 - 0.05, 0) * VERTICAL
	housing.Color = stats.color
	local collar = makePart("Collar", model)
	collar.Shape = Enum.PartType.Cylinder
	collar.Size = Vector3.new(0.3, CLAW_HOUSING.Y + 0.3, CLAW_HOUSING.Z + 0.3)
	collar.CFrame = top * CFrame.new(0, CLAW_HOUSING.X - 0.12, 0) * VERTICAL
	collar.Color = BRASS
	local arm = makePart("Arm", model)
	arm.Color = steel
	local head = makePart("Head", model)
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.one * CLAW_HEAD
	head.Color = iron
	for k = 1, CLAW_JAWS do
		local jaw = makePart(`Jaw{k}`, model)
		jaw.Size = CLAW_JAW
		jaw.Color = steel
		local tip = makePart(`Tip{k}`, model)
		tip.Size = CLAW_TIP
		tip.Color = BRASS
	end
	DefenseModel.poseClaw(model, 0, 0)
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
	elseif stats.shot == "Claw" then
		body.Transparency = 1
		buildClaw(model, stats, cframe, size)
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
