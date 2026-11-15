--!strict
-- Client only, used by both places: the saved stock (StockRules) as a row of tiles that scrolls sideways, one per
-- stockable good in menu order: its picture (FormTile) with how many are left top right and its Cog price bottom
-- right, its name under it. The match shop's Stock tab and the lobby Shop's Supplies tab place it (`place`), pass
-- the counts each frame (`update`) and hear taps (`onTap`, with the tile). Holding a tile tells what the good does.
local Config = require(script.Parent.Config)
local FormTile = require(script.Parent.FormTile)
local IconTips = require(script.Parent.IconTips)
local LoadoutBar = require(script.Parent.LoadoutBar)
local StockRules = require(script.Parent.StockRules)
local Ui = require(script.Parent.Ui)

local COLOR = Ui.COLOR
-- A tile's picture at most, and the name line under it.
local TILE_MAX = 76
local NAME_HEIGHT = 18
-- Rows of tiles at most (more fit on tall screens).
local ROWS_MAX = 2

export type View = {
	frame: ScrollingFrame,
	-- Places the row at (`x`, `y`), `width` wide, its tiles fitted to `height` panel pixels, the frame as tall as
	-- they need (no taller than `height`, the scroll bar under them); returns that height.
	place: (x: number, y: number, width: number, height: number) -> number,
	-- Each good's count (StockRules.left in a match), faded where `faded` says.
	update: (counts: { [string]: number }, faded: (id: string) -> boolean) -> (),
}

local StockView = {}

function StockView.new(parent: Instance, name: string, onTap: (id: string, tile: GuiObject) -> ()): View
	local frame = Ui.scroller(parent, name)
	frame.ScrollingDirection = Enum.ScrollingDirection.X
	frame.HorizontalScrollBarInset = Enum.ScrollBarInset.None
	local tiles: { [string]: FormTile.Tile } = {}
	local names: { [string]: TextLabel } = {}
	for _, id in StockRules.STOCKABLE do
		local tile = FormTile.new(frame, id)
		tile.button.Activated:Connect(function()
			if not IconTips.wasHold() then
				onTap(id, tile.button)
			end
		end)
		local good = Config.GOODS[id]
		IconTips.hold(tile.button, function()
			return {
				icon = good.icon,
				title = good.displayName,
				lines = {
					{ text = good.text },
					{ text = `{StockRules.cogPrice(id)} Cogs each for your stock`, color = COLOR.Brass },
				},
			}
		end)
		tiles[id] = tile
		local label = LoadoutBar.caption(frame, `{id}Name`)
		label.Text = good.displayName
		names[id] = label
	end

	local function place(x: number, y: number, width: number, height: number): number
		frame.Position = UDim2.fromOffset(x, y)
		-- As many rows of full-size tiles as fit (at most ROWS_MAX), room under them for the scroll bar.
		local rowRoom = TILE_MAX + NAME_HEIGHT + 10
		local rows = math.clamp(math.floor((height - Ui.PAD) / rowRoom), 1, ROWS_MAX)
		local size = math.floor(math.min(TILE_MAX, (height - Ui.PAD) / rows - NAME_HEIGHT - 10))
		local rowHeight = size + NAME_HEIGHT + 10
		local each = size + Ui.GAP + 8
		local columns = math.ceil(#StockRules.STOCKABLE / rows)
		for index, id in StockRules.STOCKABLE do
			local column, row = (index - 1) % columns, (index - 1) // columns
			local left, top = column * each + 4, row * rowHeight + 4
			tiles[id].button.Position = UDim2.fromOffset(left, top)
			tiles[id].button.Size = UDim2.fromOffset(size, size)
			names[id].Position = UDim2.fromOffset(left - 4, top + size + 2)
			names[id].Size = UDim2.fromOffset(size + 8, NAME_HEIGHT)
		end
		frame.CanvasSize = UDim2.fromOffset(columns * each, 0)
		local used = math.min(height, rows * rowHeight + Ui.PAD)
		frame.Size = UDim2.fromOffset(width, used)
		return used
	end

	local function update(counts: { [string]: number }, faded: (id: string) -> boolean)
		for id, tile in tiles do
			local count = counts[id] or 0
			tile.set(id, {
				mark = `×{count}`,
				price = { icon = "Cog", text = tostring(StockRules.cogPrice(id)) },
				faded = faded(id),
				level = false,
			})
		end
	end

	return { frame = frame, place = place, update = update }
end

return StockView
