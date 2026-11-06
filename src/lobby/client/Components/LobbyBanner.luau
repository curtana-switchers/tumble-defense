--!strict
-- An archway banner's cloth (LobbyWalls): its `Icon` (an Icons kind) drawn in the middle of its front (-Z), lit
-- partly by the room so it reads as stitched on, hidden past MAX_DISTANCE like the signs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = require(ReplicatedStorage.Shared.Icons)

local PIXELS_PER_STUD = 50
local ICON_SHARE = 0.8 -- of the cloth's height
local MAX_DISTANCE = 140
local LIGHT = 0.4

return function(cloth: Instance): () -> ()
	local icon = cloth:GetAttribute("Icon")
	if not cloth:IsA("BasePart") or type(icon) ~= "string" or not Icons.has(icon) then
		warn(`[LobbyBanner] {cloth:GetFullName()} needs a part with an Icon attribute naming an icon`)
		return function() end
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LobbyBanner"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.MaxDistance = MAX_DISTANCE
	gui.LightInfluence = LIGHT
	local size = cloth.Size.Y * PIXELS_PER_STUD * ICON_SHARE
	local drawn = Icons.make(gui, icon :: any, size)
	drawn.Position = UDim2.fromScale(0.5, 0.5)
	gui.Parent = cloth
	return function()
		gui:Destroy()
	end
end
