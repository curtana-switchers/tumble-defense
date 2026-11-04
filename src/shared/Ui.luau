--!strict
-- Client only, used by both places: the one UI look (Tinker's Keep: dark wood framed in brass, cream text) and
-- its responsive layout. Every screen is made with `screen` (inside the safe area) and every top-level panel is
-- `scaled`: laid out in pixels for a phone's safe area (PHONE) at scale 1, grown for bigger screens by GROW of
-- the extra (a PC's panels grow, but don't swell to fill the screen), times the player's UI Scale setting
-- (`setUserScale`), never under MIN_SCALE, so the smallest text (Small) is at least MIN_TEXT pixels on screen
-- and a TOUCH-tall button a fingertip. A panel too big for the safe area shrinks to fit, down to MIN_SCALE; one
-- taller than `fitHeight` should scroll part of itself instead. Inside a panel, keep laying things out in pixels.
-- Screens not yet moved to that layout are `legacyScaled` (laid out for 1280x720, shrinking to 0.55 on a phone,
-- `legacyFitHeight`, `TAP`); 0.4.8.4 moves the last (the lobby menus) over.
-- Key hints ([F], [C] ...) only show with a keyboard and the Key hints setting on (`key`, `hint`); `onLayout`
-- runs a function now and whenever either changes, so touch screens can keep their bottom corners free for touch
-- controls. A device with both touch and a keyboard switches with the last input it got. On legacy touch screens
-- every button is at least `TAP` panel pixels tall (`tap`).
-- Studio tests can force the touch layout and the scale with the LocalPlayer's UiTouchTest (boolean) and
-- UiScaleTest (number, the phone-first scale before the setting) attributes. `toast` says why an action was
-- refused. While a menu (`menu`, `blurs`) shows, the world behind it is blurred (`setBlur` turns that off).
-- A place can reserve a band along the top of the screen (`setTopReserve`: the match's top bar); menus placed
-- with `belowTop` are centred and fitted under it, and `fitHeight` leaves it out. A `fullScreen` menu fills the
-- safe area (over the reserved band and the HUD) and is told its size in panel pixels to lay itself out.
-- Text never scales to its box: every label and button has a role (TEXT) with one size, so the same kind of text
-- is the same size everywhere whatever its length. Text that doesn't fit wraps, then ends in "...".
local Lighting = game:GetService("Lighting")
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
	-- Cancel and other quiet buttons.
	Grey = Color3.fromRGB(104, 96, 88),
	-- Badges: something to claim, afford or see.
	Badge = Color3.fromRGB(224, 52, 44),
})
-- Text sizes in panel pixels, one per role: Hero (wave banner, end screen), Title (menu plaques, big counters),
-- Heading (panel and card titles), Body (most lines and buttons), Small (sub-lines, notes; the smallest text).
export type TextRole = "Hero" | "Title" | "Heading" | "Body" | "Small"
Ui.TEXT = table.freeze({
	Hero = 48,
	Title = 24,
	Heading = 19,
	Body = 16,
	Small = 14,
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
-- Phone-first layout: the safe area panels are laid out for at scale 1 (a phone held sideways), the share of a
-- bigger screen's extra size they grow by, the smallest text on screen in pixels and the biggest scale.
local PHONE = Vector2.new(760, 320)
local GROW = 0.35
local MIN_TEXT = 12
local MAX_SCALE = 2.5
local MIN_SCALE = MIN_TEXT / Ui.TEXT.Small
-- Legacy layout: the safe-area size those panels were laid out for, and how far they may shrink or grow from it.
local LEGACY_REFERENCE = Vector2.new(1280, 720)
local LEGACY_MIN_SCALE = 0.55
local LEGACY_MAX_SCALE = 1.25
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
-- The blur behind open menus: its size, and how fast it eases in and out (higher is faster).
local BLUR_SIZE = 16
local BLUR_EASE = 12
-- The top right bar's screen (Settings, TEST), over the HUD and under menus.
local TOP_RIGHT_ORDER = 6
-- A tile's label height and badge size, in panel pixels.
local TILE_LABEL = 22
local TILE_BADGE = 24

-- The smallest button height in phone-first panels, in panel pixels: TOUCH_TARGET on screen at MIN_SCALE.
Ui.TOUCH = math.ceil(TOUCH_TARGET / MIN_SCALE)
-- Legacy screens: smallest button height on touch screens, in panel pixels (TOUCH_TARGET at their smallest scale).
Ui.TAP = math.ceil(TOUCH_TARGET / LEGACY_MIN_SCALE)

type LayoutListener = (touch: boolean) -> ()

-- Each scaled panel's UIScale and the panel, phone-first and legacy.
local scales: { [UIScale]: GuiObject } = {}
local legacyScales: { [UIScale]: GuiObject } = {}
local layoutListeners: { LayoutListener } = {}
local scaleListeners: { () -> () } = {}
local scale = 1
local legacyScale = 1
-- The UI Scale setting's multiplier.
local userScale = 1
local keyHints = true
local blurOn = true
-- Panels that blur the world while they show (menus).
local blurring: { [GuiObject]: true } = {}
local blur: BlurEffect? = nil
local topRight: Frame? = nil
local probe: ScreenGui? = nil
-- The reserved top band's height in screen pixels (`setTopReserve`) and the menus centred under it.
local topReserve: () -> number = function()
	return 0
end
local reserved = 0
local belowTopPanels: { [GuiObject]: true } = {}
-- Full-screen menus and what to tell when their size changes.
local fullPanels: { [GuiObject]: (size: Vector2) -> () } = {}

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

-- True when `object` and every GuiObject over it are visible, in an enabled screen in the PlayerGui.
local function showing(object: GuiObject): boolean
	local at: Instance? = object
	while at do
		if at:IsA("GuiObject") then
			if not at.Visible then
				return false
			end
		elseif at:IsA("ScreenGui") then
			return at.Enabled and at.Parent ~= nil and at.Parent:IsA("PlayerGui")
		end
		at = at.Parent
	end
	return false
end

-- Eases the blur in while a blurring panel shows (and the setting is on), out otherwise.
local function updateBlur(dt: number)
	local wanted = false
	if blurOn then
		for object in blurring do
			if showing(object) then
				wanted = true
				break
			end
		end
	end
	local effect = blur
	if not effect then
		if not wanted then
			return
		end
		local made = Instance.new("BlurEffect")
		made.Name = "MenuBlur"
		made.Size = 0
		made.Parent = Lighting
		blur = made
		effect = made
	end
	local shown = effect :: BlurEffect
	local target = if wanted then BLUR_SIZE else 0
	shown.Size += (target - shown.Size) * math.min(1, dt * BLUR_EASE)
	if math.abs(target - shown.Size) < 0.2 then
		shown.Size = target
	end
	shown.Enabled = shown.Size > 0
end

-- Each panel's scale: `base`, shrunk (down to `floor`) so one with a fixed pixel size fits `room` (legacy panels:
-- its height only; `belowTop` panels: under the reserved band).
local function fitAll(all: { [UIScale]: GuiObject }, base: number, floor: number, room: Vector2)
	for uiScale, object in all do
		local fitted = base
		local size = object.Size
		if size.Y.Offset > 0 and size.Y.Scale == 0 then
			local roomY = if belowTopPanels[object] then room.Y - reserved else room.Y
			fitted = math.min(fitted, math.floor(roomY / size.Y.Offset * 100) / 100)
		end
		if size.X.Offset > 0 and size.X.Scale == 0 and all == scales then
			fitted = math.min(fitted, math.floor(room.X / size.X.Offset * 100) / 100)
		end
		fitted = math.max(fitted, math.min(floor, base))
		if uiScale.Scale ~= fitted then
			uiScale.Scale = fitted
		end
	end
end

local function rescale(dt: number)
	updateBlur(dt)
	local size = if probe then probe.AbsoluteSize else Vector2.zero
	if size.X <= 0 or size.Y <= 0 then
		return
	end
	local forced = test(SCALE_TEST)
	local fit = math.min(size.X / PHONE.X, size.Y / PHONE.Y)
	local base = if fit > 1 then 1 + (fit - 1) * GROW else fit
	if typeof(forced) == "number" then
		base = forced
	end
	local nextScale = math.clamp(math.round(base * userScale * 100) / 100, MIN_SCALE, MAX_SCALE)
	local legacyFit = math.min(size.X / LEGACY_REFERENCE.X, size.Y / LEGACY_REFERENCE.Y)
	local legacyBase = math.clamp(math.round(legacyFit * 100) / 100, LEGACY_MIN_SCALE, LEGACY_MAX_SCALE)
	if typeof(forced) == "number" then
		-- A phone-first scale of 1 is a phone, where legacy panels sit at their smallest.
		legacyBase = forced * LEGACY_MIN_SCALE
	end
	local nextLegacy = math.round(legacyBase * userScale * 100) / 100
	local changed = nextScale ~= scale or nextLegacy ~= legacyScale
	scale, legacyScale = nextScale, nextLegacy
	reserved = math.max(0, topReserve())
	-- Centred in the safe area, or under the reserved band (and its plaque under that).
	local middle = if reserved > 0 then math.floor((reserved + PLAQUE_ROOM + size.Y) / 2) else size.Y / 2
	for object in belowTopPanels do
		object.AnchorPoint = Vector2.new(0.5, 0.5)
		object.Position = UDim2.new(0.5, 0, 0, middle)
	end
	-- A menu's plaque sticks out above it.
	local room = Vector2.new(size.X - 2 * Ui.MARGIN, size.Y - 2 * Ui.MARGIN - PLAQUE_ROOM)
	for object, sized in fullPanels do
		local fill = Vector2.new(math.floor(room.X / scale), math.floor(room.Y / scale))
		object.AnchorPoint = Vector2.new(0.5, 0.5)
		object.Position = UDim2.new(0.5, 0, 0.5, PLAQUE_ROOM / 2)
		if object.Size.X.Offset ~= fill.X or object.Size.Y.Offset ~= fill.Y then
			object.Size = UDim2.fromOffset(fill.X, fill.Y)
			task.spawn(sized, fill)
		end
	end
	fitAll(scales, scale, MIN_SCALE, room)
	fitAll(legacyScales, legacyScale, 0, room)
	if changed then
		for _, listener in scaleListeners do
			task.spawn(listener)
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

local function relayout(force: boolean?)
	local now = isTouchOnly()
	if now == touchOnly and not force then
		return
	end
	touchOnly = now
	for _, listener in layoutListeners do
		task.spawn(listener, touchOnly)
	end
end
UserInputService:GetPropertyChangedSignal("TouchEnabled"):Connect(function()
	relayout()
end)
UserInputService:GetPropertyChangedSignal("KeyboardEnabled"):Connect(function()
	relayout()
end)
UserInputService.LastInputTypeChanged:Connect(function()
	relayout()
end)
if testing and Players.LocalPlayer then
	Players.LocalPlayer:GetAttributeChangedSignal(TOUCH_TEST):Connect(function()
		relayout()
	end)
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

-- "[F] " for key `name`, or "" without a keyboard or with key hints off.
function Ui.key(name: string): string
	return if touchOnly or not keyHints then "" else `[{name}] `
end

-- `text` made of parts split by " · "; without a keyboard (or key hints), the parts that start with a [key] are
-- left out.
function Ui.hint(text: string): string
	if not touchOnly and keyHints then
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

local function addScale(all: { [UIScale]: GuiObject }, object: GuiObject, now: number): UIScale
	local uiScale = Instance.new("UIScale")
	all[uiScale] = object
	uiScale.Destroying:Connect(function()
		all[uiScale] = nil
	end)
	watchSize()
	uiScale.Scale = now
	uiScale.Parent = object
	return uiScale
end

-- Makes `object` (a top-level panel laid out phone-first) grow and shrink with the screen, around its AnchorPoint.
function Ui.scaled(object: GuiObject): UIScale
	return addScale(scales, object, scale)
end

-- Legacy screens (laid out for 1280x720): makes `object` grow and shrink with the screen.
function Ui.legacyScaled(object: GuiObject): UIScale
	return addScale(legacyScales, object, legacyScale)
end

-- The phone-first scale now (before a panel's own fit), so screen pixels = panel pixels x this.
function Ui.scale(): number
	return scale
end

-- Calls `listener` whenever the scales change (screen size or the UI Scale setting).
function Ui.onScale(listener: () -> ())
	table.insert(scaleListeners, listener)
end

-- The UI Scale setting: every panel's scale is multiplied by `multiplier`.
function Ui.setUserScale(multiplier: number)
	userScale = multiplier
end

-- The Key hints setting: off hides every [key] hint, as on touch screens.
function Ui.setKeyHints(on: boolean)
	if keyHints ~= on then
		keyHints = on
		relayout(true)
	end
end

-- The Menu blur setting.
function Ui.setBlur(on: boolean)
	blurOn = on
end

-- Reserves a band `getter()` screen pixels tall along the safe area's top (read every frame; 0 for none), which
-- `belowTop` menus stay under.
function Ui.setTopReserve(getter: () -> number)
	topReserve = getter
end

-- Keeps `object` (a top-level menu) centred in the safe area under the reserved top band, fitted to the room left.
function Ui.belowTop(object: GuiObject)
	belowTopPanels[object] = true
	object.Destroying:Connect(function()
		belowTopPanels[object] = nil
	end)
	watchSize()
end

-- Makes `object` (a top-level phone-first menu, `scaled`) fill the safe area under its plaque, over the reserved
-- top band; `sized(size)` hears its size in panel pixels (at least the phone's room) once measured and on changes.
function Ui.fullScreen(object: GuiObject, sized: (size: Vector2) -> ())
	fullPanels[object] = sized
	object.Destroying:Connect(function()
		fullPanels[object] = nil
	end)
	watchSize()
end

-- Blurs the world behind `object` while it shows (menus do this already).
function Ui.blurs(object: GuiObject)
	blurring[object] = true
	object.Destroying:Connect(function()
		blurring[object] = nil
	end)
	watchSize()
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
	Ui.blurs(panel)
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

-- A menu's Close button (with key `key` shown with a keyboard). Phone-first menus (`phone`): a round X a fingertip
-- across inside the top right corner, clear of the title plaque (keep the header row, TOUCH tall, free of
-- content on the right). Legacy menus: a small button in the top right corner, or on touch screens a round X
-- over the corner (they have no room for it inside).
function Ui.closeButton(menu: Instance, key: string?, phone: boolean?): TextButton
	local close = Ui.button(menu, "Close")
	Ui.paint(close, COLOR.Bad)
	local corner = close:FindFirstChildOfClass("UICorner") :: UICorner
	close.ZIndex = 4
	Ui.onLayout(function(touch)
		local round = phone or touch
		local across = if phone then Ui.TOUCH else Ui.TAP
		local over = touch and not phone
		close.AnchorPoint = if over then Vector2.new(0.5, 0.5) else Vector2.new(1, 0)
		close.Position = if over then UDim2.new(1, -Ui.TAP / 2, 0, 20) else UDim2.new(1, -Ui.PAD, 0, Ui.PAD)
		close.Size = if round then UDim2.fromOffset(across, across) else UDim2.fromOffset(110, 30)
		corner.CornerRadius = if round then UDim.new(0.5, 0) else BUTTON_RADIUS
		close.TextSize = if round then Ui.TEXT.Title else Ui.TEXT.Body
		close.Text = if round then "X" elseif key then `{Ui.key(key)}Close` else "Close"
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

local function fitFor(now: number): number
	local size = if probe then probe.AbsoluteSize else Vector2.zero
	if size.Y <= 0 then
		return math.huge
	end
	return math.floor((size.Y - 2 * Ui.MARGIN - PLAQUE_ROOM - reserved) / now)
end

-- The tallest a phone-first panel can be, in panel pixels, and still fit the screen at the current scale; a
-- taller one should scroll part of itself instead of shrinking. Huge until the screen is measured.
function Ui.fitHeight(): number
	return fitFor(scale)
end

-- `fitHeight` for legacy panels.
function Ui.legacyFitHeight(): number
	return fitFor(legacyScale)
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

-- The top right bar, made on first use: a phone-first row of TOUCH-tall buttons in the safe area's top right
-- corner (clear of Roblox's own buttons), left to right by LayoutOrder (Settings, last, in the corner; TEST).
function Ui.topRight(): Frame
	local made = topRight
	if made then
		return made
	end
	local gui = Ui.screen("TopRight", TOP_RIGHT_ORDER)
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.BackgroundTransparency = 1
	bar.AnchorPoint = Vector2.new(1, 0)
	bar.Position = UDim2.new(1, -Ui.MARGIN, 0, Ui.MARGIN)
	bar.Size = UDim2.fromOffset(0, Ui.TOUCH)
	bar.AutomaticSize = Enum.AutomaticSize.X
	bar.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, Ui.GAP)
	layout.Parent = bar
	Ui.scaled(bar)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	topRight = bar
	return bar
end

-- How far down from the safe area's top the top right bar reaches, in screen pixels (panels on the right edge
-- go below it; `onScale` says when it changes).
function Ui.topRightBottom(): number
	return Ui.MARGIN + Ui.TOUCH * scale + Ui.GAP
end

export type Tile = {
	button: TextButton,
	-- Draw the tile's picture in here (Icons.make, a Thumbnail ...).
	picture: Frame,
	label: TextLabel,
	-- Shows the red badge with `count` in it (true: a "!"; 0, false or nil: hidden).
	setBadge: (count: (number | boolean)?) -> (),
}

-- A picture tile button (phone-first): a picture over a one-word label `text`, with a red badge in its top right
-- corner for something to claim, afford or see. Place and size it yourself (square, at least TOUCH across).
function Ui.tile(parent: Instance, name: string, text: string): Tile
	local button = Ui.button(parent, name)
	local padding = button:FindFirstChildOfClass("UIPadding")
	if padding then
		padding:Destroy()
	end
	local picture = Instance.new("Frame")
	picture.Name = "Picture"
	picture.BackgroundTransparency = 1
	picture.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD)
	picture.Size = UDim2.new(1, -2 * Ui.PAD, 1, -Ui.PAD - TILE_LABEL - 2)
	picture.Parent = button
	local label = Ui.label(button, "Label", text, "Body")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -2)
	label.Size = UDim2.new(1, -4, 0, TILE_LABEL)
	label.TextWrapped = false
	local badge = Ui.label(button, "Badge", "", "Small")
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Position = UDim2.new(1, -6, 0, 6)
	badge.Size = UDim2.fromOffset(TILE_BADGE, TILE_BADGE)
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.TextWrapped = false
	badge.TextTruncate = Enum.TextTruncate.None
	badge.BackgroundColor3 = COLOR.Badge
	badge.BackgroundTransparency = 0
	badge.ZIndex = 5
	badge.Visible = false
	addCorner(badge, UDim.new(0.5, 0))
	addStroke(badge, COLOR.Cream, BUTTON_BORDER)
	local badgePad = Instance.new("UIPadding")
	badgePad.PaddingLeft = UDim.new(0, 6)
	badgePad.PaddingRight = UDim.new(0, 6)
	badgePad.Parent = badge
	local function setBadge(count: (number | boolean)?)
		local shown = count == true or (type(count) == "number" and count > 0)
		badge.Visible = shown
		badge.Text = if type(count) == "number" then (if count > 99 then "99+" else tostring(count)) else "!"
	end
	return { button = button, picture = picture, label = label, setBadge = setBadge }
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
