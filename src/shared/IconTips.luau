--!strict
-- Client only, used by both places: what a UI icon means, on demand. Resting the mouse on an icon (any Icons
-- frame in a ScreenGui; not the ones over enemies) for HOVER seconds shows a tooltip with its name and line
-- (IconInfo, as the Codex). Pressing and holding (touch or mouse) for HOLD seconds shows the same, or over a hold
-- area (`hold`: a perk card, a perks view row) the area's own tip (the card as sentences), or over a trap or
-- weapon tile (a Form attribute: FormTile) that form in words (FormWords); it goes when
-- the press ends. A Robux button (a Product attribute: Products.describe) and a hover area (`hold` with `hover`:
-- the shop's reroll) also show their tip when the mouse rests on them. A press that became a hold never activates the button under it: those buttons are made non-interactable
-- until it ends, and `wasHold` tells a button's handler too. Icons behind a solid panel are left alone.
-- `pin` shows a tip over an object on a tap (a form tile) until the next press.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local FormWords = require(script.Parent.FormWords)
local IconInfo = require(script.Parent.IconInfo)
local Icons = require(script.Parent.Icons)
local Products = require(script.Parent.Products)
local Ui = require(script.Parent.Ui)

-- A tooltip: an icon (none for nil), a title and lines (Cream for no colour).
export type Tip = { icon: string?, title: string, lines: { { text: string, color: Color3? } } }

local COLOR = Ui.COLOR
local HOVER = 0.3
local HOLD = 0.45
-- A press that moves further than this many pixels is a drag or a scroll, not a hold.
local SLOP = 12
-- Seconds between looks under a resting mouse.
local LOOK_EVERY = 0.05
local WIDTH = 240
local ICON = 26
-- Pixels between the pointer and the tooltip, and kept from the screen's edges.
local OFFSET = 16
local EDGE = 6
-- Over everything else.
local ORDER = 50

local IconTips = {}

-- Set by start.
local pinTip: (object: GuiObject, tip: Tip) -> () = function() end
local hideTip: () -> () = function() end

local areas: { [GuiObject]: () -> Tip? } = {}
-- Hold areas that show their tip on hover too.
local hoverAreas: { [GuiObject]: boolean } = {}
local held = false

-- Shows `tip` for a hold anywhere on `object` (instead of the icon's own), and with `hover` when the mouse rests
-- on it too, for as long as `object` exists.
function IconTips.hold(object: GuiObject, tip: () -> Tip?, hover: boolean?)
	areas[object] = tip
	hoverAreas[object] = hover == true
	object.Destroying:Connect(function()
		areas[object] = nil
		hoverAreas[object] = nil
	end)
end

-- Shows `tip` over `object` (a tap on a form tile: LoadoutSwap) until the next press, or until the mouse leaves it.
function IconTips.pin(object: GuiObject, tip: Tip)
	pinTip(object, tip)
end

-- Hides the tip shown now (a drag began).
function IconTips.hide()
	hideTip()
end

-- Product or pass `key`'s tip: its name, what it does and its price (Products).
function IconTips.productTip(key: string): Tip
	local name, text = Products.describe(key)
	local lines = { { text = text } }
	table.insert(lines, { text = `Price: {Products.priceText(Products.kindOf(key), key)}`, color = Ui.COLOR.Coin })
	return { title = name, lines = lines }
end

-- True when the last press became a hold (a button's handler skips it); reset by the next press.
function IconTips.wasHold(): boolean
	return held
end

-- Icon `kind`'s tip: its name and line.
function IconTips.iconTip(kind: string): Tip?
	local info = IconInfo.get(kind)
	return if info then { icon = kind, title = info.name, lines = { { text = info.text } } } else nil
end

-- Form `id` (a trap or weapon)'s tip: its family icon, name and lines (FormWords).
function IconTips.formTip(id: string): Tip?
	local words = FormWords.of(id)
	if not words then
		return nil
	end
	local lines = {}
	for _, line in words.lines do
		table.insert(lines, { text = line })
	end
	return { icon = words.icon, title = words.title, lines = lines }
end

-- What's under a point: the first icon kind, hold area, form and product, and every button.
type Found = { kind: string?, area: GuiObject?, form: string?, product: string?, buttons: { GuiButton } }

-- What's under screen point `point` (in input coordinates), down to the first solid object that is no icon.
local function under(point: Vector2): Found
	local found: Found = { buttons = {} }
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return found
	end
	for _, object in playerGui:GetGuiObjectsAtPosition(point.X, point.Y) do
		if object:FindFirstAncestor("IconTips") then
			continue
		end
		if object:IsA("GuiButton") then
			table.insert(found.buttons, object)
		end
		if not found.area and areas[object] then
			found.area = object
		end
		local form = object:GetAttribute("Form")
		if not found.form and type(form) == "string" then
			found.form = form
		end
		local product = object:GetAttribute("Product")
		if not found.product and type(product) == "string" then
			found.product = product
		end
		local icon = object:GetAttribute("Icon")
		local parent = object.Parent
		if icon == nil and parent and parent:IsA("GuiObject") then
			icon = parent:GetAttribute("Icon")
		end
		if type(icon) == "string" then
			found.kind = found.kind or icon
		elseif object.BackgroundTransparency < 0.95 then
			break
		end
	end
	return found
end

-- Call once per place.
function IconTips.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "IconTips"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = ORDER
	gui.Enabled = false
	local panel = Instance.new("Frame")
	panel.Name = "Tip"
	panel.Size = UDim2.fromOffset(WIDTH, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundColor3 = COLOR.WoodDark
	panel.BackgroundTransparency = 0.05
	panel.BorderSizePixel = 0
	panel.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR.Brass
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = panel
	local padding = Instance.new("UIPadding")
	for _, side in { "PaddingTop", "PaddingBottom", "PaddingLeft", "PaddingRight" } do
		(padding :: any)[side] = UDim.new(0, Ui.PAD)
	end
	padding.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 2)
	layout.Parent = panel
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.BackgroundTransparency = 1
	header.Size = UDim2.new(1, 0, 0, ICON)
	header.Parent = panel
	local icon = Icons.make(header, "Coin", ICON)
	icon.Position = UDim2.fromOffset(ICON / 2, ICON / 2)
	local title = Ui.label(header, "Title", "", "Heading")
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = COLOR.Coin
	title.TextTruncate = Enum.TextTruncate.AtEnd
	local lines: { TextLabel } = {}
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	-- Where the tip points (screen pixels, inset included); above it, or under it when there's no room.
	local at = Vector2.zero
	local function show(tip: Tip, point: Vector2)
		icon.Visible = tip.icon ~= nil and Icons.has(tip.icon)
		if icon.Visible and icon:GetAttribute("Icon") ~= tip.icon then
			Icons.paint(icon, tip.icon :: any)
		end
		local titleX = if icon.Visible then ICON + Ui.GAP else 0
		title.Position = UDim2.fromOffset(titleX, 0)
		title.Size = UDim2.new(1, -titleX, 1, 0)
		title.Text = tip.title
		for index, line in tip.lines do
			local label = lines[index] or Ui.label(panel, `Line{index}`, "", "Small")
			if not lines[index] then
				label.LayoutOrder = index
				label.Size = UDim2.fromScale(1, 0)
				label.AutomaticSize = Enum.AutomaticSize.Y
				label.TextWrapped = true
				label.TextXAlignment = Enum.TextXAlignment.Left
				lines[index] = label
			end
			label.Text = line.text
			label.TextColor3 = line.color or COLOR.Cream
			label.Visible = true
		end
		for index = #tip.lines + 1, #lines do
			lines[index].Visible = false
		end
		at = point + GuiService:GetGuiInset()
		gui.Enabled = true
	end
	local function hide()
		gui.Enabled = false
	end
	-- Kept on screen beside the pointer as its size settles.
	RunService.RenderStepped:Connect(function()
		if not gui.Enabled then
			return
		end
		scale.Scale = Ui.scale()
		local size = panel.AbsoluteSize
		local screen = gui.AbsoluteSize
		local y = at.Y - OFFSET - size.Y
		if y < EDGE then
			y = at.Y + OFFSET
		end
		local x = math.clamp(at.X - size.X / 2, EDGE, math.max(EDGE, screen.X - size.X - EDGE))
		panel.Position = UDim2.fromOffset(x, math.clamp(y, EDGE, math.max(EDGE, screen.Y - size.Y - EDGE)))
	end)

	-- Hover (mouse): what's under a resting pointer (a hover area, an icon kind or "Product:key"), and since when.
	local hoverTarget: any = nil
	local hoverSince = 0
	local lastLook = 0
	-- The press now: where it began and is, when, and the buttons made non-interactable by its hold.
	local pressing: InputObject? = nil
	local pressStart = Vector2.zero
	local pressAt = 0
	local holding = false
	local blocked: { GuiButton } = {}

	hideTip = hide
	pinTip = function(object, tip)
		local top = object.AbsolutePosition + Vector2.new(object.AbsoluteSize.X / 2, 0)
		show(tip, top)
		-- The hover check sees it as already shown over this object.
		hoverTarget, hoverSince = object, os.clock()
	end

	local function release()
		pressing = nil
		if holding then
			holding = false
			hide()
			-- After this frame's Activated, so the button under the hold doesn't fire.
			local buttons = blocked
			blocked = {}
			task.defer(function()
				for _, button in buttons do
					button.Interactable = true
				end
			end)
		end
	end

	UserInputService.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			release()
			held = false
			pressing = input
			pressStart = Vector2.new(input.Position.X, input.Position.Y)
			pressAt = os.clock()
			hoverTarget = nil
			hide()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == pressing or input.UserInputType == Enum.UserInputType.MouseButton1 then
			release()
		end
	end)

	RunService.Heartbeat:Connect(function()
		local press = pressing
		if press then
			local point = if press.UserInputType == Enum.UserInputType.Touch
				then Vector2.new(press.Position.X, press.Position.Y)
				else UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
			if not holding and (point - pressStart).Magnitude > SLOP then
				pressing = nil
			elseif not holding and os.clock() - pressAt >= HOLD then
				local found = under(pressStart)
				local buttons = found.buttons
				local makeTip = if found.area then areas[found.area] else nil
				local tip = if makeTip
					then makeTip()
					elseif found.form then IconTips.formTip(found.form)
					elseif found.product then IconTips.productTip(found.product)
					elseif found.kind then IconTips.iconTip(found.kind)
					else nil
				if tip then
					holding, held = true, true
					for _, button in buttons do
						if button.Interactable then
							button.Interactable = false
							table.insert(blocked, button)
						end
					end
					show(tip, pressStart)
				else
					pressing = nil
				end
			end
			return
		end
		if not UserInputService.MouseEnabled or os.clock() - lastLook < LOOK_EVERY then
			return
		end
		lastLook = os.clock()
		local mouse = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
		-- A hover area first (its icons are part of it), then an icon, then a Robux button.
		local found = under(mouse)
		local area = if found.area and hoverAreas[found.area] then found.area else nil
		local target: any = area or found.kind or (if found.product then `Product:{found.product}` else nil)
		if target ~= hoverTarget then
			hoverTarget, hoverSince = target, os.clock()
			hide()
		elseif target and not gui.Enabled and os.clock() - hoverSince >= HOVER then
			local makeTip = if area then areas[area] else nil
			local tip = if makeTip
				then makeTip()
				elseif found.kind then IconTips.iconTip(found.kind)
				elseif found.product then IconTips.productTip(found.product)
				else nil
			if tip then
				show(tip, mouse)
			end
		end
	end)
end

return IconTips
