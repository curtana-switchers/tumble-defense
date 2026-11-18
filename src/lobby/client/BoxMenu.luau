--!strict
-- Lobby: the daily box menu (user 2026-11-15; DailyBoxRules, Common.DailyBox), opened at a chest (DailyChest) as
-- one of LobbyHud's menus ("Box"), phone-first. The box's picture beside its state (ready, or the time to the next
-- one), Open (RequestOpenBox) and Details (user 2026-11-18: the word beside the Odds icon, shown before the roll),
-- which lays every outcome's chance for this player (BoxOddsList) over the menu's body, the menu taller while it
-- shows; its odds as icon chips (the piece drops out once every box cosmetic is finished);
-- the next box cosmetic's pieces. Under them, once they've opened today's box and Roblox has an ad for them
-- (AdAvailability), one line for an ad's roll (RequestOpenBox "Ad"). (The VIP chest went, user 2026-11-17.)
-- Opening shakes the chest, then the reward pops up over the menu (Nice! closes it); a roll opened with the menu
-- shut (an ad's) toasts instead.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local AchievementToasts = require(ReplicatedStorage.Shared.AchievementToasts)
local AdAvailability = require(ReplicatedStorage.Shared.AdAvailability)
local BoxOddsList = require(ReplicatedStorage.Shared.BoxOddsList)
local Config = require(ReplicatedStorage.Shared.Config)
local DailyBoxRules = require(ReplicatedStorage.Shared.DailyBoxRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local ATTR = DailyBoxRules.ATTR
local WIDTH = 380
local PICTURE = 88
local LINE = 24
local SHAKE = 0.7
local REVEAL_ICON = 96
-- The reward card's least height: icon, two text lines, Nice! (the menu is at least that tall below its header).
local REVEAL_MIN = 12 + REVEAL_ICON + 2 * LINE + Ui.GAP + Ui.TOUCH + Ui.PAD
-- The Details button's width and icon; the menu's height while the odds show (less on a short screen).
local DETAILS = 112
local DETAILS_ICON = 24
local ODDS_HEIGHT = 520

export type Menu = {
	menu: Frame,
	close: TextButton,
	opened: () -> (),
	setBox: (DailyBoxRules.Box) -> (),
}

local BoxMenu = {}

-- "5h 12m", "12m" or "40s".
function BoxMenu.timeText(seconds: number): string
	local hours = math.floor(seconds / 3600)
	local minutes = math.floor(seconds % 3600 / 60)
	if hours > 0 then
		return `{hours}h {minutes}m`
	elseif minutes > 0 then
		return `{minutes}m`
	end
	return `{math.max(math.ceil(seconds), 0)}s`
end

-- The local player's box state and today.
function BoxMenu.state(): (DailyBoxRules.State?, number)
	local player = Players.LocalPlayer
	local state = DailyBoxRules.decodeState(player:GetAttribute(ATTR.State))
	local today = DailyBoxRules.today(math.floor(workspace:GetServerTimeNow()))
	return state, today
end

function BoxMenu.new(gui: ScreenGui): Menu
	local player = Players.LocalPlayer
	local openRemote = Remotes.get("RequestOpenBox")
	local inner = WIDTH - 2 * Ui.PAD

	local menu = Ui.menu(gui, "DailyBox", "DAILY BOX")
	Icons.menuIcon(menu, "DailyBox")
	menu.Visible = false
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)

	local y = Ui.HEADER
	local picture = Instance.new("Frame")
	picture.Name = "Picture"
	picture.Position = UDim2.fromOffset(Ui.PAD, y)
	picture.Size = UDim2.fromOffset(PICTURE, PICTURE)
	Ui.fill(picture, COLOR.WoodDark)
	picture.BorderSizePixel = 0
	picture.Parent = menu
	local pictureCorner = Instance.new("UICorner")
	pictureCorner.CornerRadius = UDim.new(0, 10)
	pictureCorner.Parent = picture
	local pictureStroke = Instance.new("UIStroke")
	pictureStroke.Color = COLOR.Brass
	pictureStroke.Thickness = 2
	pictureStroke.Parent = picture
	local chest = Icons.make(picture, "DailyBox", PICTURE - 14)
	chest.Position = UDim2.fromScale(0.5, 0.5)
	local rightX = Ui.PAD + PICTURE + Ui.GAP
	local rightWidth = WIDTH - rightX - Ui.PAD
	local status = Ui.label(menu, "Status", "", "Heading")
	status.Position = UDim2.fromOffset(rightX, y)
	status.Size = UDim2.fromOffset(rightWidth, PICTURE - Ui.TOUCH - Ui.GAP)
	status.TextWrapped = true
	local openButton = Ui.button(menu, "Open", "Open", "Heading")
	openButton.Position = UDim2.fromOffset(rightX, y + PICTURE - Ui.TOUCH)
	openButton.Size = UDim2.fromOffset(rightWidth - DETAILS - Ui.GAP, Ui.TOUCH)
	local details = Ui.button(menu, "Details", "Details")
	details.Position = UDim2.fromOffset(rightX + rightWidth - DETAILS, y + PICTURE - Ui.TOUCH)
	details.Size = UDim2.fromOffset(DETAILS, Ui.TOUCH)
	local detailsPadding = details:FindFirstChildOfClass("UIPadding") :: UIPadding
	detailsPadding.PaddingLeft = UDim.new(0, DETAILS_ICON + 10)
	local detailsIcon = Icons.make(details, "Odds", DETAILS_ICON)
	detailsIcon.Position = UDim2.new(0, -DETAILS_ICON / 2 - 4, 0.5, 0)
	y += PICTURE + Ui.GAP

	local odds = Icons.tagList(menu, "Odds", "Body", true)
	odds.frame.Position = UDim2.fromOffset(Ui.PAD + 2, y)
	odds.frame.Size = UDim2.fromOffset(inner, 0)
	odds.frame.Active = true
	local oddsY = y
	local piece = Icons.tag(menu, "Piece", "Body")
	local extra = Ui.button(menu, "Extra", "", "Body")
	extra.Size = UDim2.fromOffset(inner, Ui.TOUCH)

	-- The reward card over the menu's body.
	local reveal = Instance.new("TextButton")
	reveal.Name = "Reveal"
	reveal.Text = ""
	reveal.AutoButtonColor = false
	Ui.fill(reveal, COLOR.WoodDark)
	reveal.BackgroundTransparency = 0.05
	reveal.Position = UDim2.fromOffset(Ui.PAD, Ui.HEADER)
	reveal.ZIndex = 10
	reveal.Visible = false
	reveal.Parent = menu
	local revealCorner = Instance.new("UICorner")
	revealCorner.CornerRadius = UDim.new(0, 10)
	revealCorner.Parent = reveal
	local revealStroke = Instance.new("UIStroke")
	revealStroke.Color = COLOR.Coin
	revealStroke.Thickness = 3
	revealStroke.Parent = reveal
	local revealBadge, revealIcon = Icons.badge(reveal, "Cog", REVEAL_ICON - 8, COLOR.Coin)
	revealBadge.Position = UDim2.new(0.5, 0, 0, 8 + REVEAL_ICON / 2)
	local revealText = Ui.label(reveal, "Text", "", "Heading")
	revealText.Position = UDim2.fromOffset(Ui.PAD, 12 + REVEAL_ICON)
	revealText.Size = UDim2.new(1, -2 * Ui.PAD, 0, 2 * LINE)
	revealText.TextWrapped = true
	revealText.TextColor3 = COLOR.Coin
	revealText.ZIndex = 11
	local nice = Ui.button(reveal, "Nice", "Nice!", "Heading")
	Ui.paint(nice, COLOR.Good)
	nice.AnchorPoint = Vector2.new(0.5, 1)
	nice.Position = UDim2.new(0.5, 0, 1, -Ui.PAD)
	nice.Size = UDim2.fromOffset(160, Ui.TOUCH)
	nice.ZIndex = 11
	nice.Activated:Connect(function()
		reveal.Visible = false
	end)

	-- The odds card over the menu's body (Details).
	local oddsCard = Instance.new("TextButton")
	oddsCard.Name = "OddsCard"
	oddsCard.Text = ""
	oddsCard.AutoButtonColor = false
	Ui.fill(oddsCard, COLOR.WoodDark)
	oddsCard.BackgroundTransparency = 0.05
	oddsCard.Position = UDim2.fromOffset(Ui.PAD, Ui.HEADER)
	oddsCard.Size = UDim2.new(1, -2 * Ui.PAD, 1, -Ui.HEADER - Ui.PAD)
	oddsCard.ZIndex = 10
	oddsCard.Visible = false
	oddsCard.Parent = menu
	local oddsCorner = Instance.new("UICorner")
	oddsCorner.CornerRadius = UDim.new(0, 10)
	oddsCorner.Parent = oddsCard
	local oddsStroke = Instance.new("UIStroke")
	oddsStroke.Color = COLOR.Brass
	oddsStroke.Thickness = 2
	oddsStroke.Parent = oddsCard
	local oddsTitle = Ui.label(oddsCard, "Title", "What's inside", "Heading")
	oddsTitle.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD)
	oddsTitle.Size = UDim2.new(1, -3 * Ui.PAD - 100, 0, Ui.TOUCH)
	oddsTitle.TextXAlignment = Enum.TextXAlignment.Left
	oddsTitle.TextColor3 = COLOR.Coin
	local back = Ui.button(oddsCard, "Back", "Back")
	back.AnchorPoint = Vector2.new(1, 0)
	back.Position = UDim2.new(1, -Ui.PAD, 0, Ui.PAD)
	back.Size = UDim2.fromOffset(100, Ui.TOUCH)
	local oddsList = BoxOddsList.new(oddsCard, "OddsList")
	oddsList.list.Position = UDim2.fromOffset(Ui.PAD, Ui.TOUCH + 2 * Ui.PAD)
	oddsList.list.Size = UDim2.new(1, -Ui.PAD, 1, -Ui.TOUCH - 3 * Ui.PAD)

	local box: DailyBoxRules.Box = "Free"
	-- Waiting for the server's roll after Open (no second tap meanwhile).
	local waiting = false
	-- What the extra line does now.
	local onExtra: (() -> ())? = nil

	local function refresh()
		local state, today = BoxMenu.state()
		local pieces = DailyBoxRules.decodePieces(player:GetAttribute(ATTR.Pieces))
		local ready = state ~= nil and DailyBoxRules.ready(state, box, today)
		local left = DailyBoxRules.secondsLeft(math.floor(workspace:GetServerTimeNow()))
		-- One line each (the status has room for one beside the picture).
		if ready then
			status.Text = "Ready to open!"
			status.TextColor3 = COLOR.Coin
		else
			status.Text = `Next box in {BoxMenu.timeText(left)}`
			status.TextColor3 = COLOR.Cream
		end
		Ui.paint(openButton, if ready and not waiting then COLOR.Good else COLOR.Off)

		local rows = {}
		for _, entry in DailyBoxRules.odds(pieces) do
			table.insert(rows, {
				icon = DailyBoxRules.KINDS[entry.kind].icon :: any,
				text = DailyBoxRules.percent(entry.chance),
			})
		end
		odds.set(rows)
		-- The chips fit one row (at most five, short).
		local yy = oddsY + LINE + Ui.GAP
		local next = DailyBoxRules.nextPiece(pieces)
		piece.frame.Position = UDim2.fromOffset(Ui.PAD + 2, yy)
		if next then
			piece.set("Piece", `{Config.COSMETICS[next].name}: {pieces[next] or 0}/{DailyBoxRules.need(next)} pieces`)
		else
			piece.set("Piece", "Every box cosmetic finished!")
		end
		yy += LINE + Ui.GAP

		onExtra = nil
		extra.Position = UDim2.fromOffset(Ui.PAD, yy)
		local adReady = state ~= nil and DailyBoxRules.ready(state, "Ad", today)
		extra.Visible = not ready and adReady and AdAvailability.available()
		if extra.Visible then
			extra.Text = "Watch an ad: open one more box"
			Ui.paint(extra, COLOR.Blue)
			extra.TextColor3 = COLOR.Cream
			onExtra = function()
				AdAvailability.used()
				openRemote:FireServer("Ad")
			end
		end
		if extra.Visible then
			yy += Ui.TOUCH + Ui.GAP
		end
		-- The odds card hides the body under it (glass would show it through).
		for _, part in { picture, status, openButton, details, odds.frame, piece.frame } :: { GuiObject } do
			part.Visible = not oddsCard.Visible
		end
		extra.Visible = extra.Visible and not oddsCard.Visible
		local height = math.max(yy + Ui.PAD - Ui.GAP, Ui.HEADER + REVEAL_MIN + Ui.PAD)
		if oddsCard.Visible then
			height = math.max(height, math.min(ODDS_HEIGHT, Ui.fitHeight()))
		end
		menu.Size = UDim2.fromOffset(WIDTH, height)
		reveal.Size = UDim2.new(1, -2 * Ui.PAD, 1, -Ui.HEADER - Ui.PAD)
	end

	openButton.Activated:Connect(function()
		local state, today = BoxMenu.state()
		if waiting then
			return
		elseif state and DailyBoxRules.ready(state, box, today) then
			waiting = true
			openRemote:FireServer(box)
			-- The roll's reveal ends the wait; a refused open (a stale state) frees the button after a moment.
			task.delay(4, function()
				if waiting then
					waiting = false
					refresh()
				end
			end)
			refresh()
		else
			Ui.toast(
				`Next box in {BoxMenu.timeText(DailyBoxRules.secondsLeft(workspace:GetServerTimeNow()))}`,
				COLOR.Blue
			)
		end
	end)
	details.Activated:Connect(function()
		reveal.Visible = false
		oddsCard.Visible = true
		oddsList.list.CanvasPosition = Vector2.zero
		-- The list's width: the card's, less its padding and the scroll bar's room.
		oddsList.refresh(WIDTH - 2 * Ui.PAD - Ui.PAD)
		refresh()
	end)
	back.Activated:Connect(function()
		oddsCard.Visible = false
		refresh()
	end)
	extra.Activated:Connect(function()
		if onExtra then
			onExtra()
		end
	end)

	-- Each roll opened: a shake then the card while the menu shows, a toast otherwise.
	local lastOpened = DailyBoxRules.decodeOpened(player:GetAttribute(ATTR.Opened))
	player:GetAttributeChangedSignal(ATTR.Opened):Connect(function()
		local n, opened, reward = DailyBoxRules.decodeOpened(player:GetAttribute(ATTR.Opened))
		if not n or n == lastOpened or not reward or not opened then
			return
		end
		lastOpened = n
		local pieces = DailyBoxRules.decodePieces(player:GetAttribute(ATTR.Pieces))
		local text = DailyBoxRules.describe(reward, if reward.piece then pieces[reward.piece] else nil)
		if not menu.Visible then
			AchievementToasts.push(`Daily box: {text}`, COLOR.Good, "Unlock")
			return
		end
		local shake = TweenService:Create(
			chest,
			TweenInfo.new(SHAKE / 8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 3, true),
			{ Rotation = 12 }
		)
		chest.Rotation = -12
		shake:Play()
		task.delay(SHAKE, function()
			chest.Rotation = 0
			waiting = false
			oddsCard.Visible = false
			Icons.paint(revealIcon, DailyBoxRules.icon(reward) :: any)
			revealText.Text = text
			revealStroke.Color = COLOR.Coin
			reveal.Visible = menu.Visible
			if menu.Visible then
				Sounds.play(if reward.finished then "Achievement" else "Unlock")
			else
				-- Shut during the shake: the toast instead.
				AchievementToasts.push(`Daily box: {text}`, COLOR.Good, "Unlock")
			end
			refresh()
		end)
	end)
	for _, attribute in { ATTR.State, ATTR.Pieces } do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			if menu.Visible then
				refresh()
			end
		end)
	end
	task.spawn(function()
		while true do
			task.wait(1)
			if menu.Visible then
				refresh()
			end
		end
	end)

	return {
		menu = menu,
		close = close,
		opened = function()
			reveal.Visible = false
			oddsCard.Visible = false
			refresh()
		end,
		setBox = function(which: DailyBoxRules.Box)
			box = which
			refresh()
		end,
	}
end

return BoxMenu
