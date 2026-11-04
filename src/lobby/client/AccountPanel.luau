--!strict
-- Lobby: the account level panel in the top left (level, XP bar, Cogs) and the reward track menu ([R] or its
-- button): every track level with what it pays, the reached ones ticked, the next one rimmed, opening scrolled to
-- it. Under it the unlock viewer's button ([U], UnlockMenu) and the achievements and titles button ([K],
-- AchievementMenu), the daily goals button ([G], DailyMenu) and the stats button ([L], StatsMenu). Reads the player attributes AccountRules.ATTR
-- (Common.AccountLevel). One menu at a time: the loadout menu closes these and they close it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local AchievementMenu = require(script.Parent.AchievementMenu)
local Config = require(ReplicatedStorage.Shared.Config)
local DailyMenu = require(script.Parent.DailyMenu)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local StatsMenu = require(script.Parent.StatsMenu)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UnlockMenu = require(script.Parent.UnlockMenu)

local COLOR = Ui.COLOR
local KEY = Enum.KeyCode.R
local UNLOCK_KEY = Enum.KeyCode.U
local ACHIEVEMENT_KEY = Enum.KeyCode.K
local DAILY_KEY = Enum.KeyCode.G
local STATS_KEY = Enum.KeyCode.L
local WIDTH = 230
local MENU_WIDTH = 480
local MENU_HEIGHT = 440
-- The menu's list starts under its plaque; each row is ROW tall.
local LIST_Y = 44
local ROW = 40
local LEVEL_WIDTH = 60
local STATE_WIDTH = 70

local AccountPanel = {}

function AccountPanel.start()
	local player = Players.LocalPlayer
	local gui = Ui.screen("AccountPanel", 1)

	local panel = Ui.panel(gui, "Account")
	panel.Position = UDim2.fromOffset(Ui.MARGIN, Ui.MARGIN)
	Ui.legacyScaled(panel)
	local levelLabel = Ui.label(panel, "Level", "", "Heading")
	levelLabel.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD)
	levelLabel.Size = UDim2.fromOffset(100, 26)
	levelLabel.TextXAlignment = Enum.TextXAlignment.Left
	local cogs = Icons.tag(panel, "Cogs")
	cogs.frame.AnchorPoint = Vector2.new(1, 0)
	cogs.frame.Position = UDim2.new(1, -Ui.PAD, 0, Ui.PAD + 2)
	cogs.label.TextColor3 = COLOR.Brass
	local trough, fill, barLabel = Ui.bar(panel, "Xp")
	trough.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD + 26 + Ui.GAP)
	trough.Size = UDim2.new(1, -2 * Ui.PAD, 0, 22)
	fill.BackgroundColor3 = COLOR.Build
	Ui.text(barLabel, "Small")
	local trackButton = Ui.button(panel, "Track")
	local unlockButton = Ui.button(panel, "Unlocks")
	local achievementButton = Ui.button(panel, "Achievements")
	local dailyButton = Ui.button(panel, "Daily")
	local statsButton = Ui.button(panel, "Stats")
	local buttonY = Ui.PAD + 26 + Ui.GAP + 22 + Ui.GAP

	local menu = Ui.menu(gui, "RewardTrack", "REWARD TRACK")
	menu.AnchorPoint = Vector2.new(0.5, 0.5)
	menu.Position = UDim2.fromScale(0.5, 0.5)
	menu.Visible = false
	Ui.legacyScaled(menu)
	local close = Ui.closeButton(menu, KEY.Name)
	local list = Ui.scroller(menu, "List")
	list.Position = UDim2.fromOffset(Ui.PAD, LIST_Y)
	local levels = AccountRules.TRACK_LEVELS
	-- The track's rows, then one for every level past it.
	local rows = {}
	for level = 1, levels + 1 do
		local row = Instance.new("Frame")
		row.Name = `Level{level}`
		row.Position = UDim2.fromOffset(0, (level - 1) * ROW)
		row.Size = UDim2.new(1, -Ui.PAD - 4, 0, ROW - 4)
		row.BackgroundColor3 = COLOR.WoodLight
		row.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 8)
		corner.Parent = row
		local stroke = Instance.new("UIStroke")
		stroke.Color = COLOR.BrassDark
		stroke.Thickness = 2
		stroke.Parent = row
		local past = level > levels
		local name = Ui.label(row, "Level", if past then `Lv {levels + 1}+` else `Lv {level}`, "Heading")
		name.Size = UDim2.new(0, LEVEL_WIDTH, 1, 0)
		local text = if past
			then `+{Config.ACCOUNT_LEVEL.pastTrack} Cogs every level`
			else AccountRules.describe({ AccountRules.reward(level) })
		local reward = Ui.label(row, "Reward", text, "Small")
		reward.Position = UDim2.fromOffset(LEVEL_WIDTH, 0)
		reward.Size = UDim2.new(1, -LEVEL_WIDTH - STATE_WIDTH, 1, 0)
		reward.TextXAlignment = Enum.TextXAlignment.Left
		local state = Ui.label(row, "State", "", "Small")
		state.AnchorPoint = Vector2.new(1, 0)
		state.Position = UDim2.new(1, -Ui.PAD, 0, 0)
		state.Size = UDim2.new(0, STATE_WIDTH - Ui.PAD, 1, 0)
		state.TextXAlignment = Enum.TextXAlignment.Right
		row.Parent = list
		rows[level] = { row = row, stroke = stroke, state = state, past = past }
	end
	list.CanvasSize = UDim2.fromOffset(0, #rows * ROW)

	local level = 0
	local function refresh()
		local xp = player:GetAttribute(AccountRules.ATTR.Xp)
		local reached, into, need = AccountRules.level(if type(xp) == "number" then xp else 0)
		level = reached
		levelLabel.Text = `Lv {reached}`
		barLabel.Text = `{into}/{need} XP`
		fill.Size = UDim2.fromScale(into / need, 1)
		local owned = player:GetAttribute(AccountRules.ATTR.Cogs)
		cogs.set("Cog", tostring(if type(owned) == "number" then owned else 0))
		for index, entry in rows do
			local done = not entry.past and index <= reached
			local upcoming = index == reached + 1 or entry.past and reached >= levels
			entry.row.BackgroundColor3 = if done then COLOR.Good else COLOR.WoodLight
			entry.stroke.Color = if upcoming then COLOR.Cream else COLOR.BrassDark
			entry.state.Text = if done then "✓" elseif upcoming then "Next" else ""
		end
	end
	refresh()
	player:GetAttributeChangedSignal(AccountRules.ATTR.Xp):Connect(refresh)
	player:GetAttributeChangedSignal(AccountRules.ATTR.Cogs):Connect(refresh)

	local unlocks = UnlockMenu.new(gui, UNLOCK_KEY.Name)
	local achievements = AchievementMenu.new(gui, ACHIEVEMENT_KEY.Name)
	local daily = DailyMenu.new(gui, DAILY_KEY.Name)
	local statsMenu = StatsMenu.new(gui, STATS_KEY.Name)
	-- Each menu by name, with its panel button.
	local menus: { [string]: { frame: Frame, button: TextButton } } = {
		Track = { frame = menu, button = trackButton },
		Unlocks = { frame = unlocks.menu, button = unlockButton },
		Achievements = { frame = achievements.menu, button = achievementButton },
		Daily = { frame = daily.menu, button = dailyButton },
		Stats = { frame = statsMenu.menu, button = statsButton },
	}

	-- Opens menu `which` (a key of `menus`) or none (nil).
	local function setOpen(which: string?)
		local opening = which and not menus[which].frame.Visible
		for name, entry in menus do
			entry.frame.Visible = name == which
			Ui.highlight(entry.button, name == which)
		end
		if which then
			LoadoutMenu.setOpen(false)
		end
		if which == "Track" then
			-- The next level near the top, with the last reached one above it.
			local first = math.clamp(level - 1, 0, #rows - 1)
			list.CanvasPosition = Vector2.new(0, first * ROW)
		elseif opening and which == "Unlocks" then
			unlocks.opened()
		elseif opening and which == "Achievements" then
			achievements.opened()
		elseif opening and which == "Daily" then
			daily.opened()
		elseif opening and which == "Stats" then
			statsMenu.opened()
		end
	end
	local function toggle(which: string)
		setOpen(if menus[which].frame.Visible then nil else which)
	end
	for name, entry in menus do
		entry.button.Activated:Connect(function()
			toggle(name)
		end)
	end
	for _, button in { close, unlocks.close, achievements.close, daily.close, statsMenu.close } do
		button.Activated:Connect(function()
			setOpen(nil)
		end)
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == KEY then
			toggle("Track")
		elseif input.KeyCode == UNLOCK_KEY then
			toggle("Unlocks")
		elseif input.KeyCode == ACHIEVEMENT_KEY then
			toggle("Achievements")
		elseif input.KeyCode == DAILY_KEY then
			toggle("Daily")
		elseif input.KeyCode == STATS_KEY then
			toggle("Stats")
		end
	end)
	RunService.Heartbeat:Connect(function()
		local anyOpen = false
		for _, entry in menus do
			anyOpen = anyOpen or entry.frame.Visible
		end
		if anyOpen and LoadoutMenu.isOpen() then
			setOpen(nil)
		end
	end)

	Ui.onLayout(function()
		local height = Ui.tap(30)
		trackButton.Text = `{Ui.key(KEY.Name)}Reward Track`
		trackButton.Position = UDim2.fromOffset(Ui.PAD, buttonY)
		trackButton.Size = UDim2.new(1, -2 * Ui.PAD, 0, height)
		unlockButton.Text = `{Ui.key(UNLOCK_KEY.Name)}Unlocks`
		unlockButton.Position = UDim2.fromOffset(Ui.PAD, buttonY + height + Ui.GAP)
		unlockButton.Size = UDim2.new(1, -2 * Ui.PAD, 0, height)
		achievementButton.Text = `{Ui.key(ACHIEVEMENT_KEY.Name)}Achievements`
		achievementButton.Position = UDim2.fromOffset(Ui.PAD, buttonY + 2 * (height + Ui.GAP))
		achievementButton.Size = UDim2.new(1, -2 * Ui.PAD, 0, height)
		dailyButton.Text = `{Ui.key(DAILY_KEY.Name)}Daily Goals`
		dailyButton.Position = UDim2.fromOffset(Ui.PAD, buttonY + 3 * (height + Ui.GAP))
		dailyButton.Size = UDim2.new(1, -2 * Ui.PAD, 0, height)
		statsButton.Text = `{Ui.key(STATS_KEY.Name)}Stats`
		statsButton.Position = UDim2.fromOffset(Ui.PAD, buttonY + 4 * (height + Ui.GAP))
		statsButton.Size = UDim2.new(1, -2 * Ui.PAD, 0, height)
		panel.Size = UDim2.fromOffset(WIDTH, buttonY + 5 * height + 4 * Ui.GAP + Ui.PAD)
	end)
	local function fit()
		local height = math.min(MENU_HEIGHT, Ui.legacyFitHeight())
		menu.Size = UDim2.fromOffset(MENU_WIDTH, height)
		list.Size = UDim2.new(1, -Ui.PAD, 0, height - LIST_Y - Ui.PAD)
	end
	fit()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	gui.Parent = player:WaitForChild("PlayerGui")
	fit()
end

return AccountPanel
