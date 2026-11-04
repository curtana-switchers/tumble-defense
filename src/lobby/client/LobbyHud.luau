--!strict
-- Lobby screen (phone-first): a grid of picture tiles in the top left (Track, Unlocks, Awards, Daily, Stats,
-- Loadout) with red badges (BadgeRules), Cogs and the build's version under it, and the account level and XP bar
-- along the bottom. Track opens the reward track menu ([R]): every track level with what it pays, the reached
-- ones ticked, the next one rimmed, opening scrolled to it. The others open the unlock viewer ([U], UnlockMenu),
-- achievements and titles ([K], AchievementMenu), daily goals ([G], DailyMenu), stats ([L], StatsMenu) and the
-- loadout menu (LoadoutMenu). Opening a badged tile tells the server (RequestMarkSeen), which clears its badge.
-- Reads the player attributes AccountRules.ATTR, BadgeRules.ATTR, UnlockRules.ATTR, AchievementRules.ATTR and
-- DailyRules.ATTR. It steps aside while the party card shows (`setHidden`). One menu at a time: the loadout menu closes these and they close it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local AchievementMenu = require(script.Parent.AchievementMenu)
local AchievementRules = require(ReplicatedStorage.Shared.AchievementRules)
local BadgeRules = require(ReplicatedStorage.Shared.BadgeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DailyMenu = require(script.Parent.DailyMenu)
local DailyRules = require(ReplicatedStorage.Shared.DailyRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatsMenu = require(script.Parent.StatsMenu)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UnlockMenu = require(script.Parent.UnlockMenu)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Version = require(ReplicatedStorage.Shared.Version)

local COLOR = Ui.COLOR
local KEY = Enum.KeyCode.R
local UNLOCK_KEY = Enum.KeyCode.U
local ACHIEVEMENT_KEY = Enum.KeyCode.K
local DAILY_KEY = Enum.KeyCode.G
local STATS_KEY = Enum.KeyCode.L
-- The tile grid: COLUMNS across, each tile TILE square.
local TILE = 72
local COLUMNS = 3
local COGS_HEIGHT = 26
local VERSION_HEIGHT = 18
-- The bottom bar: the level, then the XP bar.
local LEVEL_WIDTH = 64
local BAR_WIDTH = 260
local BAR_HEIGHT = 30
local MENU_WIDTH = 480
local MENU_HEIGHT = 440
-- The menu's list starts under its plaque; each row is ROW tall.
local LIST_Y = 44
local ROW = 40
local ROW_LEVEL_WIDTH = 60
local STATE_WIDTH = 70

-- Each tile: its menu's name, label and icon, left to right, top to bottom.
local TILES: { { name: string, label: string, icon: Icons.Kind } } = {
	{ name = "Track", label = "Track", icon = "Gift" },
	{ name = "Unlocks", label = "Unlocks", icon = "Lock" },
	{ name = "Achievements", label = "Awards", icon = "Medal" },
	{ name = "Daily", label = "Daily", icon = "Calendar" },
	{ name = "Stats", label = "Stats", icon = "Chart" },
	{ name = "Loadout", label = "Loadout", icon = "Loadout" },
}

local LobbyHud = {}

-- Hides or shows the screen's tiles and bar (set by `start`).
local hide: (boolean) -> () = function() end

local function number(value: unknown): number
	return if type(value) == "number" then value else 0
end

function LobbyHud.start()
	local player = Players.LocalPlayer
	local gui = Ui.screen("LobbyHud", 1)
	local markSeen = Remotes.get("RequestMarkSeen")

	local rows = math.ceil(#TILES / COLUMNS)
	local gridHeight = rows * TILE + (rows - 1) * Ui.GAP
	local corner = Instance.new("Frame")
	corner.Name = "Tiles"
	corner.BackgroundTransparency = 1
	corner.Position = UDim2.fromOffset(Ui.MARGIN, Ui.MARGIN)
	corner.Size = UDim2.fromOffset(
		COLUMNS * TILE + (COLUMNS - 1) * Ui.GAP,
		gridHeight + 2 * Ui.GAP + COGS_HEIGHT + VERSION_HEIGHT
	)
	corner.Parent = gui
	Ui.scaled(corner)
	local tiles: { [string]: Ui.Tile } = {}
	for index, entry in TILES do
		local tile = Ui.tile(corner, entry.name, entry.label)
		local column, row = (index - 1) % COLUMNS, (index - 1) // COLUMNS
		tile.button.Position = UDim2.fromOffset(column * (TILE + Ui.GAP), row * (TILE + Ui.GAP))
		tile.button.Size = UDim2.fromOffset(TILE, TILE)
		local icon = Icons.make(tile.picture, entry.icon, TILE - 2 * Ui.PAD - 22)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		tiles[entry.name] = tile
	end
	local cogs = Icons.tag(corner, "Cogs", "Heading")
	cogs.frame.Position = UDim2.fromOffset(Ui.PAD, gridHeight + Ui.GAP)
	cogs.label.TextColor3 = COLOR.Brass
	local version = Ui.label(corner, "Version", `v{Version}`, "Small")
	version.Position = UDim2.fromOffset(Ui.PAD, gridHeight + 2 * Ui.GAP + COGS_HEIGHT)
	version.Size = UDim2.fromOffset(120, VERSION_HEIGHT)
	version.TextXAlignment = Enum.TextXAlignment.Left
	version.TextTransparency = 0.3

	local bottom = Instance.new("Frame")
	bottom.Name = "Account"
	bottom.BackgroundTransparency = 1
	bottom.AnchorPoint = Vector2.new(0.5, 1)
	bottom.Position = UDim2.new(0.5, 0, 1, -Ui.MARGIN)
	bottom.Size = UDim2.fromOffset(LEVEL_WIDTH + Ui.GAP + BAR_WIDTH, BAR_HEIGHT)
	bottom.Parent = gui
	Ui.scaled(bottom)
	local levelLabel = Ui.label(bottom, "Level", "", "Heading")
	levelLabel.Size = UDim2.fromOffset(LEVEL_WIDTH, BAR_HEIGHT)
	levelLabel.TextXAlignment = Enum.TextXAlignment.Right
	local trough, fill, barLabel = Ui.bar(bottom, "Xp")
	trough.Position = UDim2.fromOffset(LEVEL_WIDTH + Ui.GAP, 0)
	trough.Size = UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHT)
	fill.BackgroundColor3 = COLOR.Build
	Ui.text(barLabel, "Small")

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
	local trackRows = {}
	for level = 1, levels + 1 do
		local row = Instance.new("Frame")
		row.Name = `Level{level}`
		row.Position = UDim2.fromOffset(0, (level - 1) * ROW)
		row.Size = UDim2.new(1, -Ui.PAD - 4, 0, ROW - 4)
		row.BackgroundColor3 = COLOR.WoodLight
		row.BorderSizePixel = 0
		local rowCorner = Instance.new("UICorner")
		rowCorner.CornerRadius = UDim.new(0, 8)
		rowCorner.Parent = row
		local stroke = Instance.new("UIStroke")
		stroke.Color = COLOR.BrassDark
		stroke.Thickness = 2
		stroke.Parent = row
		local past = level > levels
		local name = Ui.label(row, "Level", if past then `Lv {levels + 1}+` else `Lv {level}`, "Heading")
		name.Size = UDim2.new(0, ROW_LEVEL_WIDTH, 1, 0)
		local text = if past
			then `+{Config.ACCOUNT_LEVEL.pastTrack} Cogs every level`
			else AccountRules.describe({ AccountRules.reward(level) })
		local reward = Ui.label(row, "Reward", text, "Small")
		reward.Position = UDim2.fromOffset(ROW_LEVEL_WIDTH, 0)
		reward.Size = UDim2.new(1, -ROW_LEVEL_WIDTH - STATE_WIDTH, 1, 0)
		reward.TextXAlignment = Enum.TextXAlignment.Left
		local state = Ui.label(row, "State", "", "Small")
		state.AnchorPoint = Vector2.new(1, 0)
		state.Position = UDim2.new(1, -Ui.PAD, 0, 0)
		state.Size = UDim2.new(0, STATE_WIDTH - Ui.PAD, 1, 0)
		state.TextXAlignment = Enum.TextXAlignment.Right
		row.Parent = list
		trackRows[level] = { row = row, stroke = stroke, state = state, past = past }
	end
	list.CanvasSize = UDim2.fromOffset(0, #trackRows * ROW)

	local level = 0
	local function refresh()
		local reached, into, need = AccountRules.level(number(player:GetAttribute(AccountRules.ATTR.Xp)))
		level = reached
		levelLabel.Text = `Lv {reached}`
		barLabel.Text = `{into}/{need} XP`
		fill.Size = UDim2.fromScale(into / need, 1)
		local owned = number(player:GetAttribute(AccountRules.ATTR.Cogs))
		cogs.set("Cog", tostring(owned))
		for index, entry in trackRows do
			local done = not entry.past and index <= reached
			local upcoming = index == reached + 1 or entry.past and reached >= levels
			entry.row.BackgroundColor3 = if done then COLOR.Good else COLOR.WoodLight
			entry.stroke.Color = if upcoming then COLOR.Cream else COLOR.BrassDark
			entry.state.Text = if done then "✓" elseif upcoming then "Next" else ""
		end
		local day = DailyRules.decode(player:GetAttribute(DailyRules.ATTR.Goals))
		local state: BadgeRules.State = {
			level = reached,
			earned = #AchievementRules.decode(player:GetAttribute(AchievementRules.ATTR.Earned)),
			day = day,
			runs = number(player:GetAttribute(BadgeRules.ATTR.Runs)),
		}
		local seen = BadgeRules.decode(player:GetAttribute(BadgeRules.ATTR.Seen))
		for _, tile in BadgeRules.TILES do
			tiles[tile].setBadge(BadgeRules.badge(tile :: BadgeRules.Tile, state, seen))
		end
		local unlocks = UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks))
		tiles.Unlocks.setBadge(BadgeRules.affordable(unlocks, owned))
	end
	refresh()
	for _, attribute in
		{
			AccountRules.ATTR.Xp,
			AccountRules.ATTR.Cogs,
			DailyRules.ATTR.Goals,
			AchievementRules.ATTR.Earned,
			BadgeRules.ATTR.Runs,
			BadgeRules.ATTR.Seen,
			UnlockRules.ATTR.Unlocks,
		}
	do
		player:GetAttributeChangedSignal(attribute):Connect(refresh)
	end

	local unlocks = UnlockMenu.new(gui, UNLOCK_KEY.Name)
	local achievements = AchievementMenu.new(gui, ACHIEVEMENT_KEY.Name)
	local daily = DailyMenu.new(gui, DAILY_KEY.Name)
	local statsMenu = StatsMenu.new(gui, STATS_KEY.Name)
	-- Each menu by tile name, and what to do when it opens.
	local menus: { [string]: { frame: Frame, opened: (() -> ())? } } = {
		Track = { frame = menu },
		Unlocks = { frame = unlocks.menu, opened = unlocks.opened },
		Achievements = { frame = achievements.menu, opened = achievements.opened },
		Daily = { frame = daily.menu, opened = daily.opened },
		Stats = { frame = statsMenu.menu, opened = statsMenu.opened },
	}

	-- Opens menu `which` (a key of `menus`) or none (nil).
	local function setOpen(which: string?)
		local opening = which and not menus[which].frame.Visible
		for name, entry in menus do
			entry.frame.Visible = name == which
			Ui.highlight(tiles[name].button, name == which)
		end
		if not which then
			return
		end
		LoadoutMenu.setOpen(false)
		if which == "Track" then
			-- The next level near the top, with the last reached one above it.
			local first = math.clamp(level - 1, 0, #trackRows - 1)
			list.CanvasPosition = Vector2.new(0, first * ROW)
		end
		local opened = menus[which].opened
		if opening and opened then
			opened()
		end
		if opening and table.find(BadgeRules.TILES, which) then
			markSeen:FireServer(which)
		end
	end
	local function toggle(which: string)
		if which == "Loadout" then
			local open = not LoadoutMenu.isOpen()
			setOpen(nil)
			LoadoutMenu.setOpen(open)
		else
			setOpen(if menus[which].frame.Visible then nil else which)
		end
	end
	for name, tile in tiles do
		tile.button.Activated:Connect(function()
			toggle(name)
		end)
	end
	for _, button in { close, unlocks.close, achievements.close, daily.close, statsMenu.close } do
		button.Activated:Connect(function()
			setOpen(nil)
		end)
	end
	local keys: { [Enum.KeyCode]: string } = {
		[KEY] = "Track",
		[UNLOCK_KEY] = "Unlocks",
		[ACHIEVEMENT_KEY] = "Achievements",
		[DAILY_KEY] = "Daily",
		[STATS_KEY] = "Stats",
	}
	UserInputService.InputBegan:Connect(function(input, processed)
		local which = keys[input.KeyCode]
		if not processed and which then
			toggle(which)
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
		Ui.highlight(tiles.Loadout.button, LoadoutMenu.isOpen())
	end)

	hide = function(hidden)
		corner.Visible = not hidden
		bottom.Visible = not hidden
		if hidden then
			setOpen(nil)
			LoadoutMenu.setOpen(false)
		end
	end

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

-- Steps the screen aside (`hidden`: tiles, bar and its menus hidden) while the party card shows.
function LobbyHud.setHidden(hidden: boolean)
	hide(hidden)
end

return LobbyHud
