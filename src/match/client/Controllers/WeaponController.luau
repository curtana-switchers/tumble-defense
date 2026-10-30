--!strict
-- Attack input and local feedback for the equipped weapon, plus the HP bar and respawn countdown.
-- Left mouse attacks (held for automatic weapons) toward the mouse, or the crosshair while aiming. The
-- client only sends the aim direction (RequestAttack); WeaponService finds the hits. Tracers and swing
-- flashes are this client's own guess at the result.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local CameraController = require(script.Parent.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local FONT = Enum.Font.FredokaOne
local FLASH_TIME = 0.12

local WeaponController = {}

local effects = Instance.new("Folder")
effects.Name = "WeaponEffects"

local function makeLabel(parent: Instance, text: string): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = FONT
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	label.Text = text
	label.Parent = parent
	return label
end

-- A neon part that fades out, then goes away.
local function flash(size: Vector3, cframe: CFrame, color: Color3, shape: Enum.PartType)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.Neon
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Transparency = 0.3
	part.Parent = effects
	local started = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local alpha = (os.clock() - started) / FLASH_TIME
		if alpha >= 1 then
			connection:Disconnect()
			part:Destroy()
		else
			part.Transparency = 0.3 + 0.7 * alpha
		end
	end)
end

-- Where a screen ray first meets an enemy or the arena, up to `range` studs from the camera.
local function aimPoint(ray: Ray, character: Model, range: number): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, effects }
	params.RespectCanCollide = true
	local direction = ray.Direction.Unit
	local result = workspace:Raycast(ray.Origin, direction * range, params)
	local nearest = if result then result.Distance else range
	-- Enemy visuals ignore queries, so test their bodies directly.
	local visuals = workspace:FindFirstChild("EnemyVisuals")
	if visuals then
		for _, model in visuals:GetChildren() do
			local body = if model:IsA("Model") then model.PrimaryPart else nil
			if body then
				local distance = WeaponRules.raySphere(ray.Origin, direction, body.Position, body.Size.X / 2)
				if distance and distance < nearest then
					nearest = distance
				end
			end
		end
	end
	return ray.Origin + direction * nearest
end

function WeaponController.start()
	local player = Players.LocalPlayer
	local requestAttack = Remotes.get("RequestAttack")
	-- The weapon lives in the hand; there is no backpack to switch it.
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false)
	effects.Parent = workspace

	local gui = Instance.new("ScreenGui")
	gui.Name = "WeaponHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true

	local crosshair = Instance.new("Frame")
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(8, 8)
	crosshair.BackgroundColor3 = Color3.new(1, 1, 1)
	crosshair.Visible = false
	crosshair.Parent = gui
	local crosshairCorner = Instance.new("UICorner")
	crosshairCorner.CornerRadius = UDim.new(1, 0)
	crosshairCorner.Parent = crosshair
	local crosshairStroke = Instance.new("UIStroke")
	crosshairStroke.Thickness = 1.5
	crosshairStroke.Parent = crosshair

	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -24)
	bar.Size = UDim2.fromOffset(280, 30)
	bar.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
	bar.BackgroundTransparency = 0.3
	bar.Parent = gui
	Instance.new("UICorner").Parent = bar
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(110, 220, 120)
	fill.Parent = bar
	Instance.new("UICorner").Parent = fill
	local barLabel = makeLabel(bar, "")
	barLabel.ZIndex = 2

	gui.Parent = player:WaitForChild("PlayerGui")

	local held = false
	local pressed = false
	local nextAttackAt = 0
	local diedAt: number? = nil

	UserInputService.InputBegan:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and not processed then
			held, pressed = true, true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			held = false
		end
	end)

	local function onCharacter(character: Model)
		diedAt = nil
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.Died:Connect(function()
			diedAt = os.clock()
		end)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end

	local function fire(character: Model, root: BasePart, stats: Types.WeaponStats)
		local camera = workspace.CurrentCamera
		local screen = if CameraController.isAiming()
			then camera.ViewportSize / 2
			else UserInputService:GetMouseLocation()
		local ray = camera:ViewportPointToRay(screen.X, screen.Y)
		local origin = WeaponRules.aimOrigin(root.Position)
		local target = aimPoint(ray, character, stats.range + (camera.CFrame.Position - origin).Magnitude)
		local aim = target - origin
		if stats.kind == "Melee" then
			aim = Vector3.new(aim.X, 0, aim.Z)
		end
		if aim.Magnitude < 1e-3 then
			aim = root.CFrame.LookVector
		end
		aim = aim.Unit
		requestAttack:FireServer(aim)

		local flat = Vector3.new(aim.X, 0, aim.Z)
		if not CameraController.isAiming() and flat.Magnitude > 1e-3 then
			root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
		end
		if stats.kind == "Ranged" then
			local length = math.min((target - origin).Magnitude, stats.range)
			local start = origin + aim * 1.5
			flash(
				Vector3.new(0.25, 0.25, length),
				CFrame.lookAt(start, start + aim) * CFrame.new(0, 0, -length / 2),
				stats.color,
				Enum.PartType.Block
			)
		else
			-- A flat disc where the swing lands, one range across.
			local center = Vector3.new(origin.X, root.Position.Y - 2.5, origin.Z) + flat.Unit * stats.range / 2
			flash(
				Vector3.new(0.2, stats.range, stats.range),
				CFrame.new(center) * CFrame.Angles(0, 0, math.pi / 2),
				stats.color,
				Enum.PartType.Cylinder
			)
		end
	end

	RunService.RenderStepped:Connect(function()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local weapon = WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon))
		local stats = if weapon then Config.WEAPONS[weapon] else nil
		local alive = character ~= nil and humanoid ~= nil and humanoid.Health > 0
		crosshair.Visible = CameraController.isAiming()

		if humanoid and alive then
			fill.Size = UDim2.fromScale(math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1), 1)
			barLabel.Text =
				`{math.ceil(humanoid.Health)}/{humanoid.MaxHealth} · {if stats then stats.displayName else ""}`
		else
			fill.Size = UDim2.fromScale(0, 1)
			local left = if diedAt then Config.PLAYER_RESPAWN_TIME - (os.clock() - diedAt) else 0
			barLabel.Text = `Respawning in {math.max(0, math.ceil(left))}`
		end

		local wantsAttack = pressed or (held and stats ~= nil and stats.automatic)
		pressed = false
		if
			wantsAttack
			and alive
			and stats
			and character
			and root
			and root:IsA("BasePart")
			and os.clock() >= nextAttackAt
		then
			nextAttackAt = os.clock() + stats.cooldown
			fire(character, root, stats)
		end
	end)
end

return WeaponController
