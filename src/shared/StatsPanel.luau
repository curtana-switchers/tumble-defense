--!strict
-- Client only, used by both places: the match stats table (StatsRules) drawn inside a frame. The match's StatsView
-- shows the live match in it; the lobby's StatsMenu a player's last run and their lifetime stats. Top: a summary
-- row of up to 4 icon tags. Under it one list scrolls (short screens: a phone): when the view asks for it, the team
-- table: a row per player (you highlighted)
-- with damage, kills, Core damage stopped and coins earned (icons head the columns), and the team's totals. Then
-- your forms, most damage first: each its model (Thumbnail), name, kills, a damage bar in its elements' colours and
-- icon tags of the rest (knocks, slams, juggles, pit kills, statuses…) that are above 0; along the bottom your
-- coins earned and spent, damage taken and downs as icon tags.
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
local COLUMNS: { { title: string, icon: Icons.Kind, width: number } } = {
	{ title = "Damage", icon = "Damage", width = 84 },
	{ title = "Kills", icon = "Skull", width = 64 },
	{ title = "CoreSaved", icon = "Core", width = 76 },
	{ title = "Coins", icon = "Coin", width = 84 },
}
local HEADER_ICON = 20
local MINUS = "−"
local FORM_HEIGHT = 64
local THUMB = 52
local BAR_HEIGHT = 10
-- The extras under a form, in this order: stat and icon (IconInfo says what each means).
local EXTRAS: { { stat: StatsRules.FormStat, icon: Icons.Kind } } = {
	{ stat = "knocks", icon = "Knockback" },
	{ stat = "slams", icon = "Slam" },
	{ stat = "juggles", icon = "Juggle" },
	{ stat = "pitKills", icon = "Pit" },
	{ stat = "combos", icon = "Combo" },
	{ stat = "statuses", icon = "Status" },
	{ stat = "cc", icon = "Control" },
	{ stat = "assists", icon = "Assist" },
	{ stat = "eliteKills", icon = "Elite" },
	{ stat = "bossKills", icon = "Boss" },
	{ stat = "coreSaved", icon = "Core" },
	{ stat = "placed", icon = "Place" },
	{ stat = "sold", icon = "Sell" },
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
	Ui.fill(frame, COLOR.WoodLight)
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
	extras: Icons.TagList,
}

local function makeFormRow(parent: Instance, form: string): FormRow
	local frame = Instance.new("Frame")
	frame.Name = form
	frame.Size = UDim2.new(1, -10, 0, FORM_HEIGHT)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	Ui.fill(frame, COLOR.WoodLight)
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
	Ui.fill(bar, COLOR.WoodDark)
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
	local extras = Icons.tagList(frame, "Extras", "Small", true)
	extras.frame.Position = UDim2.fromOffset(x, 42)
	extras.frame.Size = UDim2.new(1, -x - Ui.PAD, 0, 0)
	local padding = Instance.new("UIPadding")
	padding.PaddingBottom = UDim.new(0, 3)
	padding.Parent = extras.frame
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
	local tags: { Icons.TagRow } = {}
	for _, extra in EXTRAS do
		local value = (record :: any)[extra.stat] :: number
		if value > 0 then
			table.insert(tags, { icon = extra.icon, text = StatsRules.short(value), color = COLOR.Brass })
		end
	end
	row.extras.set(tags)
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

	-- The team table, the forms title and the forms, scrolling between the summary and the "you" line.
	local list = Ui.scroller(body, "Forms")
	list.Position = UDim2.fromOffset(Ui.PAD, TABLE_Y)
	list.Size = UDim2.new(1, -2 * Ui.PAD, 1, -TABLE_Y - 20 - 2 * Ui.PAD)
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	local listLayout = Instance.new("UIListLayout")
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, Ui.GAP)
	listLayout.Parent = list

	local tableFrame = Instance.new("Frame")
	tableFrame.Name = "Team"
	tableFrame.LayoutOrder = -2
	tableFrame.Size = UDim2.new(1, -Ui.PAD - 4, 0, 0)
	tableFrame.AutomaticSize = Enum.AutomaticSize.Y
	tableFrame.BackgroundTransparency = 1
	tableFrame.Parent = list
	local tableLayout = Instance.new("UIListLayout")
	tableLayout.SortOrder = Enum.SortOrder.LayoutOrder
	tableLayout.Padding = UDim.new(0, 2)
	tableLayout.Parent = tableFrame
	local header = makeTeamRow(tableFrame, 0, "Small")
	local headerCells = {}
	for i, column in COLUMNS do
		headerCells[i] = column.title
	end
	setRow(header, "", {})
	-- The header's icons, right-aligned over their numbers.
	Icons.make(header.name, "Player", HEADER_ICON).Position = UDim2.new(0, HEADER_ICON / 2, 0.5, 0)
	for i, value in header.values do
		local icon = Icons.make(value, COLUMNS[i].icon, HEADER_ICON)
		icon.Position = UDim2.new(1, -HEADER_ICON / 2, 0.5, 0)
	end
	local teamRows: { TeamRow } = {}
	local totalRow = makeTeamRow(tableFrame, 100, "Body")
	totalRow.frame.BackgroundTransparency = 0.5
	Ui.fill(totalRow.frame, COLOR.WoodDark)
	totalRow.name.TextColor3 = COLOR.Coin
	totalRow.frame.Visible = false

	local formsTitle = Ui.label(list, "FormsTitle", "Your forms", "Heading")
	formsTitle.LayoutOrder = -1
	formsTitle.Size = UDim2.new(1, -Ui.PAD - 4, 0, 24)
	formsTitle.TextXAlignment = Enum.TextXAlignment.Left
	formsTitle.TextColor3 = COLOR.Coin
	local youLine = Icons.tagList(body, "You", "Small", true)
	youLine.frame.AnchorPoint = Vector2.new(0, 1)
	youLine.frame.Position = UDim2.new(0, Ui.PAD, 1, -Ui.PAD)
	youLine.frame.Size = UDim2.new(1, -2 * Ui.PAD, 0, 0)
	local empty = Ui.label(list, "Empty", "", "Body")
	empty.Size = UDim2.new(1, -10, 0, 40)
	local formRows: { [string]: FormRow } = {}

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
			-- Your row in glass (the fill's own see-through-ness; a fixed 0.3 made it a near-white bar).
			if you then
				Ui.fill(row.frame, COLOR.WoodLight)
			else
				row.frame.BackgroundTransparency = 1
			end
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
			youLine.set({
				{ icon = "Player", text = "" },
				{ icon = "Coin", text = `+{StatsRules.short(record.coinsEarned)}`, color = COLOR.Health },
				{ icon = "Coin", text = `{MINUS}{StatsRules.short(record.coinsSpent)}`, color = COLOR.Warn },
				{ icon = "Hurt", text = StatsRules.short(record.damageTaken) },
				{ icon = "Down", text = StatsRules.short(record.downs) },
			})
		else
			youLine.set({})
		end
		for form, row in formRows do
			if not seen[form] then
				row.frame:Destroy()
				formRows[form] = nil
			end
		end
		empty.Text = view.empty
		empty.Visible = next(seen) == nil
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
