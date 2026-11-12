--!strict
-- A part trimmed in the run's stage metal (MapKit.coreDais, MapKit.stageBanner): bronze, silver or gold as the
-- stage's emblem (MatchState Stage; Icons.emblemColor), else the map's iron when the run has no stage.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Types = require(ReplicatedStorage.Shared.Types)

return function(instance: Instance): Types.Cleanup
	if not instance:IsA("BasePart") then
		return function() end
	end
	local part = instance
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local mapColor, mapMaterial = part.Color, part.Material

	local function refresh()
		local stage = state:GetAttribute(MatchRules.ATTR.Stage)
		local level = if type(stage) == "number" then EmblemRules.tier(stage) else 0
		part.Color = if level > 0 then Icons.emblemColor(level) else mapColor
		part.Material = if level > 0 then Enum.Material.Metal else mapMaterial
	end
	refresh()
	local changed = state:GetAttributeChangedSignal(MatchRules.ATTR.Stage):Connect(refresh)
	return function()
		changed:Disconnect()
		part.Color, part.Material = mapColor, mapMaterial
	end
end
