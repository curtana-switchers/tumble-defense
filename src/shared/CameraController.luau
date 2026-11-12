--!strict
-- Third-person camera over the right shoulder, everywhere in both places (what differs comes in `Options`: the
-- lobby locks the cursor and aims only in the weapon yard). The living character always faces
-- where the camera looks (unless seated). While `lockable` (the match: the build, combat and perk phases) the mouse locks to the crosshair at screen center, unless left Ctrl has freed it
-- (a toggle; Alt opens the Windows menu and beeps) or a menu is open (`setMenuOpen`: BuildController's B menu,
-- ShopMenu).
-- Holding right mouse with a ranged weapon aims: the camera pulls in and the mouse locks even then. On touch
-- screens the Aim button (TouchControls, while `aimable`: the combat phase) toggles it instead; touch has no cursor to free.
-- Roblox's camera still does orbit, zoom and wall pop-in; this shifts its result each frame, plus any kick
-- (recoil and shake) that `kick` adds. The lobby's cursor locks too, but aiming is only in its weapon yard (`canAim`).
-- The shoulder shift is swept from the focus with a small sphere, so it stops
-- short of a wall instead of poking through it (user 2026-11-07); characters and parts nothing queries don't stop it.
-- Studio only: F2 is the inspect camera. The body stops turning and attacks go where it faces, while the mouse
-- orbits the camera around it, for watching animations from any side.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local TouchControls = require(script.Parent.TouchControls)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

-- Higher eases into and out of aim faster.
local EASE_RATE = 14
-- Higher settles a kick faster.
local KICK_SETTLE = 12
-- Sideways kick, as a share of the upward kick.
local KICK_SIDEWAYS = 0.4
-- The most kick that can pile up, in degrees.
local KICK_MAX = 8
-- Toggles the free cursor.
local FREE_KEY = Enum.KeyCode.LeftControl
-- A LocalPlayer attribute (boolean) that never locks the cursor, so automated Studio tests leave the mouse free.
local FREE_TEST = "MouseFreeTest"
-- Toggles the inspect camera (Studio only), and the LocalPlayer attribute (boolean) that tells the weapon code.
local INSPECT_KEY = Enum.KeyCode.F2
local INSPECT_ATTR = "InspectCamera"
-- The sphere swept to the shifted camera, in studs (keeps the near plane off walls), and the most hits skipped.
local CLEAR_RADIUS = 0.6
local CLEAR_TRIES = 4

local CameraController = {}

local aiming = false
local locked = false
local freed = false
local menuOpen = false
-- Names of the open menus; the cursor is free while any is open.
local openMenus: { [string]: true } = {}
-- True while alive in the build or combat phase, when the cursor locks unless freed.
local lockable = false
-- Current kick in degrees: up and sideways.
local kickPitch, kickYaw = 0, 0
-- The kick already in the camera: Roblox's camera starts each frame from the last one's look, so only the
-- change is applied, and the aim drifts back as the kick settles.
local appliedPitch, appliedYaw = 0, 0
-- The flat direction the body is held to while the inspect camera is on.
local inspectFacing: Vector3? = nil

-- Turns the camera round its focus to look along `direction` (flat), keeping its pitch and distance; the
-- character turns with it. For the Sandbox's Go to.
function CameraController.face(direction: Vector3)
	local camera = workspace.CurrentCamera
	local look = camera.CFrame.LookVector
	if Vector3.new(direction.X, 0, direction.Z).Magnitude < 1e-3 or Vector3.new(look.X, 0, look.Z).Magnitude < 1e-3 then
		return
	end
	local turn = math.atan2(-direction.X, -direction.Z) - math.atan2(-look.X, -look.Z)
	local focus = CFrame.new(camera.Focus.Position)
	camera.CFrame = focus * CFrame.Angles(0, turn, 0) * focus:Inverse() * camera.CFrame
end

-- True while the player is holding aim with a ranged weapon and is alive.
function CameraController.isAiming(): boolean
	return aiming
end

-- True while the mouse is locked to the crosshair at screen center.
function CameraController.isMouseLocked(): boolean
	return locked
end

-- The key hint for freeing or relocking the cursor, or nil when Ctrl has nothing to toggle.
function CameraController.cursorHint(): string?
	if not lockable or menuOpen or aiming then
		return nil
	end
	return if freed then "[Ctrl] Lock cursor" else "[Ctrl] Free cursor"
end

-- Menus that play their own open/close sound (the lobby's covered state is LobbyHud's menus).
local SILENT_MENUS = { Lobby = true, Perk = true }

-- Frees the cursor while menu `name` is open, for clicking it, and hides the touch controls.
function CameraController.setMenuOpen(name: string, open: boolean)
	if (openMenus[name] == true) ~= open and not SILENT_MENUS[name] then
		Sounds.menu(open)
	end
	if open then
		openMenus[name] = true
	else
		openMenus[name] = nil
	end
	menuOpen = next(openMenus) ~= nil
	TouchControls.setHidden(menuOpen)
end

-- True while any menu is open.
function CameraController.isAnyMenuOpen(): boolean
	return menuOpen
end

-- True while menu `name` is open.
function CameraController.isMenuOpen(name: string): boolean
	return openMenus[name] == true
end

-- Kicks the camera up by about `degrees` (with a random sideways part); it settles back on its own. Nothing with
-- the Camera shake setting off (PlayerSettings).
function CameraController.kick(degrees: number)
	if PlayerSettings.get("Shake") ~= "On" then
		return
	end
	kickPitch = math.min(kickPitch + degrees, KICK_MAX)
	kickYaw = math.clamp(kickYaw + (math.random() * 2 - 1) * degrees * KICK_SIDEWAYS, -KICK_MAX, KICK_MAX)
end

local function weaponStats(player: Player): Types.WeaponStats?
	local weapon = WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon))
	return if weapon then Config.WEAPONS[weapon] else nil
end

export type Options = {
	-- True while the cursor locks to the crosshair unless freed.
	lockable: () -> boolean,
	-- True while the touch Aim button shows.
	aimable: () -> boolean,
	-- True while holding right mouse (or the Aim button) may aim; defaults to always.
	canAim: (() -> boolean)?,
}

function CameraController.start(options: Options)
	local player = Players.LocalPlayer
	-- Never first person: a menu opened there would leave the cursor stuck.
	player.CameraMinZoomDistance = Config.CAMERA_MIN_ZOOM
	player.CameraMaxZoomDistance = Config.CAMERA_MAX_ZOOM
	local blend = 0
	local aimButton = TouchControls.add("Aim", "Second")
	aimButton.Text = "AIM"
	local touchAim = false
	aimButton.Activated:Connect(function()
		touchAim = not touchAim
	end)

	UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == FREE_KEY and not processed then
			freed = not freed
		elseif input.KeyCode == INSPECT_KEY and not processed and RunService:IsStudio() then
			local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
			if inspectFacing then
				CameraController.face(inspectFacing)
				inspectFacing = nil
			elseif root and root:IsA("BasePart") then
				local look = root.CFrame.LookVector
				inspectFacing = Vector3.new(look.X, 0, look.Z).Unit
			end
			player:SetAttribute(INSPECT_ATTR, inspectFacing ~= nil)
		end
	end)

	local clearParams = RaycastParams.new()
	clearParams.FilterType = Enum.RaycastFilterType.Exclude
	clearParams.RespectCanCollide = true
	clearParams.IgnoreWater = true
	-- `wanted`, pulled back toward `focus` until a sphere there clears every wall (characters and see-through
	-- parts ignored).
	local function clear(focus: Vector3, wanted: CFrame): CFrame
		local offset = wanted.Position - focus
		local length = offset.Magnitude
		if length < 1e-3 then
			return wanted
		end
		local skip: { Instance } = {}
		for _, other in Players:GetPlayers() do
			if other.Character then
				table.insert(skip, other.Character)
			end
		end
		for _ = 1, CLEAR_TRIES do
			clearParams.FilterDescendantsInstances = skip
			local hit = workspace:Spherecast(focus, CLEAR_RADIUS, offset, clearParams)
			if not hit then
				return wanted
			end
			local model = hit.Instance:FindFirstAncestorOfClass("Model")
			if hit.Instance.Transparency < 0.95 and not (model and model:FindFirstChildOfClass("Humanoid")) then
				return wanted.Rotation + focus + offset.Unit * hit.Distance
			end
			table.insert(skip, if model and model:FindFirstChildOfClass("Humanoid") then model else hit.Instance)
		end
		return wanted
	end

	RunService:BindToRenderStep("ShoulderCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local camera = workspace.CurrentCamera
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local stats = weaponStats(player)
		local alive = humanoid ~= nil and humanoid.Health > 0 and root ~= nil and root:IsA("BasePart")
		local wasLocked = locked
		local canAim = alive
			and stats ~= nil
			and WeaponRules.aims(stats)
			and (if options.canAim then options.canAim() else true)
		aimButton.Visible = canAim and options.aimable()
		touchAim = touchAim and aimButton.Visible and Ui.touchOnly()
		Ui.highlight(aimButton, touchAim)
		lockable = alive and options.lockable()
		-- Not over an open menu (the perk pick too) or outside Build/Combat/Perk, where it would grab the cursor.
		local wantsAim = touchAim or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		aiming = canAim and lockable and not menuOpen and wantsAim and inspectFacing == nil
		locked = alive
			and player:GetAttribute(FREE_TEST) ~= true
			and (aiming or (inspectFacing ~= nil and not menuOpen) or (lockable and not freed and not menuOpen))

		blend += ((if aiming then 1 else 0) - blend) * (1 - math.exp(-EASE_RATE * dt))
		camera.FieldOfView = Config.CAMERA_FOV + (Config.CAMERA_AIM_FOV - Config.CAMERA_FOV) * blend
		if alive and not inspectFacing then
			local shoulder = Config.CAMERA_SHOULDER:Lerp(Config.CAMERA_AIM_SHOULDER, blend)
			camera.CFrame = clear(camera.Focus.Position, camera.CFrame * CFrame.new(shoulder))
		end
		local settle = math.exp(-KICK_SETTLE * dt)
		kickPitch *= settle
		kickYaw *= settle
		camera.CFrame *= CFrame.Angles(math.rad(kickPitch - appliedPitch), math.rad(kickYaw - appliedYaw), 0)
		appliedPitch, appliedYaw = kickPitch, kickYaw

		if humanoid then
			humanoid.AutoRotate = not alive
		end
		-- Not while seated: the seat is welded to the root and would turn with it (on this client only).
		if alive and root and root:IsA("BasePart") and not (humanoid and humanoid.SeatPart) then
			local look = inspectFacing or camera.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 1e-3 then
				root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
			end
		end
		if locked then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		elseif wasLocked then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
	end)
end

return CameraController
