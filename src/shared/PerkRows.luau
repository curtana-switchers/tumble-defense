--!strict
-- Draws a perk card's rows (PerkRules.rows) stacked down a frame, one layout for the perk pick (PerkMenu) and the
-- perks view (PerksView): each row in words (PerkRules.pieces), every named thing's icon before its word (so the
-- icons over enemies become familiar) and a paired trap or weapon's thumbnail (Thumbnail) before its name; gains
-- green, costs red, info cream. A row too long for the width wraps between pieces. `set` rebuilds only when the
-- rows change; `fit` drops the rows that don't fit whole. `tip` gives the rows as plain sentences for a held card
-- (IconTips), all of them where a card leaves some out.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IconTips = require(ReplicatedStorage.Shared.IconTips)
local Icons = require(ReplicatedStorage.Shared.Icons)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local Thumbnail = require(ReplicatedStorage.Shared.Thumbnail)
local Ui = require(ReplicatedStorage.Shared.Ui)

export type View = {
	frame: Frame,
	set: (rows: { PerkRules.Row }) -> (),
	-- Hides the rows that would reach past screen y `bottom` (all after the first that does); true when any are.
	fit: (bottom: number) -> boolean,
}

local COLOR = Ui.COLOR
local TONE_COLOR: { [PerkRules.RowTone]: Color3 } = { Gain = COLOR.Health, Cost = COLOR.Warn, Info = COLOR.Cream }
-- An icon this many times the text size, a thumbnail this many; gaps between a row's pieces (an icon and its word
-- closer) and between rows.
local ICON = 1.15
local THUMB = 1.4
local GAP = 4
local ICON_GAP = 2
local ROW_GAP = 3

local PerkRows = {}

-- The kill pay a picked Dare's coins follow now (PerkRules.dareCoins, for PerkRules.rows): the run's stage's, in the
-- range its picked pay stage's.
function PerkRows.killPay(): number
	local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
	if not state then
		return 1
	end
	local inRange = state:GetAttribute(MatchRules.ATTR.Range) == true
	return MatchRules.stage(state:GetAttribute(if inRange then RangeRules.ATTR.Pay else MatchRules.ATTR.Stage)).killPay
end

-- A held card's tip: its icon and name over its plain `line` (if given) and its rows as sentences.
function PerkRows.tip(icon: string, title: string, rows: { PerkRules.Row }, line: string?): IconTips.Tip
	local lines = {}
	if line then
		table.insert(lines, { text = line, color = COLOR.Cream })
	end
	for _, row in rows do
		table.insert(lines, { text = `• {PerkRules.sentence(row)}`, color = TONE_COLOR[row.tone] })
	end
	return { icon = icon, title = title, lines = lines }
end

-- The rows' pieces as text, for telling whether they changed.
local function keyOf(rows: { PerkRules.Row }): string
	local lines = {}
	for _, row in rows do
		local line = { row.tone }
		for _, piece in PerkRules.pieces(row) do
			table.insert(line, `{piece.icon or piece.form or ""}={piece.text}`)
		end
		table.insert(lines, table.concat(line, ";"))
	end
	return table.concat(lines, "|")
end

-- Rows in role `role` (default Small), stacked down `frame`; size its width and place it yourself (it grows as
-- tall as its rows).
function PerkRows.new(parent: Instance, name: string, role: Ui.TextRole?): View
	local textRole: Ui.TextRole = role or "Small"
	local textSize = (Ui.TEXT :: any)[textRole] :: number
	local height = math.ceil(textSize * 1.3)
	local iconSize = math.round(textSize * ICON)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.AutomaticSize = Enum.AutomaticSize.Y
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, ROW_GAP)
	list.Parent = frame
	frame.Parent = parent

	local shown: string? = nil
	local function set(rows: { PerkRules.Row })
		local key = keyOf(rows)
		if key == shown then
			return
		end
		shown = key
		for _, child in frame:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		for index, row in rows do
			local line = Instance.new("Frame")
			line.Name = `Row{index}`
			line.BackgroundTransparency = 1
			line.Size = UDim2.fromScale(1, 0)
			line.AutomaticSize = Enum.AutomaticSize.Y
			line.LayoutOrder = index
			local layout = Instance.new("UIListLayout")
			layout.FillDirection = Enum.FillDirection.Horizontal
			layout.VerticalAlignment = Enum.VerticalAlignment.Center
			layout.SortOrder = Enum.SortOrder.LayoutOrder
			layout.Padding = UDim.new(0, GAP)
			layout.Wraps = true
			layout.Parent = line
			line.Parent = frame
			local color = TONE_COLOR[row.tone]
			for order, piece in PerkRules.pieces(row) do
				-- A piece: its icon or thumbnail, then its words, kept together when the row wraps.
				local holder = Instance.new("Frame")
				holder.Name = `Piece{order}`
				holder.BackgroundTransparency = 1
				holder.Size = UDim2.fromOffset(0, height)
				holder.AutomaticSize = Enum.AutomaticSize.X
				holder.LayoutOrder = order
				local inner = Instance.new("UIListLayout")
				inner.FillDirection = Enum.FillDirection.Horizontal
				inner.VerticalAlignment = Enum.VerticalAlignment.Center
				inner.SortOrder = Enum.SortOrder.LayoutOrder
				inner.Padding = UDim.new(0, ICON_GAP)
				inner.Parent = holder
				holder.Parent = line
				if piece.icon and Icons.has(piece.icon) then
					local slot = Instance.new("Frame")
					slot.Name = "IconSlot"
					slot.BackgroundTransparency = 1
					slot.Size = UDim2.fromOffset(iconSize, height)
					slot.LayoutOrder = 1
					slot.Parent = holder
					Icons.make(slot, piece.icon :: any, iconSize).Position = UDim2.fromScale(0.5, 0.5)
				elseif piece.form then
					local view = Thumbnail.new(holder)
					view.Size = UDim2.fromOffset(textSize * THUMB, textSize * THUMB)
					view.LayoutOrder = 1
					Thumbnail.show(view, piece.form)
				end
				local label = Ui.label(holder, "Text", piece.text, textRole)
				label.Size = UDim2.fromOffset(0, height)
				label.AutomaticSize = Enum.AutomaticSize.X
				label.TextWrapped = false
				label.TextTruncate = Enum.TextTruncate.None
				label.TextColor3 = color
				label.LayoutOrder = 2
			end
		end
	end
	local function fit(bottom: number): boolean
		local lines = {}
		for _, child in frame:GetChildren() do
			if child:IsA("Frame") then
				table.insert(lines, child)
			end
		end
		table.sort(lines, function(a, b)
			return a.LayoutOrder < b.LayoutOrder
		end)
		local y = frame.AbsolutePosition.Y
		local cut = false
		for _, line in lines do
			-- Sizes are laid out for hidden rows too, so this doesn't flicker.
			cut = cut or y + line.AbsoluteSize.Y > bottom
			line.Visible = not cut
			y += line.AbsoluteSize.Y + ROW_GAP
		end
		return cut
	end
	return { frame = frame, set = set, fit = fit }
end

return PerkRows
