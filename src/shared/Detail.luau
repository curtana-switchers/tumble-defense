--!strict
-- Whether this client draws the lower-detail look (Detail.low): no glow lights on enemies and enemy bolts, no aura
-- edge motes, fewer burst particles and pop-up numbers, enemies posed less often, no sun shadows (LowLighting). On a touch device without a keyboard (a phone or tablet: steady full detail heats them up); else
-- when the player's graphics quality is set to Config.LOW_DETAIL_QUALITY or lower; on Automatic it switches on (for
-- the rest of the match) once the frame rate stays under Config.LOW_DETAIL_FPS for Config.LOW_DETAIL_AFTER seconds.
-- The LocalPlayer attribute LowDetail (bool) forces it either way, for tests; the Detail setting (PlayerSettings:
-- Low or High) forces it for players.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)

local Detail = {}

local settings = UserSettings():GetService("UserGameSettings")
local tripped = false
-- Seconds the frame rate has stayed low.
local slow = 0

local function read(): boolean
	local forced = Players.LocalPlayer:GetAttribute("LowDetail")
	if typeof(forced) == "boolean" then
		return forced
	end
	local chosen = PlayerSettings.get("Detail")
	if chosen ~= "Auto" then
		return chosen == "Low"
	end
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return true
	end
	local level = settings.SavedQualityLevel.Value
	if level == 0 then
		return tripped
	end
	return level <= Config.LOW_DETAIL_QUALITY
end
local low = read()

-- Kept once a frame, so callers can ask every frame.
function Detail.low(): boolean
	return low
end

RunService.Heartbeat:Connect(function(dt)
	if not tripped then
		if dt > 1 / Config.LOW_DETAIL_FPS then
			-- One long hitch (loading) counts as a short slow spell.
			slow += math.min(dt, 0.1)
		else
			slow = math.max(0, slow - dt)
		end
		tripped = slow >= Config.LOW_DETAIL_AFTER
	end
	low = read()
end)

return Detail
