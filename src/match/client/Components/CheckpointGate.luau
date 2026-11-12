--!strict
-- Draws a checkpoint gate (CheckpointService) inside its marker: two stone posts with brass caps and a low
-- palisade of planks between them (iron bands, a brass gear on each face), low enough to hop over. An HP bar
-- floats over it while it stands; each hit shakes it with a thud and splinters; at 0 (CheckpointBroken) the
-- palisade falls flat with a crash and stays down, the posts left standing. Reads MatchRules.ATTR CheckpointHp,
-- CheckpointMaxHp and CheckpointBroken on the Model. Local to this client.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Effects = require(ReplicatedStorage.Shared.Effects)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = MatchRules.ATTR

local STONE = Color3.fromRGB(128, 122, 116)
local BRASS = Color3.fromRGB(206, 156, 66)
local IRON = Color3.fromRGB(62, 62, 68)
local WOOD = { Color3.fromRGB(156, 104, 58), Color3.fromRGB(138, 90, 50) }
local POST = Vector3.new(1, 5.4, 1.2)
-- How long (seconds) the component waits for a gate Model's marker to arrive.
local MARKER_WAIT = 5
-- Gap left between the posts and the marker's ends (the walls beside it).
local POST_INSET = 0.05
local PLANK_WIDTH = 0.8
local PLANK_DEPTH = 0.5
local PLANK_HEIGHTS = { 3.9, 4.3 }
local BAND_HEIGHT = 0.35
local BAND_DEPTH = 0.2
local BAND_YS = { 1.1, 3 }
local GEAR_SIZE = 1.5
local GEAR_DEPTH = 0.15
local HP_BAR_SIZE = UDim2.fromOffset(110, 12)
local HP_COLOR = Color3.fromRGB(110, 220, 90)
local HP_LOW_COLOR = Color3.fromRGB(240, 90, 60)
local SHAKE_TIME = 0.2
local SHAKE = 0.12
-- How far the palisade falls (radians, short of flat so it never lies in the floor's plane; each piece up to
-- FALL_SPREAD less, so no two lie in one plane) and how long.
local FALL_ANGLE = math.rad(86)
local FALL_SPREAD = math.rad(5)
local FALL_TIME = 0.45
local SCATTER = 0.25

local function makePart(name: string, size: Vector3, color: Color3, material: Enum.Material, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanQuery = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

return function(instance: Instance): Types.Cleanup
	if not instance:IsA("Model") then
		return function() end
	end
	local model = instance :: Model
	-- The Model can arrive before its marker (its PrimaryPart): wait for it a little.
	local marker = model.PrimaryPart
	local waited = 0
	while not marker and model.Parent and waited < MARKER_WAIT do
		waited += task.wait()
		marker = model.PrimaryPart
	end
	if not marker then
		return function() end
	end
	local folder = Instance.new("Folder")
	folder.Name = "Look"
	local width = marker.Size.X
	-- The marker's frame at floor level.
	local base = marker.CFrame * CFrame.new(0, -marker.Size.Y / 2, 0)

	for _, side in { -1, 1 } do
		local x = side * (width / 2 - POST_INSET - POST.X / 2)
		local post = makePart("Post", POST, STONE, Enum.Material.Slate, folder)
		post.CFrame = base * CFrame.new(x, POST.Y / 2, 0)
		local cap = makePart("Cap", Vector3.new(1.1, 1.1, 1.1), BRASS, Enum.Material.Metal, folder)
		cap.Shape = Enum.PartType.Ball
		cap.CanCollide = false
		cap.CFrame = base * CFrame.new(x, POST.Y + 0.3, 0)
	end

	-- The palisade: the parts that fall, each with its standing frame.
	local palisade: { [BasePart]: CFrame } = {}
	local inner = width - 2 * (POST_INSET + POST.X)
	local count = math.max(1, math.floor(inner / PLANK_WIDTH + 0.5))
	local plankWidth = inner / count
	for i = 1, count do
		local height = PLANK_HEIGHTS[(i - 1) % #PLANK_HEIGHTS + 1]
		local plank = makePart(
			"Plank",
			Vector3.new(plankWidth, height, PLANK_DEPTH),
			WOOD[(i - 1) % #WOOD + 1],
			Enum.Material.WoodPlanks,
			folder
		)
		plank.CFrame = base * CFrame.new(-inner / 2 + plankWidth * (i - 0.5), height / 2, 0)
		palisade[plank] = plank.CFrame
	end
	for _, face in { -1, 1 } do
		local z = face * (PLANK_DEPTH + BAND_DEPTH) / 2
		for _, y in BAND_YS do
			local band =
				makePart("Band", Vector3.new(inner, BAND_HEIGHT, BAND_DEPTH), IRON, Enum.Material.Metal, folder)
			band.CanCollide = false
			band.CFrame = base * CFrame.new(0, y, z)
			palisade[band] = band.CFrame
		end
		local gear = makePart("Gear", Vector3.new(GEAR_DEPTH, GEAR_SIZE, GEAR_SIZE), BRASS, Enum.Material.Metal, folder)
		gear.Shape = Enum.PartType.Cylinder
		gear.CanCollide = false
		gear.CFrame = base
			* CFrame.new(0, (BAND_YS[1] + BAND_YS[2]) / 2, face * (PLANK_DEPTH + GEAR_DEPTH) / 2)
			* CFrame.Angles(0, math.pi / 2, 0)
		palisade[gear] = gear.CFrame
	end
	folder.Parent = model

	local gui = Instance.new("BillboardGui")
	gui.Name = "HpBar"
	gui.Size = HP_BAR_SIZE
	gui.StudsOffsetWorldSpace = Vector3.new(0, POST.Y + 1.6 - marker.Size.Y / 2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 150
	gui.Adornee = marker
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.new(0, 0, 0)
	back.BackgroundTransparency = 0.35
	back.BorderSizePixel = 0
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.BorderSizePixel = 0
	fill.Parent = back
	gui.Parent = model

	-- The hinge the palisade falls about: its bottom edge on the +Z face.
	local hinge = base * CFrame.new(0, 0, PLANK_DEPTH / 2 + BAND_DEPTH)
	local fallen: { [BasePart]: CFrame } = {}
	local random = Random.new(#model.Name)
	for part, standing in palisade do
		local angle = FALL_ANGLE - random:NextNumber(0, FALL_SPREAD)
		local down = hinge * CFrame.Angles(angle, 0, 0) * hinge:ToObjectSpace(standing)
		-- Scattered: turned a little about the vertical through its middle.
		local yaw = CFrame.Angles(0, random:NextNumber(-SCATTER, SCATTER), 0)
		fallen[part] = CFrame.new(down.Position) * yaw * down.Rotation
	end

	local shownHp = model:GetAttribute(ATTR.CheckpointHp) :: number? or 0
	local broken = false
	local hitAt, brokeAt = -math.huge, -math.huge
	local function show(sounds: boolean)
		local hp = model:GetAttribute(ATTR.CheckpointHp) :: number? or 0
		local maxHp = math.max(model:GetAttribute(ATTR.CheckpointMaxHp) :: number? or 1, 1)
		local isBroken = model:GetAttribute(ATTR.CheckpointBroken) == true
		gui.Enabled = not isBroken
		fill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
		fill.BackgroundColor3 = HP_LOW_COLOR:Lerp(HP_COLOR, math.clamp(hp / maxHp, 0, 1))
		if hp < shownHp and not isBroken and sounds then
			hitAt = os.clock()
			Effects.burst(marker.Position, WOOD[1], 5, 12, 0.4)
			Sounds.playSpaced("BarricadeHit", 0.15, marker.Position)
		end
		shownHp = hp
		if isBroken ~= broken then
			broken = isBroken
			for part in palisade do
				part.CanCollide = not isBroken and part.Name == "Plank"
			end
			if isBroken and sounds then
				brokeAt = os.clock()
				Effects.burst(marker.Position, WOOD[1], 24, 20, 0.8)
				Sounds.play("BarricadeBreak", marker.Position)
			else
				-- Already down when it streamed in (or stood back up): no fall to watch.
				brokeAt = if isBroken then -math.huge else brokeAt
				for part, standing in palisade do
					part.CFrame = if isBroken then fallen[part] else standing
				end
			end
		end
	end
	show(false)
	local changed = {
		model:GetAttributeChangedSignal(ATTR.CheckpointHp):Connect(function()
			show(true)
		end),
		model:GetAttributeChangedSignal(ATTR.CheckpointBroken):Connect(function()
			show(true)
		end),
	}

	local render = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local fall = (now - brokeAt) / FALL_TIME
		if broken and fall <= 1.2 then
			-- Eased in, like a toppling wall.
			local alpha = math.clamp(fall, 0, 1) ^ 2
			for part, standing in palisade do
				part.CFrame = standing:Lerp(fallen[part], alpha)
			end
		elseif not broken then
			local shake = 1 - math.clamp((now - hitAt) / SHAKE_TIME, 0, 1)
			if shake > 0 or now - hitAt < SHAKE_TIME + 0.1 then
				local offset = CFrame.new(math.sin(now * 90) * SHAKE * shake, 0, 0)
				for part, standing in palisade do
					part.CFrame = standing * offset
				end
			end
		end
	end)

	return function()
		for _, connection in changed do
			connection:Disconnect()
		end
		render:Disconnect()
		folder:Destroy()
		gui:Destroy()
	end
end
