--!strict
-- Third-person camera over the right shoulder (both places; what differs comes in `Options`: the lobby turns it on
-- only in the training yard, and gives Roblox's own camera back outside it). The living character always faces
-- where the camera looks. While `lockable` (the match: the build and combat phases) the mouse locks to the crosshair at screen center, unless left Ctrl has freed it
-- (a toggle; Alt opens the Windows menu and beeps) or a menu is open (`setMenuOpen`: BuildController's B menu,
-- ShopMenu).
-- Holding right mouse with a ranged weapon aims: the camera pulls in and the mouse locks even then. On touch
-- screens the Aim button (TouchControls, while `aimable`: the combat phase) toggles it instead; touch has no cursor to free.
-- Roblox's camera still does orbit, zoom and wall pop-in; this shifts its result each frame, plus any kick
-- (recoil and shake) that `kick` adds.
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
local SILENT_MENUS = { Lobby = true }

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
	-- False hands the camera, cursor and turning back to Roblox (the lobby outside the yard).
	enabled: () -> boolean,
	-- True while the cursor locks to the crosshair unless freed.
	lockable: () -> boolean,
	-- True while the touch Aim button shows.
	aimable: () -> boolean,
}

function CameraController.start(options: Options)
	local player = Players.LocalPlayer
	-- Roblox's own zoom and field of view, given back while disabled.
	local plain = {
		min = player.CameraMinZoomDistance,
		max = player.CameraMaxZoomDistance,
		fov = workspace.CurrentCamera.FieldOfView,
	}
	local on = false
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
		end
	end)

	RunService:BindToRenderStep("ShoulderCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local camera = workspace.CurrentCamera
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local enabled = options.enabled()
		if enabled ~= on then
			on = enabled
			player.CameraMinZoomDistance = if on then Config.CAMERA_MIN_ZOOM else plain.min
			player.CameraMaxZoomDistance = if on then Config.CAMERA_MAX_ZOOM else plain.max
			if not on then
				camera.FieldOfView = plain.fov
				if humanoid then
					humanoid.AutoRotate = true
				end
				if locked then
					UserInputService.MouseBehavior = Enum.MouseBehavior.Default
				end
				aiming, locked, lockable, blend, touchAim = false, false, false, 0, false
				kickPitch, kickYaw, appliedPitch, appliedYaw = 0, 0, 0, 0
				aimButton.Visible = false
			end
		end
		if not on then
			return
		end
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local stats = weaponStats(player)
		local alive = humanoid ~= nil and humanoid.Health > 0 and root ~= nil and root:IsA("BasePart")
		local wasLocked = locked
		local canAim = alive and stats ~= nil and WeaponRules.aims(stats)
		aimButton.Visible = canAim and options.aimable()
		touchAim = touchAim and aimButton.Visible and Ui.touchOnly()
		Ui.highlight(aimButton, touchAim)
		lockable = alive and options.lockable()
		-- Not over an open menu or outside Build/Combat (the perk pick), where it would grab the cursor.
		local wantsAim = touchAim or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		aiming = canAim and lockable and not menuOpen and wantsAim
		locked = alive
			and player:GetAttribute(FREE_TEST) ~= true
			and (aiming or (lockable and not freed and not menuOpen))

		blend += ((if aiming then 1 else 0) - blend) * (1 - math.exp(-EASE_RATE * dt))
		camera.FieldOfView = Config.CAMERA_FOV + (Config.CAMERA_AIM_FOV - Config.CAMERA_FOV) * blend
		if alive then
			local shoulder = Config.CAMERA_SHOULDER:Lerp(Config.CAMERA_AIM_SHOULDER, blend)
			camera.CFrame *= CFrame.new(shoulder)
		end
		local settle = math.exp(-KICK_SETTLE * dt)
		kickPitch *= settle
		kickYaw *= settle
		camera.CFrame *= CFrame.Angles(math.rad(kickPitch - appliedPitch), math.rad(kickYaw - appliedYaw), 0)
		appliedPitch, appliedYaw = kickPitch, kickYaw

		if humanoid then
			humanoid.AutoRotate = not alive
		end
		if alive and root and root:IsA("BasePart") then
			local look = camera.CFrame.LookVector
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
