--!strict
-- Client only, used by both places: what the loadout menu and the shop share (phone-first, `Ui.scaled` menus).
-- `new` makes the loadout bar along a menu's bottom: the weapon slot (W, shown only: a weapon is swapped by tapping
-- one above) and trap slots 1-6 (numbered as their keys, each with its item's icon and name, tappable), grouped as
-- starter slots (1 to Config.STARTER_TRAPS) and shop slots,
-- with a note under each group and a status pill over the bar saying what a tap does. The menu passes the state each frame (`update`):
-- slots that wiggle while the player has to pick one, a picked slot (rimmed), slots that can't change there
-- (faded). `fly` sends an item's icon from its button into a slot. `item` makes the item buttons above the bar.
-- An icon is a dark tile tinted the item's colour with its model on it (Thumbnail; initials for one without); a
-- trap's thick dark edge shows its surface (bottom floor, left wall, top ceiling) and weapons are round; a gold
-- badge in its top-right corner shows the local player's mastery stars for it (LevelRules.ATTR.Stars).
-- Prices show with a coin (Icons.tag).
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent.Config)
local Icons = require(script.Parent.Icons)
local LevelRules = require(script.Parent.LevelRules)
local Thumbnail = require(script.Parent.Thumbnail)
local Ui = require(script.Parent.Ui)

local COLOR = Ui.COLOR
-- The weapon slot's index in `update`, `fly` and `onSlot`.
local WEAPON = 0
-- The weapon slot is this much wider than a trap slot and the slot groups have this much more gap between them,
-- except on touch screens, where every slot needs the room to be a fingertip wide.
local WEAPON_WIDTH = 1.4
local GROUP_GAP = 10
local TOUCH_GROUP_GAP = 4
local SLOT_HEIGHT = 74
local STATUS_HEIGHT = 26
local NOTE_HEIGHT = 18
-- A slot's name has two lines; an item button's name line and price line are this tall.
local NAME_HEIGHT = 32
local ITEM_LINE = 20
-- How much of the way from the item's colour to dark wood a tile with a model is.
local TILE_DARK = 0.6
-- Largest icon on an item button; the surface edge's thickness, in icon pixels.
local ITEM_ICON = 48
local EDGE = 5
local FLY_TIME = 0.35
-- A slot's icon grows by POP_SCALE as an item lands in it, shrinking back over POP_TIME seconds.
local POP_TIME = 0.25
local POP_SCALE = 0.35
local WIGGLE_DEGREES = 5
local WIGGLE_SPEED = 18
-- The star badge's size, as a share of its icon.
local STAR_BADGE = Vector2.new(0.62, 0.36)

export type State = {
	weapon: string?,
	slots: { [number]: string },
	-- The status pill's text, red with `warn`.
	status: string,
	warn: boolean,
	-- The notes under the starter and shop slot groups.
	starterNote: string,
	shopNote: string,
	-- Slots to pick from now (they wiggle), the picked slot, slots that can't change here.
	wiggle: { [number]: boolean }?,
	picked: number?,
	locked: { [number]: boolean }?,
	-- Slots the account level hasn't opened (LoadoutRules.openSlots): a lock and the level that opens them.
	closed: { [number]: boolean }?,
}

export type Bar = {
	-- Lays the status pill and bar out across a menu `width` pixels wide, from `y` down; returns their height.
	layout: (width: number, y: number) -> number,
	update: (state: State) -> (),
	-- Flies item `id`'s icon from `from` (a button in the same menu) into slot `slot`.
	fly: (from: GuiObject, id: string, slot: number) -> (),
	-- A slot's icon size from the last `layout`, in panel pixels.
	iconSize: () -> number,
}

export type Item = {
	button: TextButton,
	-- Shows item `id` with its name, a line under it (after icon `subIcon`, if any) and an optional third one (a
	-- price, after a coin, or the icon `extraIcon`); usable or faded, rimmed (picked, held) or not.
	set: (
		id: string,
		sub: string,
		extra: string?,
		usable: boolean,
		rimmed: boolean,
		extraIcon: Icons.Kind?,
		subIcon: Icons.Kind?
	) -> (),
}

local LoadoutBar = {}
LoadoutBar.WEAPON = WEAPON

local function statsOf(id: string?): { displayName: string, color: Color3 }?
	if not id then
		return nil
	end
	return Config.DEFENSES[id] or Config.WEAPONS[id]
end

-- "SP" for Spring Pad, "Sn" for Snare.
local function initials(name: string): string
	local words = string.split(name, " ")
	if #words > 1 then
		return string.upper(string.sub(words[1], 1, 1) .. string.sub(words[2], 1, 1))
	end
	return string.sub(name, 1, 1) .. string.lower(string.sub(name, 2, 2))
end

-- Every icon, with the item it shows ("" for none), so a change of stars repaints their badges.
local iconItems: { [Frame]: string } = setmetatable({}, { __mode = "k" }) :: any
local watchingStars = false

local function paintStars(icon: Frame, id: string?)
	local badge = icon:FindFirstChild("Stars") :: TextLabel
	local stars = if id
		then LevelRules.decodeStars(Players.LocalPlayer:GetAttribute(LevelRules.ATTR.Stars))[id]
		else nil
	badge.Visible = stars ~= nil and stars > 0
	badge.Text = `★{stars or 0}`
end

local function watchStars()
	if watchingStars then
		return
	end
	watchingStars = true
	Players.LocalPlayer:GetAttributeChangedSignal(LevelRules.ATTR.Stars):Connect(function()
		for icon, id in iconItems do
			paintStars(icon, if id ~= "" then id else nil)
		end
	end)
end

-- Shows item `id` (a trap or weapon) on `icon` (made by `icon`), or an empty slot's "+" for nil. The icon and
-- the button holding it carry it as their Form attribute (holding them reads it in words: IconTips).
function LoadoutBar.paintIcon(icon: Frame, id: string?)
	iconItems[icon] = id or ""
	icon:SetAttribute("Form", id)
	local holder = icon.Parent
	if holder and holder:IsA("GuiButton") then
		holder:SetAttribute("Form", id)
	end
	paintStars(icon, id)
	local defense = id and Config.DEFENSES[id]
	local stats = statsOf(id)
	local edge = icon:FindFirstChild("Edge") :: Frame
	local text = icon:FindFirstChild("Initials") :: TextLabel
	local view = icon:FindFirstChild("Thumbnail") :: ViewportFrame
	local modelled = Thumbnail.has(id)
	local stroke = icon:FindFirstChildOfClass("UIStroke") :: UIStroke
	local corner = icon:FindFirstChildOfClass("UICorner") :: UICorner
	icon.BackgroundTransparency = if stats then 0 else 1
	icon.BackgroundColor3 = if not stats
		then COLOR.Off
		elseif modelled then stats.color:Lerp(COLOR.WoodDark, TILE_DARK)
		else stats.color
	stroke.Color = if stats then COLOR.Ink else COLOR.BrassDark
	Thumbnail.show(view, if modelled then id else nil)
	text.Visible = not modelled
	text.Text = if stats then initials(stats.displayName) else "+"
	text.TextColor3 = if stats then COLOR.Ink else COLOR.BrassDark
	corner.CornerRadius = if stats and not defense then UDim.new(0.5, 0) else UDim.new(0.2, 0)
	edge.Visible = defense ~= nil
	if defense then
		-- Its first surface: floor = bottom edge, wall = left edge, ceiling = top edge.
		local surface = defense.surfaces[1]
		local floor = surface == "Floor"
		edge.AnchorPoint = if floor then Vector2.new(0, 1) else Vector2.zero
		edge.Position = UDim2.fromScale(0, if floor then 1 else 0)
		edge.Size = if surface == "Wall" then UDim2.new(0, EDGE, 1, 0) else UDim2.new(1, 0, 0, EDGE)
	end
end

-- An item's icon in `parent`, sized by the caller.
function LoadoutBar.icon(parent: Instance, id: string?): Frame
	local icon = Instance.new("Frame")
	icon.Name = "Icon"
	icon.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.Parent = icon
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Parent = icon
	local edge = Instance.new("Frame")
	edge.Name = "Edge"
	edge.BorderSizePixel = 0
	edge.BackgroundColor3 = COLOR.Ink
	edge.BackgroundTransparency = 0.25
	edge.ZIndex = 2
	local edgeCorner = Instance.new("UICorner")
	edgeCorner.CornerRadius = UDim.new(0, 3)
	edgeCorner.Parent = edge
	edge.Parent = icon
	local view = Thumbnail.new(icon)
	view.Size = UDim2.fromScale(1, 1)
	local text = Ui.label(icon, "Initials", nil, "Heading")
	text.AnchorPoint = Vector2.new(0.5, 0.5)
	text.Position = UDim2.fromScale(0.5, 0.5)
	text.Size = UDim2.fromScale(1, 1)
	text.TextStrokeTransparency = 1
	local badge = Ui.label(icon, "Stars", nil, "Small")
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, 2, 0, -2)
	badge.Size = UDim2.fromScale(STAR_BADGE.X, STAR_BADGE.Y)
	badge.BackgroundTransparency = 0.15
	badge.BackgroundColor3 = COLOR.Ink
	badge.TextColor3 = COLOR.Coin
	badge.TextScaled = true
	badge.ZIndex = 4
	local badgeCorner = Instance.new("UICorner")
	badgeCorner.CornerRadius = UDim.new(0.5, 0)
	badgeCorner.Parent = badge
	watchStars()
	LoadoutBar.paintIcon(icon, id)
	icon.Parent = parent
	return icon
end

-- An item button in `parent` (place and size it yourself, at least ITEM_ICON + 10 tall for a full-size icon):
-- the icon on its left, then the item's name, a line under it (two if it needs them) and its price at the bottom.
function LoadoutBar.item(parent: Instance, name: string): Item
	local button = Ui.button(parent, name)
	local icon = LoadoutBar.icon(button)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.fromScale(0, 0.5)
	icon.Size = UDim2.fromScale(1, 1)
	icon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	local cap = Instance.new("UISizeConstraint")
	cap.MaxSize = Vector2.new(ITEM_ICON, ITEM_ICON)
	cap.Parent = icon
	local textX = ITEM_ICON + Ui.GAP
	local function line(lineName: string, role: Ui.TextRole): TextLabel
		local label = Ui.label(button, lineName, nil, role)
		label.TextXAlignment = Enum.TextXAlignment.Left
		return label
	end
	local title, sub = line("ItemName", "Body"), line("Sub", "Small")
	title.Position = UDim2.fromOffset(textX, 0)
	title.Size = UDim2.new(1, -textX, 0, ITEM_LINE)
	title.TextWrapped = false
	sub.Position = UDim2.fromOffset(textX, ITEM_LINE)
	sub.TextYAlignment = Enum.TextYAlignment.Top
	-- The sub-line's icon (a trap's family), its text after it.
	local subIconSize = math.round(Ui.TEXT.Small * 1.2)
	local subIconFrame = Icons.make(button, "Kinetic", subIconSize)
	subIconFrame.AnchorPoint = Vector2.zero
	subIconFrame.Position = UDim2.fromOffset(textX, ITEM_LINE)
	local subIconShown: Icons.Kind? = nil
	local price = Icons.tag(button, "Price", "Small")
	price.frame.AnchorPoint = Vector2.new(0, 1)
	price.frame.Position = UDim2.new(0, textX, 1, 0)
	price.label.TextColor3 = COLOR.Coin
	local extra = price.label
	local shown: string? = nil

	local function set(
		id: string,
		subText: string,
		extraText: string?,
		usable: boolean,
		rimmed: boolean,
		extraIcon: Icons.Kind?,
		subIcon: Icons.Kind?
	)
		if shown ~= id then
			shown = id
			LoadoutBar.paintIcon(icon, id)
		end
		local stats = statsOf(id)
		title.Text = if stats then stats.displayName else id
		sub.Text = subText
		if subIcon and subIcon ~= subIconShown then
			Icons.paint(subIconFrame, subIcon)
		end
		subIconShown = subIcon
		subIconFrame.Visible = subIcon ~= nil
		local subX = textX + (if subIcon then subIconSize + 4 else 0)
		sub.Position = UDim2.fromOffset(subX, ITEM_LINE)
		price.set(extraIcon or "Coin", extraText or "")
		price.label.TextColor3 = if extraIcon == "Cog" then COLOR.Brass else COLOR.Coin
		price.frame.Visible = extraText ~= nil
		sub.Size = UDim2.new(1, -subX, 1, -ITEM_LINE - (if extraText then ITEM_LINE else 0))
		Ui.paint(button, if usable or rimmed then nil else COLOR.Off)
		for _, label in { title, sub, extra } do
			label.TextTransparency = if usable or rimmed then 0 else 0.45
		end
		Ui.highlight(button, rimmed)
	end

	return { button = button, set = set }
end

-- The bar at the bottom of `panel` (a scaled menu); `onSlot(slot)` hears taps on a trap slot.
function LoadoutBar.new(panel: Frame, onSlot: (slot: number) -> ()): Bar
	local status = Ui.label(panel, "LoadoutStatus")
	status.BackgroundTransparency = 0
	local statusCorner = Instance.new("UICorner")
	statusCorner.CornerRadius = UDim.new(0, 8)
	statusCorner.Parent = status
	local statusPadding = Instance.new("UIPadding")
	statusPadding.PaddingTop = UDim.new(0, 3)
	statusPadding.PaddingBottom = UDim.new(0, 3)
	statusPadding.Parent = status

	local frame = Instance.new("Frame")
	frame.Name = "LoadoutBar"
	frame.BackgroundColor3 = COLOR.WoodDark
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR.Brass
	stroke.Thickness = 2
	stroke.Parent = frame
	frame.Parent = panel

	local function note(name: string, text: string): TextLabel
		local label = Ui.label(frame, name, text, "Small")
		label.TextColor3 = COLOR.Brass
		local rule = Instance.new("Frame")
		rule.Name = "Rule"
		rule.BorderSizePixel = 0
		rule.BackgroundColor3 = COLOR.BrassDark
		rule.Size = UDim2.new(1, 0, 0, 1)
		rule.Parent = label
		return label
	end
	local weaponNote = note("WeaponNote", "weapon")
	local starterNote = note("StarterNote", "")
	local shopNote = note("ShopNote", "")

	local buttons: { [number]: TextButton } = {}
	local icons: { [number]: Frame } = {}
	local names: { [number]: TextLabel } = {}
	local pops: { [number]: UIScale } = {}
	local popUntil: { [number]: number } = {}
	local shownIds: { [number]: string | false } = {}
	local locks: { [number]: Frame } = {}
	for slot = WEAPON, Config.LOADOUT_SLOTS do
		local button = Ui.button(frame, if slot == WEAPON then "SlotW" else `Slot{slot}`)
		if slot == WEAPON then
			button.AutoButtonColor = false
		else
			button.Activated:Connect(function()
				onSlot(slot)
			end)
		end
		local number = Ui.label(button, "Number", if slot == WEAPON then "W" else tostring(slot), "Small")
		number.BackgroundTransparency = 0
		number.BackgroundColor3 = COLOR.Brass
		number.TextColor3 = COLOR.Ink
		number.TextStrokeTransparency = 1
		number.Position = UDim2.fromOffset(-3, -2)
		number.Size = UDim2.fromOffset(18, 16)
		number.ZIndex = 2
		local numberCorner = Instance.new("UICorner")
		numberCorner.CornerRadius = UDim.new(0, 4)
		numberCorner.Parent = number
		local icon = LoadoutBar.icon(button)
		icon.AnchorPoint = Vector2.new(0.5, 0)
		local pop = Instance.new("UIScale")
		pop.Parent = icon
		local nameLabel = Ui.label(button, "ItemName", nil, "Small")
		nameLabel.AnchorPoint = Vector2.new(0, 1)
		nameLabel.Position = UDim2.fromScale(0, 1)
		nameLabel.Size = UDim2.new(1, 0, 0, NAME_HEIGHT)
		nameLabel.TextYAlignment = Enum.TextYAlignment.Top
		buttons[slot], icons[slot], names[slot], pops[slot] = button, icon, nameLabel, pop
		if slot ~= WEAPON then
			local lock = Icons.make(button, "Lock", 24)
			lock.Visible = false
			lock.ZIndex = 2
			locks[slot] = lock
		end
		shownIds[slot] = false
	end

	local shownIcon = 0
	local function layout(width: number, y: number): number
		local slotHeight = SLOT_HEIGHT
		status.Position = UDim2.fromOffset(Ui.PAD, y)
		status.Size = UDim2.new(1, -2 * Ui.PAD, 0, STATUS_HEIGHT)
		local touch = Ui.touchOnly()
		local weaponWidth = if touch then 1 else WEAPON_WIDTH
		local groupGap = if touch then TOUCH_GROUP_GAP else GROUP_GAP
		local frameWidth = width - 2 * Ui.PAD
		local inner = frameWidth - 2 * Ui.PAD
		local each = (inner - Config.LOADOUT_SLOTS * Ui.GAP - 2 * groupGap) / (weaponWidth + Config.LOADOUT_SLOTS)
		local slotY = Ui.PAD / 2
		-- Icon above the name, as big as fits.
		local iconSize = math.min(each - 12, slotHeight - NAME_HEIGHT - 4)
		shownIcon = iconSize
		local x = Ui.PAD
		local spans: { { number } } = {}
		for slot = WEAPON, Config.LOADOUT_SLOTS do
			local slotWidth = if slot == WEAPON then each * weaponWidth else each
			local button = buttons[slot]
			button.Position = UDim2.fromOffset(x, slotY)
			button.Size = UDim2.fromOffset(slotWidth, slotHeight)
			icons[slot].Position = UDim2.new(0.5, 0, 0, 1)
			icons[slot].Size = UDim2.fromOffset(iconSize, iconSize)
			if locks[slot] then
				locks[slot].Position = UDim2.new(0.5, 0, 0, 1 + iconSize / 2)
				locks[slot].Size = UDim2.fromOffset(iconSize * 0.6, iconSize * 0.6)
			end
			local group = if slot == WEAPON then 1 elseif slot <= Config.STARTER_TRAPS then 2 else 3
			local span = spans[group] or { x, x }
			span[2] = x + slotWidth
			spans[group] = span
			x += slotWidth + Ui.GAP + (if slot == WEAPON or slot == Config.STARTER_TRAPS then groupGap else 0)
		end
		local noteY = slotY + slotHeight + 1
		for group, label in { weaponNote, starterNote, shopNote } do
			local span = spans[group]
			label.Position = UDim2.fromOffset(span[1], noteY)
			label.Size = UDim2.fromOffset(span[2] - span[1], NOTE_HEIGHT)
		end
		local frameHeight = noteY + NOTE_HEIGHT + 2
		local frameY = y + STATUS_HEIGHT + 4
		frame.Position = UDim2.fromOffset(Ui.PAD, frameY)
		frame.Size = UDim2.fromOffset(frameWidth, frameHeight)
		return frameY + frameHeight - y
	end

	local function update(state: State)
		status.Text = state.status
		status.BackgroundColor3 = if state.warn then COLOR.Bad else COLOR.Brass
		status.TextColor3 = if state.warn then COLOR.Cream else COLOR.Ink
		status.TextStrokeTransparency = if state.warn then 0.35 else 1
		starterNote.Text = state.starterNote
		shopNote.Text = state.shopNote
		local now = os.clock()
		for slot, button in buttons do
			local id = if slot == WEAPON then state.weapon else state.slots[slot]
			if shownIds[slot] ~= (id or false) then
				shownIds[slot] = id or false
				LoadoutBar.paintIcon(icons[slot], id)
			end
			local stats = statsOf(id)
			local closed = state.closed ~= nil and state.closed[slot] == true
			names[slot].Text = if closed then `Lv {slot}` elseif stats then stats.displayName else "Empty"
			if locks[slot] then
				locks[slot].Visible = closed
			end
			local locked = closed or state.locked ~= nil and state.locked[slot] == true
			local color = if not stats or locked
				then COLOR.Off
				elseif slot > Config.STARTER_TRAPS then COLOR.Wood
				else nil
			Ui.paint(button, color, not locked)
			names[slot].TextTransparency = if locked then 0.45 else 0
			local wiggling = state.wiggle ~= nil and state.wiggle[slot] == true
			button.Rotation = if wiggling then math.sin(now * WIGGLE_SPEED + slot) * WIGGLE_DEGREES else 0
			Ui.highlight(button, wiggling or state.picked == slot)
			local left = math.max(0, (popUntil[slot] or 0) - now) / POP_TIME
			pops[slot].Scale = 1 + POP_SCALE * left
		end
	end

	local function fly(from: GuiObject, id: string, slot: number)
		local target = icons[slot]
		if not target then
			return
		end
		local scale = if panel.Size.X.Offset > 0 then panel.AbsoluteSize.X / panel.Size.X.Offset else 1
		local origin = panel.AbsolutePosition
		local function middle(object: GuiObject): Vector2
			return (object.AbsolutePosition + object.AbsoluteSize / 2 - origin) / scale
		end
		local start, finish, size = middle(from), middle(target), target.AbsoluteSize / scale
		local ghost = LoadoutBar.icon(panel, id)
		ghost.Name = "FlyingIcon"
		ghost.AnchorPoint = Vector2.new(0.5, 0.5)
		ghost.Position = UDim2.fromOffset(start.X, start.Y)
		ghost.Size = UDim2.fromOffset(ITEM_ICON, ITEM_ICON)
		ghost.ZIndex = 10
		local tween = TweenService:Create(
			ghost,
			TweenInfo.new(FLY_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.fromOffset(finish.X, finish.Y), Size = UDim2.fromOffset(size.X, size.Y) }
		)
		tween.Completed:Connect(function()
			ghost:Destroy()
			popUntil[slot] = os.clock() + POP_TIME
		end)
		tween:Play()
	end

	return {
		layout = layout,
		update = update,
		fly = fly,
		iconSize = function()
			return shownIcon
		end,
	}
end

return LoadoutBar
