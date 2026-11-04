--!strict
-- A shop stall, built on this client from Parts inside its ShopStall marker (the marker's front, -Z, faces the
-- players; its size is the stall's). A metal roller shutter covers the counter: it rolls up when a build phase
-- starts and slams down when it ends, with a clang and a couple of bounces. While it is open, the prompt (E)
-- opens the shop (ShopMenu); it hides while the menu is open. Reads Phase from MatchState (MatchRules.ATTR).
-- A gnome Shopkeeper tinkers behind the counter and reacts to the local player's shop events; he ducks while the
-- shutter is down and, like enemies, is posed only on screen (less often far away). Walls and the counter stand on
-- the floor rather than in it, so no faces are coplanar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local ShopMenu = require(script.Parent.Parent.Controllers.ShopMenu)
local Shopkeeper = require(script.Parent.Parent.Shopkeeper)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)

local WOOD_COLOR = Color3.fromRGB(165, 115, 65)
local DARK_WOOD_COLOR = Color3.fromRGB(110, 75, 45)
local METAL_COLOR = Color3.fromRGB(150, 155, 165)
local AWNING_COLORS = { Color3.fromRGB(220, 60, 60), Color3.fromRGB(245, 240, 230) }
local SIGN_TEXT_COLOR = Color3.fromRGB(255, 220, 90)
local AWNING_STRIPES = 6
local AWNING_TILT = math.rad(20)
-- Studs: the floor's thickness, the wall height, the counter's top, the shutter's thickness and its height rolled
-- up.
local FLOOR = 0.4
local WALL_HEIGHT = 9
local COUNTER_TOP = 3.7
local SHUTTER_THICKNESS = 0.25
local SHUTTER_ROLLED = 0.2
local PROMPT_DISTANCE = 10
-- Seconds: rolling up, falling shut, and the first bounce (the second is BOUNCE_SHRINK as long and high).
local LIFT_TIME = 1.2
local SLAM_TIME = 0.22
local BOUNCE_TIME = 0.22
-- Share of the opening the first bounce lifts it.
local BOUNCE_HEIGHT = 0.12
local BOUNCE_SHRINK = 0.5
-- Where the shopkeeper's gizmo stands on the counter (studs from the stall's center line, + toward the back
-- edge), how open the shutter is before he stands up, and his size for view checks.
local KEEPER_X = -0.6
local KEEPER_Z = 1.4
local KEEPER_UP = 0.6
local KEEPER_RADIUS = 2.5

local REACTIONS: { [ShopMenu.ShopEvent]: Shopkeeper.Reaction } =
	{ Open = "Wave", Buy = "Cheer", Reroll = "Shrug", Refused = "Shake" }

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- How open the shutter is (0 shut, 1 rolled up) `t` seconds into slamming down from `from`, and whether it is done.
local function slamOpenness(from: number, t: number): (number, boolean)
	if t < SLAM_TIME then
		return from * (1 - (t / SLAM_TIME) ^ 2), false
	end
	local b = t - SLAM_TIME
	if b < BOUNCE_TIME then
		return BOUNCE_HEIGHT * math.sin(math.pi * b / BOUNCE_TIME), false
	end
	b -= BOUNCE_TIME
	local second = BOUNCE_TIME * BOUNCE_SHRINK
	if b < second then
		return BOUNCE_HEIGHT * BOUNCE_SHRINK * math.sin(math.pi * b / second), false
	end
	return 0, true
end

-- True when a body of `radius` around `center` may be in view (the same test as Components/Enemy).
local function inView(camera: Camera, center: Vector3, radius: number): boolean
	local point = camera:WorldToViewportPoint(center)
	if point.Z < -radius * 2 then
		return false
	end
	local size = camera.ViewportSize
	local scale = size.Y / (2 * math.tan(math.rad(camera.FieldOfView) / 2) * math.max(point.Z, 1))
	local margin = radius * 2 * scale
	return point.X > -margin and point.X < size.X + margin and point.Y > -margin and point.Y < size.Y + margin
end

return function(instance: Instance): Types.Cleanup
	if not instance:IsA("BasePart") then
		warn(`[ShopStall] {instance:GetFullName()} is not a part`)
		return function() end
	end
	local marker = instance
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local width, depth = marker.Size.X, marker.Size.Z
	local base = marker.CFrame * CFrame.new(0, -marker.Size.Y / 2, 0)
	local front = -depth / 2

	local model = Instance.new("Model")
	model.Name = "Stall"
	makePart(
		model,
		"Floor",
		Vector3.new(width, FLOOR, depth),
		base * CFrame.new(0, FLOOR / 2, 0),
		DARK_WOOD_COLOR,
		Enum.Material.WoodPlanks
	)
	local counter = makePart(
		model,
		"Counter",
		Vector3.new(width - 2, COUNTER_TOP - 0.3 - FLOOR, 1.6),
		base * CFrame.new(0, (COUNTER_TOP - 0.3 + FLOOR) / 2, front + 0.8),
		WOOD_COLOR,
		Enum.Material.WoodPlanks
	)
	makePart(
		model,
		"CounterTop",
		Vector3.new(width - 1.6, 0.3, 2),
		base * CFrame.new(0, COUNTER_TOP - 0.15, front + 0.8),
		DARK_WOOD_COLOR,
		Enum.Material.Wood
	)
	for _, side in { -1, 1 } do
		makePart(
			model,
			"Side",
			Vector3.new(1, WALL_HEIGHT - FLOOR, depth),
			base * CFrame.new(side * (width / 2 - 0.5), (WALL_HEIGHT + FLOOR) / 2, 0),
			DARK_WOOD_COLOR,
			Enum.Material.Wood
		)
	end
	makePart(
		model,
		"Back",
		Vector3.new(width - 2, WALL_HEIGHT - FLOOR, 0.6),
		base * CFrame.new(0, (WALL_HEIGHT + FLOOR) / 2, depth / 2 - 0.3),
		WOOD_COLOR,
		Enum.Material.WoodPlanks
	)
	makePart(
		model,
		"Roof",
		Vector3.new(width + 1, 0.6, depth + 1),
		base * CFrame.new(0, WALL_HEIGHT + 0.3, 0),
		DARK_WOOD_COLOR,
		Enum.Material.Wood
	)
	-- A little narrower than the roof, so its ends aren't flush with the roof's.
	local stripe = (width + 0.9) / AWNING_STRIPES
	for index = 1, AWNING_STRIPES do
		makePart(
			model,
			"Awning",
			Vector3.new(stripe, 0.25, 2.6),
			base
				* CFrame.new(-(width + 0.9) / 2 + (index - 0.5) * stripe, WALL_HEIGHT - 0.2, front - 1)
				* CFrame.Angles(-AWNING_TILT, 0, 0),
			AWNING_COLORS[(index - 1) % #AWNING_COLORS + 1],
			Enum.Material.Fabric
		)
	end
	local housingBottom = WALL_HEIGHT - 1
	makePart(
		model,
		"ShutterBox",
		Vector3.new(width - 2, 1, 1),
		base * CFrame.new(0, housingBottom + 0.5, front + 0.5),
		METAL_COLOR,
		Enum.Material.Metal
	)
	local sign = makePart(
		model,
		"Sign",
		Vector3.new(width * 0.6, 1.8, 0.3),
		base * CFrame.new(0, WALL_HEIGHT + 1.5, front + 0.3),
		DARK_WOOD_COLOR,
		Enum.Material.Wood
	)
	-- PixelsPerStud only applies in that sizing mode; the default stretches a fixed 800x600 canvas over the face.
	local signGui = Instance.new("SurfaceGui")
	signGui.Face = Enum.NormalId.Front
	signGui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	signGui.PixelsPerStud = 40
	signGui.Parent = sign
	local signPadding = Instance.new("UIPadding")
	signPadding.PaddingTop = UDim.new(0.12, 0)
	signPadding.PaddingBottom = UDim.new(0.08, 0)
	signPadding.Parent = signGui
	local signText = Instance.new("TextLabel")
	signText.BackgroundTransparency = 1
	signText.Size = UDim2.fromScale(1, 1)
	signText.Font = Enum.Font.FredokaOne
	signText.TextScaled = true
	signText.TextColor3 = SIGN_TEXT_COLOR
	signText.TextStrokeTransparency = 0.3
	signText.Text = "SHOP"
	signText.Parent = signGui
	for index, offset in { -1.2, -0.6 } do
		local coins = makePart(
			model,
			"Coins",
			Vector3.new(0.2 * index + 0.3, 0.9, 0.9),
			base
				* CFrame.new(width / 2 - 2 + offset * 1.5, COUNTER_TOP + 0.15 * index, front + 1.1)
				* CFrame.Angles(0, 0, math.pi / 2),
			SIGN_TEXT_COLOR,
			Enum.Material.Metal
		)
		coins.Shape = Enum.PartType.Cylinder
	end

	local shutterWidth = width - 2.2
	local shutterZ = front + 0.4
	local shutterSpan = housingBottom - COUNTER_TOP
	local shutter = makePart(
		model,
		"Shutter",
		Vector3.new(shutterWidth, shutterSpan, SHUTTER_THICKNESS),
		base * CFrame.new(0, COUNTER_TOP + shutterSpan / 2, shutterZ),
		METAL_COLOR,
		Enum.Material.DiamondPlate
	)
	shutter.CanCollide = false
	shutter.CanQuery = false
	shutter.CanTouch = false
	model.Parent = marker
	local keeper =
		Shopkeeper.new(model, base * CFrame.new(KEEPER_X, COUNTER_TOP, front + KEEPER_Z), COUNTER_TOP - FLOOR)
	local unlisted = ShopMenu.addStall(marker)
	local reacted = ShopMenu.onEvent(function(at, event)
		if at == marker then
			keeper.react(REACTIONS[event])
		end
	end)
	-- Seconds of shopkeeper animation not yet posed.
	local pending = 0

	-- 0 = shut, 1 = rolled up.
	local function setOpenness(openness: number)
		local height = SHUTTER_ROLLED + (shutterSpan - SHUTTER_ROLLED) * (1 - openness)
		shutter.Size = Vector3.new(shutterWidth, height, SHUTTER_THICKNESS)
		shutter.CFrame = base * CFrame.new(0, housingBottom - height / 2, shutterZ)
	end

	local function isOpenPhase(): boolean
		return state:GetAttribute(MatchRules.ATTR.Phase) == "Build"
	end

	local openness = if isOpenPhase() then 1 else 0
	setOpenness(openness)
	local moving: "Lift" | "Slam" | nil = nil
	local movedAt = 0
	local movedFrom = openness
	local clanged = false

	local phaseChanged = state:GetAttributeChangedSignal(MatchRules.ATTR.Phase):Connect(function()
		local open = isOpenPhase()
		if open and openness < 1 then
			moving = "Lift"
			Sounds.play("ShutterLift", shutter.Position)
		elseif not open and (openness > 0 or moving == "Lift") then
			moving = "Slam"
			clanged = false
		else
			return
		end
		movedAt = os.clock()
		movedFrom = openness
	end)

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Shop"
	prompt.ObjectText = "Shop stall"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = counter
	local triggered = prompt.Triggered:Connect(function()
		ShopMenu.open(marker, "Offers")
	end)

	local heartbeat = RunService.Heartbeat:Connect(function(dt)
		local usable = isOpenPhase() and player:GetAttribute(MatchRules.ATTR.InMatch) == true and not ShopMenu.isOpen()
		if prompt.Enabled ~= usable then
			prompt.Enabled = usable
		end

		local camera = workspace.CurrentCamera
		local center = keeper.center()
		pending += dt
		if not inView(camera, center, KEEPER_RADIUS) then
			pending = 0
		elseif
			pending >= Config.ENEMY_FAR_ANIM_INTERVAL
			or (center - camera.CFrame.Position).Magnitude < Config.ENEMY_FAR_ANIM_DISTANCE
		then
			keeper.step(pending, isOpenPhase() and openness >= KEEPER_UP)
			pending = 0
		end

		if not moving then
			return
		end
		local t = os.clock() - movedAt
		local done = false
		if moving == "Lift" then
			local alpha = math.min(t / LIFT_TIME, 1)
			openness = movedFrom + (1 - movedFrom) * (1 - (1 - alpha) ^ 2)
			done = alpha >= 1
		else
			openness, done = slamOpenness(movedFrom, t)
			if not clanged and t >= SLAM_TIME then
				clanged = true
				Sounds.play("ShutterClang", shutter.Position)
			end
		end
		setOpenness(openness)
		if done then
			moving = nil
		end
	end)

	return function()
		phaseChanged:Disconnect()
		triggered:Disconnect()
		reacted()
		unlisted()
		heartbeat:Disconnect()
		prompt:Destroy()
		model:Destroy()
	end
end
