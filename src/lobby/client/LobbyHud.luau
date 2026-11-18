--!strict
-- Lobby screen (phone-first): a grid of picture tiles in the top left, folded (on every device) behind one Menu button
-- (it slides them out; a tap anywhere folds them back) (Rewards, Track, Awards, Style, Shop,
-- Daily, Pass, Stats, Loadout) with red badges (BadgeRules; Rewards: the claims waiting, RewardsPanel), Cogs and the build's version under it, then the XP boosts running (the XP
-- Boost's and the Playtime Boost's minutes left, a watched ad's doubled next run: BoostRules.ATTR, PlaytimeRules.ATTR) and, while Roblox has a rewarded ad for the
-- player (AdAvailability) and no doubled run waits, a button watching one (RequestAdXpRun), and the account level and XP bar
-- along the bottom, with the cursor hint (CameraController.cursorHint) over it. With a keyboard, number keys 1-9 open the
-- tiles' menus in tile order (Keys.TILES), each tile showing its number. Track opens the reward track menu (phone-first): a sideways row of picture tiles, one per
-- track level with what it pays (a cog, a title's medal, or a cosmetic's palette), the reached ones green and ticked,
-- the next one rimmed and tagged, opening scrolled to it; the header shows the level and XP. The others open
-- achievements and titles (AchievementMenu), cosmetics (CosmeticMenu), the Shop (ShopMenu), daily goals (DailyMenu), the Tumble Pass (TumblePassMenu), stats (StatsMenu) and the
-- loadout menu (LoadoutMenu: Cog unlocks and today's deals too since 0.8.3.0, its badge counting the locked forms
-- affordable now); kiosks in the lobby open them too (`open`). Each menu covers the screen behind it (Ui.backdrop), the tiles and the top right bar
-- included. Opening a badged tile tells the server (RequestMarkSeen), which clears its badge.
-- Reads the player attributes AccountRules.ATTR, BadgeRules.ATTR, UnlockRules.ATTR, AchievementRules.ATTR and
-- DailyRules.ATTR. It steps aside while the party card shows (`setHidden`). Two menus have no tile: the daily
-- box's (BoxMenu, `openBox`, from a chest) and the DJ booth's (DjMenu, `openDj`). One menu at a time: the loadout menu closes these and they close it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local AchievementMenu = require(script.Parent.AchievementMenu)
local AchievementRules = require(ReplicatedStorage.Shared.AchievementRules)
local AdAvailability = require(ReplicatedStorage.Shared.AdAvailability)
local CameraController = require(ReplicatedStorage.Shared.CameraController)
local BoostRules = require(ReplicatedStorage.Shared.BoostRules)
local BoxMenu = require(script.Parent.BoxMenu)
local DjMenu = require(script.Parent.DjMenu)
local CosmeticMenu = require(script.Parent.CosmeticMenu)
local BadgeRules = require(ReplicatedStorage.Shared.BadgeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DailyMenu = require(script.Parent.DailyMenu)
local DailyRules = require(ReplicatedStorage.Shared.DailyRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Keys = require(ReplicatedStorage.Shared.Keys)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local PlaytimeRules = require(ReplicatedStorage.Shared.PlaytimeRules)
local RewardsPanel = require(script.Parent.RewardsPanel)
local ShopMenu = require(script.Parent.ShopMenu)
local ShopReport = require(ReplicatedStorage.Shared.ShopReport)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TumblePassMenu = require(script.Parent.TumblePassMenu)
local StatsMenu = require(script.Parent.StatsMenu)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Version = require(ReplicatedStorage.Shared.Version)

local COLOR = Ui.COLOR
-- The tile grid: COLUMNS across, each tile TILE square.
local TILE = 72
local COLUMNS = 5
local TRAY_TWEEN = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local COGS_HEIGHT = 26
local VERSION_HEIGHT = 18
-- The cursor hint's height and width, over the bottom bar.
local CURSOR_HINT_HEIGHT = 20
local CURSOR_HINT_WIDTH = 240
-- Under the version: the boosts line and the ad button.
local BOOST_HEIGHT = 20
local AD_WIDTH = 260
-- The bottom bar: the level, then the XP bar.
local LEVEL_WIDTH = 64
local BAR_WIDTH = 260
local BAR_HEIGHT = 30
local MENU_WIDTH = 620
-- The menus' screen: over the top right bar (6), so their backdrops hide it.
local MENU_ORDER = 7
-- The track's tiles, side by side: TRACK_TILE wide, TRACK_HEIGHT tall, the picture TRACK_ICON across.
local TRACK_TILE = 112
local TRACK_HEIGHT = 136
local TRACK_ICON = 44
local STATE_HEIGHT = 20

-- Each tile: its menu's name, label and icon, left to right, top to bottom.
local TILES: { { name: string, label: string, icon: Icons.Kind } } = {
	{ name = "Rewards", label = "Rewards", icon = "Chest" },
	{ name = "Track", label = "Track", icon = "Gift" },
	{ name = "Achievements", label = "Awards", icon = "Medal" },
	{ name = "Cosmetics", label = "Style", icon = "Palette" },
	{ name = "Shop", label = "Shop", icon = "Shop" },
	{ name = "Daily", label = "Daily", icon = "Calendar" },
	{ name = "Pass", label = "Pass", icon = "Pass" },
	{ name = "Stats", label = "Stats", icon = "Chart" },
	{ name = "Loadout", label = "Loadout", icon = "Loadout" },
}

local LobbyHud = {}

-- Hides or shows the screen's tiles and bar (set by `start`).
local hide: (boolean) -> () = function() end
local openMenu: (string) -> () = function() end
local shopTab: (string) -> () = function(_tab: string) end
local shopEmote: (string) -> () = function(_id: string) end
local boxOf: (string) -> () = function(_box: string) end
local anyMenuOpen: () -> boolean = function()
	return false
end
local rewardsCue: () -> GuiObject? = function()
	return nil
end

local function number(value: unknown): number
	return if type(value) == "number" then value else 0
end

function LobbyHud.start()
	local player = Players.LocalPlayer
	local gui = Ui.screen("LobbyHud", 1)
	local markSeen = Remotes.get("RequestMarkSeen")

	local rows = math.ceil(#TILES / COLUMNS)
	local gridHeight = rows * TILE + (rows - 1) * Ui.GAP
	local belowHeight = 4 * Ui.GAP + COGS_HEIGHT + VERSION_HEIGHT + BOOST_HEIGHT + Ui.TOUCH
	local corner = Instance.new("Frame")
	corner.Name = "Tiles"
	corner.BackgroundTransparency = 1
	corner.Position = UDim2.fromOffset(Ui.MARGIN, Ui.MARGIN)
	corner.Parent = gui
	Ui.scaled(corner)
	-- The tray button: its badge adds up the tiles'.
	local trayTile = Ui.tile(corner, "Tray", "Menu")
	trayTile.button.Size = UDim2.fromOffset(TILE, TILE)
	trayTile.button.ZIndex = 3
	Icons.make(trayTile.picture, "Menu", TILE - 2 * Ui.PAD - 22).Position = UDim2.fromScale(0.5, 0.5)
	local badges: { [string]: (number | boolean)? } = {}
	local function badgeTile(name: string, count: (number | boolean)?)
		badges[name] = count
		local total = 0
		local flagged = false
		for _, value in badges do
			if type(value) == "number" then
				total += value
			elseif value == true then
				flagged = true
			end
		end
		trayTile.setBadge(if total > 0 then total else flagged)
	end
	local tiles: { [string]: Ui.Tile } = {}
	for _, entry in TILES do
		local tile = Ui.tile(corner, entry.name, entry.label)
		tile.button.Size = UDim2.fromOffset(TILE, TILE)
		local icon = Icons.make(tile.picture, entry.icon, TILE - 2 * Ui.PAD - 22)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		local setBadge = tile.setBadge
		tile.setBadge = function(count)
			setBadge(count)
			badgeTile(entry.name, count)
		end
		tiles[entry.name] = tile
	end
	-- Under the tiles (under the tray button while the tray is folded): Cogs, the version, the boosts, the ad button.
	local below = Instance.new("Frame")
	below.Name = "Below"
	below.BackgroundTransparency = 1
	below.Size = UDim2.fromOffset(AD_WIDTH, belowHeight)
	below.Parent = corner

	-- The tiles sit to the right of the tray button and fold away behind it.
	local trayOpen = false
	local trayTweens: { Tween } = {}
	local function placeTiles(animated: boolean)
		for _, tween in trayTweens do
			tween:Cancel()
		end
		table.clear(trayTweens)
		local spread = trayOpen
		local function move(object: GuiObject, target: UDim2, hideAfter: boolean)
			if not animated then
				object.Position = target
				object.Visible = not hideAfter
				return
			end
			object.Visible = true
			local tween = TweenService:Create(object, TRAY_TWEEN, { Position = target })
			if hideAfter then
				tween.Completed:Connect(function(state)
					if state == Enum.PlaybackState.Completed then
						object.Visible = false
					end
				end)
			end
			table.insert(trayTweens, tween)
			tween:Play()
		end
		for index, entry in TILES do
			local column, row = (index - 1) % COLUMNS + 1, (index - 1) // COLUMNS
			local slot = UDim2.fromOffset(column * (TILE + Ui.GAP), row * (TILE + Ui.GAP))
			move(tiles[entry.name].button, if spread then slot else UDim2.fromOffset(0, 0), not spread)
		end
		move(below, UDim2.fromOffset(0, if spread then gridHeight else TILE), false)
	end
	local function setTray(open: boolean)
		if trayOpen ~= open then
			trayOpen = open
			Sounds.menu(open)
			placeTiles(true)
		end
	end
	corner.Size = UDim2.fromOffset((COLUMNS + 1) * TILE + COLUMNS * Ui.GAP, gridHeight + belowHeight)
	placeTiles(false)
	trayTile.button.Activated:Connect(function()
		setTray(not trayOpen)
	end)
	-- A press that starts while the tray is out folds it when it lifts, except on the tray button (which toggles); a
	-- tile's own tap still lands first, and a thumb already on the joystick doesn't count.
	local trayPresses: { [InputObject]: boolean } = {}
	local trayPress: InputObject? = nil
	local function isPress(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
	end
	trayTile.button.InputBegan:Connect(function(input)
		if isPress(input) then
			trayPress = input
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if trayOpen and isPress(input) then
			trayPresses[input] = true
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if trayPresses[input] then
			trayPresses[input] = nil
			if input ~= trayPress then
				setTray(false)
			end
		end
		if input == trayPress then
			trayPress = nil
		end
	end)

	local cogs = Icons.tag(below, "Cogs", "Heading")
	cogs.frame.Position = UDim2.fromOffset(Ui.PAD, Ui.GAP)
	cogs.label.TextColor3 = COLOR.Brass
	local version = Ui.label(below, "Version", `v{Version}`, "Small")
	version.Position = UDim2.fromOffset(Ui.PAD, 2 * Ui.GAP + COGS_HEIGHT)
	version.Size = UDim2.fromOffset(120, VERSION_HEIGHT)
	version.TextXAlignment = Enum.TextXAlignment.Left
	version.TextTransparency = 0.3
	local boostY = 3 * Ui.GAP + COGS_HEIGHT + VERSION_HEIGHT
	local boostTag = Icons.tag(below, "XpBoost", "Small")
	boostTag.frame.Position = UDim2.fromOffset(Ui.PAD, boostY)
	boostTag.label.TextColor3 = COLOR.Coin
	local adButton = Ui.button(below, "AdXpRun", `Watch an ad: next run XP x{Config.AD_XP_RUN}`)
	adButton.Position = UDim2.fromOffset(0, boostY + BOOST_HEIGHT + Ui.GAP)
	adButton.Size = UDim2.fromOffset(AD_WIDTH, Ui.TOUCH)
	adButton:SetAttribute("Product", "AdXpRun")
	adButton.Visible = false
	local adRequest = Remotes.get("RequestAdXpRun")
	adButton.Activated:Connect(function()
		AdAvailability.used()
		adButton.Visible = false
		adRequest:FireServer()
	end)

	local bottom = Instance.new("Frame")
	bottom.Name = "Account"
	bottom.BackgroundTransparency = 1
	bottom.AnchorPoint = Vector2.new(0.5, 1)
	bottom.Position = UDim2.new(0.5, 0, 1, -Ui.MARGIN)
	bottom.Size = UDim2.fromOffset(LEVEL_WIDTH + Ui.GAP + BAR_WIDTH, BAR_HEIGHT)
	bottom.Parent = gui
	Ui.scaled(bottom)
	local levelTag = Icons.tag(bottom, "Level", "Heading")
	levelTag.frame.AnchorPoint = Vector2.new(1, 0.5)
	levelTag.frame.Position = UDim2.fromOffset(LEVEL_WIDTH, BAR_HEIGHT / 2)
	local trough, fill = Ui.bar(bottom, "Xp")
	trough.Position = UDim2.fromOffset(LEVEL_WIDTH + Ui.GAP, 0)
	trough.Size = UDim2.fromOffset(BAR_WIDTH, BAR_HEIGHT)
	fill.BackgroundColor3 = COLOR.Build
	local barTags = Icons.barTags(trough)
	local cursorHint = Ui.label(bottom, "CursorHint", nil, "Small")
	cursorHint.AnchorPoint = Vector2.new(0.5, 1)
	cursorHint.Position = UDim2.new(0.5, 0, 0, -2)
	cursorHint.Size = UDim2.fromOffset(CURSOR_HINT_WIDTH, CURSOR_HINT_HEIGHT)

	local menuGui = Ui.screen("LobbyMenus", MENU_ORDER)
	local menu = Ui.menu(menuGui, "RewardTrack", "REWARD TRACK")
	Icons.menuIcon(menu, "Gift")
	menu.Visible = false
	-- The header row, the tiles, then the list's scroll bar under them.
	menu.Size = UDim2.fromOffset(MENU_WIDTH, Ui.HEADER + TRACK_HEIGHT + 2 * Ui.PAD + 4)
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)
	local trackLevel = Icons.tagList(menu, "Progress", "Heading", true)
	trackLevel.frame.AnchorPoint = Vector2.new(0, 0.5)
	trackLevel.frame.Position = UDim2.fromOffset(Ui.PAD + 4, Ui.PAD + Ui.TOUCH / 2)
	trackLevel.frame.Size = UDim2.fromOffset(MENU_WIDTH - 2 * Ui.PAD - Ui.TOUCH - 2 * Ui.GAP, 0)
	local list = Ui.scroller(menu, "List")
	list.ScrollingDirection = Enum.ScrollingDirection.X
	list.Position = UDim2.fromOffset(Ui.PAD, Ui.HEADER)
	list.Size = UDim2.new(1, -2 * Ui.PAD, 0, TRACK_HEIGHT + Ui.PAD + 4)
	local levels = AccountRules.TRACK_LEVELS
	-- The track's tiles from level 2 (a new account's level is 1), then one for every level past it.
	local trackTiles = {}
	local tileCount = 0
	for level = 2, levels + 1 do
		tileCount += 1
		local tile = Instance.new("Frame")
		tile.Name = `Level{level}`
		tile.Position = UDim2.fromOffset(2 + (tileCount - 1) * (TRACK_TILE + Ui.GAP), 2)
		tile.Size = UDim2.fromOffset(TRACK_TILE, TRACK_HEIGHT)
		Ui.fill(tile, COLOR.WoodLight)
		tile.BorderSizePixel = 0
		local tileCorner = Instance.new("UICorner")
		tileCorner.CornerRadius = UDim.new(0, 8)
		tileCorner.Parent = tile
		local stroke = Instance.new("UIStroke")
		Ui.rim(stroke, COLOR.BrassDark)
		stroke.Thickness = 2
		stroke.Parent = tile
		local past = level > levels
		local name = Ui.label(tile, "Level", if past then `Lv {levels + 1}+` else `Lv {level}`, "Heading")
		name.Position = UDim2.fromOffset(Ui.PAD, 4)
		name.Size = UDim2.new(1, -Ui.PAD, 0, 24)
		name.TextXAlignment = Enum.TextXAlignment.Left
		-- Ticked (reached) or NEXT, in the top right corner.
		local state = Ui.label(tile, "State", "", "Small")
		state.AnchorPoint = Vector2.new(1, 0)
		state.Position = UDim2.new(1, -4, 0, 6)
		state.Size = UDim2.fromOffset(STATE_HEIGHT, STATE_HEIGHT)
		state.AutomaticSize = Enum.AutomaticSize.X
		state.TextWrapped = false
		state.BackgroundTransparency = 0
		state.ZIndex = 2
		local stateCorner = Instance.new("UICorner")
		stateCorner.CornerRadius = UDim.new(0.5, 0)
		stateCorner.Parent = state
		local statePad = Instance.new("UIPadding")
		statePad.PaddingLeft = UDim.new(0, 5)
		statePad.PaddingRight = UDim.new(0, 5)
		statePad.Parent = state
		local reward = if past then nil else AccountRules.reward(level)
		local title = reward and reward.title
		local cosmetic = reward and reward.cosmetic and Config.COSMETICS[reward.cosmetic]
		local badge = Icons.badge(tile, if title then "Medal" elseif cosmetic then "Palette" else "Cog", TRACK_ICON - 4)
		badge.Position = UDim2.new(0.5, 0, 0, 32 + TRACK_ICON / 2)
		local words = {}
		if title then
			table.insert(words, `{Config.TITLES[title] or title} title`)
		elseif cosmetic then
			table.insert(words, if cosmetic.kind == "TitleLook" then `{cosmetic.name} title effect` else cosmetic.name)
		end
		local item = Ui.label(tile, "Item", table.concat(words, " · "), "Small")
		item.Position = UDim2.fromOffset(4, 32 + TRACK_ICON + 2)
		item.Size = UDim2.new(1, -8, 0, 34)
		local pays = Ui.label(
			tile,
			"Cogs",
			if reward then `+{reward.cogs} Cogs` else `+{Config.ACCOUNT_LEVEL.pastTrack} each level`,
			"Body"
		)
		pays.AnchorPoint = Vector2.new(0, 1)
		pays.Position = UDim2.new(0, 2, 1, -4)
		pays.Size = UDim2.new(1, -4, 0, 20)
		pays.TextColor3 = COLOR.Brass
		tile.Parent = list
		trackTiles[level] = { tile = tile, stroke = stroke, state = state, past = past }
	end
	list.CanvasSize = UDim2.fromOffset(4 + tileCount * (TRACK_TILE + Ui.GAP) - Ui.GAP, 0)

	local level = 1
	local function refresh()
		local reached, into, need = AccountRules.level(number(player:GetAttribute(AccountRules.ATTR.Xp)))
		level = reached
		levelTag.set("Level", tostring(reached))
		barTags.set({ { icon = "Xp", text = `{into}/{need}` } })
		fill.Size = UDim2.fromScale(into / need, 1)
		local owned = number(player:GetAttribute(AccountRules.ATTR.Cogs))
		cogs.set("Cog", tostring(owned))
		trackLevel.set({ { icon = "Level", text = tostring(reached) }, { icon = "Xp", text = `{into}/{need}` } })
		for index, entry in trackTiles do
			local done = not entry.past and index <= reached
			local upcoming = index == reached + 1 or entry.past and reached >= levels
			Ui.fill(entry.tile, if done then COLOR.Good else COLOR.WoodLight)
			Ui.rim(entry.stroke, if upcoming then COLOR.Cream elseif done then COLOR.Brass else COLOR.BrassDark)
			entry.stroke.Thickness = if upcoming then 3 else 2
			entry.state.Visible = done or upcoming
			entry.state.Text = if done then "✓" else "NEXT"
			Ui.fill(entry.state, if done then COLOR.WoodDark else COLOR.Brass)
			entry.state.TextColor3 = if done then COLOR.Health else COLOR.Ink
			entry.state.TextStrokeTransparency = if done then 0.35 else 1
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
		tiles.Loadout.setBadge(
			BadgeRules.affordable(
				unlocks,
				owned,
				number(player:GetAttribute(UnlockRules.ATTR.Bought)),
				UnlockRules.dealsOf(player.UserId, player:GetAttributes(), workspace:GetServerTimeNow()),
				UnlockRules.keptOf(player:GetAttributes())
			)
		)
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
			UnlockRules.ATTR.Bought,
			UnlockRules.ATTR.Deals,
		}
	do
		player:GetAttributeChangedSignal(attribute):Connect(refresh)
	end

	local achievements = AchievementMenu.new(menuGui)
	local cosmetics = CosmeticMenu.new(menuGui)
	local shop = ShopMenu.new(menuGui)
	shopTab = shop.setTab
	shopEmote = shop.showEmote
	local daily = DailyMenu.new(menuGui)
	local pass = TumblePassMenu.new(menuGui)
	local statsMenu = StatsMenu.new(menuGui)
	local rewards = RewardsPanel.new(menuGui)
	local boxMenu = BoxMenu.new(menuGui)
	boxOf = boxMenu.setBox :: any
	local djMenu = DjMenu.new(menuGui)
	-- Each menu by tile name, and what to do when it opens.
	local menus: { [string]: { frame: Frame, opened: (() -> ())? } } = {
		Track = { frame = menu },
		Achievements = { frame = achievements.menu, opened = achievements.opened },
		Cosmetics = { frame = cosmetics.menu, opened = cosmetics.opened },
		Shop = { frame = shop.menu, opened = shop.opened },
		Daily = { frame = daily.menu, opened = daily.opened },
		Pass = { frame = pass.menu, opened = pass.opened },
		Stats = { frame = statsMenu.menu, opened = statsMenu.opened },
		Rewards = { frame = rewards.menu, opened = rewards.opened },
		Box = { frame = boxMenu.menu, opened = boxMenu.opened },
		Dj = { frame = djMenu.menu, opened = djMenu.opened },
	}
	for _, entry in menus do
		Ui.backdrop(entry.frame)
	end

	-- Opens menu `which` (a key of `menus`) or none (nil).
	local function setOpen(which: string?)
		local opening = which and not menus[which].frame.Visible
		local wasOpen = false
		for _, entry in menus do
			wasOpen = wasOpen or entry.frame.Visible
		end
		if opening then
			Sounds.menu(true)
		elseif not which and wasOpen then
			Sounds.menu(false)
		end
		if menus.Rewards.frame.Visible and which ~= "Rewards" then
			rewards.closed()
		end
		for name, entry in menus do
			entry.frame.Visible = name == which
			if tiles[name] then
				Ui.highlight(tiles[name].button, name == which)
			end
		end
		ShopReport.set("Shop", which == "Shop")
		ShopReport.set("Pass", which == "Pass")
		if not which then
			return
		end
		setTray(false)
		LoadoutMenu.setOpen(false)
		if which == "Track" then
			-- The next level near the left, with the last reached one before it.
			local first = math.clamp(level - 2, 0, tileCount - 1)
			list.CanvasPosition = Vector2.new(first * (TRACK_TILE + Ui.GAP), 0)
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
	for _, button in
		{
			close,
			achievements.close,
			cosmetics.close,
			shop.close,
			daily.close,
			pass.close,
			statsMenu.close,
			rewards.close,
			boxMenu.close,
			djMenu.close,
		}
	do
		button.Activated:Connect(function()
			setOpen(nil)
		end)
	end
	-- Number keys in tile order (Keys.TILES), shown on each tile with a keyboard.
	local keys: { [Enum.KeyCode]: string } = {}
	for index, entry in TILES do
		keys[Keys.TILES[index]] = entry.name
	end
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
		local keyboard = Ui.key("1") ~= ""
		for index, entry in TILES do
			tiles[entry.name].setKey(if keyboard then Keys.labelOf(Keys.TILES[index]) else nil)
		end
		tiles.Rewards.setBadge(rewards.badge())
		local left = number(player:GetAttribute(BoostRules.ATTR.XpBoostUntil)) - workspace:GetServerTimeNow()
		local adRun = player:GetAttribute(BoostRules.ATTR.AdXpRun) == true
		local parts = {}
		if left > 0 then
			table.insert(parts, `x{Config.XP_BOOST.multiplier} · {math.ceil(left / 60)} min`)
		end
		local played = number(player:GetAttribute(PlaytimeRules.ATTR.PlayBoostUntil)) - workspace:GetServerTimeNow()
		if played > 0 then
			table.insert(parts, `x{Config.PLAYTIME.boost} · {math.ceil(played / 60)} min`)
		end
		if adRun then
			table.insert(parts, `next run x{Config.AD_XP_RUN}`)
		end
		boostTag.set(if #parts > 0 then "Xp" else nil, table.concat(parts, " · "))
		adButton.Visible = not adRun and AdAvailability.available()
		local hint = CameraController.cursorHint()
		cursorHint.Visible = hint ~= nil and not Ui.touchOnly()
		cursorHint.Text = hint or ""
	end)

	anyMenuOpen = function()
		for _, entry in menus do
			if entry.frame.Visible then
				return true
			end
		end
		return LoadoutMenu.isOpen()
	end

	rewardsCue = function()
		local badge = rewards.badge()
		local waiting = badge == true or type(badge) == "number" and badge > 0
		if not waiting or not corner.Visible or anyMenuOpen() then
			return nil
		end
		return if trayOpen then tiles.Rewards.button else trayTile.button
	end

	openMenu = function(which)
		if menus[which] and corner.Visible then
			setOpen(which)
		end
	end

	hide = function(hidden)
		corner.Visible = not hidden
		bottom.Visible = not hidden
		if hidden then
			setTray(false)
			setOpen(nil)
			LoadoutMenu.setOpen(false)
		end
	end

	gui.Parent = player:WaitForChild("PlayerGui")
	menuGui.Parent = gui.Parent
end

-- Opens menu `which` (a tile's name: "Daily", "Cosmetics", ...) from a lobby kiosk (LobbyKiosk);
-- nothing while the party card hides the screen.
function LobbyHud.open(which: string)
	openMenu(which)
end

-- Opens the Shop on tab `tab` ("Themes", "Emotes" or "Passes"; the emote wheel's locked emotes).
function LobbyHud.openShop(tab: string)
	openMenu("Shop")
	shopTab(tab)
end

-- Opens the Shop at emote `id` (a Config.EMOTES id; an emote NPC's tap, EmoteNpc).
function LobbyHud.openEmote(id: string)
	openMenu("Shop")
	shopEmote(id)
end

-- Opens the daily box menu at box `box` ("Free"; the chest, DailyChest).
function LobbyHud.openBox(box: string)
	boxOf(box)
	openMenu("Box")
end

-- Opens the DJ booth's menu (DjBooth).
function LobbyHud.openDj()
	openMenu("Dj")
end

-- True while one of the lobby's menus (or the loadout menu) is open.
function LobbyHud.isMenuOpen(): boolean
	return anyMenuOpen()
end

-- While rewards wait in the inbox and the tiles show with no menu open, what opens it next: the Rewards tile, or
-- the tray button while the tray is folded (LobbyGuide points at it); else nil.
function LobbyHud.rewardsCue(): GuiObject?
	return rewardsCue()
end

-- Steps the screen aside (`hidden`: tiles, bar and its menus hidden) while the party card shows.
function LobbyHud.setHidden(hidden: boolean)
	hide(hidden)
end

return LobbyHud
