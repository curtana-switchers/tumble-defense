--!strict
-- Draws a sub-core (SubCoreService) over its pedestal (the marker's top): a violet crystal like the Core's, floating
-- low on a corner over its middle at enemy height, slowly turning and bobbing, lighting the ground round it. An HP bar
-- floats over it while it stands; each hit flashes it white with a thud and sparks; at 0 (SubCoreFallen) it shatters
-- with a crash and its shards lie dark on the pedestal for the rest of the run (a buy-in that puts it back makes it whole again). Reads
-- MatchRules.ATTR SubCoreHp, SubCoreMaxHp and SubCoreFallen on the Model. Local to this client.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Effects = require(ReplicatedStorage.Shared.Effects)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = MatchRules.ATTR

local CRYSTAL = Color3.fromRGB(176, 110, 255)
local DAMAGED = Color3.fromRGB(70, 30, 90)
local DARK = Color3.fromRGB(46, 40, 52)
local FLASH = Color3.new(1, 1, 1)
local SIZE = 3
-- Gap from the pedestal's top to the crystal's lowest corner at the low point of the bob (over its cap).
local FLOAT_GAP = 0.6
-- A pedestal's cap (map dressing) on its top: the shards lie on that.
local CAP = 0.3
local BOB_HEIGHT = 0.6
local BOB_PERIOD = 3.2
local SPIN_SPEED = math.rad(30)
-- Turns the cube so one body diagonal points straight up (as the Core).
local TILT = CFrame.Angles(0, 0, math.atan(1 / math.sqrt(2))) * CFrame.Angles(-math.pi / 4, 0, 0)
local LIGHT_RANGE = 22
local LIGHT_BRIGHTNESS = 1.6
local HIT_TIME = 0.25
local MARKER_WAIT = 5
local HP_BAR_SIZE = UDim2.fromOffset(160, 14)
local HP_COLOR = Color3.fromRGB(176, 110, 255)
local HP_LOW_COLOR = Color3.fromRGB(240, 90, 60)
-- The fallen crystal's shards on the pedestal: how many, their size range and how far they scatter (inside its cap).
local SHARDS = 7
local SHARD_MIN, SHARD_MAX = 0.5, 1.1
local SHARD_SCATTER = 2.6

local function makePart(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Neon
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

return function(instance: Instance): Types.Cleanup
	if not instance:IsA("Model") then
		return function() end
	end
	local model = instance :: Model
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
	local roof = marker.Position + Vector3.new(0, marker.Size.Y / 2, 0)
	-- The tilted cube's half height (a corner up).
	local halfHeight = SIZE * math.sqrt(3) / 2
	local rest = roof + Vector3.new(0, FLOAT_GAP + halfHeight, 0)

	local crystal = makePart("Crystal", Vector3.new(SIZE, SIZE, SIZE), CRYSTAL, folder)
	local light = Instance.new("PointLight")
	light.Color = CRYSTAL
	light.Range = LIGHT_RANGE
	light.Brightness = LIGHT_BRIGHTNESS
	light.Shadows = false
	light.Parent = crystal

	-- The shards it leaves, scattered on the roof, each a little turned and at its own height so none share a plane.
	local shards: { Part } = {}
	local random = Random.new(#model.Name)
	for i = 1, SHARDS do
		local size = random:NextNumber(SHARD_MIN, SHARD_MAX)
		local shard = makePart("Shard", Vector3.new(size, size * 0.6, size), DARK, folder)
		shard.Material = Enum.Material.Glass
		local x, z = random:NextNumber(-SHARD_SCATTER, SHARD_SCATTER), random:NextNumber(-SHARD_SCATTER, SHARD_SCATTER)
		shard.CFrame = CFrame.new(roof + Vector3.new(x, CAP + size * 0.3 + 0.02 * i, z))
			* CFrame.Angles(random:NextNumber(-0.3, 0.3), random:NextNumber(0, math.pi), random:NextNumber(-0.3, 0.3))
		shard.Transparency = 1
		table.insert(shards, shard)
	end
	folder.Parent = model

	local gui = Instance.new("BillboardGui")
	gui.Name = "HpBar"
	gui.Size = HP_BAR_SIZE
	gui.StudsOffsetWorldSpace = Vector3.new(0, marker.Size.Y / 2 + FLOAT_GAP + 2 * halfHeight + 2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 200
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

	local shownHp = model:GetAttribute(ATTR.SubCoreHp) :: number? or 0
	local fallen = false
	local share = 1
	local hitAt = -math.huge
	local function show(sounds: boolean)
		local hp = model:GetAttribute(ATTR.SubCoreHp) :: number? or 0
		local maxHp = math.max(model:GetAttribute(ATTR.SubCoreMaxHp) :: number? or 1, 1)
		local isFallen = model:GetAttribute(ATTR.SubCoreFallen) == true
		share = math.clamp(hp / maxHp, 0, 1)
		gui.Enabled = not isFallen
		fill.Size = UDim2.fromScale(share, 1)
		fill.BackgroundColor3 = HP_LOW_COLOR:Lerp(HP_COLOR, share)
		if hp < shownHp and not isFallen and sounds then
			hitAt = os.clock()
			Effects.burst(crystal.Position, CRYSTAL, 4, 10, 0.4)
			Sounds.playSpaced("CoreHit", 0.3, crystal.Position)
		end
		shownHp = hp
		if isFallen ~= fallen then
			fallen = isFallen
			crystal.Transparency = if isFallen then 1 else 0
			light.Enabled = not isFallen
			for _, shard in shards do
				shard.Transparency = if isFallen then 0 else 1
			end
			if isFallen and sounds then
				Effects.burst(rest, CRYSTAL, 30, 26, 1)
				Sounds.play("BarricadeBreak", rest)
			end
		end
	end
	show(false)
	local changed = {
		model:GetAttributeChangedSignal(ATTR.SubCoreHp):Connect(function()
			show(true)
		end),
		model:GetAttributeChangedSignal(ATTR.SubCoreFallen):Connect(function()
			show(true)
		end),
	}

	local render = RunService.RenderStepped:Connect(function()
		if fallen then
			return
		end
		local now = os.clock()
		local bob = (math.sin(now * 2 * math.pi / BOB_PERIOD) + 1) / 2 * BOB_HEIGHT
		crystal.CFrame = CFrame.new(rest + Vector3.new(0, bob, 0)) * CFrame.Angles(0, now * SPIN_SPEED, 0) * TILT
		local hit = 1 - math.clamp((now - hitAt) / HIT_TIME, 0, 1)
		local color = DAMAGED:Lerp(CRYSTAL, share)
		crystal.Color = color:Lerp(FLASH, hit)
		light.Color = color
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
