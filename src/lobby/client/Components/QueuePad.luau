--!strict
-- Shows a lobby QueuePad's queue on its Label billboard: player count and countdown.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)

local ATTR = MatchRules.ATTR

return function(pad: Instance): () -> ()
	local text = pad:WaitForChild("Label"):WaitForChild("Text") :: TextLabel
	local mode = pad:GetAttribute("Mode")
	local title = if mode == "Range" then "TEST RANGE" else string.upper(tostring(mode))

	local connection = RunService.Heartbeat:Connect(function()
		local count = pad:GetAttribute(ATTR.QueueCount) :: number? or 0
		local endsAt = pad:GetAttribute(ATTR.QueueEndsAt) :: number? or 0
		local status = `{count}/{Config.SURVIVAL_MAX_PLAYERS}`
		if endsAt > 0 then
			status ..= ` · starting in {MatchRules.secondsLeft(endsAt, workspace:GetServerTimeNow())}`
		end
		text.Text = `{title}\n{status}`
	end)

	return function()
		connection:Disconnect()
	end
end
