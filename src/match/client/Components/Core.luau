--!strict
-- Shows the Core's HP on the Core itself: it darkens toward DAMAGED_COLOR as HP drops and flashes white and
-- swells on each hit. Reads CoreHp/CoreMaxHp from MatchState (MatchRules.ATTR). It only writes to the part while
-- a hit plays or after HP changes. Local to this client.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Sounds = require(script.Parent.Parent.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = MatchRules.ATTR
local DAMAGED_COLOR = Color3.fromRGB(70, 20, 20)
local HIT_TIME = 0.3
-- How much bigger the Core gets at the start of a hit.
local HIT_SWELL = 0.15

return function(instance: Instance): Types.Cleanup
	if not instance:IsA("BasePart") then
		return function() end
	end
	local core = instance
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local fullColor = core.Color
	local fullSize = core.Size
	local lastHp = state:GetAttribute(ATTR.CoreHp)
	local hitAt = -math.huge
	-- False until the part shows the current HP with no hit playing.
	local settled = false

	local function healthColor(): Color3
		local hp, maxHp = state:GetAttribute(ATTR.CoreHp), state:GetAttribute(ATTR.CoreMaxHp)
		if typeof(hp) ~= "number" or typeof(maxHp) ~= "number" or maxHp <= 0 then
			return fullColor
		end
		return DAMAGED_COLOR:Lerp(fullColor, math.clamp(hp / maxHp, 0, 1))
	end

	local hpChanged = state:GetAttributeChangedSignal(ATTR.CoreHp):Connect(function()
		local hp = state:GetAttribute(ATTR.CoreHp)
		if typeof(hp) == "number" and typeof(lastHp) == "number" and hp < lastHp then
			hitAt = os.clock()
			Sounds.play("CoreHit", core.Position)
		end
		lastHp = hp
		settled = false
	end)
	local maxHpChanged = state:GetAttributeChangedSignal(ATTR.CoreMaxHp):Connect(function()
		settled = false
	end)
	local render = RunService.RenderStepped:Connect(function()
		if settled then
			return
		end
		local alpha = math.clamp((os.clock() - hitAt) / HIT_TIME, 0, 1)
		core.Color = Color3.new(1, 1, 1):Lerp(healthColor(), alpha)
		core.Size = fullSize * (1 + HIT_SWELL * (1 - alpha))
		settled = alpha >= 1
	end)

	return function()
		hpChanged:Disconnect()
		maxHpChanged:Disconnect()
		render:Disconnect()
		core.Color = fullColor
		core.Size = fullSize
	end
end
