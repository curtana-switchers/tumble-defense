--!strict
-- A lobby spoke's sign (LobbyMap): a board whose front (-Z) faces the hub, drawn with its `Title`, an optional
-- `Icon` (an Icons kind) on the left and an optional `Note` under the title. World text, sized in studs, not a
-- Ui text role.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = require(ReplicatedStorage.Shared.Icons)
local Ui = require(ReplicatedStorage.Shared.Ui)

local PIXELS_PER_STUD = 50
local TITLE_SIZE = 72
local NOTE_SIZE = 40
local MAX_DISTANCE = 140

return function(sign: Instance): () -> ()
	local title = sign:GetAttribute("Title")
	if not sign:IsA("BasePart") or type(title) ~= "string" then
		warn(`[LobbySign] {sign:GetFullName()} needs a part with a Title attribute`)
		return function() end
	end
	local icon = sign:GetAttribute("Icon")
	local note = sign:GetAttribute("Note")
	local width, height = sign.Size.X * PIXELS_PER_STUD, sign.Size.Y * PIXELS_PER_STUD

	local gui = Instance.new("SurfaceGui")
	gui.Name = "LobbySign"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PIXELS_PER_STUD
	gui.MaxDistance = MAX_DISTANCE
	gui.LightInfluence = 0

	local left = 0
	if type(icon) == "string" and Icons.has(icon) then
		local size = height - 40
		local drawn = Icons.make(gui, icon :: any, size)
		drawn.Position = UDim2.fromOffset(20 + size / 2, height / 2)
		left = size + 40
	end
	local function text(name: string, value: string, size: number, color: Color3, y: number, tall: number)
		local label = Instance.new("TextLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(left, y)
		label.Size = UDim2.fromOffset(width - left - 20, tall)
		label.Font = Ui.FONT
		label.Text = value
		label.TextSize = size
		label.TextColor3 = color
		label.TextXAlignment = if left > 0 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
		label.Parent = gui
	end
	if type(note) == "string" then
		text("Title", title, TITLE_SIZE, Ui.COLOR.Cream, 14, TITLE_SIZE + 10)
		text("Note", note, NOTE_SIZE, Ui.COLOR.Brass, TITLE_SIZE + 26, NOTE_SIZE + 6)
	else
		text("Title", title, TITLE_SIZE, Ui.COLOR.Cream, 0, height)
	end
	gui.Parent = sign

	return function()
		gui:Destroy()
	end
end
