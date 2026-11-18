--!strict
-- Lobby: the daily box menu (user 2026-11-15; DailyBoxRules, Common.DailyBox), opened at a chest (DailyChest) as
-- one of LobbyHud's menus ("Box"), phone-first. The box's picture beside its state (ready, or the time to the next
-- one), Open (RequestOpenBox) and Details (user 2026-11-18: the word beside the Odds icon, shown before the roll),
-- which lays every outcome's chance for this player (BoxOddsList) over the menu's body, the menu taller while it
-- shows; its odds as icon chips (the piece drops out once every box cosmetic is finished);
-- the next box cosmetic's pieces and the earned rolls banked (user 2026-11-18: Open opens one once today's box is
-- open). Under them, once they've opened today's box and Roblox has an ad for them (AdAvailability), one line for an
-- ad's roll (RequestOpenBox "Ad"). (The VIP chest went, user 2026-11-17.)
-- Opening builds up (user 2026-11-18, juice; DailyBoxRules.BUILDUP, longer the rarer): the chest shakes faster and
-- wider with rising ticks, its frame glows and turns the rarity's colour near the end (a hint), then the lid pops
-- with a flash. The reward pops up over the menu in its rarity's colour and word (DailyBoxRules.RARITY), sparks fly
-- from its badge, rays turn behind a Rare or Epic one and Cogs count up (Nice! closes it); a roll opened with the
-- menu shut (an ad's) toasts instead.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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
-- The word over each rarity's reward (none for Common).
local WORD: { [DailyBoxRules.Rarity]: string? } = { Rare = "RARE", Epic = "EPIC!" }
-- The build-up's widest swing (degrees) per rarity, and its first and last tick gaps (seconds).
local SWING: { [DailyBoxRules.Rarity]: number } = { Common = 12, Rare = 15, Epic = 20 }
local TICK_FIRST, TICK_LAST = 0.16, 0.05
-- The glow turns the rarity's colour this long before the end.
local HINT = 0.45
-- The reveal's sparks and rays.
local SPARKS = 12
local RAYS = 8
local COUNT_UP = 0.6
local REVEAL_ICON = 96
-- The reward card's least height: the rarity word, icon, two text lines, Nice! (the menu is at least that tall below
-- its header).
local REVEAL_MIN = LINE + 12 + REVEAL_ICON + 2 * LINE + Ui.GAP + Ui.TOUCH + Ui.PAD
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

-- The box Open opens for the local player now: today's free box, else a banked earned roll, else nil.
function BoxMenu.readyBox(): DailyBoxRules.Box?
	local state, today = BoxMenu.state()
	if not state then
		return nil
	elseif DailyBoxRules.ready(state, "Free", today) then
		return "Free"
	elseif DailyBoxRules.ready(state, "Earned", today) then
		return "Earned"
	end
	return nil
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
	local chestScale = Instance.new("UIScale")
	chestScale.Parent = chest
	-- The lid's flash over the picture.
	local flash = Instance.new("Frame")
	flash.Name = "Flash"
	flash.Size = UDim2.fromScale(1, 1)
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = 1
	flash.BorderSizePixel = 0
	flash.ZIndex = 5
	flash.Parent = picture
	local flashCorner = Instance.new("UICorner")
	flashCorner.CornerRadius = UDim.new(0, 10)
	flashCorner.Parent = flash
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
	local earned = Icons.tag(menu, "Earned", "Body")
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
	-- The reveal's rays and sparks stay inside the card.
	reveal.ClipsDescendants = true
	reveal.Parent = menu
	local revealCorner = Instance.new("UICorner")
	revealCorner.CornerRadius = UDim.new(0, 10)
	revealCorner.Parent = reveal
	local revealStroke = Instance.new("UIStroke")
	revealStroke.Color = COLOR.Coin
	revealStroke.Thickness = 3
	-- A TextButton's stroke outlines its text unless told otherwise.
	revealStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	revealStroke.Parent = reveal
	local revealBadge, revealIcon = Icons.badge(reveal, "Cog", REVEAL_ICON - 8, COLOR.Coin)
	revealBadge.Position = UDim2.new(0.5, 0, 0, LINE + 8 + REVEAL_ICON / 2)
	local revealScale = Instance.new("UIScale")
	revealScale.Parent = reveal
	-- Rays turning behind the badge (a Rare or Epic reward), under it among the card's children.
	local rays = Instance.new("Frame")
	rays.Name = "Rays"
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = revealBadge.Position
	rays.Size = UDim2.fromOffset(2, 2)
	rays.BackgroundTransparency = 1
	rays.ZIndex = 0
	rays.Visible = false
	rays.Parent = reveal
	local rayParts: { Frame } = {}
	for index = 1, RAYS do
		local ray = Instance.new("Frame")
		ray.Name = "Ray"
		ray.AnchorPoint = Vector2.new(0.5, 0.5)
		ray.Position = UDim2.fromScale(0.5, 0.5)
		ray.Size = UDim2.fromOffset(14, REVEAL_ICON * 2.4)
		ray.Rotation = (index - 1) * 180 / RAYS
		ray.BorderSizePixel = 0
		ray.BackgroundTransparency = 0.45
		ray.ZIndex = 0
		ray.Parent = rays
		local fade = Instance.new("UIGradient")
		fade.Rotation = 90
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = ray
		table.insert(rayParts, ray)
	end
	RunService.RenderStepped:Connect(function(dt)
		if rays.Visible and reveal.Visible then
			rays.Rotation = (rays.Rotation + dt * 40) % 360
		end
	end)
	-- The rarity's word, over the badge (blank for Common).
	local rarityWord = Ui.label(reveal, "Rarity", "", "Heading")
	rarityWord.AnchorPoint = Vector2.new(0.5, 0)
	rarityWord.Position = UDim2.new(0.5, 0, 0, 6)
	rarityWord.Size = UDim2.new(1, -2 * Ui.PAD, 0, LINE)
	rarityWord.ZIndex = 12
	local revealText = Ui.label(reveal, "Text", "", "Heading")
	revealText.Position = UDim2.fromOffset(Ui.PAD, LINE + 12 + REVEAL_ICON)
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
	oddsStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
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

	-- Waiting for the server's roll after Open (no second tap meanwhile).
	local waiting = false
	-- What the extra line does now.
	local onExtra: (() -> ())? = nil

	local function refresh()
		local state, today = BoxMenu.state()
		local pieces = DailyBoxRules.decodePieces(player:GetAttribute(ATTR.Pieces))
		local box = BoxMenu.readyBox()
		local ready = box ~= nil
		local left = DailyBoxRules.secondsLeft(math.floor(workspace:GetServerTimeNow()))
		-- One line each (the status has room for one beside the picture).
		if box == "Free" then
			status.Text = "Ready to open!"
			status.TextColor3 = COLOR.Coin
		elseif box == "Earned" then
			status.Text = "Earned roll ready!"
			status.TextColor3 = COLOR.Coin
		else
			status.Text = `Next box in {BoxMenu.timeText(left)}`
			status.TextColor3 = COLOR.Cream
		end
		Ui.paint(openButton, if ready and not waiting then COLOR.Good else COLOR.Off)

		local rows = {}
		for _, entry in DailyBoxRules.odds(pieces, DailyBoxRules.poolOf(player)) do
			table.insert(rows, {
				icon = DailyBoxRules.KINDS[entry.kind].icon :: any,
				text = DailyBoxRules.percent(entry.chance),
			})
		end
		odds.set(rows)
		-- The chips take one row, or two on a phone's scale (six, short): the list's own height, unscaled.
		local scale = menu.AbsoluteSize.Y / math.max(menu.Size.Y.Offset, 1)
		local oddsHeight = if scale > 0 then odds.frame.AbsoluteSize.Y / scale else LINE
		local yy = oddsY + math.max(LINE, math.ceil(oddsHeight)) + Ui.GAP
		local next = DailyBoxRules.nextPiece(pieces)
		piece.frame.Position = UDim2.fromOffset(Ui.PAD + 2, yy)
		if next then
			piece.set("Piece", `{Config.COSMETICS[next].name}: {pieces[next] or 0}/{DailyBoxRules.need(next)} pieces`)
		else
			piece.set("Piece", "Every box cosmetic finished!")
		end
		yy += LINE + Ui.GAP
		earned.frame.Position = UDim2.fromOffset(Ui.PAD + 2, yy)
		local rolls = if state then state.rolls else 0
		earned.set("Trophy", `Earned rolls: {rolls}/{Config.DAILY_BOX.banked} (win a Daily or Weekly)`)
		earned.label.TextColor3 = if rolls > 0 then COLOR.Coin else COLOR.Cream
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
		for _, part in { picture, status, openButton, details, odds.frame, piece.frame, earned.frame } :: { GuiObject } do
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
		local box = BoxMenu.readyBox()
		if waiting then
			return
		elseif box then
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
		local rarityKind: DailyBoxRules.Rarity = DailyBoxRules.RARITY[reward.kind] :: any
		local color = DailyBoxRules.RARITY_COLOR[rarityKind]
		local word = WORD[rarityKind]
		if not menu.Visible then
			AchievementToasts.push(`Daily box: {text}`, COLOR.Good, "Unlock")
			return
		end
		local seconds = DailyBoxRules.BUILDUP[rarityKind]
		local swing = SWING[rarityKind]
		-- The build-up: ticks closer together and swings wider as it goes, a rising tick each.
		local swingTween: Tween? = nil
		task.spawn(function()
			local started = os.clock()
			local side = 1
			local hinted = false
			while true do
				local t = (os.clock() - started) / seconds
				if t >= 1 then
					break
				end
				local gap = TICK_FIRST + (TICK_LAST - TICK_FIRST) * t
				side = -side
				local tween = TweenService:Create(
					chest,
					TweenInfo.new(gap, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
					{ Rotation = side * swing * (0.35 + 0.65 * t) }
				)
				swingTween = tween
				tween:Play()
				Sounds.play("TallyTick", nil, 0.8 + 0.7 * t)
				pictureStroke.Thickness = 2 + 3 * t
				if not hinted and os.clock() - started >= seconds - HINT then
					hinted = true
					TweenService:Create(pictureStroke, TweenInfo.new(0.2), { Color = color }):Play()
				end
				task.wait(gap)
			end
		end)
		task.delay(seconds, function()
			-- The lid pops: the chest jumps, a white flash fades.
			if swingTween then
				swingTween:Cancel()
			end
			chest.Rotation = 0
			chestScale.Scale = 1.3
			TweenService
				:Create(chestScale, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
				:Play()
			flash.BackgroundTransparency = 0.1
			TweenService:Create(flash, TweenInfo.new(0.35), { BackgroundTransparency = 1 }):Play()
			Sounds.play("CorkThunk", nil, 1.3)
			TweenService:Create(pictureStroke, TweenInfo.new(0.6), { Color = COLOR.Brass, Thickness = 2 }):Play()
			waiting = false
			oddsCard.Visible = false
			Icons.paint(revealIcon, DailyBoxRules.icon(reward) :: any)
			revealText.Text = text
			revealText.TextColor3 = color
			revealStroke.Color = color
			rarityWord.Text = word or ""
			rarityWord.TextColor3 = color
			reveal.Visible = menu.Visible
			if menu.Visible then
				-- The card pops in, overshooting a little.
				revealScale.Scale = 0.6
				TweenService:Create(
					revealScale,
					TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ Scale = 1 }
				):Play()
				Sounds.play(if reward.finished or word then "Achievement" else "Unlock")
				-- Rays behind a Rare or Epic reward.
				rays.Visible = word ~= nil
				for _, ray in rayParts do
					ray.BackgroundColor3 = color
				end
				-- Sparks fly out of the badge and fade.
				for index = 1, SPARKS do
					local spark = Instance.new("Frame")
					spark.Name = "Spark"
					spark.AnchorPoint = Vector2.new(0.5, 0.5)
					spark.Position = revealBadge.Position
					local size = math.random(6, 11)
					spark.Size = UDim2.fromOffset(size, size)
					spark.Rotation = math.random(0, 90)
					spark.BackgroundColor3 = if index % 3 == 0 then Color3.new(1, 1, 1) else color
					spark.BorderSizePixel = 0
					spark.ZIndex = 13
					spark.Parent = reveal
					local angle = (index + math.random()) / SPARKS * 2 * math.pi
					local reach = math.random(80, 150)
					local tween = TweenService:Create(
						spark,
						TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
						{
							Position = revealBadge.Position
								+ UDim2.fromOffset(math.cos(angle) * reach, math.sin(angle) * reach * 0.7),
							BackgroundTransparency = 1,
							Rotation = spark.Rotation + 180,
						}
					)
					tween.Completed:Once(function()
						spark:Destroy()
					end)
					tween:Play()
				end
				-- Cogs count up.
				if reward.kind == "Cogs" and reward.cogs then
					local total = reward.cogs
					local began = os.clock()
					task.spawn(function()
						while reveal.Visible do
							local t = math.min((os.clock() - began) / COUNT_UP, 1)
							revealText.Text = DailyBoxRules.describe({ kind = "Cogs", cogs = math.floor(total * t) })
							if t >= 1 then
								break
							end
							task.wait()
						end
						revealText.Text = text
					end)
				end
			else
				-- Shut during the build-up: the toast instead.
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
		setBox = function(_which: DailyBoxRules.Box)
			refresh()
		end,
	}
end

return BoxMenu
