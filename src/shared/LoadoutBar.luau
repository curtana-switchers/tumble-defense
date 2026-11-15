--!strict
-- Client only, used by both places: what the loadout menu and the shop share (phone-first, `Ui.scaled` menus).
-- `new` makes the loadout bar along a menu's bottom (`layout`) or as a block of slots in rows of three (`layoutBlock`,
-- the match shop; user 2026-11-15: the weapon alone on its row over the traps in rows of three, or just one of them,
-- or none, the block one size whatever it shows, each row centred in it): the weapon slot (W) and trap slots 1-6 (numbered as their keys), each
-- a square picture of its form (FormTile) over its name (a block too short for names leaves them out), all tappable,
-- with a status pill saying what a tap does. The menu passes the state each frame (`update`): slots that wiggle while the player has to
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
-- The block (`layoutBlock`): its columns, a slot's picture at most, and a column's width at least with names.
local BLOCK_COLUMNS = 3
local BLOCK_TILE_MAX = 64
local NAMED_COLUMN = 64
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
	-- Rented slots (LoadoutRules.readRented): the eye badge.
	rented: { [number]: boolean }?,
}

-- What a block shows: the weapon slot over the trap slots, the trap slots, the weapon slot, no slots (the block
-- empty, for the owner to fill), or no block at all.
export type BlockShow = "All" | "Traps" | "Weapon" | "Empty" | "Hidden"
-- The arrangements whose biggest sets the block's size.
local BLOCK_SHAPES: { BlockShow } = { "All" :: BlockShow, "Traps" :: BlockShow, "Weapon" :: BlockShow }

export type Bar = {
	-- Lays the status pill (none with `noStatus`) and bar out across a menu `width` pixels wide, from `y` down;
	-- returns their height. The pill's row can keep `statusRoom` pixels free at its right and be `rowHeight` tall
	-- (the pill centred in it), for the shop's tray.
	layout: (width: number, y: number, noStatus: boolean?, statusRoom: number?, rowHeight: number?) -> number,
	-- Lays the bar out as a block at `x`, `y` showing `shown`'s slots (the weapon on its own row, the traps
	-- BLOCK_COLUMNS a row), fitted to `height` (names under the slots where there's room); the block is the size of
	-- its biggest arrangement, the slots in its middle, each row centred. Returns its width and height (0 when
	-- Hidden). Place the status pill yourself (`placeStatus`).
	layoutBlock: (x: number, y: number, height: number, shown: BlockShow) -> (number, number),
	-- The status as a slim line of brass text (SLIM_STATUS tall, no pill, from then on) at `x`, `y`, `width` wide
	-- (hidden unless `visible`).
	placeStatus: (x: number, y: number, width: number, visible: boolean) -> (),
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
-- The status line's height once placed by `placeStatus` (a slim line of text, no pill).
LoadoutBar.SLIM_STATUS = 20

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
	Ui.fill(frame, COLOR.WoodDark)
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
	-- A slim line of brass text instead of the pill (`placeStatus`).
	local slim = false
	-- Whether the names show under the slots (not in a block too short for them).
	local named = true
	local function showNames(on: boolean)
		named = on
		for _, label in names do
			label.Visible = on
		end
	end
	local function layout(width: number, y: number, noStatus: boolean?, statusRoom: number?, rowHeight: number?): number
		showNames(true)
		frame.Visible = true
		for _, tile in tiles do
			tile.button.Visible = true
		end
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

	-- How `shown`'s slots sit in a block `height` tall: their rows (the weapon alone on its own, the traps
	-- BLOCK_COLUMNS a row), a picture's size, whether names fit, the widest row's column count, a column's width and a
	-- row's height, and the slots' width and height together.
	type Grid = {
		rows: { { number } },
		columns: number,
		tile: number,
		named: boolean,
		column: number,
		row: number,
		width: number,
		height: number,
	}
	local function gridFor(shown: string, height: number): Grid
		local rows: { { number } } = {}
		if shown == "All" or shown == "Weapon" then
			table.insert(rows, { WEAPON })
		end
		if shown == "All" or shown == "Traps" then
			for first = 1, Config.LOADOUT_SLOTS, BLOCK_COLUMNS do
				local row = {}
				for slot = first, math.min(first + BLOCK_COLUMNS - 1, Config.LOADOUT_SLOTS) do
					table.insert(row, slot)
				end
				table.insert(rows, row)
			end
		end
		local columns = 0
		for _, row in rows do
			columns = math.max(columns, #row)
		end
		local count = math.max(#rows, 1)
		local each = math.floor((height - 2 * Ui.PAD - (count - 1) * Ui.GAP) / count)
		-- Names under the slots only where a slot's picture still gets a fingertip with them.
		local fits = each - 2 - NAME_HEIGHT >= Ui.TOUCH
		local tile = math.min(BLOCK_TILE_MAX, if fits then each - 2 - NAME_HEIGHT else each)
		local column = if fits then math.max(tile, NAMED_COLUMN) else tile
		local row = tile + (if fits then 2 + NAME_HEIGHT else 0)
		return {
			rows = rows,
			columns = columns,
			tile = tile,
			named = fits,
			column = column,
			row = row,
			width = math.max(0, columns * column + (columns - 1) * Ui.GAP),
			height = math.max(0, #rows * row + (#rows - 1) * Ui.GAP),
		}
	end

	local function layoutBlock(x: number, y: number, height: number, shown: BlockShow): (number, number)
		-- The block is as big as its biggest arrangement, so it keeps one size whatever it shows; the slots shown
		-- sit in its middle, each row centred.
		local most = Vector2.zero
		for _, each in BLOCK_SHAPES do
			local grid = gridFor(each, height)
			most = most:Max(Vector2.new(grid.width, grid.height))
		end
		local grid = gridFor(shown, height)
		showNames(grid.named)
		shownIcon = grid.tile
		for _, tile in tiles do
			tile.button.Visible = false
		end
		for _, label in names do
			label.Visible = false
		end
		local top = Ui.PAD + math.floor((most.Y - grid.height) / 2)
		for at, row in grid.rows do
			local rowWidth = #row * grid.column + (#row - 1) * Ui.GAP
			local left = Ui.PAD + (most.X - rowWidth) / 2
			local rowTop = top + (at - 1) * (grid.row + Ui.GAP)
			for index, slot in row do
				local middle = left + (index - 1) * (grid.column + Ui.GAP) + grid.column / 2
				tiles[slot].button.Visible = true
				tiles[slot].button.Position = UDim2.fromOffset(middle, rowTop)
				tiles[slot].button.Size = UDim2.fromOffset(grid.tile, grid.tile)
				names[slot].Visible = grid.named
				names[slot].Position = UDim2.fromOffset(middle, rowTop + grid.tile + 2)
				names[slot].Size = UDim2.fromOffset(grid.column + Ui.GAP, NAME_HEIGHT)
			end
		end
		frame.Visible = shown ~= "Hidden"
		if shown == "Hidden" then
			return 0, 0
		end
		local width, frameHeight = 2 * Ui.PAD + most.X, 2 * Ui.PAD + most.Y
		frame.Position = UDim2.fromOffset(x, y)
		frame.Size = UDim2.fromOffset(width, frameHeight)
		return width, frameHeight
	end

	local function placeStatus(x: number, y: number, width: number, visible: boolean)
		if not slim then
			slim = true
			Ui.text(status, "Small")
			status.TextXAlignment = Enum.TextXAlignment.Left
			status.BackgroundTransparency = 1
			statusPadding.PaddingTop = UDim.new(0, 0)
			statusPadding.PaddingBottom = UDim.new(0, 0)
		end
		status.Visible = visible
		status.Position = UDim2.fromOffset(x, y)
		status.Size = UDim2.fromOffset(width, LoadoutBar.SLIM_STATUS)
	end

	local function update(state: State)
		status.Text = state.status
		if slim then
			status.TextColor3 = if state.warn then COLOR.Warn else COLOR.Brass
			status.TextStrokeTransparency = 0.35
		else
			status.BackgroundColor3 = if state.warn then COLOR.Bad else COLOR.Brass
			status.TextColor3 = if state.warn then COLOR.Cream else COLOR.Ink
			status.TextStrokeTransparency = if state.warn then 0.35 else 1
		end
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
				preview = state.rented ~= nil and state.rented[slot] == true,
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
			if not tile.button.Visible then
				continue
			end
			-- The slot's column: its picture's top down to its name's bottom, the name's width (the picture alone
			-- without names).
			local under: GuiObject = if named then names[slot] else tile.button
			local left, right = under.AbsolutePosition.X, under.AbsolutePosition.X + under.AbsoluteSize.X
			local top, bottom = tile.button.AbsolutePosition.Y, under.AbsolutePosition.Y + under.AbsoluteSize.Y
			if point.X >= left and point.X <= right and point.Y >= top and point.Y <= bottom then
				return slot
			end
		end
		return nil
	end

	return {
		layout = layout,
		layoutBlock = layoutBlock,
		placeStatus = placeStatus,
		update = update,
		fly = fly,
		iconSize = function()
			return shownIcon
		end,
		slotAt = slotAt,
	}
end

return LoadoutBar
