--!strict
-- Client only, used by both places: the match stats table (StatsRules) drawn inside a frame. The match's StatsView
-- shows the live match in it; the lobby's StatsMenu a player's last run and their lifetime stats. Top: a summary
-- row of up to 4 icon tags. Then, when the view asks for it, the team table: a row per player (you highlighted)
-- with damage, kills, Core damage stopped and coins earned, and the team's totals. Then your forms, most damage
-- first: each its model (Thumbnail), name, kills, a damage bar in its elements' colours and a line of the rest
-- (knocks, slams, Juggles, pit kills, statuses…) that are above 0, then your coins, damage taken and downs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Icons = require(ReplicatedStorage.Shared.Icons)
local StatsRules = require(ReplicatedStorage.Shared.StatsRules)
local Thumbnail = require(ReplicatedStorage.Shared.Thumbnail)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local TABLE_Y = 32
local ROW_HEIGHT = 24
-- The team table's number columns, right of the player's name: title and width.
local COLUMNS = {
	{ title = "Damage", width = 90 },
	{ title = "Kills", width = 70 },
	{ title = "Core saved", width = 100 },
	{ title = "Coins", width = 90 },
}
local FORM_HEIGHT = 64
local THUMB = 52
local BAR_HEIGHT = 10
-- The extras line under a form, in this order: stat and label.
local EXTRAS: { { stat: StatsRules.FormStat, label: string } } = {
	{ stat = "knocks", label = "knocks" },
	{ stat = "slams", label = "slams" },
	{ stat = "juggles", label = "Juggles" },
	{ stat = "pitKills", label = "pit kills" },
	{ stat = "combos", label = "combos" },
	{ stat = "statuses", label = "statuses" },
	{ stat = "cc", label = "crowd control" },
	{ stat = "assists", label = "assists" },
	{ stat = "eliteKills", label = "Elite kills" },
	{ stat = "bossKills", label = "boss kills" },
	{ stat = "placed", label = "placed" },
	{ stat = "sold", label = "sold" },
}

-- What a panel shows: the summary tags (icon, text, text colour), the players (the team table, when `team`), whose
-- forms to list (`userId`), the forms list's title and what it says when there are none.
export type View = {
	summary: { { icon: Icons.Kind, text: string, color: Color3? } },
	players: { StatsRules.PlayerEntry },
	team: boolean,
	userId: number,
	formsTitle: string,
	empty: string,
}

export type Panel = {
	frame: Frame,
	render: (view: View) -> (),
	-- Scrolls the forms list back to the top.
	scrollTop: () -> (),
}

local StatsPanel = {}

-- A label in `parent` at `x`, `width` wide (negative: to the right edge less that much), one row tall.
local function cell(parent: Instance, name: string, x: number, width: number, role: Ui.TextRole?): TextLabel
	local label = Ui.label(parent, name, "", role)
	label.Position = UDim2.fromOffset(x, 0)
	label.Size = if width > 0 then UDim2.new(0, width, 1, 0) else UDim2.new(1, width - x, 1, 0)
	return label
end

type TeamRow = { frame: Frame, name: TextLabel, values: { TextLabel } }

local function makeTeamRow(parent: Instance, order: number, role: Ui.TextRole): TeamRow
	local frame = Instance.new("Frame")
	frame.Name = `Row{order}`
	frame.LayoutOrder = order
	frame.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
	frame.BackgroundColor3 = COLOR.WoodLight
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = frame
	local numbers = 0
	for _, column in COLUMNS do
		numbers += column.width
	end
	local name = cell(frame, "Name", Ui.PAD, -numbers - Ui.PAD, role)
	name.TextXAlignment = Enum.TextXAlignment.Left
	-- Placed from the right edge, the last column first.
	local values = {}
	local x = 0
	for i = #COLUMNS, 1, -1 do
		local column = COLUMNS[i]
		local value = Ui.label(frame, column.title, "", role)
		value.AnchorPoint = Vector2.new(1, 0)
		value.Position = UDim2.new(1, -x - Ui.PAD, 0, 0)
		value.Size = UDim2.new(0, column.width - Ui.PAD, 1, 0)
		value.TextXAlignment = Enum.TextXAlignment.Right
		values[i] = value
		x += column.width
	end
	frame.Parent = parent
	return { frame = frame, name = name, values = values }
end

-- `cells` in COLUMNS' order.
local function setRow(row: TeamRow, name: string, cells: { string })
	row.name.Text = name
	for i, value in row.values do
		value.Text = cells[i] or ""
	end
end

type FormRow = {
	frame: Frame,
	name: TextLabel,
	kills: Icons.Tag,
	bar: Frame,
	total: TextLabel,
	extras: TextLabel,
}

local function makeFormRow(parent: Instance, form: string): FormRow
	local frame = Instance.new("Frame")
	frame.Name = form
	frame.Size = UDim2.new(1, -10, 0, FORM_HEIGHT)
	frame.BackgroundColor3 = COLOR.WoodLight
	frame.BackgroundTransparency = 0.2
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local view = Thumbnail.new(frame)
	view.Position = UDim2.fromOffset(Ui.PAD / 2, (FORM_HEIGHT - THUMB) / 2)
	view.Size = UDim2.fromOffset(THUMB, THUMB)
	Thumbnail.show(view, form)
	local x = THUMB + Ui.PAD
	local name = Ui.label(frame, "Name", StatsRules.formName(form), "Heading")
	name.Position = UDim2.fromOffset(x, 3)
	name.Size = UDim2.new(1, -x - 120, 0, 22)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local kills = Icons.tag(frame, "Kills")
	kills.frame.AnchorPoint = Vector2.new(1, 0)
	kills.frame.Position = UDim2.new(1, -Ui.PAD, 0, 3)
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Position = UDim2.fromOffset(x, 29)
	bar.Size = UDim2.new(1, -x - 70, 0, BAR_HEIGHT)
	bar.BackgroundColor3 = COLOR.WoodDark
	bar.BorderSizePixel = 0
	bar.ClipsDescendants = true
	local barCorner = Instance.new("UICorner")
	barCorner.CornerRadius = UDim.new(0.5, 0)
	barCorner.Parent = bar
	local fill = Instance.new("UIListLayout")
	fill.FillDirection = Enum.FillDirection.Horizontal
	fill.SortOrder = Enum.SortOrder.LayoutOrder
	fill.Parent = bar
	bar.Parent = frame
	local total = Ui.label(frame, "Total", "", "Body")
	total.AnchorPoint = Vector2.new(1, 0)
	total.Position = UDim2.new(1, -Ui.PAD, 0, 23)
	total.Size = UDim2.fromOffset(60, 22)
	total.TextXAlignment = Enum.TextXAlignment.Right
	local extras = Ui.label(frame, "Extras", "", "Small")
	extras.Position = UDim2.fromOffset(x, 43)
	extras.Size = UDim2.new(1, -x - Ui.PAD, 0, 18)
	extras.TextXAlignment = Enum.TextXAlignment.Left
	extras.TextColor3 = COLOR.Brass
	frame.Parent = parent
	return { frame = frame, name = name, kills = kills, bar = bar, total = total, extras = extras }
end

-- Fills a form row: the bar's segments are its elements' shares of its damage, in Config.ELEMENT_COLORS' order.
local function setFormRow(row: FormRow, record: StatsRules.FormRecord, order: number)
	row.frame.LayoutOrder = order
	row.kills.set("Skull", tostring(record.kills))
	local damage = StatsRules.damage(record)
	row.total.Text = StatsRules.short(damage)
	for _, child in row.bar:GetChildren() do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	if damage > 0 then
		local elements = {}
		for element in record.damage do
			table.insert(elements, element)
		end
		table.sort(elements)
		for i, element in elements do
			local segment = Instance.new("Frame")
			segment.Name = element
			segment.LayoutOrder = i
			segment.Size = UDim2.fromScale(record.damage[element] / damage, 1)
			segment.BackgroundColor3 = (Config.ELEMENT_COLORS :: any)[element] or COLOR.Cream
			segment.BorderSizePixel = 0
			segment.Parent = row.bar
		end
	end
	local parts = {}
	for _, extra in EXTRAS do
		local value = (record :: any)[extra.stat] :: number
		if value > 0 then
			table.insert(parts, `{StatsRules.short(value)} {extra.label}`)
		end
	end
	if record.coreSaved > 0 then
		table.insert(parts, `{StatsRules.short(record.coreSaved)} Core saved`)
	end
	row.extras.Text = table.concat(parts, " · ")
end

-- Builds a panel filling `parent`.
function StatsPanel.new(parent: Instance): Panel
	local body = Instance.new("Frame")
	body.Name = "StatsPanel"
	body.Size = UDim2.fromScale(1, 1)
	body.BackgroundTransparency = 1
	body.Parent = parent

	local summary = Instance.new("Frame")
	summary.Name = "Summary"
	summary.Position = UDim2.fromOffset(Ui.PAD, 0)
	summary.Size = UDim2.new(1, -2 * Ui.PAD, 0, 26)
	summary.BackgroundTransparency = 1
	summary.Parent = body
	local summaryLayout = Instance.new("UIListLayout")
	summaryLayout.FillDirection = Enum.FillDirection.Horizontal
	summaryLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	summaryLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	summaryLayout.SortOrder = Enum.SortOrder.LayoutOrder
	summaryLayout.Padding = UDim.new(0, 22)
	summaryLayout.Parent = summary
	local tags: { Icons.Tag } = {}
	for i = 1, 4 do
		local tag = Icons.tag(summary, `Tag{i}`)
		tag.frame.LayoutOrder = i
		tags[i] = tag
	end

	local tableFrame = Instance.new("Frame")
	tableFrame.Name = "Team"
	tableFrame.Position = UDim2.fromOffset(Ui.PAD, TABLE_Y)
	tableFrame.Size = UDim2.new(1, -2 * Ui.PAD, 0, 0)
	tableFrame.AutomaticSize = Enum.AutomaticSize.Y
	tableFrame.BackgroundTransparency = 1
	tableFrame.Parent = body
	local tableLayout = Instance.new("UIListLayout")
	tableLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tableLayout.Padding = UDim.new(0, 2)
	tableLayout.Parent = tableFrame
	local header = makeTeamRow(tableFrame, 0, "Small")
	local headerCells = {}
	for i, column in COLUMNS do
		headerCells[i] = column.title
	end
	setRow(header, "Player", headerCells)
	header.name.TextColor3 = COLOR.Brass
	for _, value in header.values do
		value.TextColor3 = COLOR.Brass
	end
	local teamRows: { TeamRow } = {}
	local totalRow = makeTeamRow(tableFrame, 100, "Body")
	totalRow.frame.BackgroundTransparency = 0.5
	totalRow.frame.BackgroundColor3 = COLOR.WoodDark
	totalRow.name.TextColor3 = COLOR.Coin
	totalRow.frame.Visible = false

	local formsTitle = Ui.label(body, "FormsTitle", "Your forms", "Heading")
	formsTitle.TextXAlignment = Enum.TextXAlignment.Left
	formsTitle.TextColor3 = COLOR.Coin
	local youLine = Ui.label(body, "You", "", "Small")
	youLine.AnchorPoint = Vector2.new(0, 1)
	youLine.Position = UDim2.new(0, Ui.PAD, 1, -Ui.PAD)
	youLine.Size = UDim2.new(1, -2 * Ui.PAD, 0, 20)
	local list = Instance.new("ScrollingFrame")
	list.Name = "Forms"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = COLOR.Brass
	list.Parent = body
	local listLayout = Instance.new("UIListLayout")
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, Ui.GAP)
	listLayout.Parent = list
	local empty = Ui.label(list, "Empty", "", "Body")
	empty.Size = UDim2.new(1, -10, 0, 40)
	local formRows: { [string]: FormRow } = {}

	-- The forms list fills the space between the team table (`rows` rows: header, players, the team's totals; 0
	-- when hidden) and the "you" line.
	local function placeForms(rows: number)
		local top = TABLE_Y + rows * (ROW_HEIGHT + 2) + (if rows > 0 then Ui.GAP else 0)
		formsTitle.Position = UDim2.fromOffset(Ui.PAD, top)
		formsTitle.Size = UDim2.new(1, -2 * Ui.PAD, 0, 24)
		list.Position = UDim2.fromOffset(Ui.PAD, top + 26)
		list.Size = UDim2.new(1, -2 * Ui.PAD, 1, -top - 26 - 20 - 2 * Ui.PAD)
	end
	placeForms(1)

	local function render(view: View)
		for i, tag in tags do
			local item = view.summary[i]
			tag.frame.Visible = item ~= nil
			if item then
				tag.set(item.icon, item.text)
				tag.label.TextColor3 = item.color or COLOR.Cream
			end
		end

		tableFrame.Visible = view.team
		local sums = { 0, 0, 0, 0 }
		for i, entry in view.players do
			local row = teamRows[i] or makeTeamRow(tableFrame, i, "Body")
			teamRows[i] = row
			row.frame.Visible = true
			local total = StatsRules.total(entry.record)
			local values = { StatsRules.damage(total), total.kills, total.coreSaved, entry.record.coinsEarned }
			local cells = {}
			for c, value in values do
				sums[c] += value
				cells[c] = StatsRules.short(value)
			end
			local you = entry.userId == view.userId
			setRow(row, entry.name, cells)
			row.frame.BackgroundTransparency = if you then 0.3 else 1
			row.name.TextColor3 = if you then COLOR.Coin else COLOR.Cream
		end
		for i = #view.players + 1, #teamRows do
			teamRows[i].frame.Visible = false
		end
		local totals = {}
		for c, value in sums do
			totals[c] = StatsRules.short(value)
		end
		setRow(totalRow, "Team", totals)
		totalRow.frame.Visible = #view.players > 1

		local mine: StatsRules.PlayerEntry? = nil
		for _, entry in view.players do
			if entry.userId == view.userId then
				mine = entry
			end
		end
		local seen: { [string]: true } = {}
		formsTitle.Text = view.formsTitle
		if mine then
			for order, item in StatsRules.formsInOrder(mine.record) do
				local row = formRows[item.form] or makeFormRow(list, item.form)
				formRows[item.form] = row
				setFormRow(row, item.record, order)
				seen[item.form] = true
			end
			local record = mine.record
			youLine.Text = string.format(
				"You: %s coins earned · %s spent · %s damage taken · %s downs",
				StatsRules.short(record.coinsEarned),
				StatsRules.short(record.coinsSpent),
				StatsRules.short(record.damageTaken),
				StatsRules.short(record.downs)
			)
		else
			youLine.Text = ""
		end
		for form, row in formRows do
			if not seen[form] then
				row.frame:Destroy()
				formRows[form] = nil
			end
		end
		empty.Text = view.empty
		empty.Visible = next(seen) == nil
		placeForms(if view.team then 1 + #view.players + (if totalRow.frame.Visible then 1 else 0) else 0)
	end

	return {
		frame = body,
		render = render,
		scrollTop = function()
			list.CanvasPosition = Vector2.zero
		end,
	}
end

return StatsPanel
