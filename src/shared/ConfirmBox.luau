--!strict
-- Client only, used by both places: the standard confirm box (phone-first). The screen dims and blurs, and a box
-- shows an icon, a title, one line and two buttons: the action (green, or `color`) and a grey Cancel, with an
-- optional third between them (`alt`: a second choice, as in the shop's rent or unlock). Tapping the
-- dimmed screen cancels too. One box at a time: asking again replaces the open one (cancelling it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = require(ReplicatedStorage.Shared.Icons)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local WIDTH = 440
local ICON_SIZE = 44
local TITLE_HEIGHT = 30
local TEXT_HEIGHT = 44
local BUTTON_WIDTH = 170
-- With three buttons each.
local NARROW_WIDTH = 132
-- Over every menu, under the toast.
local ORDER = 18
local DIM = 0.45

export type Options = {
	icon: Icons.Kind?,
	title: string,
	-- One line (wraps to two at most).
	text: string,
	-- The action button's text ("Buy", "Surrender" ...).
	action: string,
	-- The action button's colour (default Good).
	color: Color3?,
	onConfirm: () -> (),
	onCancel: (() -> ())?,
	-- A second choice between Cancel and the action: its text, what it does and its colour (default Blue).
	alt: { text: string, onPick: () -> (), color: Color3? }?,
}

local ConfirmBox = {}

type Built = {
	gui: ScreenGui,
	box: Frame,
	icon: Frame,
	title: TextLabel,
	text: TextLabel,
	action: TextButton,
	cancel: TextButton,
	alt: TextButton,
}

local built: Built? = nil
local current: Options? = nil

local function close(confirmed: boolean)
	local options = current
	current = nil
	if built then
		built.gui.Enabled = false
	end
	if not options then
		return
	end
	Sounds.menu(false)
	if confirmed then
		options.onConfirm()
	elseif options.onCancel then
		options.onCancel()
	end
end

local function build(): Built
	local made = built
	if made then
		return made
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "ConfirmBox"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = ORDER
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- The dim covers the whole screen, the box stays in the safe area.
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.Enabled = false
	local dim = Instance.new("TextButton")
	dim.Name = "Dim"
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = DIM
	dim.BorderSizePixel = 0
	dim.Size = UDim2.fromScale(1, 1)
	dim.Parent = gui
	dim.Activated:Connect(function()
		close(false)
	end)

	local safe = Ui.screen("ConfirmBoxSafe", ORDER + 1)
	local box = Ui.panel(safe, "Box")
	box.Active = true
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	local tall = Ui.PAD + ICON_SIZE + TITLE_HEIGHT + TEXT_HEIGHT + Ui.GAP + Ui.TOUCH + Ui.PAD
	box.Size = UDim2.fromOffset(WIDTH, tall)
	Ui.scaled(box)
	Ui.blurs(box)
	local icon = Instance.new("Frame")
	icon.Name = "IconSpot"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, Ui.PAD)
	icon.Size = UDim2.fromOffset(ICON_SIZE, ICON_SIZE)
	icon.Parent = box
	local title = Ui.line(box, "Title", Ui.PAD + ICON_SIZE, TITLE_HEIGHT, "", "Title")
	title.TextColor3 = COLOR.Coin
	local text = Ui.line(box, "Text", Ui.PAD + ICON_SIZE + TITLE_HEIGHT, TEXT_HEIGHT, "", "Body")
	local buttonY = tall - Ui.PAD - Ui.TOUCH
	local cancel = Ui.button(box, "Cancel", "Cancel", "Heading")
	Ui.paint(cancel, COLOR.Grey)
	cancel.AnchorPoint = Vector2.new(1, 0)
	cancel.Position = UDim2.new(0.5, -Ui.GAP / 2, 0, buttonY)
	cancel.Size = UDim2.fromOffset(BUTTON_WIDTH, Ui.TOUCH)
	cancel.Activated:Connect(function()
		close(false)
	end)
	local action = Ui.button(box, "Action", "", "Heading")
	action.Position = UDim2.new(0.5, Ui.GAP / 2, 0, buttonY)
	action.Size = UDim2.fromOffset(BUTTON_WIDTH, Ui.TOUCH)
	action.Activated:Connect(function()
		close(true)
	end)
	local alt = Ui.button(box, "Alt", "", "Heading")
	alt.Visible = false
	alt.AnchorPoint = Vector2.new(0.5, 0)
	alt.Position = UDim2.new(0.5, 0, 0, buttonY)
	alt.Size = UDim2.fromOffset(NARROW_WIDTH, Ui.TOUCH)
	Ui.paint(alt, COLOR.Blue)
	alt.Activated:Connect(function()
		local options = current
		current = nil
		if built then
			built.gui.Enabled = false
		end
		Sounds.menu(false)
		if options and options.alt then
			options.alt.onPick()
		end
	end)

	-- The box's screen shows with the dim's.
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		safe.Enabled = gui.Enabled
	end)
	safe.Enabled = false
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui.Parent = playerGui
	safe.Parent = playerGui
	local view: Built =
		{ gui = gui, box = box, icon = icon, title = title, text = text, action = action, cancel = cancel, alt = alt }
	built = view
	return view
end

-- Opens the confirm box.
function ConfirmBox.ask(options: Options)
	if current then
		close(false)
	end
	local view = build()
	current = options
	view.icon:ClearAllChildren()
	if options.icon then
		local badge = Icons.badge(view.icon, options.icon, ICON_SIZE, options.color)
		badge.Position = UDim2.fromScale(0.5, 0.5)
	end
	view.title.Text = options.title
	view.text.Text = options.text
	view.action.Text = options.action
	Ui.paint(view.action, options.color or COLOR.Good)
	-- Three buttons sit a row of narrower ones; the side ones move out to make room for the middle one.
	local three = options.alt ~= nil
	local width = if three then NARROW_WIDTH else BUTTON_WIDTH
	local side = (if three then NARROW_WIDTH / 2 + Ui.GAP else Ui.GAP / 2)
	view.alt.Visible = three
	view.alt.Text = if options.alt then options.alt.text else ""
	Ui.paint(view.alt, options.alt and options.alt.color or COLOR.Blue)
	view.cancel.Size = UDim2.fromOffset(width, Ui.TOUCH)
	view.cancel.Position = UDim2.new(0.5, -side, 0, view.cancel.Position.Y.Offset)
	view.action.Size = UDim2.fromOffset(width, Ui.TOUCH)
	view.action.Position = UDim2.new(0.5, side, 0, view.action.Position.Y.Offset)
	view.gui.Enabled = true
	Sounds.menu(true)
end

-- Closes an open box as if Cancel was pressed.
function ConfirmBox.cancel()
	close(false)
end

function ConfirmBox.isOpen(): boolean
	return current ~= nil
end

return ConfirmBox
