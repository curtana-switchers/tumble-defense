--!strict
-- Client only, used by both places: what the loadout menu and the shop share (phone-first, `Ui.scaled` menus).
-- `new` makes the loadout bar along a menu's bottom: the weapon slot (W) and trap slots 1-6 (numbered as their
-- keys), each a square picture of its form (FormTile) over its name, all tappable, with a status pill over the bar
-- saying what a tap does. The menu passes the state each frame (`update`): slots that wiggle while the player has to
-- pick one, a picked slot (rimmed), slots that can't change there (faded), slots the tutorial hasn't opened (a
-- lock). `fly` sends a form's picture from a button into a slot.
local TweenService = game:GetService("TweenService")

local Config = require(script.Parent.Config)
local FormTile = require(script.Parent.FormTile)
local Ui = require(script.Parent.Ui)

local COLOR = Ui.COLOR
-- The weapon slot's index in `update`, `fly` and `onSlot`.
local WEAPON = 0
-- The extra gap after the weapon slot (less on touch screens, where every slot needs the room).
local GROUP_GAP = 10
local TOUCH_GROUP_GAP = 4
-- A slot's picture at most, and the name line under it.
local TILE_MAX = 56
local NAME_HEIGHT = 18
local STATUS_HEIGHT = 26
local FLY_TIME = 0.35
-- A slot's picture grows by POP_SCALE as a form lands in it, shrinking back over POP_TIME seconds.
local POP_TIME = 0.25
local POP_SCALE = 0.35
local WIGGLE_DEGREES = 5
local WIGGLE_SPEED = 18

export type State = {
	weapon: string?,
	slots: { [number]: string },
	-- The status pill's text, red with `warn`.
	status: string,
	warn: boolean,
	-- Slots to pick from now (they wiggle), the picked slot (WEAPON for the weapon), slots that can't change here.
	wiggle: { [number]: boolean }?,
	picked: number?,
	locked: { [number]: boolean }?,
	-- Slots the tutorial hasn't opened (LoadoutRules.openSlots): a lock.
	closed: { [number]: boolean }?,
}

export type Bar = {
	-- Lays the status pill (none with `noStatus`) and bar out across a menu `width` pixels wide, from `y` down;
	-- returns their height. The pill's row can keep `statusRoom` pixels free at its right and be `rowHeight` tall
	-- (the pill centred in it), for the shop's tray.
	layout: (width: number, y: number, noStatus: boolean?, statusRoom: number?, rowHeight: number?) -> number,
	update: (state: State) -> (),
	-- Flies form `id`'s picture from `from` (a button in the same menu) into slot `slot`.
	fly: (from: GuiObject, id: string, slot: number) -> (),
	-- A slot's picture size from the last `layout`, in panel pixels.
	iconSize: () -> number,
	-- The slot (its picture or name) under screen point `point` (input coordinates), or nil.
	slotAt: (point: Vector2) -> number?,
}

local LoadoutBar = {}
LoadoutBar.WEAPON = WEAPON

local function statsOf(id: string?): { displayName: string, color: Color3 }?
	if not id then
		return nil
	end
	return Config.DEFENSES[id] or Config.WEAPONS[id]
end

-- A one-line name under a picture in `parent`, shrinking to fit (never under 12 px).
function LoadoutBar.caption(parent: Instance, name: string): TextLabel
	local label = Ui.label(parent, name, nil, "Small")
	label.TextWrapped = false
	label.TextScaled = true
	local fit = Instance.new("UITextSizeConstraint")
	fit.MinTextSize = 12
	fit.MaxTextSize = Ui.TEXT.Small
	fit.Parent = label
	return label
end

-- The bar at the bottom of `panel` (a scaled menu); `onSlot(slot)` hears taps on a slot (WEAPON for the weapon).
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

	local tiles: { [number]: FormTile.Tile } = {}
	local names: { [number]: TextLabel } = {}
	local pops: { [number]: UIScale } = {}
	local popUntil: { [number]: number } = {}
	for slot = WEAPON, Config.LOADOUT_SLOTS do
		local tile = FormTile.new(frame, if slot == WEAPON then "SlotW" else `Slot{slot}`)
		tile.button.AnchorPoint = Vector2.new(0.5, 0)
		tile.button.Activated:Connect(function()
			onSlot(slot)
		end)
		local pop = Instance.new("UIScale")
		pop.Parent = tile.button
		local nameLabel = LoadoutBar.caption(frame, `Name{slot}`)
		nameLabel.AnchorPoint = Vector2.new(0.5, 0)
		tiles[slot], names[slot], pops[slot] = tile, nameLabel, pop
	end

	local shownIcon = 0
	local function layout(width: number, y: number, noStatus: boolean?, statusRoom: number?, rowHeight: number?): number
		local row = math.max(STATUS_HEIGHT, rowHeight or 0)
		status.Visible = not noStatus
		status.Position = UDim2.fromOffset(Ui.PAD, y + math.floor((row - STATUS_HEIGHT) / 2))
		status.Size = UDim2.new(1, -2 * Ui.PAD - (statusRoom or 0), 0, STATUS_HEIGHT)
		local groupGap = if Ui.touchOnly() then TOUCH_GROUP_GAP else GROUP_GAP
		local frameWidth = width - 2 * Ui.PAD
		local inner = frameWidth - 2 * Ui.PAD
		local each = (inner - Config.LOADOUT_SLOTS * Ui.GAP - groupGap) / (1 + Config.LOADOUT_SLOTS)
		local iconSize = math.floor(math.min(each - 8, TILE_MAX))
		shownIcon = iconSize
		-- Room for the badges hanging over the tiles' edges.
		local slotY = Ui.PAD
		local x = Ui.PAD
		for slot = WEAPON, Config.LOADOUT_SLOTS do
			local middle = x + each / 2
			tiles[slot].button.Position = UDim2.fromOffset(middle, slotY)
			tiles[slot].button.Size = UDim2.fromOffset(iconSize, iconSize)
			names[slot].Position = UDim2.fromOffset(middle, slotY + iconSize + 2)
			names[slot].Size = UDim2.fromOffset(each, NAME_HEIGHT)
			x += each + Ui.GAP + (if slot == WEAPON then groupGap else 0)
		end
		local frameHeight = slotY + iconSize + 2 + NAME_HEIGHT + 2
		local frameY = y + (if noStatus then 0 else row + 4)
		frame.Position = UDim2.fromOffset(Ui.PAD, frameY)
		frame.Size = UDim2.fromOffset(frameWidth, frameHeight)
		return frameY + frameHeight - y
	end

	local function update(state: State)
		status.Text = state.status
		status.BackgroundColor3 = if state.warn then COLOR.Bad else COLOR.Brass
		status.TextColor3 = if state.warn then COLOR.Cream else COLOR.Ink
		status.TextStrokeTransparency = if state.warn then 0.35 else 1
		local now = os.clock()
		for slot, tile in tiles do
			local id = if slot == WEAPON then state.weapon else state.slots[slot]
			local stats = statsOf(id)
			local closed = state.closed ~= nil and state.closed[slot] == true
			local locked = state.locked ~= nil and state.locked[slot] == true
			local wiggling = state.wiggle ~= nil and state.wiggle[slot] == true
			tile.set(id, {
				key = if slot == WEAPON then "W" else tostring(slot),
				locked = closed,
				faded = locked and not closed,
				rimmed = wiggling or state.picked == slot,
				empty = if closed then "" else "+",
			})
			names[slot].Text = if closed then "" elseif stats then stats.displayName else "Empty"
			names[slot].TextColor3 = if state.picked == slot then COLOR.Coin else COLOR.Cream
			names[slot].TextTransparency = if closed or locked then 0.45 else 0
			tile.button.Rotation = if wiggling then math.sin(now * WIGGLE_SPEED + slot) * WIGGLE_DEGREES else 0
			local left = math.max(0, (popUntil[slot] or 0) - now) / POP_TIME
			pops[slot].Scale = 1 + POP_SCALE * left
		end
	end

	local function fly(from: GuiObject, id: string, slot: number)
		local target = tiles[slot] and tiles[slot].button
		if not target then
			return
		end
		local scale = if panel.Size.X.Offset > 0 then panel.AbsoluteSize.X / panel.Size.X.Offset else 1
		local origin = panel.AbsolutePosition
		local function middle(object: GuiObject): Vector2
			return (object.AbsolutePosition + object.AbsoluteSize / 2 - origin) / scale
		end
		local start, finish = middle(from), middle(target)
		local startSize, size = from.AbsoluteSize / scale, target.AbsoluteSize / scale
		local side = math.min(startSize.X, startSize.Y)
		local ghost = FormTile.new(panel, "FlyingIcon")
		ghost.set(id, { level = false })
		ghost.button.Active = false
		ghost.button.AnchorPoint = Vector2.new(0.5, 0.5)
		ghost.button.Position = UDim2.fromOffset(start.X, start.Y)
		ghost.button.Size = UDim2.fromOffset(side, side)
		ghost.button.ZIndex = 10
		local tween = TweenService:Create(
			ghost.button,
			TweenInfo.new(FLY_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Position = UDim2.fromOffset(finish.X, finish.Y), Size = UDim2.fromOffset(size.X, size.Y) }
		)
		tween.Completed:Connect(function()
			ghost.button:Destroy()
			popUntil[slot] = os.clock() + POP_TIME
		end)
		tween:Play()
	end

	local function slotAt(point: Vector2): number?
		if not frame.Visible then
			return nil
		end
		for slot, tile in tiles do
			-- The slot's column: its picture's top down to its name's bottom, the name's width.
			local name = names[slot]
			local left, right = name.AbsolutePosition.X, name.AbsolutePosition.X + name.AbsoluteSize.X
			local top, bottom = tile.button.AbsolutePosition.Y, name.AbsolutePosition.Y + name.AbsoluteSize.Y
			if point.X >= left and point.X <= right and point.Y >= top and point.Y <= bottom then
				return slot
			end
		end
		return nil
	end

	return {
		layout = layout,
		update = update,
		fly = fly,
		iconSize = function()
			return shownIcon
		end,
		slotAt = slotAt,
	}
end

return LoadoutBar
