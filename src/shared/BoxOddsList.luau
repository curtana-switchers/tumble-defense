--!strict
-- Client only, used by both places: the daily box's odds as a scrolling list (user 2026-11-18; DailyBoxRules.oddsList
-- for the local player's saved pieces), in the box menu's Details card (BoxMenu) and the Codex's Odds page
-- (CodexMenu). Each kind with its icon and chance, then its items: one with its own chance on its own line, items
-- sharing a chance under one "each" line in columns. Ends with the total and the rounding note.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local DailyBoxRules = require(ReplicatedStorage.Shared.DailyBoxRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local KIND_HEIGHT = 30
local KIND_ICON = 26
local ROW_HEIGHT = 24
local ROW_ICON = 20
-- How far items sit in from their kind.
local INDENT = 34
-- Item columns for a group: as many as fit its longest name, at most three.
local MOST_COLUMNS = 3
local NOTE_HEIGHT = 80

export type List = {
	list: ScrollingFrame,
	-- Rebuilds it `width` panel pixels wide (the last width when nil) from the local player's pieces.
	refresh: (width: number?) -> (),
}

local BoxOddsList = {}

-- A left-aligned label at (`x`, `y`), `width` wide, `height` tall.
local function text(
	parent: Instance,
	name: string,
	value: string,
	role: Ui.TextRole,
	x: number,
	y: number,
	width: number,
	height: number
): TextLabel
	local label = Ui.label(parent, name, value, role)
	label.Position = UDim2.fromOffset(x, y)
	label.Size = UDim2.fromOffset(width, height)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	return label
end

local function icon(parent: Instance, kind: string, x: number, y: number, size: number)
	local made = Icons.make(parent, kind :: any, size)
	made.Position = UDim2.fromOffset(x + size / 2, y)
end

-- The list in `parent`, named `name`; place and size it yourself, then `refresh(width)`.
function BoxOddsList.new(parent: Instance, name: string): List
	local player = Players.LocalPlayer
	local list = Ui.scroller(parent, name)
	local lastWidth = 0

	local function refresh(width: number?)
		local wide = width or lastWidth
		lastWidth = wide
		for _, child in list:GetChildren() do
			child:Destroy()
		end
		-- Clear of the scroll bar.
		local inner = wide - 2 * Ui.PAD
		local percentWidth = 64
		local pieces = DailyBoxRules.decodePieces(player:GetAttribute(DailyBoxRules.ATTR.Pieces))
		local y = 0
		local total = 0
		local function percent(
			parentFrame: Instance,
			chance: number,
			role: Ui.TextRole,
			top: number,
			height: number,
			color: Color3
		)
			local label = Ui.label(parentFrame, "Percent", DailyBoxRules.oddsPercent(chance), role)
			label.Position = UDim2.fromOffset(inner - percentWidth, top)
			label.Size = UDim2.fromOffset(percentWidth, height)
			label.TextXAlignment = Enum.TextXAlignment.Right
			label.TextColor3 = color
		end
		for at, kind in DailyBoxRules.oddsList(pieces, DailyBoxRules.poolOf(player)) do
			local frame = Instance.new("Frame")
			frame.Name = kind.kind
			frame.BackgroundTransparency = 1
			frame.LayoutOrder = at
			frame.Position = UDim2.fromOffset(0, y)
			frame.Parent = list
			local yy = 0
			icon(frame, kind.icon, 0, KIND_HEIGHT / 2, KIND_ICON)
			local title = text(
				frame,
				"Name",
				kind.name,
				"Body",
				KIND_ICON + Ui.GAP,
				0,
				inner - KIND_ICON - Ui.GAP - percentWidth,
				KIND_HEIGHT
			)
			title.TextColor3 = COLOR.Coin
			percent(frame, kind.chance, "Body", 0, KIND_HEIGHT, COLOR.Coin)
			total += kind.chance
			yy += KIND_HEIGHT
			for _, group in kind.groups do
				if #group.items == 1 then
					local item = group.items[1]
					icon(frame, item.icon, INDENT, yy + ROW_HEIGHT / 2, ROW_ICON)
					local x = INDENT + ROW_ICON + Ui.GAP
					text(frame, "Item", item.name, "Small", x, yy, inner - x - percentWidth, ROW_HEIGHT)
					percent(frame, group.chance, "Small", yy, ROW_HEIGHT, COLOR.Cream)
					yy += ROW_HEIGHT
				else
					local each =
						text(frame, "Each", "each:", "Small", INDENT, yy, inner - INDENT - percentWidth, ROW_HEIGHT)
					each.TextColor3 = COLOR.Brass
					percent(frame, group.chance, "Small", yy, ROW_HEIGHT, COLOR.Brass)
					yy += ROW_HEIGHT
					local longest = 0
					for _, item in group.items do
						local size = TextService:GetTextSize(item.name, Ui.TEXT.Small, Ui.FONT, Vector2.new(1000, 100))
						longest = math.max(longest, size.X)
					end
					local columns = MOST_COLUMNS
					while columns > 1 and (inner - INDENT) / columns - ROW_ICON - 8 < longest do
						columns -= 1
					end
					local cell = (inner - INDENT) / columns
					for index, item in group.items do
						local column, row = (index - 1) % columns, (index - 1) // columns
						local x = INDENT + column * cell
						local top = yy + row * ROW_HEIGHT
						icon(frame, item.icon, x, top + ROW_HEIGHT / 2, ROW_ICON)
						text(frame, "Item", item.name, "Small", x + ROW_ICON + 4, top, cell - ROW_ICON - 8, ROW_HEIGHT)
					end
					yy += math.ceil(#group.items / columns) * ROW_HEIGHT
				end
			end
			frame.Size = UDim2.fromOffset(inner, yy)
			y += yy + Ui.GAP
		end
		local sum = text(list, "Total", "Total", "Body", 0, y, inner - percentWidth, ROW_HEIGHT)
		sum.TextColor3 = COLOR.Brass
		percent(list, total, "Body", y, ROW_HEIGHT, COLOR.Brass)
		y += ROW_HEIGHT
		local note = Ui.label(
			list,
			"Note",
			"One reward a box; potions and kits go into your stock. Odds are for you now (a finished cosmetic's pieces and theme looks you own drop out; looks only for forms you own). Rounded, so the numbers may not add up to exactly 100%.",
			"Small"
		)
		note.Position = UDim2.fromOffset(0, y)
		note.Size = UDim2.fromOffset(inner, NOTE_HEIGHT)
		note.TextWrapped = true
		note.TextXAlignment = Enum.TextXAlignment.Left
		note.TextYAlignment = Enum.TextYAlignment.Top
		y += NOTE_HEIGHT
		list.CanvasSize = UDim2.fromOffset(0, y)
	end

	player:GetAttributeChangedSignal(DailyBoxRules.ATTR.Pieces):Connect(function()
		if lastWidth > 0 then
			refresh()
		end
	end)

	return { list = list, refresh = refresh }
end

return BoxOddsList
