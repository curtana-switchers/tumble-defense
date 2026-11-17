--!strict
-- Round touch buttons in the bottom right corner, shown only on touch screens (Ui.touchOnly), laid out around
-- Roblox's own jump button (movement stays Roblox's thumbstick and jump, the camera its drag):
--   UpperSecond  UpperMain   UpperJump
--   Second       Main  (jump)
-- Compact (`setCompact`, for a trap bar too wide for the bottom row; phones, 2026-11-16) clears the bottom row's
-- left column: Second goes above Main, UpperMain above that.
--                UpperMain
--   UpperSecond  Second      UpperJump
--                Main  (jump)
-- Each controller adds its own buttons to a slot (`add`) and shows, labels and handles them; buttons sharing a
-- slot are never visible at once (Main: Attack or Place; Second: Turn or Aim; UpperSecond: Ready or Cancel;
-- UpperJump: Line; UpperMain: Emote). A button can move to another slot (`setSlot`); `leftEdge` says where the
-- bottom row starts and `upperEdge` the rows over it, for panels along the bottom to stay left of them (`edges`: the
-- bottom row's start either way). A pad (`addPad`) is a button that doesn't take the touch: holding it reports
-- `held`, and the same finger still turns the camera. `onTap` reports taps on the world (not on buttons). All of
-- them hide while a menu is open (`setHidden`); menus have their own Close button.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
-- Sizes on a phone (Roblox's 70-pixel jump button) in screen pixels; up to MAX_GROW times that on bigger screens.
local MAIN_SIZE = 80
local SMALL_SIZE = 64
local GAP = 8
local JUMP_SIZE = 70
local MAX_GROW = 1.25
-- Where Roblox puts its jump button on a phone, from the bottom right, if it can't be found.
local JUMP_FROM_CORNER = Vector2.new(95, 90)
-- Keeps the buttons' bottoms this far inside the safe area.
local BOTTOM_PAD = 4

export type Slot = "Main" | "Second" | "UpperSecond" | "UpperJump" | "UpperMain"
export type Pad = {
	label: TextLabel,
	-- A finger is on it.
	held: boolean,
	-- It was touched since the owner last cleared this.
	pressed: boolean,
}

local TouchControls = {}

local gui: ScreenGui? = nil
local items: { { object: GuiObject, slot: Slot } } = {}
local pads: { Pad } = {}
local padTouches: { [InputObject]: Pad } = {}
local tapListeners: { (Vector2) -> () } = {}
local touchLayout = false
local hidden = false
local compact = false

local function inside(object: GuiObject, position: Vector2): boolean
	local radius = object.AbsoluteSize.X / 2
	return object.Visible and (position - object.AbsolutePosition - object.AbsoluteSize / 2).Magnitude <= radius
end

local function releasePads()
	for _, pad in pads do
		pad.held = false
		Ui.highlight(pad.label, false)
	end
	table.clear(padTouches)
end

-- Each slot's centre in `screen`, next to the jump button (or where Roblox would put it), and the big and small
-- buttons' sizes; `packed` for the compact layout.
type Centers = { Main: Vector2, Second: Vector2, UpperSecond: Vector2, UpperJump: Vector2, UpperMain: Vector2 }
local function geometry(screen: ScreenGui, packed: boolean): (Centers, number, number)
	local origin, size = screen.AbsolutePosition, screen.AbsoluteSize
	local touchGui = Players.LocalPlayer.PlayerGui:FindFirstChild("TouchGui")
	local frame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	local jump = frame and frame:FindFirstChild("JumpButton")
	local jumpAt, jumpSize = size - JUMP_FROM_CORNER, JUMP_SIZE
	if jump and jump:IsA("GuiObject") and jump.AbsoluteSize.X > 0 then
		jumpAt, jumpSize = jump.AbsolutePosition - origin, jump.AbsoluteSize.X
	end
	local grow = math.clamp(jumpSize / JUMP_SIZE, 1, MAX_GROW)
	local main, small, gap = MAIN_SIZE * grow, SMALL_SIZE * grow, GAP * grow
	local bottom = math.min(jumpAt.Y + jumpSize, size.Y - BOTTOM_PAD)
	local mainX = jumpAt.X - gap - main / 2
	local secondX = mainX - main / 2 - gap - small / 2
	local centers: Centers = {
		Main = Vector2.new(mainX, bottom - main / 2),
		Second = Vector2.new(secondX, bottom - small / 2),
		UpperSecond = Vector2.new(secondX, bottom - small - gap - small / 2),
		UpperJump = Vector2.new(jumpAt.X + jumpSize / 2, jumpAt.Y - gap - small / 2),
		UpperMain = Vector2.new(mainX, bottom - main - gap - small / 2),
	}
	if packed then
		centers.Second = centers.UpperMain
		centers.UpperMain = centers.UpperMain - Vector2.new(0, small + gap)
	end
	return centers, main, small
end

-- Places every item in its slot.
local function layout(screen: ScreenGui)
	local centers, main, small = geometry(screen, compact)
	for _, item in items do
		local across = if item.slot == "Main" then main else small
		local center: Vector2 = (centers :: any)[item.slot]
		item.object.Position = UDim2.fromOffset(center.X, center.Y)
		item.object.Size = UDim2.fromOffset(across, across)
	end
end

local function screen(): ScreenGui
	if gui then
		return gui
	end
	local made = Ui.screen("TouchControls")
	-- Attack, jump and build buttons act in the world: no UI clicks (UiSounds).
	made:SetAttribute("NoUiSound", true)
	gui = made
	Ui.onLayout(function(touch)
		touchLayout = touch
		TouchControls.setHidden(hidden)
	end)
	RunService.RenderStepped:Connect(function()
		if made.Enabled then
			layout(made)
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.Touch or not made.Enabled then
			return
		end
		local position = Vector2.new(input.Position.X, input.Position.Y)
		for _, pad in pads do
			if inside(pad.label, position) then
				padTouches[input] = pad
				pad.held, pad.pressed = true, true
				Ui.highlight(pad.label, true)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local pad = padTouches[input]
		if pad then
			padTouches[input] = nil
			pad.held = false
			Ui.highlight(pad.label, false)
		end
	end)
	UserInputService.TouchTap:Connect(function(positions, processed)
		local position = positions[1]
		if processed or not made.Enabled or not position then
			return
		end
		local at = Vector2.new(position.X, position.Y)
		for _, pad in pads do
			if inside(pad.label, at) then
				return
			end
		end
		for _, listener in tapListeners do
			task.spawn(listener, at)
		end
	end)
	made.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return made
end

local function round(object: GuiObject, slot: Slot)
	object.AnchorPoint = Vector2.new(0.5, 0.5)
	object.Visible = false
	-- A round button's middle line is its full width: little side padding, so short labels stay on one line.
	local padding = object:FindFirstChildOfClass("UIPadding")
	if padding and object:IsA("TextButton") then
		padding.PaddingLeft = UDim.new(0, 2)
		padding.PaddingRight = UDim.new(0, 2)
	end
	local corner = object:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = object
	table.insert(items, { object = object, slot = slot })
end

-- The x in screen pixels (in the safe area) where the bottom row starts: in the usual layout (Second's column) and
-- in the compact one (Main's).
function TouchControls.edges(): (number, number)
	local made = screen()
	local centers, main, small = geometry(made, false)
	return centers.Second.X - small / 2, centers.Main.X - main / 2
end

-- The bottom row's start now (`edges`).
function TouchControls.leftEdge(): number
	local usual, packed = TouchControls.edges()
	return if compact then packed else usual
end

-- The x in screen pixels (in the safe area) where the buttons in the rows over the bottom one start, counting what
-- hangs off them (MatchHud's Auto Ready over Ready).
function TouchControls.upperEdge(): number
	local made = screen()
	local centers, _, small = geometry(made, compact)
	local edge = centers.UpperSecond.X - small / 2
	local origin = made.AbsolutePosition.X
	for _, item in items do
		if item.slot ~= "Main" and not (item.slot == "Second" and not compact) and item.object.Visible then
			edge = math.min(edge, item.object.AbsolutePosition.X - origin)
			for _, child in item.object:GetChildren() do
				if child:IsA("GuiObject") and child.Visible then
					edge = math.min(edge, child.AbsolutePosition.X - origin)
				end
			end
		end
	end
	return edge
end

-- The x in screen pixels (in the safe area) where Roblox's thumbstick zone ends (a touch left of it moves), or nil
-- when there's none; the bar stays right of it.
function TouchControls.stickRight(): number?
	local made = screen()
	local touchGui = Players.LocalPlayer.PlayerGui:FindFirstChild("TouchGui")
	local frame = touchGui and touchGui:FindFirstChild("TouchControlFrame")
	if not frame then
		return nil
	end
	for _, name in { "DynamicThumbstickFrame", "ThumbstickFrame" } do
		local stick = frame:FindFirstChild(name)
		if stick and stick:IsA("GuiObject") and stick.Visible and stick.AbsoluteSize.X > 0 then
			return stick.AbsolutePosition.X + stick.AbsoluteSize.X - made.AbsolutePosition.X
		end
	end
	return nil
end

-- The compact layout (see the top) on or off.
function TouchControls.setCompact(on: boolean)
	compact = on
end

-- Hides every touch control (while a menu covers the screen) or shows them again on touch screens.
function TouchControls.setHidden(hide: boolean)
	hidden = hide
	local made = gui
	if not made then
		return
	end
	made.Enabled = touchLayout and not hide
	if not made.Enabled then
		releasePads()
	end
end

-- A round button in `slot`, hidden until its owner shows it.
function TouchControls.add(name: string, slot: Slot): TextButton
	local button = Ui.button(screen(), name, nil, "Small")
	round(button, slot)
	return button
end

-- Moves `object` (from `add` or `addPad`) to `slot`.
function TouchControls.setSlot(object: GuiObject, slot: Slot)
	for _, item in items do
		if item.object == object then
			item.slot = slot
		end
	end
end

-- A round pad in `slot` that reports a held finger without taking the touch from the camera.
function TouchControls.addPad(name: string, slot: Slot): Pad
	local label = Ui.label(screen(), name, nil, "Small")
	Ui.fill(label, COLOR.WoodLight)
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	Ui.rim(stroke, COLOR.BrassDark)
	stroke.Thickness = 2
	stroke.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0.1, 0)
	padding.PaddingRight = UDim.new(0.1, 0)
	padding.PaddingTop = UDim.new(0.3, 0)
	padding.PaddingBottom = UDim.new(0.3, 0)
	padding.Parent = label
	round(label, slot)
	local pad: Pad = { label = label, held = false, pressed = false }
	table.insert(pads, pad)
	return pad
end

-- Calls `listener` with the screen position (as InputObject.Position) of each tap on the world.
function TouchControls.onTap(listener: (Vector2) -> ())
	screen()
	table.insert(tapListeners, listener)
end

return TouchControls
