--!strict
-- Client only, used by both places: the one UI look (glass, 0.9.1.0: see-through black panels with a light rim,
-- glass buttons, gradient colours, a gold accent; cream text) and its responsive layout. Colour a button with
-- `paint` and any other box with `fill`: neutral colours (WoodLight, Grey, Off, WoodDark) turn to glass, the others
-- to a lit gradient. The world's wood and brass (signs, boards) and the icons keep the old colours: `WORLD`. Every screen is made with `screen` (inside the safe area) and every top-level panel is
-- `scaled`: laid out in pixels for a phone's safe area (PHONE) at scale 1, grown for bigger screens by GROW of
-- the extra (a PC's panels grow, but don't swell to fill the screen), times the player's UI Scale setting
-- (`setUserScale`), never under MIN_SCALE, so the smallest text (Small) is at least MIN_TEXT pixels on screen
-- and a TOUCH-tall button a fingertip. A panel too big for the safe area shrinks to fit, down to MIN_SCALE; one
-- taller than `fitHeight` should scroll part of itself instead. Inside a panel, keep laying things out in pixels.
-- Key hints ([F], [C] ...) only show with a keyboard and the Key hints setting on (`key`, `hint`); `onLayout`
-- runs a function now and whenever either changes, so touch screens can keep their bottom corners free for touch
-- controls. A device with both touch and a keyboard switches with the last input it got.
-- Studio tests can force the touch layout and the scale with the LocalPlayer's UiTouchTest (boolean) and
-- UiScaleTest (number, the phone-first scale before the setting) attributes. `toast` says why an action was
-- refused, mid-screen; `newsToast` shows good news over the match's loadout bar (`setNewsAnchor`). While a menu (`menu`, `blurs`) shows, the world behind it is blurred (`setBlur` turns that off); a scaled one
-- pops in with an overshoot and shrinks out when its own Visible hides it (shown, unclickable, POP_CLOSE s longer).
-- A place can reserve a band along the top of the screen (`setTopReserve`: the match's top bar); menus placed
-- with `belowTop` are centred and fitted under it, and `fitHeight` leaves it out. Roblox's top bar strip (outside
-- the safe area) is free between its corner buttons: where a MENU_WIDTH menu clears them, menus too tall for the
-- safe area reach up into it, their bottoms where they were (user 2026-11-07: taller windows); where only a plaque
-- clears them (phones), the plaques go up into it instead (user 2026-11-11). A `fullScreen` menu fills the
-- safe area on a phone (over the reserved band and the HUD); on bigger screens it keeps a spacer around it and stops
-- growing at FULL_MAX (or its own biggest size), so it stays a contained panel. It is told its size in panel pixels
-- to lay itself out. A menu with a `backdrop` (full-screen ones, Menu, Settings) hides the screens behind it.
-- Text never scales to its box: every label and button has a role (TEXT) with one size, so the same kind of text
-- is the same size everywhere whatever its length. Text that doesn't fit wraps, then ends in "...".
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Ui = {}

Ui.FONT = Enum.Font.FredokaOne
-- The names are the old wood-and-brass look's; `fill` and `paint` turn the neutral ones (Wood*, Grey, Off) to glass.
Ui.COLOR = table.freeze({
	-- Panels (glass over black), neutral boxes and buttons (light glass), wells and troughs (dark glass).
	Wood = Color3.fromRGB(22, 21, 28),
	WoodLight = Color3.fromRGB(62, 62, 74),
	WoodDark = Color3.fromRGB(8, 8, 12),
	-- Buttons that can't be used right now (too poor, sold, taken): faint glass.
	Off = Color3.fromRGB(44, 44, 52),
	-- The gold accent (filled: a gradient into Accent), and quiet rims.
	Brass = Color3.fromRGB(255, 204, 84),
	BrassDark = Color3.fromRGB(128, 128, 146),
	Accent = Color3.fromRGB(255, 132, 48),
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
	-- The melee shield over a player's HP.
	Shield = Color3.fromRGB(150, 190, 235),
	Core = Color3.fromRGB(90, 225, 245),
	-- Cancel and other quiet buttons: a little brighter glass.
	Grey = Color3.fromRGB(96, 96, 108),
	-- Badges: something to claim, afford or see.
	Badge = Color3.fromRGB(224, 52, 44),
	-- The VIP pass's gold (its line over heads, its chat tag).
	Vip = Color3.fromRGB(255, 205, 50),
})
-- The old look's wood and brass, for things in the world (boards, signs) and the icons' drawings.
Ui.WORLD = table.freeze({
	Wood = Color3.fromRGB(74, 47, 30),
	WoodLight = Color3.fromRGB(112, 74, 47),
	WoodDark = Color3.fromRGB(36, 23, 14),
	Brass = Color3.fromRGB(206, 156, 66),
	BrassDark = Color3.fromRGB(128, 90, 36),
	Grey = Color3.fromRGB(104, 96, 88),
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
-- The tallest a big menu (full-screen or the lobby's) grows on a big screen, in panel pixels: tall enough that it
-- fills the height a PC gives it (user 2026-11-11: no unused room above the shop), short of a thin tower on 4K.
Ui.MENU_HEIGHT = 800

local COLOR = Ui.COLOR
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local RADIUS = UDim.new(0, 16)
local BUTTON_RADIUS = UDim.new(0, 10)
-- Rims: a picked button's, and every other one's (thin glass edges).
local BORDER = 2.5
local BUTTON_BORDER = 1.5
local TEXT_OUTLINE = 0.35
-- Glass: a panel's see-through-ness and its top and bottom tint; how see-through each neutral fill is (light glass,
-- quiet buttons, unusable ones, dark wells); a rim's see-through-ness at its top and bottom.
local PANEL_GLASS = 0.25
local PANEL_TOP = Color3.fromRGB(28, 27, 36)
local PANEL_BOTTOM = BLACK
local GLASS = 0.9
local GLASS_GREY = 0.82
local GLASS_OFF = 0.95
local GLASS_DARK = 0.45
local RIM_TOP = 0.45
local RIM_BOTTOM = 0.92
-- A picked tab's solid white rim's see-through-ness (`select`).
local SELECT_RIM = 0.5
-- A coloured fill's top: its colour this far to white (it shades down to the colour itself).
local LIT = 0.28
-- How faded the text of a button that can't be used is.
local OFF_TEXT = 0.45
-- Phone-first layout: the safe area panels are laid out for at scale 1 (a phone held sideways), the share of a
-- bigger screen's extra size they grow by, the smallest text on screen in pixels and the biggest scale.
local PHONE = Vector2.new(760, 320)
local GROW = 0.35
local MIN_TEXT = 12
local MAX_SCALE = 2.5
local MIN_SCALE = MIN_TEXT / Ui.TEXT.Small
-- A menu's title plaque: its height, and how far it reaches down into the menu (over the rim only, clear of the
-- header row), in panel pixels; the rest sticks out above, and room is kept for it.
local PLAQUE_HEIGHT = 34
local PLAQUE_IN = 6
local PLAQUE_OUT = PLAQUE_HEIGHT - PLAQUE_IN
-- The widest plaque (a long title, TESTING RANGE), in panel pixels, that must clear the top bar strip's buttons
-- for plaques to go up into it.
local PLAQUE_CLEAR = 240
-- Full-screen menus: the room a phone gives them (never less), the spacer kept around them on bigger screens and
-- their biggest size, in panel pixels; the backdrop's darkness.
local FULL_MIN = Vector2.new(PHONE.X - 2 * Ui.MARGIN, PHONE.Y - 2 * Ui.MARGIN - PLAQUE_OUT)
local FULL_SPACER = 40
local FULL_MAX = Vector2.new(980, Ui.MENU_HEIGHT)
local BACKDROP_TRANSPARENCY = 0.3
-- The width every big menu shares (the lobby's, the loadout menu's), in panel pixels, for `above`.
local MENU_WIDTH = 620
local BACKDROP_Z = 4
-- The smallest a touch target should be on screen, in screen pixels.
local TOUCH_TARGET = 44
local TOUCH_TEST = "UiTouchTest"
local SCALE_TEST = "UiScaleTest"
local testing = RunService:IsStudio()
-- The toast: seconds it stays up, then fades; its screen is over every menu. It sits TOAST_ABOVE screen pixels
-- over the screen's middle (the crosshair).
local TOAST_ABOVE = 48
local TOAST_TIME = 2
local TOAST_FADE = 0.3
local TOAST_ORDER = 20
local TOAST_HEIGHT = 40
-- The blur behind open menus: its size, and how fast it eases in and out (higher is faster).
local BLUR_SIZE = 16
local BLUR_EASE = 12
-- A menu (`blurs`, scaled) opening scales in from POP_FROM with a slight overshoot as its backdrop fades in; closing
-- it shrinks back to POP_FROM and fades out first, unclickable, then hides (seconds).
local POP_FROM = 0.85
local POP_OPEN = 0.15
local POP_CLOSE = 0.1
-- A slide-in toast (good news) rises TOAST_SLIDE screen pixels into place with a bounce, in TOAST_SLIDE_TIME s.
local TOAST_SLIDE = 36
local TOAST_SLIDE_TIME = 0.35
-- The top right bar's screen (Settings, TEST), over the HUD and under menus.
local TOP_RIGHT_ORDER = 6
-- A check box's box, in panel pixels.
local CHECK_BOX = 30
-- A tile's label height and badge size, in panel pixels.
local TILE_LABEL = 22
local TILE_BADGE = 24
-- A tile's key pill (`Ui.tile` setKey), as tall as the build bar's (FormTile).
local TILE_KEY = 17

-- The smallest button height in phone-first panels, in panel pixels: TOUCH_TARGET on screen at MIN_SCALE.
Ui.TOUCH = math.ceil(TOUCH_TARGET / MIN_SCALE)

type LayoutListener = (touch: boolean) -> ()

-- Each scaled panel's UIScale and the panel.
local scales: { [UIScale]: GuiObject } = {}
local layoutListeners: { LayoutListener } = {}
local scaleListeners: { () -> () } = {}
local scale = 1
-- The UI Scale setting's multiplier.
local userScale = 1
local keyHints = true
local blurOn = true
-- Panels that blur the world while they show (menus).
local blurring: { [GuiObject]: true } = {}
-- Each scaled panel's UIScale by panel; menus that showed last frame; menus opening or closing (`closing`: kept
-- on screen by `hold` until it ends) since `began`.
local scaleOf: { [GuiObject]: UIScale } = {}
local wasShown: { [GuiObject]: boolean } = {}
local pops: { [GuiObject]: { began: number, closing: boolean } } = {}
-- True while Ui itself sets a closing menu's Visible.
local holding = false
local blur: BlurEffect? = nil
local topRight: Frame? = nil
-- Screen pixels the top right bar is raised into Roblox's top bar strip (`topLift`).
local topRightLift = 0
local probe: ScreenGui? = nil
-- The reserved top band's height in screen pixels (`setTopReserve`) and the menus centred under it.
local topReserve: () -> number = function()
	return 0
end
local reserved = 0
-- Screen pixels of Roblox's top bar strip a centred menu can reach up into: all of it where a MENU_WIDTH menu
-- clears the strip's buttons, else its plaque's height where a PLAQUE_CLEAR plaque does, else 0.
local above = 0
local belowTopPanels: { [GuiObject]: true } = {}
-- Menus centred in the whole safe area, over the reserved band (`centred`).
local centredPanels: { [GuiObject]: true } = {}
-- Full-screen menus: what to tell when their size changes, their own biggest size (none: FULL_MAX with a
-- spacer), their scale (`rescale`: the UI Scale setting grows them only while they keep their phone room) and the
-- height they fill at it in screen pixels. Menus with a backdrop, and their backdrops.
local fullPanels: { [GuiObject]: { sized: (size: Vector2) -> (), most: Vector2?, scale: number?, tall: number? } } = {}
local backdrops: { [GuiObject]: Frame } = {}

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

-- Whether what `object` sits in shows (`object`'s own Visible aside).
local function parentShowing(object: GuiObject): boolean
	local parent = object.Parent
	if parent and parent:IsA("GuiObject") then
		return showing(parent)
	elseif parent and parent:IsA("ScreenGui") then
		return parent.Enabled and parent.Parent ~= nil and parent.Parent:IsA("PlayerGui")
	end
	return false
end

-- Ends a menu's close: hides it for real.
local function endClose(object: GuiObject)
	pops[object] = nil
	wasShown[object] = false
	holding = true
	object.Visible = false
	holding = false
	object.Interactable = true
end

-- Starts `object`'s shrink: shown again, unclickable, until it ends.
local function startClose(object: GuiObject)
	pops[object] = { began = os.clock(), closing = true }
	object.Interactable = false
	holding = true
	object.Visible = true
	holding = false
end

-- Starts `object`'s pop, at its start size now (it may open after this frame's rescale).
local function startOpen(object: GuiObject)
	pops[object] = { began = os.clock(), closing = false }
	local uiScale = scaleOf[object]
	if uiScale then
		uiScale.Scale *= POP_FROM
	end
	local backdrop = backdrops[object]
	if backdrop then
		backdrop.BackgroundTransparency = 1
	end
end

-- Starts a scaled menu's pop when it opens, and its shrink when its own Visible hid it (shown again, unclickable,
-- until the shrink ends); ends finished pops.
local function updatePops()
	local now = os.clock()
	for object in blurring do
		local pop = pops[object]
		if pop and now - pop.began >= (if pop.closing then POP_CLOSE else POP_OPEN) then
			if pop.closing then
				endClose(object)
			else
				pops[object] = nil
			end
		end
		local shown = showing(object)
		if shown ~= (wasShown[object] == true) and not (pops[object] and pops[object].closing) then
			wasShown[object] = shown
			if scaleOf[object] then
				if shown then
					startOpen(object)
				elseif not object.Visible and parentShowing(object) then
					startClose(object)
				else
					pops[object] = nil
				end
			end
		end
	end
end

-- How far through its pop `object` is: its scale's multiplier and its backdrop's share of full darkness.
local function popAt(object: GuiObject): (number, number)
	local pop = pops[object]
	if not pop then
		return 1, 1
	end
	local t = os.clock() - pop.began
	if pop.closing then
		local alpha = math.clamp(t / POP_CLOSE, 0, 1)
		return 1 - (1 - POP_FROM) * TweenService:GetValue(alpha, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			1 - alpha
	end
	local alpha = math.clamp(t / POP_OPEN, 0, 1)
	return POP_FROM + (1 - POP_FROM) * TweenService:GetValue(alpha, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		alpha
end

-- Each panel's scale: `base` (a full-screen menu's own), shrunk (down to `floor`) so one with a fixed pixel size
-- fits `room` (`belowTop` panels: under the reserved band).
local function fitAll(shared: number, floor: number, room: Vector2)
	for uiScale, object in scales do
		local full = fullPanels[object]
		local base = if full and full.scale then full.scale else shared
		local fitted = base
		local size = object.Size
		if size.Y.Offset > 0 and size.Y.Scale == 0 then
			local roomY = if belowTopPanels[object]
				then room.Y - reserved + (if reserved > 0 then 0 else above)
				elseif full then full.tall or room.Y + above
				else room.Y
			fitted = math.min(fitted, math.floor(roomY / size.Y.Offset * 100) / 100)
		end
		if size.X.Offset > 0 and size.X.Scale == 0 then
			fitted = math.min(fitted, math.floor(room.X / size.X.Offset * 100) / 100)
		end
		fitted = math.max(fitted, math.min(floor, base)) * (popAt(object))
		if uiScale.Scale ~= fitted then
			uiScale.Scale = fitted
		end
	end
end

local function rescale(dt: number)
	updatePops()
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
	-- The scale without the UI Scale setting (full-screen menus never shrink past it).
	local plain = math.clamp(math.round(base * 100) / 100, MIN_SCALE, MAX_SCALE)
	local changed = nextScale ~= scale
	scale = nextScale
	reserved = math.max(0, topReserve())
	local camera = workspace.CurrentCamera
	-- How far a centred menu at scale `at` reaches up into Roblox's top bar strip (`above`).
	local function reach(at: number): number
		if not camera then
			return 0
		end
		local free = GuiService.TopbarInset
		local view = camera.ViewportSize
		local function clears(width: number): boolean
			local from = (view.X - width) / 2
			return from >= free.Min.X + Ui.MARGIN and from + width <= free.Max.X - Ui.MARGIN
		end
		local inset = GuiService:GetGuiInset().Y
		if clears(MENU_WIDTH * at + 2 * BORDER) then
			return inset
		elseif clears(PLAQUE_CLEAR * at) then
			-- Only the plaque fits between the buttons (phones): it goes up into the strip, the menu under it.
			return math.min(PLAQUE_OUT * at, inset)
		end
		return 0
	end
	above = reach(scale)
	-- How far up a menu `height` screen pixels tall (and its plaque) moves to fit, its bottom staying put; `at` and
	-- `up` for a menu at its own scale (full-screen menus).
	local function lift(height: number, room: number, at: number?, up: number?): number
		local plaque = PLAQUE_OUT * (at or scale)
		return math.floor(math.clamp(height + plaque + 2 * Ui.MARGIN - room, 0, up or above) / 2)
	end
	-- Centred in the safe area, or under the reserved band (and its plaque under that).
	-- The plaque's room in screen pixels.
	local plaqueRoom = PLAQUE_OUT * scale
	local middle = if reserved > 0
		then math.floor((reserved + plaqueRoom + size.Y) / 2)
		else math.floor((plaqueRoom + size.Y) / 2)
	for object in belowTopPanels do
		object.AnchorPoint = Vector2.new(0.5, 0.5)
		local up = if reserved > 0 then 0 else lift(object.AbsoluteSize.Y, size.Y)
		object.Position = UDim2.new(0.5, 0, 0, middle - up)
	end
	for object in centredPanels do
		object.AnchorPoint = Vector2.new(0.5, 0.5)
		object.Position = UDim2.new(0.5, 0, 0, math.floor((plaqueRoom + size.Y) / 2))
	end
	-- A menu's plaque sticks out above it.
	local room = Vector2.new(size.X - 2 * Ui.MARGIN, size.Y - 2 * Ui.MARGIN - plaqueRoom)
	for object, backdrop in backdrops do
		backdrop.Visible = object.Visible
		local _, dark = popAt(object)
		backdrop.BackgroundTransparency = 1 - (1 - BACKDROP_TRANSPARENCY) * dark
	end
	for object, full in fullPanels do
		local most = full.most
		local cap = most or FULL_MAX
		-- The UI Scale setting grows a full-screen menu only while it keeps a phone's room (its biggest size if
		-- smaller), so its header never crowds; it never shrinks past the plain scale (Small still shrinks it).
		local least = Vector2.new(math.min(FULL_MIN.X, cap.X), math.min(FULL_MIN.Y, cap.Y))
		-- The biggest scale `at` or under whose height (under its plaque, up into the strip as far as it reaches)
		-- keeps that room: a smaller menu reaches up as far or further.
		local function down(at: number): number
			return math.min(at, (size.Y - 2 * Ui.MARGIN + reach(at)) / (least.Y + PLAQUE_OUT))
		end
		local fits = down(math.min(scale, room.X / least.X))
		local own = math.min(scale, math.max(plain, math.floor(fits * 100) / 100))
		-- Its height to fill at its own scale (screen pixels): under its own plaque, up into the strip as far as it
		-- reaches at that scale.
		local up = if own == scale then above else reach(own)
		local tall = size.Y - 2 * Ui.MARGIN - PLAQUE_OUT * own + up
		full.scale, full.tall = own, tall
		local function across(roomAxis: number, floor: number, biggest: number): number
			local all = math.floor(roomAxis / own)
			return if most
				then math.min(all, biggest)
				else math.min(all, math.max(floor, all - 2 * FULL_SPACER), biggest)
		end
		local fill = Vector2.new(across(room.X, FULL_MIN.X, cap.X), across(tall, FULL_MIN.Y, cap.Y))
		object.AnchorPoint = Vector2.new(0.5, 0.5)
		object.Position = UDim2.new(0.5, 0, 0.5, PLAQUE_OUT * own / 2 - lift(fill.Y * own, size.Y, own, up))
		if object.Size.X.Offset ~= fill.X or object.Size.Y.Offset ~= fill.Y then
			object.Size = UDim2.fromOffset(fill.X, fill.Y)
			task.spawn(full.sized, fill)
		end
	end
	-- The top right bar rises into Roblox's top bar strip where it clears Roblox's buttons; panels under it follow
	-- (topRightBottom, the scale listeners).
	local bar = topRight
	if bar then
		local barLift = Ui.topLift(bar.AbsolutePosition.X, bar.AbsolutePosition.X + bar.AbsoluteSize.X)
		if barLift ~= topRightLift then
			topRightLift = barLift
			bar.Position = UDim2.new(1, -Ui.MARGIN, 0, Ui.MARGIN - barLift)
			changed = true
		end
	end
	fitAll(scale, MIN_SCALE, room)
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
local function addShade(parent: Instance, bottom: number): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Name = "Shade"
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(WHITE, Color3.new(bottom, bottom, bottom))
	gradient.Parent = parent
	return gradient
end

-- A glass rim: a white edge, bright on top and fading down (`Ui.highlight` makes it solid).
local function addRim(parent: Instance, thickness: number): UIStroke
	local stroke = addStroke(parent, WHITE, thickness)
	local gradient = Instance.new("UIGradient")
	gradient.Name = "Rim"
	gradient.Rotation = 90
	gradient.Transparency = NumberSequence.new(RIM_TOP, RIM_BOTTOM)
	gradient.Parent = stroke
	return stroke
end

local FLAT = ColorSequence.new(WHITE)
-- Each coloured fill's background colour and shade, made once per colour (by its hex).
local looks: { [string]: { color: Color3, shade: ColorSequence } } = {}

-- How `color` fills a box: its background colour, see-through-ness and shade (UIGradient colours).
local function look(color: Color3?): (Color3, number, ColorSequence)
	if color == nil or color == COLOR.WoodLight then
		return WHITE, GLASS, FLAT
	elseif color == COLOR.Grey then
		return WHITE, GLASS_GREY, FLAT
	elseif color == COLOR.Off then
		return WHITE, GLASS_OFF, FLAT
	elseif color == COLOR.WoodDark or color == COLOR.Wood then
		return BLACK, GLASS_DARK, FLAT
	end
	local hex = color:ToHex()
	local made = looks[hex]
	if not made then
		if color == COLOR.Brass then
			made = { color = WHITE, shade = ColorSequence.new(COLOR.Brass, COLOR.Accent) }
		else
			-- Lit from above: the top is the colour toward white, shading down (a UIGradient multiplies) to the colour.
			local top = color:Lerp(WHITE, LIT)
			local function part(of: number, at: number): number
				return if at > 0 then math.min(1, of / at) else 1
			end
			made = {
				color = top,
				shade = ColorSequence.new(
					WHITE,
					Color3.new(part(color.R, top.R), part(color.G, top.G), part(color.B, top.B))
				),
			}
		end
		looks[hex] = made
	end
	return made.color, 0, made.shade
end

-- Fills `object`'s background with `color` (default WoodLight): neutral colours as glass (see `look`), the gold
-- accent as its gradient, any other colour as a lit gradient. Use it in place of setting BackgroundColor3.
function Ui.fill(object: GuiObject, color: Color3?)
	local background, glass, shade = look(color)
	if object.BackgroundColor3 ~= background then
		object.BackgroundColor3 = background
	end
	if object.BackgroundTransparency ~= glass then
		object.BackgroundTransparency = glass
	end
	local gradient = object:FindFirstChild("Shade")
	if not gradient then
		gradient = addShade(object, 1)
	end
	local shown = gradient :: UIGradient
	if shown.Color ~= shade then
		shown.Color = shade
	end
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

-- Makes `object` (a top-level panel laid out phone-first) grow and shrink with the screen, around its AnchorPoint.
function Ui.scaled(object: GuiObject): UIScale
	local uiScale = Instance.new("UIScale")
	scales[uiScale] = object
	scaleOf[object] = uiScale
	uiScale.Destroying:Connect(function()
		scales[uiScale] = nil
		if scaleOf[object] == uiScale then
			scaleOf[object] = nil
		end
	end)
	watchSize()
	uiScale.Scale = scale
	uiScale.Parent = object
	return uiScale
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

-- Keeps `object` (a top-level menu with a backdrop, which hides the reserved band's HUD) centred in the whole safe
-- area, its plaque included.
function Ui.centred(object: GuiObject)
	centredPanels[object] = true
	object.Destroying:Connect(function()
		centredPanels[object] = nil
	end)
	watchSize()
end

-- Makes `object` (a top-level phone-first menu, `scaled`) fill the safe area under its plaque, over the reserved
-- top band, up to `most` panel pixels (default: FULL_MAX, keeping a spacer around it on screens bigger than a
-- phone), over a backdrop; `sized(size)` hears its size in panel pixels once measured and on changes.
function Ui.fullScreen(object: GuiObject, sized: (size: Vector2) -> (), most: Vector2?)
	fullPanels[object] = { sized = sized, most = most }
	object.Destroying:Connect(function()
		fullPanels[object] = nil
	end)
	Ui.backdrop(object)
end

-- A dark backdrop under `object` (a top-level menu) in its screen, shown with it, hiding the screens with a lower
-- DisplayOrder (the HUD, other menus) and taking their taps.
function Ui.backdrop(object: GuiObject)
	-- Reaching past the safe area to every edge.
	local backdrop = Instance.new("Frame")
	backdrop.Name = `{object.Name}Backdrop`
	backdrop.AnchorPoint = Vector2.new(0.5, 0.5)
	backdrop.Position = UDim2.fromScale(0.5, 0.5)
	backdrop.Size = UDim2.fromScale(2, 2)
	backdrop.BackgroundColor3 = BLACK
	backdrop.BackgroundTransparency = BACKDROP_TRANSPARENCY
	backdrop.BorderSizePixel = 0
	backdrop.Active = true
	-- Over the screen's other panels, under the menu.
	object.ZIndex = math.max(object.ZIndex, BACKDROP_Z + 1)
	backdrop.ZIndex = object.ZIndex - 1
	backdrop.Parent = object.Parent
	backdrops[object] = backdrop
	object.Destroying:Connect(function()
		backdrops[object] = nil
		backdrop:Destroy()
	end)
	watchSize()
end

-- True while `object` (Ui.blurs) shrinks closed: still Visible, but closing.
function Ui.closing(object: GuiObject): boolean
	local pop = pops[object]
	return pop ~= nil and pop.closing
end

-- Shows `object` (Ui.blurs): mid-shrink, the close ends at once and it pops open again (setting Visible true while it
-- shrinks would change nothing, and the shrink's end would hide it).
function Ui.show(object: GuiObject)
	if Ui.closing(object) then
		endClose(object)
	end
	object.Visible = true
end

-- Blurs the world behind `object` while it shows (menus do this already).
function Ui.blurs(object: GuiObject)
	blurring[object] = true
	-- Starts the pop or shrink as its own Visible changes (the per-frame check catches the rest). Hidden again by
	-- its own code while it shrinks: it closes now. A hide waits for the end of the current step, so code that hides
	-- and shows it again in one go doesn't close it.
	object:GetPropertyChangedSignal("Visible"):Connect(function()
		if holding then
			return
		end
		local pop = pops[object]
		if object.Visible then
			if scaleOf[object] and not wasShown[object] and showing(object) then
				wasShown[object] = true
				startOpen(object)
			end
		elseif pop and pop.closing then
			endClose(object)
		else
			task.defer(function()
				if
					not holding
					and not object.Visible
					and wasShown[object]
					and scaleOf[object]
					and parentShowing(object)
					and not (pops[object] and pops[object].closing)
				then
					startClose(object)
				end
			end)
		end
	end)
	object.Destroying:Connect(function()
		blurring[object] = nil
		wasShown[object] = nil
		pops[object] = nil
	end)
	watchSize()
end

-- A glass panel: see-through black, darker toward the bottom, with a light rim.
function Ui.panel(parent: Instance, name: string): Frame
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.BackgroundColor3 = WHITE
	panel.BackgroundTransparency = PANEL_GLASS
	panel.BorderSizePixel = 0
	addCorner(panel, RADIUS)
	addRim(panel, BUTTON_BORDER)
	local shade = addShade(panel, 1)
	shade.Color = ColorSequence.new(PANEL_TOP, PANEL_BOTTOM)
	panel.Parent = parent
	return panel
end

-- A big menu: a panel with `title` on a gold pill across its top edge (sticking out PLAQUE_OUT pixels above it,
-- clear of the header row; Icons.menuIcon puts an icon on its left end).
function Ui.menu(parent: Instance, name: string, title: string): Frame
	local panel = Ui.panel(parent, name)
	-- Takes clicks and taps on its background, so they don't reach the world or buttons under it.
	panel.Active = true
	Ui.blurs(panel)
	local plaque = Instance.new("TextLabel")
	plaque.Name = "Title"
	plaque.AnchorPoint = Vector2.new(0.5, 1)
	plaque.Position = UDim2.new(0.5, 0, 0, PLAQUE_IN)
	plaque.Size = UDim2.fromOffset(170, PLAQUE_HEIGHT)
	plaque.AutomaticSize = Enum.AutomaticSize.X
	plaque.Font = Ui.FONT
	Ui.text(plaque, "Title")
	plaque.TextWrapped = false
	plaque.TextTruncate = Enum.TextTruncate.None
	plaque.TextColor3 = COLOR.Ink
	plaque.Text = title
	plaque.ZIndex = 3
	plaque.Parent = panel
	addCorner(plaque, UDim.new(0.5, 0))
	addStroke(plaque, WHITE, BUTTON_BORDER).Transparency = 0.5
	Ui.fill(plaque, COLOR.Brass)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 18)
	padding.PaddingRight = UDim.new(0, 18)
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

-- A glass button with a light rim, text in role `role` (default Body). Place and size it yourself; colour it with
-- `paint`.
function Ui.button(parent: Instance, name: string, text: string?, role: TextRole?): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.BorderSizePixel = 0
	button.Font = Ui.FONT
	Ui.text(button, role or "Body")
	button.TextColor3 = COLOR.Cream
	button.TextStrokeColor3 = COLOR.Ink
	button.TextStrokeTransparency = TEXT_OUTLINE
	button.Text = text or ""
	addCorner(button, BUTTON_RADIUS)
	addRim(button, BUTTON_BORDER)
	Ui.fill(button)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 6)
	padding.PaddingRight = UDim.new(0, 6)
	padding.PaddingTop = UDim.new(0, 2)
	padding.PaddingBottom = UDim.new(0, 2)
	padding.Parent = button
	button.Parent = parent
	return button
end

-- A menu's Close button: a round glass X a fingertip across inside the top right corner, clear of the title plaque
-- (keep the header row, TOUCH tall, free of content on the right).
function Ui.closeButton(menu: Instance): TextButton
	local close = Ui.button(menu, "Close", "X", "Title")
	local corner = close:FindFirstChildOfClass("UICorner") :: UICorner
	corner.CornerRadius = UDim.new(0.5, 0)
	close.ZIndex = 4
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -Ui.PAD, 0, Ui.PAD)
	close.Size = UDim2.fromOffset(Ui.TOUCH, Ui.TOUCH)
	return close
end

-- Where a phone-first menu's content starts: under its header row (the X on its right).
Ui.HEADER = Ui.PAD + Ui.TOUCH + Ui.GAP
-- Menus whose header row runs under their title plaque (tabs) start it this much lower, clear of the plaque
-- (user 2026-11-07): the row's top and the content's top under it.
Ui.UNDER_PLAQUE = 10
Ui.TAB_Y = Ui.PAD + Ui.UNDER_PLAQUE
Ui.TAB_HEADER = Ui.HEADER + Ui.UNDER_PLAQUE

export type Check = {
	button: TextButton,
	-- Ticks or clears the box.
	set: (on: boolean) -> (),
}

-- A check box: a button with a box on its left (green with a tick when on) and `text` after it. Place and size it
-- yourself (TOUCH tall); it doesn't tick itself, `set` it.
function Ui.check(parent: Instance, name: string, text: string, role: TextRole?): Check
	local button = Ui.button(parent, name, text, role or "Heading")
	button.TextXAlignment = Enum.TextXAlignment.Left
	local box = Ui.label(button, "Box", "", "Title")
	box.AnchorPoint = Vector2.new(0, 0.5)
	box.Size = UDim2.fromOffset(CHECK_BOX, CHECK_BOX)
	box.TextColor3 = COLOR.Cream
	addCorner(box, UDim.new(0, 8))
	addRim(box, BUTTON_BORDER)
	local padding = button:FindFirstChildOfClass("UIPadding") :: UIPadding
	padding.PaddingLeft = UDim.new(0, 6 + CHECK_BOX + 2 * Ui.GAP)
	-- Back over the padding, near the button's left edge.
	box.Position = UDim2.new(0, -CHECK_BOX - 2 * Ui.GAP + 2, 0.5, 0)
	local function set(on: boolean)
		box.Text = if on then "✓" else ""
		Ui.fill(box, if on then COLOR.Good else COLOR.WoodDark)
	end
	set(false)
	return { button = button, set = set }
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

-- The tallest a phone-first panel can be, in panel pixels, and still fit the screen at the current scale; a
-- taller one should scroll part of itself instead of shrinking. Huge until the screen is measured.
function Ui.fitHeight(): number
	local size = if probe then probe.AbsoluteSize else Vector2.zero
	if size.Y <= 0 then
		return math.huge
	end
	return math.floor((size.Y - 2 * Ui.MARGIN - reserved + (if reserved > 0 then 0 else above)) / scale) - PLAQUE_OUT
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

-- Colours `button` as `fill` does (default WoodLight: glass); a button that can't be used gets faded text.
function Ui.paint(button: GuiButton, color: Color3?, usable: boolean?)
	Ui.fill(button, color)
	local faded = if usable == false then OFF_TEXT else 0
	if button:IsA("TextButton") then
		button.TextTransparency = faded
		button.TextStrokeTransparency = TEXT_OUTLINE + (1 - TEXT_OUTLINE) * faded
	end
end

-- Colours `stroke`: a glass rim (white, fading down) for nil or BrassDark, else solid `color`. Use it in place of
-- setting a rim's Color.
function Ui.rim(stroke: UIStroke, color: Color3?)
	local glass = color == nil or color == COLOR.BrassDark
	local gradient = stroke:FindFirstChild("Rim") :: UIGradient?
	if not gradient then
		local made = Instance.new("UIGradient")
		made.Name = "Rim"
		made.Rotation = 90
		made.Transparency = NumberSequence.new(RIM_TOP, RIM_BOTTOM)
		made.Parent = stroke
		gradient = made
	end
	local shown = gradient :: UIGradient
	if shown.Enabled ~= glass then
		shown.Enabled = glass
	end
	local wanted = if glass then WHITE else color :: Color3
	if stroke.Color ~= wanted then
		stroke.Color = wanted
	end
end

-- A glass card inside a panel (a row, a tile's back) with a glass rim; place and size it yourself, colour it with
-- `fill` and its rim with `rim`.
function Ui.card(parent: Instance, name: string, radius: number?): (Frame, UIStroke)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	Ui.fill(frame)
	addCorner(frame, if radius then UDim.new(0, radius) else BUTTON_RADIUS)
	local stroke = addRim(frame, BUTTON_BORDER)
	frame.Parent = parent
	return frame, stroke
end

-- Shows `button` (a tab, or one choice of a row) as picked: the gold pill with Ink text, or back to glass with
-- cream text.
function Ui.select(button: TextButton, on: boolean)
	Ui.fill(button, if on then COLOR.Brass else nil)
	button.TextColor3 = if on then COLOR.Ink else COLOR.Cream
	button.TextTransparency = 0
	button.TextStrokeTransparency = if on then 1 else TEXT_OUTLINE
	local stroke = button:FindFirstChildOfClass("UIStroke")
	if stroke then
		Ui.rim(stroke, if on then WHITE else nil)
		stroke.Transparency = if on then SELECT_RIM else 0
		stroke.Thickness = BUTTON_BORDER
	end
end

-- Rims `button` in solid bright cream (picked) or back in a glass rim.
function Ui.highlight(button: GuiObject, on: boolean)
	local stroke = button:FindFirstChildOfClass("UIStroke")
	if stroke then
		Ui.rim(stroke, if on then COLOR.Cream else nil)
		stroke.Thickness = if on then BORDER else BUTTON_BORDER
	end
end

-- A small glowing dot on `parent`'s top right corner (something waits there, like an offer), hidden: show it with
-- Visible. Its halo pulses out of it.
local DOT = 14
function Ui.dot(parent: GuiObject): Frame
	local dot = Instance.new("Frame")
	dot.Name = "Dot"
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(1, -3, 0, 3)
	dot.Size = UDim2.fromOffset(DOT, DOT)
	dot.BackgroundTransparency = 1
	dot.ZIndex = 8
	dot.Visible = false
	local halo = Instance.new("Frame")
	halo.Name = "Halo"
	halo.AnchorPoint = Vector2.new(0.5, 0.5)
	halo.Position = UDim2.fromScale(0.5, 0.5)
	halo.Size = UDim2.fromScale(1, 1)
	halo.BackgroundColor3 = COLOR.Coin
	halo.BackgroundTransparency = 0.3
	halo.BorderSizePixel = 0
	halo.ZIndex = 7
	addCorner(halo, UDim.new(0.5, 0))
	halo.Parent = dot
	local core = Instance.new("Frame")
	core.Name = "Core"
	core.Size = UDim2.fromScale(1, 1)
	core.BackgroundColor3 = COLOR.Coin
	core.BorderSizePixel = 0
	core.ZIndex = 8
	addCorner(core, UDim.new(0.5, 0))
	addStroke(core, COLOR.Cream, BUTTON_BORDER)
	core.Parent = dot
	TweenService:Create(
		halo,
		TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, -1),
		{ Size = UDim2.fromScale(2.4, 2.4), BackgroundTransparency = 1 }
	):Play()
	dot.Parent = parent
	return dot
end

-- A meter: a dark glass trough with a light rim, its fill (size it by X scale) and a label over both.
function Ui.bar(parent: Instance, name: string): (Frame, Frame, TextLabel)
	local trough = Instance.new("Frame")
	trough.Name = name
	trough.BorderSizePixel = 0
	Ui.fill(trough, COLOR.WoodDark)
	addCorner(trough, BUTTON_RADIUS)
	addRim(trough, BUTTON_BORDER)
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

-- Screen pixels a top-row element spanning screen x `left` to `right` (AbsolutePosition's, in a safe-area screen)
-- can rise into Roblox's top bar strip, its top then MARGIN under the screen's (playtest 2026-11-13: phones): the
-- strip's height where it clears Roblox's own buttons there (GuiService.TopbarInset), else 0.
function Ui.topLift(left: number, right: number): number
	local free = GuiService.TopbarInset
	local inset = GuiService:GetGuiInset().Y
	-- A pixel's slack: the top right bar ends exactly MARGIN short of a strip that runs to the screen's edge.
	if inset > 0 and left >= free.Min.X + Ui.MARGIN - 1 and right <= free.Max.X - Ui.MARGIN + 1 then
		return inset
	end
	return 0
end

-- The top right bar, made on first use: a phone-first row of TOUCH-tall buttons in the safe area's top right
-- corner (clear of Roblox's own buttons; up in Roblox's top bar strip where it clears its buttons: `topLift`), left
-- to right by LayoutOrder (Settings, last, in the corner; TEST).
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

-- Panel pixels taken right under the top right bar by buttons there, stacked top down in UNDER_ORDER: the
-- tutorial's Skip Tutorial, the Testing Range's TESTING.
local UNDER_ORDER = { "Skip", "Sandbox" }
local under: { [string]: number } = {}
function Ui.setUnderTopRight(key: string, height: number)
	under[key] = height
end

-- Panel pixels under the top right bar taken above `key`'s spot (by everything there when nil).
local function underAbove(key: string?): number
	local total = 0
	for _, name in UNDER_ORDER do
		if name == key then
			break
		end
		total += under[name] or 0
	end
	return total
end

-- How far down from the safe area's top the top right bar reaches, in screen pixels (panels on the right edge
-- go below it; `onScale` says when it changes), plus what sits right under it (setUnderTopRight) unless `barOnly`.
-- The panel below keeps a visible MARGIN clear: both borders draw outside their boxes, so they are added on top.
function Ui.topRightBottom(barOnly: boolean?): number
	return Ui.MARGIN
		- topRightLift
		+ (Ui.TOUCH + (if barOnly then 0 else underAbove(nil)) + BUTTON_BORDER + BORDER) * scale
		+ Ui.MARGIN
end

-- Where button `key` (UNDER_ORDER) goes under the top right bar: its top, in screen pixels from the safe area's top.
function Ui.underTopRightAt(key: string): number
	return Ui.topRightBottom(true) + underAbove(key) * scale
end

export type Tile = {
	button: TextButton,
	-- Draw the tile's picture in here (Icons.make, a Thumbnail ...).
	picture: Frame,
	label: TextLabel,
	-- Shows the red badge with `count` in it (true: a "!"; 0, false or nil: hidden).
	setBadge: (count: (number | boolean)?) -> (),
	-- Shows the brass key pill with `key` in it in the top left corner (nil: hidden), as the build bar's tiles do.
	setKey: (key: string?) -> (),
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
	Ui.fill(badge, COLOR.Badge)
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
	local keyPill = Ui.label(button, "Key", "", "Small")
	-- Just inside the corner, clear of a left neighbour's badge (it overhangs its tile's top right).
	keyPill.Position = UDim2.fromOffset(2, 2)
	keyPill.Size = UDim2.fromOffset(TILE_KEY, TILE_KEY)
	keyPill.AutomaticSize = Enum.AutomaticSize.X
	keyPill.TextWrapped = false
	keyPill.TextTruncate = Enum.TextTruncate.None
	Ui.fill(keyPill, COLOR.Brass)
	keyPill.TextColor3 = COLOR.Ink
	keyPill.TextStrokeTransparency = 1
	keyPill.ZIndex = 5
	keyPill.Visible = false
	addCorner(keyPill, UDim.new(0.5, 0))
	local keyPad = Instance.new("UIPadding")
	keyPad.PaddingLeft = UDim.new(0, 5)
	keyPad.PaddingRight = UDim.new(0, 5)
	keyPad.Parent = keyPill
	local function setKey(key: string?)
		if keyPill.Visible ~= (key ~= nil) then
			keyPill.Visible = key ~= nil
		end
		if key and keyPill.Text ~= key then
			keyPill.Text = key
		end
	end
	return { button = button, picture = picture, label = label, setBadge = setBadge, setKey = setKey }
end

-- A toast's pill: `count` counts its toasts, so an old one's fade-out leaves a newer one alone; `fades` is the
-- running fade of the last one; `slideFrom` when the last one began sliding in (nil: none slides).
type Toast = { label: TextLabel, stroke: UIStroke, count: number, fades: { Tween }, slideFrom: number? }

local toastScreen: ScreenGui? = nil
local refusalToast: Toast? = nil
local newsToast: Toast? = nil
-- Where news toasts sit (`setNewsAnchor`).
local newsAnchor: (() -> (number?, number))? = nil

-- The toasts' screen, over every menu.
local function toastGui(): ScreenGui
	local gui = toastScreen
	if not gui then
		local made = Ui.screen("Toast", TOAST_ORDER)
		made.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		toastScreen = made
		gui = made
	end
	return gui :: ScreenGui
end

local function makeToast(name: string): Toast
	local label = Ui.label(toastGui(), name)
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 0.5, -TOAST_ABOVE)
	label.Size = UDim2.fromOffset(0, TOAST_HEIGHT)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.TextSize = Ui.TEXT.Heading
	label.TextWrapped = false
	label.TextTruncate = Enum.TextTruncate.None
	Ui.fill(label, COLOR.Bad)
	label.Visible = false
	addCorner(label, UDim.new(0.5, 0))
	local stroke = addStroke(label, WHITE, BUTTON_BORDER)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 18)
	padding.PaddingRight = UDim.new(0, 18)
	padding.Parent = label
	Ui.scaled(label)
	return { label = label, stroke = stroke, count = 0, fades = {}, slideFrom = nil }
end

-- Screen pixels `toast` sits under its place while it slides in.
local function slideDown(toast: Toast): number
	local from = toast.slideFrom
	if not from then
		return 0
	end
	local alpha = math.clamp((os.clock() - from) / TOAST_SLIDE_TIME, 0, 1)
	if alpha >= 1 then
		toast.slideFrom = nil
	end
	return TOAST_SLIDE * (1 - TweenService:GetValue(alpha, Enum.EasingStyle.Back, Enum.EasingDirection.Out))
end

-- Shows `text` on `toast` in `color` for a moment, a new one replacing it: a refusal (COLOR.Bad) with a little
-- shake, good news sliding up into place with a bounce.
local function showToast(toast: Toast, text: string, color: Color3)
	local shown, stroke = toast.label, toast.stroke
	toast.count += 1
	local mine = toast.count
	-- A fade still running from the last toast would hide this one.
	for _, tween in toast.fades do
		tween:Cancel()
	end
	table.clear(toast.fades)
	shown.Text = text
	Ui.fill(shown, color)
	-- The gold pill takes Ink text, as a picked tab does: its gradient would tint cream text gold too.
	local gold = color == COLOR.Brass
	shown.TextColor3 = if gold then COLOR.Ink else COLOR.Cream
	shown.Visible = true
	shown.BackgroundTransparency = 0
	shown.TextTransparency = 0
	shown.TextStrokeTransparency = if gold then 1 else TEXT_OUTLINE
	stroke.Transparency = 0.4
	if color == COLOR.Bad then
		toast.slideFrom = nil
		shown.Rotation = 4
		TweenService:Create(shown, TweenInfo.new(0.4, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
	else
		shown.Rotation = 0
		toast.slideFrom = os.clock()
	end
	task.delay(TOAST_TIME, function()
		if toast.count ~= mine then
			return
		end
		local fade = TweenInfo.new(TOAST_FADE)
		toast.fades = {
			TweenService:Create(
				shown,
				fade,
				{ BackgroundTransparency = 1, TextTransparency = 1, TextStrokeTransparency = 1 }
			),
			TweenService:Create(stroke, fade, { Transparency = 1 }),
		}
		for _, tween in toast.fades do
			tween:Play()
		end
		task.delay(TOAST_FADE, function()
			if toast.count == mine then
				shown.Visible = false
			end
		end)
	end)
end

-- Shows `text` (why an action was refused: "Not enough coins · need 90") in a red pill in the middle of the screen,
-- just above the crosshair (user 2026-11-11: not over the Core's HP at the top), for a moment, over every menu, with a little shake; a new one replaces it. `color` paints good news instead.
function Ui.toast(text: string, color: Color3?)
	local toast = refusalToast
	if not toast then
		local made = makeToast("Toast")
		local label = made.label
		RunService.RenderStepped:Connect(function()
			if label.Visible then
				label.Position = UDim2.new(0.5, 0, 0.5, -TOAST_ABOVE + slideDown(made))
			end
		end)
		refusalToast = made
		toast = made
	end
	showToast(toast :: Toast, text, color or COLOR.Bad)
end

-- Where news toasts sit: `anchor` gives the screen Y they sit just over and the X they centre on (the match's
-- loadout bar stack), or nil to fall back to the middle.
function Ui.setNewsAnchor(anchor: (() -> (number?, number))?)
	newsAnchor = anchor
end

-- Shows good news (an achievement, a Codex find: AchievementToasts) in a pill of `color`, like `toast` but its own:
-- over the news anchor (`setNewsAnchor`; mid-screen it blocked the fight: 2026-11-13 checkpoint), else just over
-- where a refusal toast shows.
function Ui.newsToast(text: string, color: Color3)
	local toast = newsToast
	if not toast then
		local made = makeToast("NewsToast")
		local label = made.label
		local gui = toastGui()
		RunService.RenderStepped:Connect(function()
			if not label.Visible then
				return
			end
			local top, middle = nil, 0
			if newsAnchor then
				top, middle = newsAnchor()
			end
			local offset, size = gui.AbsolutePosition, gui.AbsoluteSize
			if top then
				-- Never past the screen's edges.
				local half = label.AbsoluteSize.X / 2
				local x = math.clamp(
					middle - offset.X,
					math.min(half + Ui.MARGIN, size.X / 2),
					math.max(size.X - half - Ui.MARGIN, size.X / 2)
				)
				label.Position = UDim2.fromOffset(x, top - Ui.GAP - offset.Y + slideDown(made))
			else
				local refusal = refusalToast
				local lift = if refusal and refusal.label.Visible then refusal.label.AbsoluteSize.Y + Ui.GAP else 0
				label.Position = UDim2.new(0.5, 0, 0.5, -TOAST_ABOVE - lift + slideDown(made))
			end
		end)
		newsToast = made
		toast = made
	end
	showToast(toast :: Toast, text, color)
end

return Ui
