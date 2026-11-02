--!strict
-- Attack input and local feedback for the equipped weapon, plus the HP bar, respawn countdown and the
-- cursor key hint (CameraController.cursorHint), all hidden once the match ends.
-- Left mouse attacks (not while placing a defense) where the character faces, pitched toward the crosshair:
-- a tap is one attack (buffered if the last one isn't done), holding repeats at the form's interval, releasing
-- starts no new one (WeaponRules.wantsAttack). On touch screens the Attack pad does the same; dragging on it
-- turns the camera. The client only sends the aim direction (RequestAttack); WeaponService runs the strikes
-- and finds the hits. Tracers (from the barrel), swing flashes, sounds and camera recoil per strike are this
-- client's own guess at the result.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local BuildController = require(script.Parent.BuildController)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local CameraController = require(script.Parent.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local Effects = require(script.Parent.Parent.Effects)
local EnemyLook = require(script.Parent.Parent.EnemyLook)
local Sounds = require(script.Parent.Parent.Sounds)
local TouchControls = require(script.Parent.TouchControls)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponAnimator = require(script.Parent.WeaponAnimator)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local COLOR = Ui.COLOR
local FLASH_TIME = 0.12

local WeaponController = {}

local effects = Instance.new("Folder")
effects.Name = "WeaponEffects"

local function makeEffect(size: Vector3, cframe: CFrame, color: Color3, shape: Enum.PartType): Part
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
	return part
end

-- A neon part that fades out over FLASH_TIME seconds, then goes away.
local function flash(size: Vector3, cframe: CFrame, color: Color3, shape: Enum.PartType)
	local part = makeEffect(size, cframe, color, shape)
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

-- The end of a character's blaster barrel nearest along `aim`, or nil without one.
local function muzzle(character: Model, aim: Vector3): Vector3?
	local tool = character:FindFirstChildOfClass("Tool")
	local barrel = tool and tool:FindFirstChild("Barrel")
	if not barrel or not barrel:IsA("BasePart") then
		return nil
	end
	local half = barrel.CFrame.LookVector * barrel.Size.Z / 2
	return if half:Dot(aim) >= 0 then barrel.Position + half else barrel.Position - half
end

-- Where a screen ray first meets an enemy or the arena, up to `range` studs from the camera.
local function aimPoint(ray: Ray, character: Model, range: number): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	-- Shots pass solid Barricades (WeaponService too).
	local ignore: { Instance } = { character, effects }
	local defenses = workspace:FindFirstChild(BuildRules.DEFENSES_FOLDER)
	if defenses then
		table.insert(ignore, defenses)
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	local direction = ray.Direction.Unit
	local result = workspace:Raycast(ray.Origin, direction * range, params)
	local nearest = if result then result.Distance else range
	-- Enemy visuals ignore queries, so test their bodies directly.
	local visuals = workspace:FindFirstChild("EnemyVisuals")
	if visuals then
		for _, model in visuals:GetChildren() do
			local body = if model:IsA("Model") then model.PrimaryPart else nil
			local radius = model:GetAttribute(EnemyLook.RADIUS_ATTR)
			if body and typeof(radius) == "number" then
				local distance = WeaponRules.raySphere(ray.Origin, direction, body.Position, radius)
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
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	-- The weapon lives in the hand; there is no backpack to switch it.
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false)
	effects.Parent = workspace

	-- The crosshair sits at the true middle of the screen, where the aim ray goes, so not in the safe area.
	local crosshairGui = Instance.new("ScreenGui")
	crosshairGui.Name = "Crosshair"
	crosshairGui.ResetOnSpawn = false
	crosshairGui.ScreenInsets = Enum.ScreenInsets.None
	local crosshair = Instance.new("Frame")
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(8, 8)
	crosshair.BackgroundColor3 = COLOR.Cream
	crosshair.Visible = false
	crosshair.Parent = crosshairGui
	local crosshairCorner = Instance.new("UICorner")
	crosshairCorner.CornerRadius = UDim.new(1, 0)
	crosshairCorner.Parent = crosshair
	local crosshairStroke = Instance.new("UIStroke")
	crosshairStroke.Color = COLOR.Ink
	crosshairStroke.Thickness = 1.5
	crosshairStroke.Parent = crosshair
	crosshairGui.Parent = player:WaitForChild("PlayerGui")

	-- Bottom middle, between the corners touch controls use: HP bar, cursor hint above it.
	local gui = Ui.screen("WeaponHud")
	local bars = Instance.new("Frame")
	bars.Name = "Bars"
	bars.AnchorPoint = Vector2.new(0.5, 1)
	bars.Position = UDim2.new(0.5, 0, 1, -Ui.MARGIN)
	bars.Size = UDim2.fromOffset(280, 56)
	bars.BackgroundTransparency = 1
	bars.Parent = gui
	Ui.scaled(bars)
	local bar, fill, barLabel = Ui.bar(bars, "Health")
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.fromScale(0.5, 1)
	bar.Size = UDim2.fromOffset(280, 30)
	fill.BackgroundColor3 = COLOR.Health

	-- Above the HP bar: how to free or relock the cursor.
	local cursorHint = Ui.label(bars, "CursorHint")
	cursorHint.AnchorPoint = Vector2.new(0.5, 1)
	cursorHint.Position = UDim2.new(0.5, 0, 1, -36)
	cursorHint.Size = UDim2.fromOffset(220, 20)
	cursorHint.TextScaled = false
	cursorHint.TextSize = 16
	cursorHint.TextTransparency = 0.2

	gui.Parent = player:WaitForChild("PlayerGui")

	local attackPad = TouchControls.addPad("Attack", "Main")
	attackPad.label.Text = "ATTACK"

	local held = false
	local tappedAt: number? = nil
	local nextAttackAt = 0
	local diedAt: number? = nil

	UserInputService.InputBegan:Connect(function(input, processed)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			and not processed
			and not BuildController.isPlacing()
		then
			held, tappedAt = true, os.clock()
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

	-- The unit aim from the shoulders, forward and pitched toward what is under the crosshair
	-- (WeaponRules.forwardAim), level when `level`, and the first thing that aim meets within `range`.
	-- CameraController keeps the character facing the camera.
	local function takeAim(character: Model, root: BasePart, range: number, level: boolean): (Vector3, Vector3)
		local camera = workspace.CurrentCamera
		local center = camera.ViewportSize / 2
		local ray = camera:ViewportPointToRay(center.X, center.Y)
		local origin = WeaponRules.aimOrigin(root.Position)
		local target = aimPoint(ray, character, range + (camera.CFrame.Position - origin).Magnitude)
		local aim = WeaponRules.forwardAim(root.CFrame.LookVector, target - origin)
		if level then
			local flat = Vector3.new(aim.X, 0, aim.Z)
			aim = if flat.Magnitude > 1e-3 then flat.Unit else root.CFrame.LookVector
		end
		return aim, aimPoint(Ray.new(origin, aim), character, range)
	end

	-- Returns seconds until the next attack may start.
	local function fire(character: Model, root: BasePart, weapon: Types.WeaponId, stats: Types.WeaponStats): number
		local ray = WeaponRules.aims(stats)
		local aim, target = takeAim(character, root, stats.range, not ray)
		requestAttack:FireServer(aim)
		local origin = WeaponRules.aimOrigin(root.Position)
		local flat = Vector3.new(aim.X, 0, aim.Z)
		local threads = PerkRules.activeThreads(PerkRules.decodeSet(player:GetAttribute(PerkRules.ATTR.Perks)), weapon)
		local link = PerkRules.weaponLink(WeaponRules.link(stats, WeaponAnimator.attacked(stats.interval)), threads)
		if stats.startSound then
			Sounds.play(stats.startSound, root.Position)
		end
		-- Each strike as it lands: a tracer from the barrel, or a kick and a flat disc one range across.
		local function strike()
			CameraController.kick(stats.recoil)
			if ray then
				local start = muzzle(character, aim) or origin + aim * 1.5
				local length = math.min((target - start).Magnitude, stats.range)
				local direction = (target - start).Unit
				Effects.burst(start, stats.color, 3, 10, 0.4)
				Sounds.play(stats.strikeSound, start)
				flash(
					Vector3.new(0.25, 0.25, length),
					CFrame.lookAt(start, start + direction) * CFrame.new(0, 0, -length / 2),
					stats.color,
					Enum.PartType.Block
				)
			else
				local at = root.Position
				local center = Vector3.new(at.X, at.Y - 2.5, at.Z) + flat.Unit * link.range / 2
				Sounds.play(stats.strikeSound, at + flat.Unit * link.range / 2)
				flash(
					Vector3.new(0.2, link.range, link.range),
					CFrame.new(center) * CFrame.Angles(0, 0, math.pi / 2),
					stats.color,
					Enum.PartType.Cylinder
				)
			end
		end
		for _, step in link.strikes do
			if step.at > 0 then
				task.delay(step.at, strike)
			else
				strike()
			end
		end
		return link.interval
	end

	RunService.RenderStepped:Connect(function()
		local phase = state:GetAttribute(MatchRules.ATTR.Phase)
		gui.Enabled = phase ~= "Ended" and phase ~= "BuyIn"
		crosshairGui.Enabled = gui.Enabled
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local weapon = WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon))
		local stats = if weapon then Config.WEAPONS[weapon] else nil
		local alive = character ~= nil and humanoid ~= nil and humanoid.Health > 0
		local fighting = phase == "Build" or phase == "Combat"
		attackPad.label.Visible = fighting and not BuildController.isPlacing()
		-- Attacks and placing both aim at screen center, so show it whenever alive.
		crosshair.Visible = CameraController.isMouseLocked() or alive
		local hint = CameraController.cursorHint()
		cursorHint.Visible = hint ~= nil and not Ui.touchOnly()
		cursorHint.Text = hint or ""

		if humanoid and alive then
			fill.Size = UDim2.fromScale(math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1), 1)
			barLabel.Text =
				`{math.ceil(humanoid.Health)}/{humanoid.MaxHealth} · {if stats then stats.displayName else ""}`
		else
			fill.Size = UDim2.fromScale(0, 1)
			local left = if diedAt then Config.PLAYER_RESPAWN_TIME - (os.clock() - diedAt) else 0
			barLabel.Text = `Respawning in {math.max(0, math.ceil(left))}`
		end

		local padUsable = attackPad.label.Visible
		if attackPad.pressed and padUsable then
			tappedAt = os.clock()
		end
		attackPad.pressed = false
		local clock = os.clock()
		local wantsAttack =
			WeaponRules.wantsAttack(held or (attackPad.held and padUsable), tappedAt, clock, nextAttackAt)
		if clock >= nextAttackAt then
			-- Used now, or too early to count.
			tappedAt = nil
		end
		if wantsAttack and alive and weapon and stats and character and root and root:IsA("BasePart") then
			BuildController.noteAttack()
			nextAttackAt = clock + fire(character, root, weapon, stats)
		end
	end)
end

return WeaponController
