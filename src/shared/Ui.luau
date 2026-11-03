--!strict
-- Client only, used by both places: the one UI look (Tinker's Keep: dark wood framed in brass, cream text) and
-- its responsive layout. Every screen is made with `screen` (inside the safe area) and every top-level panel is
-- `scaled`: one UIScale for all, from the safe area's size against REFERENCE, so the same pixel layout fits a
-- phone and a 1080p screen; a panel taller than the safe area (less margins) shrinks a little more to fit it.
-- Inside a panel, keep laying things out in pixels.
-- Key hints ([F], [C] ...) only show with a keyboard (`key`, `hint`); `onLayout` runs a function now and
-- whenever that changes, so touch screens can keep their bottom corners free for touch controls. A device with
-- both touch and a keyboard switches with the last input it got. On touch screens every button is at least
-- `TAP` panel pixels tall (`tap`), about a fingertip on screen even at the smallest scale.
-- Studio tests can force the touch layout and the scale with the LocalPlayer's UiTouchTest (boolean) and
-- UiScaleTest (number) attributes. `toast` says why an action was refused.
-- Text never scales to its box: every label and button has a role (TEXT) with one size, so the same kind of text
-- is the same size everywhere whatever its length. Text that doesn't fit wraps, then ends in "...".
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Ui = {}

Ui.FONT = Enum.Font.FredokaOne
Ui.COLOR = table.freeze({
	Wood = Color3.fromRGB(74, 47, 30),
	WoodLight = Color3.fromRGB(112, 74, 47),
	WoodDark = Color3.fromRGB(36, 23, 14),
	-- Buttons that can't be used right now (too poor, sold, taken).
	Off = Color3.fromRGB(56, 39, 27),
	Brass = Color3.fromRGB(206, 156, 66),
	BrassDark = Color3.fromRGB(128, 90, 36),
	Cream = Color3.fromRGB(248, 235, 206),
	-- Text on brass, and every text outline.
	Ink = Color3.fromRGB(40, 25, 13),
	Coin = Color3.fromRGB(255, 214, 80),
	Build = Color3.fromRGB(130, 205, 255),
	Combat = Color3.fromRGB(255, 150, 70),
	Good = Color3.fromRGB(86, 148, 58),
	Bad = Color3.fromRGB(168, 64, 50),
	Blue = Color3.fromRGB(64, 108, 150),
	Sell = Color3.fromRGB(176, 120, 44),
	Robux = Color3.fromRGB(52, 140, 84),
	Warn = Color3.fromRGB(255, 140, 110),
	Health = Color3.fromRGB(125, 210, 95),
	Low = Color3.fromRGB(235, 70, 60),
	Core = Color3.fromRGB(90, 225, 245),
})
-- Text sizes in panel pixels, one per role: Hero (wave banner, end screen), Title (menu plaques, big counters),
-- Heading (panel and card titles), Body (most lines and buttons), Small (sub-lines, notes, fine print).
export type TextRole = "Hero" | "Title" | "Heading" | "Body" | "Small"
Ui.TEXT = table.freeze({
	Hero = 56,
	Title = 26,
	Heading = 20,
	Body = 16,
	Small = 13,
})
-- Gap between a top-level panel and the safe area's edge, in screen pixels.
Ui.MARGIN = 12
-- Inner padding of panels and gap between buttons, in panel pixels.
Ui.PAD = 8
Ui.GAP = 6

local COLOR = Ui.COLOR
local RADIUS = UDim.new(0, 12)
local BUTTON_RADIUS = UDim.new(0, 8)
local BORDER = 3
local BUTTON_BORDER = 2
local TEXT_OUTLINE = 0.35
-- How faded the text of a button that can't be used is.
local OFF_TEXT = 0.45
-- The safe-area size the panels were laid out for, and how far they may shrink or grow from it.
local REFERENCE = Vector2.new(1280, 720)
local MIN_SCALE = 0.55
local MAX_SCALE = 1.25
-- Room kept over a panel for a menu's title plaque, in screen pixels.
local PLAQUE_ROOM = 20
-- The smallest a touch target should be on screen, in screen pixels.
local TOUCH_TARGET = 44
local TOUCH_TEST = "UiTouchTest"
local SCALE_TEST = "UiScaleTest"
local testing = RunService:IsStudio()
-- The toast: seconds it stays up, then fades; its screen is over every menu.
local TOAST_TIME = 2
local TOAST_FADE = 0.3
local TOAST_ORDER = 20
local TOAST_HEIGHT = 40

-- Smallest button height on touch screens, in panel pixels: TOUCH_TARGET on screen at the smallest scale.
Ui.TAP = math.ceil(TOUCH_TARGET / MIN_SCALE)
-- On touch screens, how far down from the top margin the top-left stack (the match vote panel, then the managed
-- defense's card) reaches, in panel pixels; panels on the left edge go below it.
Ui.TOUCH_TOP_LEFT = Ui.TAP + 3 * Ui.PAD + Ui.GAP + 126

type LayoutListener = (touch: boolean) -> ()

-- Each scaled panel's UIScale and the panel.
local scales: { [UIScale]: GuiObject } = {}
local layoutListeners: { LayoutListener } = {}
local scale = 1
local probe: ScreenGui? = nil

-- A Studio test override from the LocalPlayer's attribute `name`, or nil.
local function test(name: string): unknown
	local player = Players.LocalPlayer
	return if testing and player then player:GetAttribute(name) else nil
end

-- Touch without a keyboard, or touch that was the last input on a device with both.
local function isTouchOnly(): boolean
	local forced = test(TOUCH_TEST)
	if typeof(forced) == "boolean" then
		return forced
	end
	if not UserInputService.TouchEnabled then
		return false
	end
	return not UserInputService.KeyboardEnabled or UserInputService:GetLastInputType() == Enum.UserInputType.Touch
end
local touchOnly = isTouchOnly()

local function rescale()
	local size = if probe then probe.AbsoluteSize else Vector2.zero
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local fit = math.min(size.X / REFERENCE.X, size.Y / REFERENCE.Y)
	local forced = test(SCALE_TEST)
	scale = if typeof(forced) == "number" then forced else math.clamp(math.round(fit * 100) / 100, MIN_SCALE, MAX_SCALE)
	-- A menu's plaque sticks out above it.
	local room = size.Y - 2 * Ui.MARGIN - PLAQUE_ROOM
	for uiScale, object in scales do
		local tall = object.Size.Y.Offset
		local fitted = if tall > 0 and object.Size.Y.Scale == 0
			then math.min(scale, math.floor(room / tall * 100) / 100)
			else scale
		if uiScale.Scale ~= fitted then
			uiScale.Scale = fitted
		end
	end
end

-- An empty screen in the safe area, measured every frame to set the scale (its AbsoluteSize signal doesn't fire
-- reliably, and it reads 800x600 until the first layout); made with the first scaled panel.
local function watchSize()
	if probe then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "UiProbe"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	probe = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	RunService.RenderStepped:Connect(rescale)
end

local function relayout()
	local now = isTouchOnly()
	if now == touchOnly then
		return
	end
	touchOnly = now
	for _, listener in layoutListeners do
		task.spawn(listener, touchOnly)
	end
end
UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(relayout)
UserInputService:GetPropertyChangedSignal("KeyboardEnabled"):Connect(relayout)
UserInputService.LastInputTypeChanged:Connect(relayout)
if testing and Players.LocalPlayer then
	Players.LocalPlayer:GetAttributeChangedSignal(TOUCH_TEST):Connect(relayout)
end

local function addCorner(parent: Instance, radius: UDim)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = radius
	corner.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = parent
	return stroke
end

-- Lit from above: the bottom of the background a little darker.
local function addShade(parent: Instance, bottom: number)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.new(bottom, bottom, bottom))
	gradient.Parent = parent
end

-- Gives `object` role `role`'s text size, wrapping and ending in "..." when it doesn't fit its box.
function Ui.text(object: TextLabel | TextButton, role: TextRole)
	local text = object :: TextLabel
	text.TextScaled = false
	text.TextSize = (Ui.TEXT :: any)[role]
	text.TextWrapped = true
	text.TextTruncate = Enum.TextTruncate.AtEnd
end

-- True on touch screens without a keyboard (or last touched): no key hints, bottom corners kept for touch
-- controls.
function Ui.touchOnly(): boolean
	return touchOnly
end

-- Calls `listener` now and whenever `touchOnly` changes.
function Ui.onLayout(listener: LayoutListener)
	table.insert(layoutListeners, listener)
	listener(touchOnly)
end

-- `height` for a button, raised to TAP on touch screens.
function Ui.tap(height: number): number
	return if touchOnly then math.max(height, Ui.TAP) else height
end

-- "[F] " for key `name`, or "" without a keyboard.
function Ui.key(name: string): string
	return if touchOnly then "" else `[{name}] `
end

-- `text` made of parts split by " · "; without a keyboard, the parts that start with a [key] are left out.
function Ui.hint(text: string): string
	if not touchOnly then
		return text
	end
	local kept = {}
	for _, part in string.split(text, " · ") do
		if string.sub(part, 1, 1) ~= "[" then
			table.insert(kept, part)
		end
	end
	return table.concat(kept, " · ")
end

-- A screen inside the safe area (clear of the top bar and notches).
function Ui.screen(name: string, displayOrder: number?): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = displayOrder or 0
	return gui
end

-- Makes `object` (a top-level panel) grow and shrink with the screen, around its AnchorPoint.
function Ui.scaled(object: GuiObject): UIScale
	local uiScale = Instance.new("UIScale")
	scales[uiScale] = object
	uiScale.Destroying:Connect(function()
		scales[uiScale] = nil
	end)
	watchSize()
	uiScale.Scale = scale
	uiScale.Parent = object
	return uiScale
end

-- A dark wood panel framed in brass.
function Ui.panel(parent: Instance, name: string): Frame
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.BackgroundColor3 = COLOR.Wood
	panel.BackgroundTransparency = 0.05
	panel.BorderSizePixel = 0
	addCorner(panel, RADIUS)
	addStroke(panel, COLOR.Brass, BORDER)
	addShade(panel, 0.8)
	panel.Parent = parent
	return panel
end

-- A big menu: a panel with brass rivets in its corners and `title` on a brass plaque across its top edge
-- (sticking out 17 pixels above it).
function Ui.menu(parent: Instance, name: string, title: string): Frame
	local panel = Ui.panel(parent, name)
	-- Takes clicks and taps on its background, so they don't reach the world or buttons under it.
	panel.Active = true
	for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		local rivet = Instance.new("Frame")
		rivet.Name = "Rivet"
		rivet.AnchorPoint = corner
		rivet.Position = UDim2.new(corner.X, if corner.X == 0 then 6 else -6, corner.Y, if corner.Y == 0 then 6 else -6)
		rivet.Size = UDim2.fromOffset(7, 7)
		rivet.BackgroundColor3 = COLOR.Brass
		rivet.ZIndex = 0
		rivet.Parent = panel
		addCorner(rivet, UDim.new(1, 0))
	end
	local plaque = Instance.new("TextLabel")
	plaque.Name = "Title"
	plaque.AnchorPoint = Vector2.new(0.5, 0.5)
	plaque.Position = UDim2.fromScale(0.5, 0)
	plaque.Size = UDim2.fromOffset(170, 34)
	plaque.AutomaticSize = Enum.AutomaticSize.X
	plaque.BackgroundColor3 = COLOR.Brass
	plaque.Font = Ui.FONT
	Ui.text(plaque, "Title")
	plaque.TextWrapped = false
	plaque.TextTruncate = Enum.TextTruncate.None
	plaque.TextColor3 = COLOR.Ink
	plaque.Text = title
	plaque.ZIndex = 3
	plaque.Parent = panel
	addCorner(plaque, BUTTON_RADIUS)
	addStroke(plaque, COLOR.BrassDark, BUTTON_BORDER)
	addShade(plaque, 0.75)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 14)
	padding.PaddingRight = UDim.new(0, 14)
	padding.Parent = plaque
	return panel
end

-- Cream text with a dark outline in role `role` (default Body). Place and size it yourself.
function Ui.label(parent: Instance, name: string, text: string?, role: TextRole?): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Font = Ui.FONT
	Ui.text(label, role or "Body")
	label.TextColor3 = COLOR.Cream
	label.TextStrokeColor3 = COLOR.Ink
	label.TextStrokeTransparency = TEXT_OUTLINE
	label.Text = text or ""
	label.Parent = parent
	return label
end

-- A label across `parent` (inset by PAD each side), `y` pixels down and `height` tall.
function Ui.line(parent: Instance, name: string, y: number, height: number, text: string?, role: TextRole?): TextLabel
	local label = Ui.label(parent, name, text, role)
	label.Position = UDim2.fromOffset(Ui.PAD, y)
	label.Size = UDim2.new(1, -2 * Ui.PAD, 0, height)
	return label
end

-- A chunky wood button with a brass rim, text in role `role` (default Body). Place and size it yourself; colour it
-- with `paint`.
function Ui.button(parent: Instance, name: string, text: string?, role: TextRole?): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.BackgroundColor3 = COLOR.WoodLight
	button.BorderSizePixel = 0
	button.Font = Ui.FONT
	Ui.text(button, role or "Body")
	button.TextColor3 = COLOR.Cream
	button.TextStrokeColor3 = COLOR.Ink
	button.TextStrokeTransparency = TEXT_OUTLINE
	button.Text = text or ""
	addCorner(button, BUTTON_RADIUS)
	addStroke(button, COLOR.BrassDark, BUTTON_BORDER)
	addShade(button, 0.78)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.PaddingTop = UDim.new(0, 2)
	padding.PaddingBottom = UDim.new(0, 2)
	padding.Parent = button
	button.Parent = parent
	return button
end

-- A menu's Close button (with key `key` shown with a keyboard): a small button in `menu`'s top right corner, or
-- on touch screens a round X a fingertip across, over the corner.
function Ui.closeButton(menu: Instance, key: string?): TextButton
	local close = Ui.button(menu, "Close")
	Ui.paint(close, COLOR.Bad)
	local corner = close:FindFirstChildOfClass("UICorner") :: UICorner
	Ui.onLayout(function(touch)
		close.AnchorPoint = if touch then Vector2.new(0.5, 0.5) else Vector2.new(1, 0)
		close.Position = if touch then UDim2.new(1, -Ui.TAP / 2, 0, 20) else UDim2.new(1, -Ui.PAD, 0, Ui.PAD)
		close.Size = if touch then UDim2.fromOffset(Ui.TAP, Ui.TAP) else UDim2.fromOffset(110, 30)
		close.ZIndex = if touch then 4 else 1
		corner.CornerRadius = if touch then UDim.new(0.5, 0) else BUTTON_RADIUS
		close.Text = if touch then "X" elseif key then `{Ui.key(key)}Close` else "Close"
	end)
	return close
end

-- A button in a row of `count` across `parent` (`width` pixels wide), at `column` (1-based).
function Ui.rowButton(
	parent: Instance,
	name: string,
	width: number,
	column: number,
	count: number,
	y: number,
	height: number
): TextButton
	local button = Ui.button(parent, name)
	Ui.placeInRow(button, width, column, count, y, height)
	return button
end

-- The tallest a scaled panel can be, in panel pixels, and still fit the screen at the current scale; a taller
-- one scrolls part of itself instead of shrinking (which would squeeze its text and buttons). Huge until the
-- screen is measured.
function Ui.fitHeight(): number
	local size = if probe then probe.AbsoluteSize else Vector2.zero
	if size.Y <= 0 then
		return math.huge
	end
	return math.floor((size.Y - 2 * Ui.MARGIN - PLAQUE_ROOM) / scale)
end

-- A vertical list inside a panel that scrolls by drag or wheel once its canvas is taller than it, with a brass
-- bar always shown, `thickness` wide (fits in the panel's PAD). Place, size and set its CanvasSize yourself.
function Ui.scroller(parent: Instance, name: string): ScrollingFrame
	local list = Instance.new("ScrollingFrame")
	list.Name = name
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = Ui.PAD
	list.ScrollBarImageColor3 = COLOR.Brass
	list.ScrollBarImageTransparency = 0
	list.VerticalScrollBarInset = Enum.ScrollBarInset.None
	list.Parent = parent
	return list
end

-- Places `object` as in `rowButton`.
function Ui.placeInRow(object: GuiObject, width: number, column: number, count: number, y: number, height: number)
	local each = (width - 2 * Ui.PAD - (count - 1) * Ui.GAP) / count
	object.Position = UDim2.fromOffset(Ui.PAD + (column - 1) * (each + Ui.GAP), y)
	object.Size = UDim2.fromOffset(each, height)
end

-- Colours `button` (default WoodLight); a button that can't be used gets faded text.
function Ui.paint(button: GuiButton, color: Color3?, usable: boolean?)
	button.BackgroundColor3 = color or COLOR.WoodLight
	local faded = if usable == false then OFF_TEXT else 0
	if button:IsA("TextButton") then
		button.TextTransparency = faded
		button.TextStrokeTransparency = TEXT_OUTLINE + (1 - TEXT_OUTLINE) * faded
	end
end

-- Rims `button` in bright cream (picked) or back in brass.
function Ui.highlight(button: GuiObject, on: boolean)
	local stroke = button:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if on then COLOR.Cream else COLOR.BrassDark
		stroke.Thickness = if on then BORDER else BUTTON_BORDER
	end
end

-- A meter: a dark trough rimmed in brass, its fill (size it by X scale) and a label over both.
function Ui.bar(parent: Instance, name: string): (Frame, Frame, TextLabel)
	local trough = Instance.new("Frame")
	trough.Name = name
	trough.BackgroundColor3 = COLOR.WoodDark
	trough.BorderSizePixel = 0
	addCorner(trough, BUTTON_RADIUS)
	addStroke(trough, COLOR.Brass, BUTTON_BORDER)
	trough.Parent = parent
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = COLOR.Health
	addCorner(fill, BUTTON_RADIUS)
	addShade(fill, 0.7)
	fill.Parent = trough
	local label = Ui.label(trough, "Label")
	label.Size = UDim2.fromScale(1, 1)
	label.ZIndex = 2
	return trough, fill, label
end

local toastLabel: TextLabel? = nil
-- Counts toasts, so an old one's fade-out leaves a newer one alone.
local toasts = 0
-- The running fade of the last toast.
local toastFades: { Tween } = {}

-- Shows `text` (why an action was refused: "Not enough coins · need 90") in a red pill at the top of the screen
-- for a moment, over every menu, with a little shake; a new one replaces it. `color` paints good news instead.
function Ui.toast(text: string, color: Color3?)
	local label = toastLabel
	if not label then
		local gui = Ui.screen("Toast", TOAST_ORDER)
		local made = Ui.label(gui, "Toast")
		made.AnchorPoint = Vector2.new(0.5, 0)
		made.Position = UDim2.new(0.5, 0, 0, Ui.MARGIN)
		made.Size = UDim2.fromOffset(0, TOAST_HEIGHT)
		made.AutomaticSize = Enum.AutomaticSize.X
		made.TextSize = Ui.TEXT.Heading
		made.TextWrapped = false
		made.TextTruncate = Enum.TextTruncate.None
		made.BackgroundColor3 = COLOR.Bad
		made.Visible = false
		addCorner(made, UDim.new(0.5, 0))
		addStroke(made, COLOR.Brass, BUTTON_BORDER)
		local padding = Instance.new("UIPadding")
		padding.PaddingLeft = UDim.new(0, 18)
		padding.PaddingRight = UDim.new(0, 18)
		padding.Parent = made
		Ui.scaled(made)
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		toastLabel = made
		label = made
	end
	local shown = label :: TextLabel
	local stroke = shown:FindFirstChildOfClass("UIStroke") :: UIStroke
	toasts += 1
	local mine = toasts
	-- A fade still running from the last toast would hide this one.
	for _, tween in toastFades do
		tween:Cancel()
	end
	table.clear(toastFades)
	shown.Text = text
	shown.BackgroundColor3 = color or COLOR.Bad
	shown.Visible = true
	shown.BackgroundTransparency = 0
	shown.TextTransparency = 0
	shown.TextStrokeTransparency = TEXT_OUTLINE
	stroke.Transparency = 0
	shown.Rotation = 4
	TweenService:Create(shown, TweenInfo.new(0.4, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
	task.delay(TOAST_TIME, function()
		if toasts ~= mine then
			return
		end
		local fade = TweenInfo.new(TOAST_FADE)
		toastFades = {
			TweenService:Create(
				shown,
				fade,
				{ BackgroundTransparency = 1, TextTransparency = 1, TextStrokeTransparency = 1 }
			),
			TweenService:Create(stroke, fade, { Transparency = 1 }),
		}
		for _, tween in toastFades do
			tween:Play()
		end
		task.delay(TOAST_FADE, function()
			if toasts == mine then
				shown.Visible = false
			end
		end)
	end)
end

return Ui
