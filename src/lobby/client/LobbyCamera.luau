--!strict
-- The lobby's camera on this client: the match's shoulder camera (CameraController) everywhere, the cursor locked as
-- in a match (Ctrl frees it; free while a lobby menu is open, `menuOpen`). No aiming or attacks here: weapons are
-- tried in the Practice Yard (DESIGN: Practice Yard).
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraController = require(ReplicatedStorage.Shared.CameraController)

local LobbyCamera = {}

local function never(): boolean
	return false
end

-- `menuOpen` is true while a lobby menu covers the screen (its cursor stays free).
function LobbyCamera.start(menuOpen: () -> boolean)
	CameraController.start({
		lockable = function()
			return true
		end,
		aimable = never,
		canAim = never,
	})
	local covered = false
	RunService.Heartbeat:Connect(function()
		if menuOpen() ~= covered then
			covered = not covered
			CameraController.setMenuOpen("Lobby", covered)
		end
	end)
end

return LobbyCamera
