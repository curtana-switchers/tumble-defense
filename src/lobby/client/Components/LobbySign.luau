--!strict
-- A lobby sign board (LobbyMap): a part whose front (-Z) is drawn with its `Title`, an optional `Icon` (an Icons
-- kind) on the left and an optional `Note` under the title (kept live: QueuePad writes it). World text, sized in
-- studs, not a Ui text role; it shrinks to fit a small board and is hidden behind walls like the board.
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
		local size = math.min(height - 40, 160)
		local drawn = Icons.make(gui, icon :: any, size)
		drawn.Position = UDim2.fromOffset(20 + size / 2, height / 2)
		left = size + 40
	end
	-- Text up to `size` pixels, smaller when it would not fit its box.
	local function text(name: string, size: number, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.Font = Ui.FONT
		label.TextScaled = true
		label.TextColor3 = color
		label.TextXAlignment = if left > 0 then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = size
		limit.Parent = label
		label.Parent = gui
		return label
	end
	local function place(label: TextLabel, y: number, tall: number)
		label.Position = UDim2.fromOffset(left, y)
		label.Size = UDim2.fromOffset(width - left - 20, tall)
	end
	local titleLabel = text("Title", TITLE_SIZE, Ui.COLOR.Cream)
	titleLabel.Text = title
	local noteLabel = text("Note", NOTE_SIZE, Ui.COLOR.Brass)
	local function refresh()
		local note = sign:GetAttribute("Note")
		if type(note) == "string" and note ~= "" then
			-- Title and note share the board, the note under it.
			local titleTall = math.min(TITLE_SIZE + 10, height * 0.6)
			local top = math.max((height - titleTall - NOTE_SIZE - 16) / 2, 4)
			place(titleLabel, top, titleTall)
			place(noteLabel, top + titleTall + 6, math.min(NOTE_SIZE + 6, height - top - titleTall - 10))
			noteLabel.Text = note
			noteLabel.Visible = true
		else
			place(titleLabel, 10, height - 20)
			noteLabel.Visible = false
		end
	end
	refresh()
	local connection = sign:GetAttributeChangedSignal("Note"):Connect(refresh)
	gui.Parent = sign

	return function()
		connection:Disconnect()
		gui:Destroy()
	end
end
