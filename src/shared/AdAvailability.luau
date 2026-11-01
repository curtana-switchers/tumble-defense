--!strict
-- Client side of rewarded ads (the server shows them through AdService): whether Roblox has an ad for this
-- player right now. Roblox serves them only to large experiences and users 13+, so an ad offer shows only
-- while `available()` is true. Checked every Config.AD_CHECK_INTERVAL seconds once started, and again after
-- `used()` (an availability covers one ad). In Studio the LocalPlayer's AdTest attribute stands in.
local Players = game:GetService("Players")
local RobloxAds = game:GetService("AdService")
local RunService = game:GetService("RunService")

local Config = require(script.Parent.Config)

local AdAvailability = {}

local available = false
local started = false

local function check()
	if RunService:IsStudio() then
		available = Players.LocalPlayer:GetAttribute("AdTest") == true
		return
	end
	local ok, result = pcall(RobloxAds.GetAdAvailabilityNowAsync, RobloxAds, Enum.AdFormat.RewardedVideo)
	available = ok and result.AdAvailabilityResult == Enum.AdAvailabilityResult.IsAvailable
end

-- Starts the checks. Client only; call once from Main.
function AdAvailability.start()
	assert(RunService:IsClient(), "AdAvailability runs on the client")
	if started then
		return
	end
	started = true
	task.spawn(function()
		while true do
			check()
			task.wait(Config.AD_CHECK_INTERVAL)
		end
	end)
end

-- Whether an ad offer may show now. Never yields.
function AdAvailability.available(): boolean
	return available
end

-- Call when the player picks an ad offer: it's hidden until the next check finds another ad.
function AdAvailability.used()
	available = false
	task.delay(1, check)
end

return AdAvailability
