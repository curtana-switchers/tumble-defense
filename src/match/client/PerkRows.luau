--!strict
-- Draws a perk card's rows (PerkRules.rows) stacked down a frame, one layout for the perk pick (PerkMenu) and the
-- perks view (PerksView): each row's icons and amounts, then a brass ▸, the when icons and the few words after
-- them; gains green, costs red, info cream; a Pairs row is the Synergy icon and thumbnails (Thumbnail) of the traps
-- and weapons it pairs with. A row too long for the width wraps. `set` rebuilds only when the rows change. With the
-- Show words setting on, each row is its sentence instead (PerkRules.sentence), in its tone's colour; `tip` gives
-- the same sentences for a held card (IconTips).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local IconTips = require(ReplicatedStorage.Shared.IconTips)
local Icons = require(ReplicatedStorage.Shared.Icons)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local Thumbnail = require(ReplicatedStorage.Shared.Thumbnail)
local Ui = require(ReplicatedStorage.Shared.Ui)

export type View = {
	frame: Frame,
	set: (rows: { PerkRules.Row }) -> (),
}

local COLOR = Ui.COLOR
local TONE_COLOR: { [PerkRules.RowTone]: Color3 } = { Gain = COLOR.Health, Cost = COLOR.Warn, Info = COLOR.Cream }
-- An icon this many times the text size, a thumbnail this many; gaps between a row's pieces and between rows.
local ICON = 1.25
local THUMB = 1.6
local GAP = 3
local ROW_GAP = 2

local PerkRows = {}

-- Each live view's redraw, run when Show words changes.
local redraws: { [Frame]: () -> () } = setmetatable({}, { __mode = "k" }) :: any
local words = PlayerSettings.get("ShowWords") == "On"
PlayerSettings.on("ShowWords", function(option)
	local now = option == "On"
	if now ~= words then
		words = now
		for _, redraw in redraws do
			redraw()
		end
	end
end)

-- A held card's tip: its icon and name over its rows as sentences.
function PerkRows.tip(icon: string, title: string, rows: { PerkRules.Row }): IconTips.Tip
	local lines = {}
	for _, row in rows do
		table.insert(lines, { text = `• {PerkRules.sentence(row)}`, color = TONE_COLOR[row.tone] })
	end
	return { icon = icon, title = title, lines = lines }
end

-- A row's text for telling whether the rows changed.
local function keyOf(rows: { PerkRules.Row }): string
	local parts = {}
	for _, row in rows do
		local line = { row.tone }
		for _, part in row.parts do
			table.insert(line, `{part.icon or ""}={part.text}`)
		end
		table.insert(line, table.concat(row.when or {}, "+"))
		table.insert(line, row.after or "")
		table.insert(line, table.concat(row.pairs or {}, "+"))
		table.insert(parts, table.concat(line, ";"))
	end
	return table.concat(parts, "|")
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
	local last: { PerkRules.Row } = {}
	local function set(rows: { PerkRules.Row })
		local key = `{words}|{keyOf(rows)}`
		if key == shown then
			return
		end
		shown, last = key, rows
		for _, child in frame:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		if words then
			for index, row in rows do
				local label = Ui.label(frame, `Row{index}`, `• {PerkRules.sentence(row)}`, textRole)
				label.Size = UDim2.fromScale(1, 0)
				label.AutomaticSize = Enum.AutomaticSize.Y
				label.TextWrapped = true
				label.TextXAlignment = Enum.TextXAlignment.Left
				label.TextColor3 = TONE_COLOR[row.tone]
				label.LayoutOrder = index
			end
			return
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
			local order = 0
			local function icon(kind: string)
				order += 1
				local holder = Instance.new("Frame")
				holder.Name = kind
				holder.BackgroundTransparency = 1
				holder.Size = UDim2.fromOffset(iconSize, height)
				holder.LayoutOrder = order
				holder.Parent = line
				if Icons.has(kind) then
					Icons.make(holder, kind :: any, iconSize).Position = UDim2.fromScale(0.5, 0.5)
				end
			end
			local function text(value: string, color: Color3)
				order += 1
				local label = Ui.label(line, "Text", value, textRole)
				label.Size = UDim2.fromOffset(0, height)
				label.AutomaticSize = Enum.AutomaticSize.X
				label.TextWrapped = false
				label.TextTruncate = Enum.TextTruncate.None
				label.TextColor3 = color
				label.LayoutOrder = order
			end
			local color = TONE_COLOR[row.tone]
			for _, part in row.parts do
				if part.icon then
					icon(part.icon)
				end
				if part.text ~= "" then
					text(part.text, color)
				end
			end
			if row.when or row.after then
				text("▸", COLOR.Brass)
			end
			local when: { string } = row.when or {}
			for _, kind in when do
				icon(kind)
			end
			if row.after then
				text(row.after, color)
			end
			local paired: { string } = row.pairs or {}
			for _, id in paired do
				order += 1
				local view = Thumbnail.new(line)
				view.Size = UDim2.fromOffset(textSize * THUMB, textSize * THUMB)
				view.LayoutOrder = order
				Thumbnail.show(view, id)
			end
		end
	end
	redraws[frame] = function()
		set(last)
	end
	return { frame = frame, set = set }
end

return PerkRows
