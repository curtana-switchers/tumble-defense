--!strict
-- Lobby: the achievements menu. On top, the player's titles: tap one to wear it over your head (RequestEquipTitle),
-- tap the worn one or None to take it off. Under them a row per achievement track (Config.ACHIEVEMENT_TRACKS): its
-- next tier with what it asks, what it pays and a progress bar, a pip per tier under the bar (gold once earned),
-- and the row green once every tier is. Phone-first: how many are earned in the header row,
-- one list scrolling under it. Reads the player attributes TitleRules.ATTR and AchievementRules.ATTR. LobbyHud
-- opens and closes it (`new`).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AchievementRules = require(ReplicatedStorage.Shared.AchievementRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TitleRules = require(ReplicatedStorage.Shared.TitleRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local WIDTH = 620
local MAX_HEIGHT = Ui.MENU_HEIGHT
local TITLE_COLUMNS = 3
local ROW = 66
local BAR_WIDTH = 130
local PIP = 14

export type Menu = {
	menu: Frame,
	close: TextButton,
	-- Call when it opens: scrolls to the top.
	opened: () -> (),
}

local AchievementMenu = {}

-- Builds the menu (hidden) in `gui`.
function AchievementMenu.new(gui: ScreenGui): Menu
	local player = Players.LocalPlayer
	local request = Remotes.get("RequestEquipTitle")

	local menu = Ui.menu(gui, "Achievements", "ACHIEVEMENTS")
	Icons.menuIcon(menu, "Medal")
	menu.Visible = false
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)
	local summary = Ui.label(menu, "Summary", "", "Heading")
	summary.Position = UDim2.fromOffset(Ui.PAD + 4, Ui.PAD)
	summary.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - Ui.TOUCH - 2 * Ui.GAP, Ui.TOUCH)
	summary.TextXAlignment = Enum.TextXAlignment.Left
	local list = Ui.scroller(menu, "List")
	list.Position = UDim2.fromOffset(0, Ui.HEADER)

	local function heading(name: string): TextLabel
		local label = Ui.line(list, name, 0, 16, "", "Small")
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextColor3 = COLOR.Brass
		return label
	end
	local titleHeading = heading("TitleHeading")
	local titleHint = Ui.line(list, "TitleHint", 0, 32, "Earn titles from achievements and the reward track", "Small")
	local achievementHeading = heading("AchievementHeading")
	achievementHeading.Text = "ACHIEVEMENTS"

	-- "" is the None button.
	local titleButtons: { [string]: TextButton } = {}
	local noneButton = Ui.button(list, "None", "None")
	titleButtons[""] = noneButton
	noneButton.Activated:Connect(function()
		request:FireServer("")
	end)
	for _, id in TitleRules.IDS do
		local button = Ui.button(list, `Title{id}`, Config.TITLES[id])
		button.Activated:Connect(function()
			local worn = player:GetAttribute(TitleRules.ATTR.Equipped)
			request:FireServer(if worn == id then "" else id)
		end)
		titleButtons[id] = button
	end

	type Row = {
		frame: Frame,
		stroke: UIStroke,
		name: TextLabel,
		text: TextLabel,
		reward: Icons.TagList,
		fill: Frame,
		bar: TextLabel,
		pips: { Frame },
	}
	local rows: { [string]: Row } = {}
	for _, track in Config.ACHIEVEMENT_TRACKS do
		local frame = Instance.new("Frame")
		frame.Name = track.id
		Ui.fill(frame, COLOR.WoodLight)
		frame.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = frame
		local stroke = Instance.new("UIStroke")
		Ui.rim(stroke, COLOR.BrassDark)
		stroke.Thickness = 2
		stroke.Parent = frame
		local name = Ui.label(frame, "Name", "", "Body")
		name.Position = UDim2.fromOffset(Ui.PAD, 4)
		name.Size = UDim2.new(1, -BAR_WIDTH - 3 * Ui.PAD, 0, 20)
		name.TextXAlignment = Enum.TextXAlignment.Left
		local text = Ui.label(frame, "Text", "", "Small")
		text.Position = UDim2.fromOffset(Ui.PAD, 24)
		text.Size = UDim2.new(1, -BAR_WIDTH - 3 * Ui.PAD, 0, 18)
		text.TextXAlignment = Enum.TextXAlignment.Left
		local reward = Icons.tagList(frame, "Reward", "Small", true)
		reward.frame.Position = UDim2.fromOffset(Ui.PAD, 42)
		reward.frame.Size = UDim2.new(1, -BAR_WIDTH - 3 * Ui.PAD, 0, 0)
		local trough, fill, bar = Ui.bar(frame, "Progress")
		trough.AnchorPoint = Vector2.new(1, 0)
		trough.Position = UDim2.new(1, -Ui.PAD, 0, 8)
		trough.Size = UDim2.fromOffset(BAR_WIDTH, 22)
		fill.BackgroundColor3 = COLOR.Build
		Ui.text(bar, "Small")
		-- The tier pips, centred under the bar.
		local pips = {}
		local count = #track.tiers
		local span = count * PIP + (count - 1) * Ui.GAP
		for i = 1, count do
			local pip = Instance.new("Frame")
			pip.Name = `Tier{i}`
			pip.BorderSizePixel = 0
			pip.AnchorPoint = Vector2.new(1, 0)
			pip.Position = UDim2.new(1, -Ui.PAD - (BAR_WIDTH - span) / 2 - (count - i) * (PIP + Ui.GAP), 0, 36)
			pip.Size = UDim2.fromOffset(PIP, PIP)
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.5, 0)
			round.Parent = pip
			local edge = Instance.new("UIStroke")
			Ui.rim(edge, COLOR.BrassDark)
			edge.Thickness = 1.5
			edge.Parent = pip
			pip.Parent = frame
			table.insert(pips, pip)
		end
		frame.Parent = list
		rows[track.id] = {
			frame = frame,
			stroke = stroke,
			name = name,
			text = text,
			reward = reward,
			fill = fill,
			bar = bar,
			pips = pips,
		}
	end

	local function refresh()
		local owned = TitleRules.decode(player:GetAttribute(TitleRules.ATTR.Owned))
		local worn = player:GetAttribute(TitleRules.ATTR.Equipped)
		worn = if TitleRules.text(worn) then worn else ""
		titleHeading.Text = `TITLE · {#owned} of {#TitleRules.IDS} owned`
		titleHint.Visible = #owned == 0
		for id, button in titleButtons do
			local has = id == "" or table.find(owned, id) ~= nil
			button.Visible = has
			Ui.paint(button, if id == worn then COLOR.Good else COLOR.WoodLight)
			Ui.highlight(button, id == worn)
		end
		local earned = AchievementRules.decode(player:GetAttribute(AchievementRules.ATTR.Earned))
		local counts = AchievementRules.decodeCounts(player:GetAttribute(AchievementRules.ATTR.Counters))
		summary.Text = `{#earned} of {#Config.ACHIEVEMENTS} earned`
		for _, track in Config.ACHIEVEMENT_TRACKS do
			local row = rows[track.id]
			local achievement, tiersEarned = AchievementRules.current(track.id, earned)
			local done = tiersEarned == #row.pips
			local reached, goal = AchievementRules.progress(achievement, counts)
			if done then
				reached = goal
			end
			row.name.Text = achievement.name
			row.text.Text = achievement.text
			row.reward.set(AchievementRules.tags(achievement) :: any)
			for i, pip in row.pips do
				Ui.fill(pip, if i <= tiersEarned then COLOR.Coin else COLOR.WoodDark)
			end
			Ui.fill(row.frame, if done then COLOR.Good else COLOR.WoodLight)
			Ui.rim(row.stroke, if done then COLOR.Brass else COLOR.BrassDark)
			row.fill.Size = UDim2.fromScale(reached / goal, 1)
			row.fill.BackgroundColor3 = if done then COLOR.Coin else COLOR.Build
			row.bar.Text = if done then "Earned ✓" else `{reached}/{goal}`
		end
	end

	local content = 0
	local function fit()
		local height = math.min(MAX_HEIGHT, Ui.fitHeight())
		menu.Size = UDim2.fromOffset(WIDTH, height)
		list.Size = UDim2.fromOffset(WIDTH, height - Ui.HEADER - Ui.PAD)
		list.CanvasSize = UDim2.fromOffset(0, content)
	end
	-- Lays out the owned titles (they change) and the rows under them.
	local function layout()
		local owned = TitleRules.decode(player:GetAttribute(TitleRules.ATTR.Owned))
		local buttonHeight = Ui.TOUCH
		local y = 0
		titleHeading.Position = UDim2.fromOffset(Ui.PAD, y)
		y += 18
		local shown = { "" }
		for _, id in owned do
			table.insert(shown, id)
		end
		for i, id in shown do
			local column, row = (i - 1) % TITLE_COLUMNS + 1, (i - 1) // TITLE_COLUMNS
			Ui.placeInRow(
				titleButtons[id],
				WIDTH - Ui.PAD,
				column,
				TITLE_COLUMNS,
				y + row * (buttonHeight + Ui.GAP),
				buttonHeight
			)
		end
		y += math.ceil(#shown / TITLE_COLUMNS) * (buttonHeight + Ui.GAP)
		titleHint.Position = UDim2.fromOffset(Ui.PAD, y)
		if #owned == 0 then
			y += 34
		end
		y += 6
		achievementHeading.Position = UDim2.fromOffset(Ui.PAD, y)
		y += 18
		for _, track in Config.ACHIEVEMENT_TRACKS do
			local frame = rows[track.id].frame
			frame.Position = UDim2.fromOffset(Ui.PAD, y)
			frame.Size = UDim2.fromOffset(WIDTH - 3 * Ui.PAD, ROW - 4)
			y += ROW
		end
		content = y
		fit()
		refresh()
	end

	layout()
	Ui.onScale(fit)
	player:GetAttributeChangedSignal(TitleRules.ATTR.Owned):Connect(layout)
	for _, attr in { TitleRules.ATTR.Equipped, AchievementRules.ATTR.Earned, AchievementRules.ATTR.Counters } do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	return {
		menu = menu,
		close = close,
		opened = function()
			list.CanvasPosition = Vector2.zero
			fit()
			refresh()
		end,
	}
end

return AchievementMenu
