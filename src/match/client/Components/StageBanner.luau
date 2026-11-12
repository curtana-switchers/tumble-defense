--!strict
-- A stage banner's cloth (MapKit.stageBanner): the run's stage emblem (MatchState Stage, EmblemRules level = the
-- stage, no crown) drawn on its front (-Z), lit partly by the map so it reads as stitched on. A plain cloth when the
-- run has no stage (the tutorial, the range).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Types = require(ReplicatedStorage.Shared.Types)

local PIXELS_PER_STUD = 50
local ICON_SHARE = 1 -- of the cloth's narrower side (the drawing keeps its own margin)
local MAX_DISTANCE = 250
local LIGHT = 0.4

return function(cloth: Instance): Types.Cleanup
	if not cloth:IsA("BasePart") then
		return function() end
	end
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "StageBanner"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.MaxDistance = MAX_DISTANCE
	gui.LightInfluence = LIGHT
	local drawn = Icons.make(gui, "EmblemBronze", math.min(cloth.Size.X, cloth.Size.Y) * PIXELS_PER_STUD * ICON_SHARE)
	drawn.Position = UDim2.fromScale(0.5, 0.5)
	gui.Parent = cloth

	local function refresh()
		local stage = state:GetAttribute(MatchRules.ATTR.Stage)
		local level = if type(stage) == "number" then EmblemRules.tier(stage) else 0
		gui.Enabled = level > 0
		if level > 0 then
			Icons.paintEmblem(drawn, level, 0)
		end
	end
	refresh()
	local changed = state:GetAttributeChangedSignal(MatchRules.ATTR.Stage):Connect(refresh)
	return function()
		changed:Disconnect()
		gui:Destroy()
	end
end
