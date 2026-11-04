--!strict
-- Lobby: the daily goals menu (phone-first). The header row says when new goals come. On top, the login streak:
-- the week's cycle of streak days (Config.DAILY.streak) as day tiles with an icon and what each pays, the reached
-- ones in green and ticked, tomorrow's rimmed. Under it today's goals (DailyRules.goals) with what they ask, what
-- they pay and a progress bar, done ones in green, and the helper bonuses (Config.DAILY.helper) paid today. Reads
-- the player attributes DailyRules.ATTR (Common.DailyGoals). LobbyHud opens and closes it (`new`).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local DailyRules = require(ReplicatedStorage.Shared.DailyRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local WIDTH = 620
local MAX_HEIGHT = 440
-- A day tile: its name, icon, Cogs and XP lines from the top.
local DAY_HEIGHT = 96
local DAY_ICON = 30
local ROW = 60
local BAR_WIDTH = 130
local HELPER_HEIGHT = 36

export type Menu = {
	menu: Frame,
	close: TextButton,
	-- Call when it opens: scrolls to the top.
	opened: () -> (),
}

local DailyMenu = {}

local function card(parent: Instance, name: string): (Frame, UIStroke)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = COLOR.WoodLight
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR.BrassDark
	stroke.Thickness = 2
	stroke.Parent = frame
	frame.Parent = parent
	return frame, stroke
end

-- Builds the menu (hidden) in `gui`.
function DailyMenu.new(gui: ScreenGui): Menu
	local player = Players.LocalPlayer

	local menu = Ui.menu(gui, "Daily", "DAILY GOALS")
	menu.Visible = false
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)
	local resetLabel = Ui.label(menu, "Reset", "", "Heading")
	resetLabel.Position = UDim2.fromOffset(Ui.PAD + 4, Ui.PAD)
	resetLabel.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - Ui.TOUCH - 2 * Ui.GAP, Ui.TOUCH)
	resetLabel.TextXAlignment = Enum.TextXAlignment.Left
	local list = Ui.scroller(menu, "List")
	list.Position = UDim2.fromOffset(0, Ui.HEADER)

	local function heading(name: string): TextLabel
		local label = Ui.line(list, name, 0, 16, "", "Small")
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextColor3 = COLOR.Brass
		return label
	end
	local streakHeading = heading("StreakHeading")
	local goalHeading = heading("GoalHeading")
	local helpLabel = Ui.line(list, "Helper", 0, HELPER_HEIGHT, "", "Small")
	helpLabel.TextXAlignment = Enum.TextXAlignment.Left

	type Day = { frame: Frame, stroke: UIStroke, name: TextLabel }
	local days: { Day } = {}
	local cycle = #Config.DAILY.streak
	for index, reward in Config.DAILY.streak do
		local frame, stroke = card(list, `Day{index}`)
		local name = Ui.label(frame, "Name", "", "Small")
		name.Position = UDim2.fromOffset(0, 4)
		name.Size = UDim2.new(1, 0, 0, 18)
		-- The week's last day pays the most: a gift.
		local icon = Icons.make(frame, if index == cycle then "Gift" else "Cog", DAY_ICON)
		icon.Position = UDim2.new(0.5, 0, 0, 24 + DAY_ICON / 2)
		local cogs = Ui.label(frame, "Cogs", `+{reward.cogs}`, "Body")
		cogs.Position = UDim2.fromOffset(0, 56)
		cogs.Size = UDim2.new(1, 0, 0, 20)
		cogs.TextColor3 = COLOR.Brass
		local xp = Ui.label(frame, "Xp", `+{reward.xp} XP`, "Small")
		xp.Position = UDim2.fromOffset(0, 74)
		xp.Size = UDim2.new(1, 0, 0, 18)
		xp.TextColor3 = COLOR.Build
		days[index] = { frame = frame, stroke = stroke, name = name }
	end

	type Row = { frame: Frame, stroke: UIStroke, text: TextLabel, reward: TextLabel, fill: Frame, bar: TextLabel }
	local rows: { Row } = {}
	for index = 1, Config.DAILY.goals do
		local frame, stroke = card(list, `Goal{index}`)
		local text = Ui.label(frame, "Text", "", "Body")
		text.Position = UDim2.fromOffset(Ui.PAD, 7)
		text.Size = UDim2.new(1, -BAR_WIDTH - 3 * Ui.PAD, 0, 22)
		text.TextXAlignment = Enum.TextXAlignment.Left
		local reward = Ui.label(frame, "Reward", "", "Small")
		reward.Position = UDim2.fromOffset(Ui.PAD, 30)
		reward.Size = UDim2.new(1, -BAR_WIDTH - 3 * Ui.PAD, 0, 20)
		reward.TextXAlignment = Enum.TextXAlignment.Left
		reward.TextColor3 = COLOR.Coin
		local trough, fill, bar = Ui.bar(frame, "Progress")
		trough.AnchorPoint = Vector2.new(1, 0.5)
		trough.Position = UDim2.new(1, -Ui.PAD, 0.5, 0)
		trough.Size = UDim2.fromOffset(BAR_WIDTH, 22)
		Ui.text(bar, "Small")
		rows[index] = { frame = frame, stroke = stroke, text = text, reward = reward, fill = fill, bar = bar }
	end

	local function refresh()
		local value = player:GetAttribute(DailyRules.ATTR.Streak)
		local streak = if type(value) == "number" then value else 0
		local reached = if streak > 0 then (streak - 1) % cycle + 1 else 0
		streakHeading.Text = `LOGIN STREAK · {streak} day{if streak == 1 then "" else "s"} in a row`
		for index, day in days do
			local done = index <= reached
			local tomorrow = index == reached % cycle + 1
			day.frame.BackgroundColor3 = if done then COLOR.Good else COLOR.WoodLight
			day.stroke.Color = if tomorrow then COLOR.Cream elseif done then COLOR.Brass else COLOR.BrassDark
			day.stroke.Thickness = if tomorrow then 3 else 2
			day.name.Text = if done then `Day {index} ✓` elseif tomorrow then "Tomorrow" else `Day {index}`
		end

		local today, progress = DailyRules.decode(player:GetAttribute(DailyRules.ATTR.Goals))
		local goals = DailyRules.goals(today, player.UserId)
		local finished = 0
		for index, row in rows do
			local goal = goals[index]
			row.frame.Visible = goal ~= nil
			if goal then
				local count = math.min(progress[goal.id] or 0, goal.goal)
				local done = count >= goal.goal
				finished += if done then 1 else 0
				row.text.Text = goal.text
				row.reward.Text = DailyRules.describe(goal)
				row.frame.BackgroundColor3 = if done then COLOR.Good else COLOR.WoodLight
				row.stroke.Color = if done then COLOR.Brass else COLOR.BrassDark
				row.fill.Size = UDim2.fromScale(count / goal.goal, 1)
				row.fill.BackgroundColor3 = if done then COLOR.Coin else COLOR.Build
				row.bar.Text = if done then "Done ✓" else `{count}/{goal.goal}`
			end
		end
		goalHeading.Text = `TODAY'S GOALS · {finished} of {#goals} done`
		local bonus = Config.DAILY.helper
		local helpedDay, helped = DailyRules.decodeHelped(player:GetAttribute(DailyRules.ATTR.Helped))
		helped = if helpedDay == today then helped else 0
		helpLabel.Text = `Help a teammate finish a goal: {DailyRules.describe(bonus)} ({helped}/{bonus.perDay} today)`
	end

	local function updateReset()
		local left = DailyRules.secondsLeft(workspace:GetServerTimeNow())
		resetLabel.Text = `New goals in {left // 3600}h {left % 3600 // 60}m`
	end

	local content = 0
	local function fit()
		local height = math.min(MAX_HEIGHT, Ui.fitHeight(), Ui.HEADER + content + Ui.PAD)
		menu.Size = UDim2.fromOffset(WIDTH, height)
		list.Size = UDim2.fromOffset(WIDTH, height - Ui.HEADER - Ui.PAD)
		list.CanvasSize = UDim2.fromOffset(0, content)
	end
	local function layout()
		local y = 0
		streakHeading.Position = UDim2.fromOffset(Ui.PAD, y)
		y += 20
		local inner = WIDTH - 3 * Ui.PAD
		local dayWidth = (inner - (cycle - 1) * Ui.GAP) / cycle
		for index, day in days do
			day.frame.Position = UDim2.fromOffset(Ui.PAD + (index - 1) * (dayWidth + Ui.GAP), y)
			day.frame.Size = UDim2.fromOffset(dayWidth, DAY_HEIGHT)
		end
		y += DAY_HEIGHT + 12
		goalHeading.Position = UDim2.fromOffset(Ui.PAD, y)
		y += 20
		for _, row in rows do
			row.frame.Position = UDim2.fromOffset(Ui.PAD, y)
			row.frame.Size = UDim2.fromOffset(inner, ROW - 4)
			y += ROW
		end
		helpLabel.Position = UDim2.fromOffset(Ui.PAD, y)
		y += HELPER_HEIGHT
		content = y
		fit()
		refresh()
	end

	layout()
	Ui.onScale(fit)
	for _, attr in { DailyRules.ATTR.Streak, DailyRules.ATTR.Goals, DailyRules.ATTR.Helped } do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if menu.Visible and elapsed >= 1 then
			elapsed = 0
			updateReset()
		end
	end)

	return {
		menu = menu,
		close = close,
		opened = function()
			list.CanvasPosition = Vector2.zero
			fit()
			refresh()
			updateReset()
		end,
	}
end

return DailyMenu
