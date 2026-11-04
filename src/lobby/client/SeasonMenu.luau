--!strict
-- Lobby: the season pass menu (phone-first). The header row shows the tier reached, the XP into the next and the
-- time the season has left. Under it the Tiers and Weekly tabs and the pass button (its Robux price, RequestBuySeasonPass;
-- "Pass owned" once the player attribute Products.passAttr shows it). Tiers: a sideways row of tier columns, each
-- a free card over a pass card with the reward's icon, its Cogs and what it gives, reached ones green, the next
-- tier's label tagged, pass cards locked while the pass isn't owned; the last column is every tier past the track.
-- It opens scrolled to the next tier; tap a card for its reward in words. Weekly: this week's goals (as the daily
-- goals) with the season XP each pays, and when new ones come. With no season running, a line says so. Reads the
-- player attributes SeasonRules.ATTR (Common.SeasonPass). LobbyHud opens and closes it (`new`).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SeasonRules = require(ReplicatedStorage.Shared.SeasonRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local WIDTH = 620
-- The Tiers and Weekly tab buttons, and the pass button.
local TAB_WIDTH = 104
local PASS_WIDTH = 220
-- The track's row labels on the left, then the tier columns: COLUMN wide, a LABEL line over two CARD-tall cards.
local ROW_LABEL = 52
local COLUMN = 116
local LABEL = 18
local CARD = 60
local CARD_ICON = 22
-- A weekly goal's row and its progress bar.
local ROW = 56
local BAR_WIDTH = 130

export type Menu = {
	menu: Frame,
	close: TextButton,
	-- Call when it opens: scrolls to the next tier.
	opened: () -> (),
}

local SeasonMenu = {}

local function card(parent: Instance, name: string): (TextButton, UIStroke)
	local frame = Instance.new("TextButton")
	frame.Name = name
	frame.Text = ""
	frame.AutoButtonColor = false
	frame.BackgroundColor3 = COLOR.WoodLight
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR.BrassDark
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
	frame.Parent = parent
	return frame, stroke
end

local function iconOf(reward: SeasonRules.Reward): Icons.Kind
	local first = reward.cosmetics[1] and Config.COSMETICS[reward.cosmetics[1]]
	if first and first.kind == "Emote" then
		return "Emote"
	elseif first then
		return "Palette"
	elseif reward.title then
		return "Medal"
	end
	return "Cog"
end

-- What `reward` gives besides Cogs, in words ("" for Cogs only).
local function itemsOf(reward: SeasonRules.Reward): string
	local words = {}
	for _, id in reward.cosmetics do
		local cosmetic = Config.COSMETICS[id]
		table.insert(words, if cosmetic then cosmetic.name else id)
	end
	if reward.title then
		table.insert(words, `{Config.TITLES[reward.title]} title`)
	end
	return table.concat(words, " · ")
end

local function timeLeft(seconds: number): string
	seconds = math.max(0, seconds)
	local days = seconds // 86400
	if days > 0 then
		return `{days}d {seconds % 86400 // 3600}h`
	end
	return `{seconds // 3600}h {seconds % 3600 // 60}m`
end

-- Builds the menu (hidden) in `gui`.
function SeasonMenu.new(gui: ScreenGui): Menu
	local player = Players.LocalPlayer
	local buyPass = Remotes.get("RequestBuySeasonPass")

	local menu = Ui.menu(gui, "Season", "SEASON")
	menu.Visible = false
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)
	local title = menu:FindFirstChild("Title") :: TextLabel
	local progress = Icons.tagList(menu, "Progress", "Heading", true)
	progress.frame.AnchorPoint = Vector2.new(0, 0.5)
	progress.frame.Position = UDim2.fromOffset(Ui.PAD + 4, Ui.PAD + Ui.TOUCH / 2)
	progress.frame.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - Ui.TOUCH - 2 * Ui.GAP, 0)

	local top = Ui.HEADER
	local tiersTab = Ui.button(menu, "TiersTab", "Tiers")
	tiersTab.Position = UDim2.fromOffset(Ui.PAD, top)
	tiersTab.Size = UDim2.fromOffset(TAB_WIDTH, Ui.TOUCH)
	local weeklyTab = Ui.button(menu, "WeeklyTab", "Weekly")
	weeklyTab.Position = UDim2.fromOffset(Ui.PAD + TAB_WIDTH + Ui.GAP, top)
	weeklyTab.Size = UDim2.fromOffset(TAB_WIDTH, Ui.TOUCH)
	local passButton = Ui.button(menu, "Pass", "")
	passButton.AnchorPoint = Vector2.new(1, 0)
	passButton.Position = UDim2.new(1, -Ui.PAD, 0, top)
	passButton.Size = UDim2.fromOffset(PASS_WIDTH, Ui.TOUCH)
	local body = top + Ui.TOUCH + Ui.GAP

	local idle = Ui.label(menu, "NoSeason", "No season is running right now. The next one starts soon.", "Body")
	idle.Position = UDim2.fromOffset(Ui.PAD, body)
	idle.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, 60)

	-- Tiers: the row labels, then the columns scrolling sideways.
	local trackHeight = LABEL + 2 * CARD + Ui.GAP
	local rowLabels = Instance.new("Frame")
	rowLabels.Name = "Rows"
	rowLabels.BackgroundTransparency = 1
	rowLabels.Position = UDim2.fromOffset(Ui.PAD, body)
	rowLabels.Size = UDim2.fromOffset(ROW_LABEL, trackHeight)
	rowLabels.Parent = menu
	for index, text in { "FREE", "PASS" } do
		local label = Ui.label(rowLabels, text, text, "Small")
		label.Position = UDim2.fromOffset(0, LABEL + (index - 1) * (CARD + Ui.GAP))
		label.Size = UDim2.fromOffset(ROW_LABEL, CARD)
		label.TextColor3 = COLOR.Brass
	end
	local tierList = Ui.scroller(menu, "Tiers")
	tierList.ScrollingDirection = Enum.ScrollingDirection.XY
	tierList.Position = UDim2.fromOffset(Ui.PAD + ROW_LABEL + Ui.GAP, body)

	type Card = { button: TextButton, stroke: UIStroke, lock: Frame?, cogs: Icons.Tag }
	type Column = { label: TextLabel, free: Card, paid: Card }
	local columns: { Column } = {}
	local built = 0
	local function buildCard(parent: Instance, name: string, y: number, paid: boolean): Card
		local button, stroke = card(parent, name)
		button.Position = UDim2.fromOffset(0, y)
		button.Size = UDim2.fromOffset(COLUMN, CARD)
		local icon = Icons.make(button, "Cog", CARD_ICON)
		icon.Name = "Icon"
		icon.Position = UDim2.fromOffset(6 + CARD_ICON / 2, 4 + CARD_ICON / 2)
		local cogs = Icons.tag(button, "Cogs", "Small")
		cogs.frame.AnchorPoint = Vector2.new(1, 0)
		cogs.frame.Position = UDim2.new(1, -6, 0, 6)
		cogs.label.TextColor3 = COLOR.Brass
		local item = Ui.label(button, "Item", "", "Small")
		item.Position = UDim2.fromOffset(4, CARD_ICON + 6)
		item.Size = UDim2.new(1, -8, 0, CARD - CARD_ICON - 8)
		item.TextYAlignment = Enum.TextYAlignment.Top
		local lock = nil
		if paid then
			lock = Icons.make(button, "Lock", 18)
			lock.Position = UDim2.new(1, -14, 1, -14)
		end
		return { button = button, stroke = stroke, lock = lock, cogs = cogs }
	end
	local function setCard(entry: Card, reward: SeasonRules.Reward?, text: string?)
		local icon = entry.button:FindFirstChild("Icon") :: Frame
		local item = entry.button:FindFirstChild("Item") :: TextLabel
		if not reward then
			icon.Visible = false
			entry.cogs.set(nil, "")
			item.Text = text or "—"
			return
		end
		icon.Visible = true
		Icons.paint(icon, iconOf(reward))
		entry.cogs.set(if reward.cogs > 0 then "Cog" else nil, if reward.cogs > 0 then `+{reward.cogs}` else "")
		local items = itemsOf(reward)
		item.Text = text or (if items == "" then "Cogs" else items)
		entry.button.Activated:Connect(function()
			local words = SeasonRules.describe(reward)
			local where = if reward.track == "paid" then `Pass tier {reward.tier}` else `Free tier {reward.tier}`
			Ui.toast(`{where} · {if words == "" then "Nothing" else words}`)
		end)
	end
	-- Builds the columns for `season` once (one season per lobby server's life is the norm).
	local function build(season: SeasonRules.Season)
		local tiers = #season.free
		for tier = 1, tiers + 1 do
			local column = Instance.new("Frame")
			column.Name = `Tier{tier}`
			column.BackgroundTransparency = 1
			column.Position = UDim2.fromOffset(2 + (tier - 1) * (COLUMN + Ui.GAP), 2)
			column.Size = UDim2.fromOffset(COLUMN, trackHeight)
			column.Parent = tierList
			local label = Ui.label(column, "Tier", if tier > tiers then `Tier {tiers + 1}+` else `Tier {tier}`, "Small")
			label.Size = UDim2.fromOffset(COLUMN, LABEL)
			local free = buildCard(column, "Free", LABEL, false)
			local paid = buildCard(column, "Paid", LABEL + CARD + Ui.GAP, true)
			if tier > tiers then
				local bonus = SeasonRules.reward(season, "free", tier)
				setCard(free, bonus, `+{bonus.cogs} Cogs every tier`)
				setCard(paid, nil, "—")
			else
				setCard(free, SeasonRules.reward(season, "free", tier))
				setCard(paid, SeasonRules.reward(season, "paid", tier))
			end
			columns[tier] = { label = label, free = free, paid = paid }
		end
		built = tiers + 1
		tierList.CanvasSize = UDim2.fromOffset(4 + built * (COLUMN + Ui.GAP) - Ui.GAP, trackHeight + 4)
	end

	-- Weekly: a heading, then a row per goal.
	local weeklyList = Ui.scroller(menu, "Weekly")
	weeklyList.Position = UDim2.fromOffset(0, body)
	local weekHeading = Ui.line(weeklyList, "Heading", 0, 18, "", "Small")
	weekHeading.Position = UDim2.fromOffset(Ui.PAD, 0)
	weekHeading.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, 18)
	weekHeading.TextXAlignment = Enum.TextXAlignment.Left
	weekHeading.TextColor3 = COLOR.Brass
	type Row = { frame: Frame, stroke: UIStroke, text: TextLabel, reward: Icons.Tag, fill: Frame, bar: TextLabel }
	local rows: { Row } = {}
	for index = 1, Config.SEASON.weeklyGoals do
		local frame = Instance.new("Frame")
		frame.Name = `Goal{index}`
		frame.BackgroundColor3 = COLOR.WoodLight
		frame.BorderSizePixel = 0
		frame.Position = UDim2.fromOffset(Ui.PAD, 22 + (index - 1) * ROW)
		frame.Size = UDim2.fromOffset(WIDTH - 3 * Ui.PAD, ROW - 4)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = frame
		local stroke = Instance.new("UIStroke")
		stroke.Color = COLOR.BrassDark
		stroke.Thickness = 2
		stroke.Parent = frame
		frame.Parent = weeklyList
		local text = Ui.label(frame, "Text", "", "Body")
		text.Position = UDim2.fromOffset(Ui.PAD, 5)
		text.Size = UDim2.new(1, -BAR_WIDTH - 3 * Ui.PAD, 0, 22)
		text.TextXAlignment = Enum.TextXAlignment.Left
		local reward = Icons.tag(frame, "Reward", "Small")
		reward.frame.Position = UDim2.fromOffset(Ui.PAD, 29)
		reward.label.TextColor3 = COLOR.Build
		local trough, fill, bar = Ui.bar(frame, "Progress")
		trough.AnchorPoint = Vector2.new(1, 0.5)
		trough.Position = UDim2.new(1, -Ui.PAD, 0.5, 0)
		trough.Size = UDim2.fromOffset(BAR_WIDTH, 22)
		Ui.text(bar, "Small")
		rows[index] = { frame = frame, stroke = stroke, text = text, reward = reward, fill = fill, bar = bar }
	end
	weeklyList.CanvasSize = UDim2.fromOffset(0, 22 + Config.SEASON.weeklyGoals * ROW)

	local tab = "Tiers"
	local reached = 0
	local running: SeasonRules.Season? = nil
	local passKey: string? = nil

	local function fit()
		local full = body + trackHeight + 2 * Ui.PAD + 4
		if tab == "Weekly" then
			full = math.max(full, body + 22 + Config.SEASON.weeklyGoals * ROW + Ui.PAD)
		end
		local height = math.min(Ui.fitHeight(), full)
		menu.Size = UDim2.fromOffset(WIDTH, height)
		local inside = height - body - Ui.PAD
		tierList.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - ROW_LABEL - Ui.GAP, inside)
		rowLabels.Size = UDim2.fromOffset(ROW_LABEL, math.min(trackHeight, inside))
		weeklyList.Size = UDim2.fromOffset(WIDTH, inside)
	end

	local function updateTime()
		local time = workspace:GetServerTimeNow()
		local n, season = SeasonRules.current(time)
		if not season then
			return
		end
		local _, ends = SeasonRules.span(n)
		local _, xp = SeasonRules.decode(player:GetAttribute(SeasonRules.ATTR.Season))
		local tier, into, need = SeasonRules.tier(xp)
		progress.set({
			{ icon = "Season", text = `Tier {tier}` },
			{ icon = "Xp", text = `{into}/{need}` },
			{ icon = "Clock", text = `{timeLeft(ends - time)} left` },
		})
		local week, progressOf, goals = SeasonRules.decodeWeekly(player:GetAttribute(SeasonRules.ATTR.Weekly))
		local _, newIn = SeasonRules.week(time)
		local done = 0
		for _, goal in goals do
			done += if (progressOf[goal.id] or 0) >= goal.goal then 1 else 0
		end
		weekHeading.Text = if week > 0
			then `THIS WEEK · {done} of {#goals} done · new goals in {timeLeft(newIn)}`
			else "THIS WEEK"
	end

	local function refresh()
		local n, xp = SeasonRules.decode(player:GetAttribute(SeasonRules.ATTR.Season))
		local season = Config.SEASONS[n]
		running = season
		passKey = season and season.pass
		title.Text = if season then `SEASON {n} · {string.upper(season.name)}` else "SEASON"
		if season and built == 0 then
			build(season)
		end
		local show = season ~= nil
		idle.Visible = not show
		passButton.Visible = show
		tiersTab.Visible, weeklyTab.Visible = show, show
		tierList.Visible = show and tab == "Tiers"
		rowLabels.Visible = tierList.Visible
		weeklyList.Visible = show and tab == "Weekly"
		Ui.highlight(tiersTab, tab == "Tiers")
		Ui.highlight(weeklyTab, tab == "Weekly")
		if not season then
			progress.set({})
			return
		end
		local owned = passKey ~= nil and player:GetAttribute(Products.passAttr(passKey)) == true
		passButton.Text = if owned
			then "Pass owned ✓"
			else `{Config.PASSES[season.pass].name} · {Products.priceText("Pass", season.pass)}`
		Ui.paint(passButton, if owned then COLOR.Good else COLOR.Robux, not owned)
		local tier = SeasonRules.tier(xp)
		reached = tier
		local tiers = #season.free
		for index, column in columns do
			local past = index > tiers
			local done = not past and index <= tier
			local upcoming = if past then tier >= tiers else index == tier + 1
			column.label.Text = if past
				then `Tier {tiers + 1}+`
				elseif done then `Tier {index} ✓`
				elseif upcoming then `Tier {index} · NEXT`
				else `Tier {index}`
			column.label.TextColor3 = if upcoming then COLOR.Cream elseif done then COLOR.Health else COLOR.Brass
			for _, entry in { column.free, column.paid } do
				local paid = entry == column.paid
				local locked = paid and not owned
				local got = done and not locked
				entry.button.BackgroundColor3 = if got
					then COLOR.Good
					elseif locked then COLOR.WoodDark
					else COLOR.WoodLight
				entry.stroke.Color = if upcoming then COLOR.Cream elseif got then COLOR.Brass else COLOR.BrassDark
				entry.stroke.Thickness = if upcoming then 3 else 2
				if entry.lock then
					entry.lock.Visible = locked and not past
				end
			end
		end
		local _, progressOf, goals = SeasonRules.decodeWeekly(player:GetAttribute(SeasonRules.ATTR.Weekly))
		for index, row in rows do
			local goal = goals[index]
			row.frame.Visible = goal ~= nil
			if goal then
				local count = math.min(progressOf[goal.id] or 0, goal.goal)
				local finished = count >= goal.goal
				row.text.Text = goal.text
				row.reward.set("Xp", `+{goal.xp} season XP`)
				row.frame.BackgroundColor3 = if finished then COLOR.Good else COLOR.WoodLight
				row.stroke.Color = if finished then COLOR.Brass else COLOR.BrassDark
				row.fill.Size = UDim2.fromScale(count / goal.goal, 1)
				row.fill.BackgroundColor3 = if finished then COLOR.Coin else COLOR.Build
				row.bar.Text = if finished then "Done ✓" else `{count}/{goal.goal}`
			end
		end
		updateTime()
	end

	local function setTab(which: string)
		tab = which
		refresh()
		fit()
	end
	tiersTab.Activated:Connect(function()
		setTab("Tiers")
	end)
	weeklyTab.Activated:Connect(function()
		setTab("Weekly")
	end)
	passButton.Activated:Connect(function()
		local key = passKey
		if not key or player:GetAttribute(Products.passAttr(key)) == true then
			return
		end
		local why = Products.unavailable("Pass", key)
		if why then
			Ui.toast(why)
		else
			buyPass:FireServer()
		end
	end)

	refresh()
	fit()
	Ui.onScale(fit)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	player:GetAttributeChangedSignal(SeasonRules.ATTR.Season):Connect(refresh)
	player:GetAttributeChangedSignal(SeasonRules.ATTR.Weekly):Connect(refresh)
	for _, season in Config.SEASONS do
		player:GetAttributeChangedSignal(Products.passAttr(season.pass)):Connect(refresh)
	end
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if menu.Visible and elapsed >= 1 then
			elapsed = 0
			updateTime()
		end
	end)

	return {
		menu = menu,
		close = close,
		opened = function()
			refresh()
			fit()
			if running then
				local first = math.clamp(reached - 1, 0, math.max(0, built - 1))
				tierList.CanvasPosition = Vector2.new(first * (COLUMN + Ui.GAP), 0)
			end
			weeklyList.CanvasPosition = Vector2.zero
		end,
	}
end

return SeasonMenu
