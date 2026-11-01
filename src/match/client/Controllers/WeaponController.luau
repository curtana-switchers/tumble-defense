--!strict
-- Attack input and local feedback for the equipped weapon, plus the HP bar, respawn countdown and the
-- cursor key hint (CameraController.cursorHint), all hidden once the match ends.
-- Left mouse attacks (held for automatic weapons, not while placing a defense) where the character faces,
-- pitched toward the crosshair; E uses the special the same way (unless a prompt on E shows, like the shop's).
-- On touch screens the Attack pad and Special button (TouchControls) do the same; dragging on the pad turns the
-- camera. The client only sends the aim direction (RequestAttack, RequestSpecial);
-- WeaponService finds the hits. Tracers (from the barrel), swing flashes and camera recoil are this client's
-- own guess at the result.
-- Specials are shown for every player from the server's WeaponRules.ATTR.SpecialAt/SpecialTarget.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local BuildController = require(script.Parent.BuildController)
local CameraController = require(script.Parent.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local Effects = require(script.Parent.Parent.Effects)
local EnemyLook = require(script.Parent.Parent.EnemyLook)
local Sounds = require(script.Parent.Parent.Sounds)
local TouchControls = require(script.Parent.TouchControls)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponAnimator = require(script.Parent.WeaponAnimator)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local COLOR = Ui.COLOR
local FLASH_TIME = 0.12
local BLAST_TIME = 0.35
local SPECIAL_KEY = Enum.KeyCode.E
-- How long a sent special blocks resending while the server's answer is on its way, in seconds.
local SPECIAL_PENDING = 0.5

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

-- A neon part that fades out over `duration` seconds (default FLASH_TIME), then goes away. With `grow`, it
-- starts at `grow` times its size and swells to full size as it fades.
local function flash(
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	shape: Enum.PartType,
	duration: number?,
	grow: number?
)
	local part = makeEffect(size, cframe, color, shape)
	local time = duration or FLASH_TIME
	local started = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local alpha = (os.clock() - started) / time
		if alpha >= 1 then
			connection:Disconnect()
			part:Destroy()
		else
			part.Transparency = 0.3 + 0.7 * alpha
			if grow then
				part.Size = size * (grow + (1 - grow) * math.min(1, alpha * 2))
				part.CFrame = cframe
			end
		end
	end)
end

-- A burst the size of a special's blast: a sphere for a grenade, a flat ring on the ground for a pound.
local function blastFlash(special: Types.WeaponSpecial, center: Vector3, color: Color3)
	local across = special.radius * 2
	Effects.burst(center, color, 40, special.radius * 4, 1.2)
	Sounds.play(if special.kind == "Grenade" then "FoamBurst" else "GroundPound", center)
	if special.kind == "Grenade" then
		flash(Vector3.one * across, CFrame.new(center), color, Enum.PartType.Ball, BLAST_TIME, 0.3)
	else
		flash(
			Vector3.new(0.4, across, across),
			CFrame.new(center - Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			color,
			Enum.PartType.Cylinder,
			BLAST_TIME,
			0.2
		)
	end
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

-- Shows a player's special from its attributes: a grenade flying to its target then bursting, or a pound.
-- The user's own special shakes their camera.
local function showSpecial(player: Player)
	local at = player:GetAttribute(WeaponRules.ATTR.SpecialAt)
	local target = player:GetAttribute(WeaponRules.ATTR.SpecialTarget)
	local weapon = WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon))
	if typeof(at) ~= "number" or typeof(target) ~= "Vector3" or not weapon then
		return
	end
	local stats = Config.WEAPONS[weapon]
	local special = stats.special
	local shake = if player == Players.LocalPlayer then special.shake else 0
	if special.kind ~= "Grenade" then
		-- Shown when the pound lands, with the server's blast.
		task.delay(special.windup, function()
			blastFlash(special, target, stats.color)
			CameraController.kick(shake)
		end)
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local from = if root and root:IsA("BasePart") then WeaponRules.aimOrigin(root.Position) else target
	from = if character then muzzle(character, (target - from).Unit) or from else from
	local flight = WeaponRules.flightTime(from, target, special.speed)
	local ball = makeEffect(Vector3.one * 1.5, CFrame.new(from), stats.color, Enum.PartType.Ball)
	local thrown = false
	local connection
	connection = RunService.RenderStepped:Connect(function()
		-- Hidden until the throw releases it at the end of the windup.
		local alpha = (workspace:GetServerTimeNow() - at - special.windup) / flight
		ball.Transparency = if alpha < 0 then 1 else 0
		if alpha >= 0 and not thrown then
			thrown = true
			CameraController.kick(shake * 0.3)
		end
		if alpha >= 1 then
			connection:Disconnect()
			ball:Destroy()
			blastFlash(special, target, stats.color)
			CameraController.kick(shake)
		else
			ball.CFrame = CFrame.new(WeaponRules.arcPoint(from, target, math.max(0, alpha)))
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
	local requestSpecial = Remotes.get("RequestSpecial")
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

	-- Bottom middle, between the corners touch controls use: HP bar, special bar above it, cursor hint on top.
	local gui = Ui.screen("WeaponHud")
	local bars = Instance.new("Frame")
	bars.Name = "Bars"
	bars.AnchorPoint = Vector2.new(0.5, 1)
	bars.Position = UDim2.new(0.5, 0, 1, -Ui.MARGIN)
	bars.Size = UDim2.fromOffset(280, 86)
	bars.BackgroundTransparency = 1
	bars.Parent = gui
	Ui.scaled(bars)
	local bar, fill, barLabel = Ui.bar(bars, "Health")
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.fromScale(0.5, 1)
	bar.Size = UDim2.fromOffset(280, 30)
	fill.BackgroundColor3 = COLOR.Health

	local specialBar, specialFill, specialLabel = Ui.bar(bars, "Special")
	specialBar.AnchorPoint = Vector2.new(0.5, 1)
	specialBar.Position = UDim2.new(0.5, 0, 1, -36)
	specialBar.Size = UDim2.fromOffset(220, 24)

	-- Above the special bar: how to free or relock the cursor.
	local cursorHint = Ui.label(bars, "CursorHint")
	cursorHint.AnchorPoint = Vector2.new(0.5, 1)
	cursorHint.Position = UDim2.new(0.5, 0, 1, -66)
	cursorHint.Size = UDim2.fromOffset(220, 20)
	cursorHint.TextScaled = false
	cursorHint.TextSize = 16
	cursorHint.TextTransparency = 0.2

	gui.Parent = player:WaitForChild("PlayerGui")

	local attackPad = TouchControls.addPad("Attack", "Main")
	attackPad.label.Text = "ATTACK"
	local specialButton = TouchControls.add("Special", "UpperJump")

	-- Shown prompts on the special key (the shop stall's): the key is theirs while one shows.
	local keyPrompts: { [ProximityPrompt]: true } = {}
	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt.KeyboardKeyCode == SPECIAL_KEY then
			keyPrompts[prompt] = true
		end
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		keyPrompts[prompt] = nil
	end)

	local held = false
	local pressed = false
	local specialPressed = false
	local nextAttackAt = 0
	local specialPendingUntil = 0
	local diedAt: number? = nil

	UserInputService.InputBegan:Connect(function(input, processed)
		if
			input.UserInputType == Enum.UserInputType.MouseButton1
			and not processed
			and not BuildController.isPlacing()
		then
			held, pressed = true, true
		elseif input.KeyCode == SPECIAL_KEY and not processed and next(keyPrompts) == nil then
			specialPressed = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			held = false
		end
	end)
	specialButton.Activated:Connect(function()
		specialPressed = true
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

	local function onPlayer(other: Player)
		other:GetAttributeChangedSignal(WeaponRules.ATTR.SpecialAt):Connect(function()
			showSpecial(other)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, other in Players:GetPlayers() do
		onPlayer(other)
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

	local function fire(character: Model, root: BasePart, stats: Types.WeaponStats)
		local aim, target = takeAim(character, root, stats.range, stats.kind == "Melee")
		requestAttack:FireServer(aim)
		local origin = WeaponRules.aimOrigin(root.Position)
		local flat = Vector3.new(aim.X, 0, aim.Z)
		WeaponAnimator.attacked()
		if stats.kind == "Ranged" then
			CameraController.kick(stats.recoil)
			local start = muzzle(character, aim) or origin + aim * 1.5
			local length = math.min((target - start).Magnitude, stats.range)
			aim = (target - start).Unit
			Effects.burst(start, stats.color, 3, 10, 0.4)
			Sounds.play("BlasterShot", start)
			flash(
				Vector3.new(0.25, 0.25, length),
				CFrame.lookAt(start, start + aim) * CFrame.new(0, 0, -length / 2),
				stats.color,
				Enum.PartType.Block
			)
		else
			-- When the swing lands: a kick, a thud and a flat disc where it hits, one range across.
			Sounds.play("HammerSwing", root.Position)
			task.delay(stats.windup, function()
				CameraController.kick(stats.recoil)
				local at = root.Position
				Sounds.play("HammerSlam", at + flat.Unit * stats.range / 2)
				local center = Vector3.new(at.X, at.Y - 2.5, at.Z) + flat.Unit * stats.range / 2
				flash(
					Vector3.new(0.2, stats.range, stats.range),
					CFrame.new(center) * CFrame.Angles(0, 0, math.pi / 2),
					stats.color,
					Enum.PartType.Cylinder
				)
			end)
		end
	end

	-- Seconds until the special is ready again (0 = ready), from the server's SpecialAt.
	local function specialWait(special: Types.WeaponSpecial): number
		local at = player:GetAttribute(WeaponRules.ATTR.SpecialAt)
		if typeof(at) ~= "number" then
			return 0
		end
		return math.max(0, at + special.cooldown - workspace:GetServerTimeNow())
	end

	player:GetAttributeChangedSignal(WeaponRules.ATTR.SpecialAt):Connect(function()
		specialPendingUntil = 0
	end)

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
		specialButton.Visible = phase == "Combat" and stats ~= nil and not BuildController.isManaging()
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

		specialBar.Visible = stats ~= nil
		if stats then
			local wait = specialWait(stats.special)
			specialFill.Size = UDim2.fromScale(1 - math.clamp(wait / stats.special.cooldown, 0, 1), 1)
			specialFill.BackgroundColor3 = if wait > 0 then COLOR.BrassDark else stats.color
			specialLabel.Text = if wait > 0
				then `{stats.special.displayName} {math.ceil(wait)}`
				else `{Ui.key(SPECIAL_KEY.Name)}{stats.special.displayName}`
			specialButton.Text = if wait > 0 then tostring(math.ceil(wait)) else string.upper(stats.special.displayName)
			Ui.paint(specialButton, if wait > 0 then COLOR.Off else stats.color, wait <= 0)
			local wantsSpecial = specialPressed and alive and wait <= 0 and os.clock() >= specialPendingUntil
			if wantsSpecial and character and root and root:IsA("BasePart") then
				specialPendingUntil = os.clock() + SPECIAL_PENDING
				BuildController.noteAttack()
				local aim = takeAim(character, root, stats.special.range, stats.special.kind == "Pound")
				requestSpecial:FireServer(aim)
			end
		end
		specialPressed = false

		local padUsable = attackPad.label.Visible
		local wantsAttack = pressed
			or (attackPad.pressed and padUsable)
			or ((held or (attackPad.held and padUsable)) and stats ~= nil and stats.automatic)
		pressed, attackPad.pressed = false, false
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
			BuildController.noteAttack()
			fire(character, root, stats)
		end
	end)
end

return WeaponController
