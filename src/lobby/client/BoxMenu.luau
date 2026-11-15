--!strict
-- Lobby: the daily box menu (user 2026-11-15; DailyBoxRules, Common.DailyBox), opened at a chest (DailyChest) as
-- one of LobbyHud's menus ("Box"), phone-first. The box's picture beside its state (ready, or the time to the next
-- one) and Open (RequestOpenBox); its odds as icon chips (the piece drops out once every box cosmetic is finished);
-- the next box cosmetic's pieces. Under them, one line for the second roll: on the free box a VIP is sent to the
-- lounge's VIP chest, anyone else shown the VIP pass (RequestBuyPass) or, once they've opened today's box and Roblox
-- has an ad for them (AdAvailability), an ad's roll (RequestOpenBox "Ad"). The VIP chest shows the pass to a guest.
-- Opening shakes the chest, then the reward pops up over the menu (Nice! closes it); a roll opened with the menu
-- shut (an ad's) toasts instead.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local AchievementToasts = require(ReplicatedStorage.Shared.AchievementToasts)
local AdAvailability = require(ReplicatedStorage.Shared.AdAvailability)
local Config = require(ReplicatedStorage.Shared.Config)
local DailyBoxRules = require(ReplicatedStorage.Shared.DailyBoxRules)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Products = require(ReplicatedStorage.Shared.Products)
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

-- The local player's box state, today and whether they own VIP.
function BoxMenu.state(): (DailyBoxRules.State?, number, boolean)
	local player = Players.LocalPlayer
	local state = DailyBoxRules.decodeState(player:GetAttribute(ATTR.State))
	local today = DailyBoxRules.today(math.floor(workspace:GetServerTimeNow()))
	return state, today, player:GetAttribute(Products.passAttr("Vip")) == true
end

function BoxMenu.new(gui: ScreenGui): Menu
	local player = Players.LocalPlayer
	local openRemote = Remotes.get("RequestOpenBox")
	local buyPass = Remotes.get("RequestBuyPass")
	local inner = WIDTH - 2 * Ui.PAD

	local menu = Ui.menu(gui, "DailyBox", "DAILY BOX")
	Icons.menuIcon(menu, "DailyBox")
	menu.Visible = false
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)
	local plaque = menu:FindFirstChild("Title") :: TextLabel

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
	openButton.Size = UDim2.fromOffset(rightWidth, Ui.TOUCH)
	y += PICTURE + Ui.GAP

	local odds = Icons.tagList(menu, "Odds", "Body", true)
	odds.frame.Position = UDim2.fromOffset(Ui.PAD + 2, y)
	odds.frame.Size = UDim2.fromOffset(inner, 0)
	odds.frame.Active = true
	IconTips.hold(odds.frame, function(): IconTips.Tip?
		local pieces = DailyBoxRules.decodePieces(player:GetAttribute(ATTR.Pieces))
		local lines: { { text: string, color: Color3? } } = {}
		for _, entry in DailyBoxRules.odds(pieces) do
			local info = DailyBoxRules.KINDS[entry.kind]
			local text = `{DailyBoxRules.percent(entry.chance)} · {info.name}`
			if entry.kind == "XpBoost" then
				text ..= ` ({Config.DAILY_BOX.xpBoost // 60} min)`
			elseif entry.kind == "Cogs" then
				text ..= ` ({Config.DAILY_BOX.cogs.min}-{Config.DAILY_BOX.cogs.max})`
			elseif entry.kind == "Potion" then
				text ..= ` (1 in {math.floor(1 / Config.DAILY_BOX.enduring + 0.5)} Enduring)`
			end
			table.insert(lines, { text = text })
		end
		table.insert(lines, { text = "One reward a box. Potions and kits go into your stock.", color = COLOR.Build })
		return { icon = "DailyBox", title = "What's inside", lines = lines }
	end, true)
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
	local revealIcon = Icons.make(reveal, "Cog", REVEAL_ICON)
	revealIcon.Position = UDim2.new(0.5, 0, 0, 8 + REVEAL_ICON / 2)
	revealIcon.ZIndex = 11
	for _, child in revealIcon:GetDescendants() do
		if child:IsA("GuiObject") then
			child.ZIndex = 11
		end
	end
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

	local box: DailyBoxRules.Box = "Free"
	-- Waiting for the server's roll after Open (no second tap meanwhile).
	local waiting = false
	-- What the extra line does now.
	local onExtra: (() -> ())? = nil

	local function refresh()
		local state, today, vip = BoxMenu.state()
		local pieces = DailyBoxRules.decodePieces(player:GetAttribute(ATTR.Pieces))
		plaque.Text = if box == "Vip" then "VIP CHEST" else "DAILY BOX"
		pictureStroke.Color = if box == "Vip" then COLOR.Vip else COLOR.Brass
		local guest = box == "Vip" and not vip
		local ready = state ~= nil and DailyBoxRules.ready(state, box, today) and not guest
		local left = DailyBoxRules.secondsLeft(math.floor(workspace:GetServerTimeNow()))
		-- One line each (the status has room for one beside the picture).
		if guest then
			status.Text = "For VIPs, every day"
			status.TextColor3 = COLOR.Vip
		elseif ready then
			status.Text = "Ready to open!"
			status.TextColor3 = COLOR.Coin
		else
			status.Text = `Next box in {BoxMenu.timeText(left)}`
			status.TextColor3 = COLOR.Cream
		end
		openButton.Text = if guest then `Get VIP · {Products.priceText("Pass", "Vip")}` else "Open"
		Ui.paint(openButton, if guest then COLOR.Vip elseif ready and not waiting then COLOR.Good else COLOR.Off)
		openButton.TextColor3 = if guest then COLOR.Ink else COLOR.Cream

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
		extra.Visible = true
		extra.Position = UDim2.fromOffset(Ui.PAD, yy)
		local adReady = state ~= nil and DailyBoxRules.ready(state, "Ad", today)
		if
			box == "Vip" or (box == "Free" and vip and state ~= nil and not DailyBoxRules.ready(state, "Vip", today))
		then
			extra.Visible = false
		elseif vip then
			extra.Text = "Your VIP chest waits in the VIP lounge"
			Ui.paint(extra, COLOR.WoodDark)
			extra.TextColor3 = COLOR.Vip
		elseif not ready and adReady and AdAvailability.available() then
			extra.Text = "Watch an ad: open one more box"
			Ui.paint(extra, COLOR.Blue)
			extra.TextColor3 = COLOR.Cream
			onExtra = function()
				AdAvailability.used()
				openRemote:FireServer("Ad")
			end
		else
			extra.Text = `VIP: a second box every day · {Products.priceText("Pass", "Vip")}`
			Ui.paint(extra, COLOR.WoodDark)
			extra.TextColor3 = COLOR.Vip
			onExtra = function()
				buyPass:FireServer("Vip")
			end
		end
		if extra.Visible then
			yy += Ui.TOUCH + Ui.GAP
		end
		menu.Size = UDim2.fromOffset(WIDTH, math.max(yy + Ui.PAD - Ui.GAP, Ui.HEADER + REVEAL_MIN + Ui.PAD))
		reveal.Size = UDim2.new(1, -2 * Ui.PAD, 1, -Ui.HEADER - Ui.PAD)
	end

	openButton.Activated:Connect(function()
		local state, today, vip = BoxMenu.state()
		if box == "Vip" and not vip then
			buyPass:FireServer("Vip")
		elseif waiting then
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
		box = opened :: DailyBoxRules.Box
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
			Icons.paint(revealIcon, DailyBoxRules.icon(reward) :: any)
			revealText.Text = text
			revealStroke.Color = if opened == "Vip" then COLOR.Vip else COLOR.Coin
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
	for _, attribute in { ATTR.State, ATTR.Pieces, Products.passAttr("Vip") } do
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
			refresh()
		end,
		setBox = function(which: DailyBoxRules.Box)
			box = which
			refresh()
		end,
	}
end

return BoxMenu
