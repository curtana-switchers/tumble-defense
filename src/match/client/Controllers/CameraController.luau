--!strict
-- Third-person camera over the right shoulder. Holding right mouse with a ranged weapon aims: the camera
-- pulls in, the mouse locks to the crosshair at screen center and the character turns with the camera.
-- Roblox's camera still does orbit, zoom and wall pop-in; this shifts its result each frame.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

-- Higher eases into and out of aim faster.
local EASE_RATE = 14

local CameraController = {}

local aiming = false

-- True while the player is holding aim with a ranged weapon and is alive.
function CameraController.isAiming(): boolean
	return aiming
end

local function weaponStats(player: Player): Types.WeaponStats?
	local weapon = WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon))
	return if weapon then Config.WEAPONS[weapon] else nil
end

function CameraController.start()
	local player = Players.LocalPlayer
	player.CameraMinZoomDistance = Config.CAMERA_MIN_ZOOM
	player.CameraMaxZoomDistance = Config.CAMERA_MAX_ZOOM
	local blend = 0

	RunService:BindToRenderStep("ShoulderCamera", Enum.RenderPriority.Camera.Value + 1, function(dt)
		local camera = workspace.CurrentCamera
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local stats = weaponStats(player)
		local alive = humanoid ~= nil and humanoid.Health > 0 and root ~= nil and root:IsA("BasePart")
		local wasAiming = aiming
		aiming = alive
			and stats ~= nil
			and stats.kind == "Ranged"
			and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)

		blend += ((if aiming then 1 else 0) - blend) * (1 - math.exp(-EASE_RATE * dt))
		camera.FieldOfView = Config.CAMERA_FOV + (Config.CAMERA_AIM_FOV - Config.CAMERA_FOV) * blend
		if alive then
			local shoulder = Config.CAMERA_SHOULDER:Lerp(Config.CAMERA_AIM_SHOULDER, blend)
			camera.CFrame *= CFrame.new(shoulder)
		end

		if humanoid then
			humanoid.AutoRotate = not aiming
		end
		if aiming and root and root:IsA("BasePart") then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
			local look = camera.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 1e-3 then
				root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
			end
		elseif wasAiming then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
	end)
end

return CameraController
