--!strict
-- Shows the match result (win, loss or surrender), the wave it ended on, the team's score, the match stats'
-- highlights (StatsRules.highlights), the account XP and Cogs the match banked (AccountXp: a bar that fills up, and on a
-- level-up a gold LEVEL UP! line with the reward track's payout and a chime), the form XP the match banked (FormXp: each form's bar, level and XP gained,
-- most gained first; past the cap the bar fills toward the next mastery star; above them, while a season runs and
-- this match gave season XP (SeasonRules.ATTR.Season since the client started), a Season bar: tier, XP into the next
-- and XP gained, gold when a tier was reached; "FORMS x2" with an XP multiplier,
-- BoostRules.ATTR.XpMultiplier), a Stats button that opens all the stats (StatsView), and the countdown back to the lobby.
-- Above that, Robux buttons: Keep It for each Preview form placed this run (BoostRules.ATTR.KeepIt, RequestKeepIt;
-- "kept" once unlocked) and the XP Boost and Party XP Boost (RequestXpBoost), which count for this run too.
-- While the defeat buy-in is on offer (phase BuyIn) it shows the offer instead: buy ([Y], RequestBuyIn true)
-- or decline ([N]), the declines so far and the offer's timer. Reads the attributes MatchService sets (MatchRules.ATTR).
-- Phone-first: the result and highlights on the left, the XP on the right, the countdown and Stats along the bottom.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local BoostRules = require(ReplicatedStorage.Shared.BoostRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LevelRules = require(ReplicatedStorage.Shared.LevelRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SeasonRules = require(ReplicatedStorage.Shared.SeasonRules)
local StatsRules = require(ReplicatedStorage.Shared.StatsRules)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local StatsView = require(script.Parent.StatsView)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)

local ATTR = MatchRules.ATTR
local BOOSTS = { "XpBoost", "PartyXpBoost" }
local COLOR = Ui.COLOR
local BUY_KEY = Enum.KeyCode.Y
local DECLINE_KEY = Enum.KeyCode.N
local WIDTH = 720
-- Each column's width; the left one's lines: title, detail, score, then the highlights.
local COLUMN = (WIDTH - 2 * Ui.PAD - Ui.GAP) / 2
local RIGHT_X = Ui.PAD + COLUMN + Ui.GAP
local TITLE_Y = 6
local TITLE_HEIGHT = 56
local DETAIL_Y = TITLE_Y + TITLE_HEIGHT
local DETAIL_HEIGHT = 24
local SCORE_Y = DETAIL_Y + DETAIL_HEIGHT
local SCORE_HEIGHT = 30
local HIGHLIGHT_Y = SCORE_Y + SCORE_HEIGHT + 4
local HIGHLIGHT_HEIGHT = 22
-- The right column: the account XP (a title, a bar and on a level-up the rewards line), then the form XP rows: a
-- title, then at most XP_ROWS bars.
local XP_Y = Ui.PAD
local REWARD_HEIGHT = 34
-- How long the account bar takes to fill.
local FILL_TIME = 0.8
local XP_TITLE = 18
local XP_ROWS = 4
local XP_HEIGHT = 22
local XP_GAP = 4
-- The buy-in offer (title and detail across the panel): its line and buttons under the detail line.
local OFFER_Y = SCORE_Y + 2
local OFFER_BUTTONS_Y = OFFER_Y + 30
local BUY_WIDTH = 330
local DECLINE_WIDTH = 170
local STATS_WIDTH = 180

local EndScreen = {}

function EndScreen.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local buyIn = Remotes.get("RequestBuyIn")

	local gui = Ui.screen("EndScreen", 10)
	gui.Enabled = false

	local panel = Ui.panel(gui, "Result")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.45)
	panel.Size = UDim2.fromOffset(WIDTH, 0)
	Ui.scaled(panel)

	-- A label in the left (`x` = Ui.PAD) or right (RIGHT_X) column.
	local function columnLine(
		name: string,
		x: number,
		y: number,
		height: number,
		text: string?,
		role: Ui.TextRole?
	): TextLabel
		local label = Ui.label(panel, name, text, role)
		label.Position = UDim2.fromOffset(x, y)
		label.Size = UDim2.fromOffset(COLUMN, height)
		return label
	end
	local titleLabel = columnLine("Title", Ui.PAD, TITLE_Y, TITLE_HEIGHT, nil, "Hero")
	titleLabel.TextWrapped = false
	local detailLabel = columnLine("Detail", Ui.PAD, DETAIL_Y, DETAIL_HEIGHT, nil, "Heading")
	-- An icon tag centred in the left (`x` = Ui.PAD) or right (RIGHT_X) column, `y` down and `height` tall.
	local function columnTag(name: string, x: number, y: number, height: number, role: Ui.TextRole): Icons.Tag
		local tag = Icons.tag(panel, name, role)
		tag.frame.AnchorPoint = Vector2.new(0.5, 0.5)
		tag.frame.Position = UDim2.fromOffset(x + COLUMN / 2, y + height / 2)
		return tag
	end
	local scoreTag = columnTag("Score", Ui.PAD, SCORE_Y, SCORE_HEIGHT, "Title")
	scoreTag.label.TextColor3 = COLOR.Coin
	local highlightTags: { Icons.Tag } = {}
	for i = 1, 3 do
		highlightTags[i] =
			columnTag(`Highlight{i}`, Ui.PAD, HIGHLIGHT_Y + (i - 1) * HIGHLIGHT_HEIGHT, HIGHLIGHT_HEIGHT, "Small")
	end
	local accountTitle = columnTag("AccountTitle", RIGHT_X, XP_Y, XP_TITLE, "Small")
	accountTitle.set("Xp", "ACCOUNT")
	accountTitle.label.TextColor3 = COLOR.Brass
	local accountTrough, accountFill = Ui.bar(panel, "AccountXp")
	accountTrough.Position = UDim2.fromOffset(RIGHT_X, XP_Y + XP_TITLE)
	accountTrough.Size = UDim2.fromOffset(COLUMN, XP_HEIGHT)
	local accountTags = Icons.barTags(accountTrough)
	local rewardLabel = columnLine("Rewards", RIGHT_X, XP_Y + XP_TITLE + XP_HEIGHT + XP_GAP, REWARD_HEIGHT, "", "Small")
	rewardLabel.TextColor3 = COLOR.Coin
	-- Shown: the account bar, and the rewards line.
	local account, rewarded = false, false
	-- The season bar, under them: its tags start with the Season icon in place of a title.
	local seasonTrough, seasonFill = Ui.bar(panel, "SeasonXp")
	seasonTrough.Size = UDim2.fromOffset(COLUMN, XP_HEIGHT)
	seasonTrough.Visible = false
	local seasonTags = Icons.barTags(seasonTrough)
	local seasonShown = false
	local xpTitle = columnTag("XpTitle", RIGHT_X, XP_Y, XP_TITLE, "Small")
	xpTitle.set("Xp", "FORMS")
	xpTitle.label.TextColor3 = COLOR.Brass
	local xpBars = {}
	for i = 1, XP_ROWS do
		local trough, fill = Ui.bar(panel, `Xp{i}`)
		trough.Size = UDim2.fromOffset(COLUMN, XP_HEIGHT)
		xpBars[i] = { trough = trough, fill = fill, tags = Icons.barTags(trough) }
	end
	local xpRows = 0
	-- Robux rows over the return line: Keep It buttons (made as forms come), then the two XP Boosts.
	local requestKeep, requestBoost = Remotes.get("RequestKeepIt"), Remotes.get("RequestXpBoost")
	local keepForms: { string } = {}
	local keepButtons: { TextButton } = {}
	local function purchase(key: string, send: () -> ())
		local problem = Products.unavailable("Product", key)
		if problem then
			Ui.toast(problem)
		else
			send()
		end
	end
	local boostButtons: { [string]: TextButton } = {}
	for _, key in BOOSTS do
		local button = Ui.button(panel, key)
		Ui.paint(button, COLOR.Robux)
		button:SetAttribute("Product", key)
		button.Activated:Connect(function()
			purchase(key, function()
				requestBoost:FireServer(key)
			end)
		end)
		boostButtons[key] = button
	end
	local returnLabel = Ui.label(panel, "Return")
	returnLabel.TextXAlignment = Enum.TextXAlignment.Left
	local statsButton = Ui.button(panel, "Stats")
	statsButton.AnchorPoint = Vector2.new(1, 0)
	statsButton.Activated:Connect(StatsView.toggle)
	local offerLabel = Ui.line(panel, "Offer", OFFER_Y, 26)
	local buyButton = Ui.button(panel, "Buy")
	Ui.paint(buyButton, COLOR.Robux)
	-- Held or hovered, it says what Second Chance does (IconTips).
	buyButton:SetAttribute("Product", "BuyIn")
	local declineButton = Ui.button(panel, "Decline")
	local buttonsX = (WIDTH - BUY_WIDTH - DECLINE_WIDTH - Ui.GAP) / 2
	buyButton.Position = UDim2.fromOffset(buttonsX, OFFER_BUTTONS_Y)
	buyButton.Size = UDim2.fromOffset(BUY_WIDTH, Ui.TOUCH)
	declineButton.Position = UDim2.fromOffset(buttonsX + BUY_WIDTH + Ui.GAP, OFFER_BUTTONS_Y)
	declineButton.Size = UDim2.fromOffset(DECLINE_WIDTH, Ui.TOUCH)
	local statusLabel = Ui.line(panel, "Status", OFFER_BUTTONS_Y + Ui.TOUCH + 6, 22, nil, "Small")
	local offerHeight = OFFER_BUTTONS_Y + Ui.TOUCH + 6 + 22 + Ui.PAD
	local resultHeight = 0
	-- Lays out the form XP rows under the account XP (right column), then the return line and Stats button along
	-- the bottom, under the taller column.
	local function layoutResult()
		local seasonY = XP_Y
			+ (if account then XP_TITLE + XP_HEIGHT + XP_GAP else 0)
			+ (if account and rewarded then REWARD_HEIGHT else 0)
		seasonTrough.Position = UDim2.fromOffset(RIGHT_X, seasonY)
		seasonTrough.Visible = seasonShown
		local formY = seasonY + if seasonShown then XP_HEIGHT + XP_GAP else 0
		xpTitle.frame.Position = UDim2.fromOffset(RIGHT_X + COLUMN / 2, formY + XP_TITLE / 2)
		for i, bar in xpBars do
			bar.trough.Position = UDim2.fromOffset(RIGHT_X, formY + XP_TITLE + (i - 1) * (XP_HEIGHT + XP_GAP))
		end
		local right = formY + if xpRows > 0 then XP_TITLE + xpRows * (XP_HEIGHT + XP_GAP) else 0
		local rowY = math.max(right, HIGHLIGHT_Y + 3 * HIGHLIGHT_HEIGHT) + Ui.GAP
		for i, button in keepButtons do
			button.Visible = keepForms[i] ~= nil
			Ui.placeInRow(button, WIDTH, i, #keepForms, rowY, Ui.TOUCH)
		end
		if #keepForms > 0 then
			rowY += Ui.TOUCH + Ui.GAP
		end
		if state:GetAttribute(ATTR.Range) ~= true then
			for i, key in BOOSTS do
				Ui.placeInRow(boostButtons[key], WIDTH, i, #BOOSTS, rowY, Ui.TOUCH)
			end
			rowY += Ui.TOUCH + Ui.GAP
		end
		returnLabel.Position = UDim2.fromOffset(Ui.PAD, rowY)
		returnLabel.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - STATS_WIDTH - Ui.GAP, Ui.TOUCH)
		statsButton.Position = UDim2.fromOffset(WIDTH - Ui.PAD, rowY)
		statsButton.Size = UDim2.fromOffset(STATS_WIDTH, Ui.TOUCH)
		resultHeight = rowY + Ui.TOUCH + Ui.PAD
	end

	gui.Parent = player:WaitForChild("PlayerGui")

	-- The highlights, filled once the match's stats arrive after it ends.
	local function showHighlights(snapshot: StatsRules.Snapshot)
		local highlights = StatsRules.highlights(snapshot)
		for i, tag in highlightTags do
			local highlight = highlights[i]
			if highlight then
				tag.set(highlight.icon :: any, `{highlight.name} · {StatsRules.short(highlight.value)}`)
			else
				tag.set(nil, "")
			end
		end
	end
	-- The banked form XP, most gained first.
	local function showXp(gains: { LevelRules.Gain })
		table.sort(gains, function(a, b)
			return a.gained > b.gained
		end)
		xpRows = math.min(#gains, XP_ROWS)
		local anyRaised = false
		for i, bar in xpBars do
			local gain = gains[i]
			bar.trough.Visible = gain ~= nil
			if gain then
				local before = LevelRules.level(gain.xp - gain.gained)
				local after, into, need = LevelRules.level(gain.xp)
				local levels = if after > before then `{before} → {after}` else tostring(after)
				local starsBefore = LevelRules.stars(gain.xp - gain.gained)
				local stars, starInto, starNeed = LevelRules.stars(gain.xp)
				local tags: { Icons.TagRow } =
					{ { text = StatsRules.formName(gain.form) }, { icon = "Level", text = levels } }
				-- Past the cap the bar fills toward the next mastery star instead.
				local raised = after > before
				if need == 0 then
					into, need = starInto, starNeed
					raised = raised or stars > starsBefore
					local mark = if stars > starsBefore then `{starsBefore} → {stars}` else tostring(stars)
					table.insert(tags, { icon = "Star", text = mark .. if starNeed == 0 then " MAX" else "" })
				end
				table.insert(tags, { icon = "Xp", text = `+{gain.gained}` })
				bar.tags.set(tags)
				bar.fill.Size = UDim2.fromScale(if need == 0 then 1 else into / need, 1)
				bar.fill.BackgroundColor3 = if raised then COLOR.Coin else COLOR.Build
				anyRaised = anyRaised or raised
			end
		end
		if anyRaised then
			Sounds.play("FormLevelUp")
		end
		xpTitle.frame.Visible = xpRows > 0
		layoutResult()
	end
	showXp({})
	-- The Preview forms this run may keep: a button each.
	local function showKeep()
		keepForms = BoostRules.decode(player:GetAttribute(BoostRules.ATTR.KeepIt))
		for i, form in keepForms do
			if not keepButtons[i] then
				local button = Ui.button(panel, `Keep{i}`)
				button:SetAttribute("Product", "KeepIt")
				button.Activated:Connect(function()
					local id = keepForms[i]
					if
						id
						and not UnlockRules.has(UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks)), id)
					then
						purchase("KeepIt", function()
							requestKeep:FireServer(id)
						end)
					end
				end)
				keepButtons[i] = button
			end
			keepButtons[i].Name = `Keep{form}`
		end
		layoutResult()
	end
	player:GetAttributeChangedSignal(BoostRules.ATTR.KeepIt):Connect(showKeep)
	showKeep()
	-- The banked account XP: the bar fills from where it was (to the top first on a level-up), and a level-up
	-- shows what the track paid.
	local function showAccount(gain: AccountRules.Gain?)
		account = gain ~= nil
		rewarded = false
		if gain then
			local before, intoBefore, needBefore = AccountRules.level(gain.xp - gain.gained)
			local after, into, need = AccountRules.level(gain.xp)
			rewarded = after > before
			local tags: { Icons.TagRow } = if rewarded
				then { { icon = "Level", text = `{before} → {after}` } }
				else { { icon = "Level", text = tostring(after) }, { text = `{into}/{need}` } }
			table.insert(tags, { icon = "Xp", text = `+{gain.gained}` })
			if gain.cogs > 0 then
				table.insert(tags, { icon = "Cog", text = `+{gain.cogs}` })
			end
			accountTags.set(tags)
			accountFill.BackgroundColor3 = if rewarded then COLOR.Coin else COLOR.Build
			accountFill.Size = UDim2.fromScale(intoBefore / needBefore, 1)
			local info = TweenInfo.new(FILL_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
			if rewarded then
				local top = TweenService:Create(accountFill, info, { Size = UDim2.fromScale(1, 1) })
				top.Completed:Connect(function()
					accountFill.Size = UDim2.fromScale(0, 1)
					TweenService:Create(accountFill, info, { Size = UDim2.fromScale(into / need, 1) }):Play()
					local payout = AccountRules.describe(gain.rewards)
					rewardLabel.Text = if payout ~= "" then `LEVEL UP! {payout}` else "LEVEL UP!"
					rewardLabel.Rotation = 4
					TweenService:Create(rewardLabel, TweenInfo.new(0.5, Enum.EasingStyle.Elastic), { Rotation = 0 })
						:Play()
					Sounds.play("LevelUp")
				end)
				rewardLabel.Text = ""
				top:Play()
			else
				TweenService:Create(accountFill, info, { Size = UDim2.fromScale(into / need, 1) }):Play()
			end
		end
		layoutResult()
	end
	showAccount(nil)
	Remotes.get("AccountXp").OnClientEvent:Connect(function(gain)
		local valid: AccountRules.Gain? = nil
		if type(gain) == "table" and type(gain.xp) == "number" and type(gain.gained) == "number" then
			local rewards = {}
			if type(gain.rewards) == "table" then
				for _, reward in gain.rewards do
					if type(reward) == "table" and type(reward.level) == "number" and type(reward.cogs) == "number" then
						table.insert(rewards, reward)
					end
				end
			end
			local cogs = if type(gain.cogs) == "number" then gain.cogs else 0
			valid = { xp = gain.xp, gained = gain.gained, cogs = cogs, rewards = rewards }
		end
		showAccount(valid)
	end)
	Remotes.get("FormXp").OnClientEvent:Connect(function(gains)
		-- Passes and boosts multiplied it (ProgressService).
		local multiplier = Players.LocalPlayer:GetAttribute(BoostRules.ATTR.XpMultiplier)
		xpTitle.set("Xp", if type(multiplier) == "number" and multiplier > 1 then `FORMS x{multiplier}` else "FORMS")
		local valid = {}
		if type(gains) == "table" then
			for _, gain in gains do
				if
					type(gain) == "table"
					and type(gain.form) == "string"
					and type(gain.xp) == "number"
					and type(gain.gained) == "number"
				then
					table.insert(valid, gain)
				end
			end
		end
		showXp(valid)
	end)
	-- The season XP this match gave: the season and XP when the client started (or the profile first loaded), then
	-- the bar from the change since, once the match ends. A new season starting counts from 0.
	local seasonAttr = SeasonRules.ATTR.Season
	local startN: number?, startXp: number? = nil, nil
	local function showSeason()
		local value = player:GetAttribute(seasonAttr)
		if value == nil then
			return
		end
		local n, xp = SeasonRules.decode(value)
		if startN == nil then
			startN, startXp = n, xp
		end
		local from = if n == startN then startXp :: number else 0
		local gained = xp - from
		local shown = Config.SEASONS[n] ~= nil and gained > 0 and state:GetAttribute(ATTR.Phase) == "Ended"
		if shown then
			local before = SeasonRules.tier(from)
			local tier, into, need = SeasonRules.tier(xp)
			local rose = tier > before
			seasonTags.set({
				{ icon = "Season", text = if rose then `{before} → {tier}` else tostring(tier) },
				{ text = `{into}/{need}` },
				{ icon = "Xp", text = `+{gained}` },
			})
			seasonFill.BackgroundColor3 = if rose then COLOR.Coin else COLOR.Build
			seasonFill.Size = UDim2.fromScale(into / need, 1)
		end
		if shown ~= seasonShown then
			seasonShown = shown
			layoutResult()
		end
	end
	showSeason()
	player:GetAttributeChangedSignal(seasonAttr):Connect(showSeason)
	state:GetAttributeChangedSignal(ATTR.Phase):Connect(showSeason)
	StatsView.onSnapshot(function(snapshot)
		if state:GetAttribute(ATTR.Phase) == "Ended" then
			showHighlights(snapshot)
		end
	end)
	local asked = false

	local function offering(): boolean
		return gui.Enabled and state:GetAttribute(ATTR.Phase) == "BuyIn"
	end
	local function choose(buy: boolean)
		if not offering() then
			return
		end
		local problem = if buy then Products.unavailable("Product", "BuyIn") else nil
		if problem then
			Ui.toast(problem)
		else
			buyIn:FireServer(buy)
		end
	end
	buyButton.Activated:Connect(function()
		choose(true)
	end)
	declineButton.Activated:Connect(function()
		choose(false)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		elseif input.KeyCode == BUY_KEY then
			choose(true)
		elseif input.KeyCode == DECLINE_KEY then
			choose(false)
		end
	end)

	RunService.Heartbeat:Connect(function()
		local phase = state:GetAttribute(ATTR.Phase)
		local result = state:GetAttribute(ATTR.Result)
		local offer = phase == "BuyIn"
		gui.Enabled = player:GetAttribute(ATTR.InMatch) == true
			and (offer or phase == "Ended" and (result == "Won" or result == "Lost" or result == "Surrendered"))
		if not gui.Enabled then
			return
		end
		if not offer and not asked then
			asked = true
			StatsView.request()
		end
		local won = result == "Won"
		local wave = state:GetAttribute(ATTR.Wave) :: number? or 0
		local endsAt = state:GetAttribute(ATTR.PhaseEndsAt) :: number? or 0
		local left = MatchRules.secondsLeft(endsAt, workspace:GetServerTimeNow())
		panel.Size = UDim2.fromOffset(WIDTH, if offer then offerHeight else resultHeight)
		-- The offer's title and detail run across the panel; the result's stay in the left column.
		local lineWidth = if offer then WIDTH - 2 * Ui.PAD else COLUMN
		titleLabel.Size = UDim2.fromOffset(lineWidth, TITLE_HEIGHT)
		detailLabel.Size = UDim2.fromOffset(lineWidth, DETAIL_HEIGHT)
		returnLabel.Visible = not offer
		statsButton.Visible = not offer
		statsButton.Text = `{Ui.key(StatsView.KEY.Name)}Stats`
		Ui.highlight(statsButton, StatsView.isOpen())
		for _, tag in highlightTags do
			tag.frame.Visible = not offer and tag.label.Text ~= ""
		end
		accountTitle.frame.Visible = not offer and account
		accountTrough.Visible = not offer and account
		rewardLabel.Visible = not offer and account and rewarded
		xpTitle.frame.Visible = not offer and xpRows > 0
		for i, bar in xpBars do
			bar.trough.Visible = not offer and i <= xpRows
		end
		scoreTag.frame.Visible = not offer
		local unlocks = UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks))
		for i, button in keepButtons do
			local form = keepForms[i]
			button.Visible = not offer and form ~= nil
			if form then
				local kept = UnlockRules.has(unlocks, form)
				button.Text = if kept
					then `{StatsRules.formName(form)} kept ✓`
					else `Keep {StatsRules.formName(form)} · {Products.priceText("Product", "KeepIt")}`
				Ui.paint(button, if kept then COLOR.Off else COLOR.Robux, not kept)
			end
		end
		-- The test range and training bank no XP.
		local banks = state:GetAttribute(ATTR.Range) ~= true
		for key, button in boostButtons do
			button.Visible = not offer and banks
			local label = if key == "XpBoost" then "XP" else "Party XP"
			button.Text =
				`{label} x{Config.XP_BOOST.multiplier} · {Config.XP_BOOST.seconds // 60} min · {Products.priceText(
					"Product",
					key
				)}`
		end
		offerLabel.Visible = offer
		buyButton.Visible = offer
		declineButton.Visible = offer
		statusLabel.Visible = offer
		if offer then
			titleLabel.Text = "THE CORE FELL"
			titleLabel.TextColor3 = COLOR.Low
			detailLabel.Text = `Retry wave {wave} from its start?`
			offerLabel.Text = "One purchase saves the whole team"
			local declined = player:GetAttribute(ATTR.BuyInDeclined) == true
			buyButton.Text = `{Ui.key(BUY_KEY.Name)}Second Chance · {Products.priceText("Product", "BuyIn")}`
			declineButton.Text = if declined then "Declined" else `{Ui.key(DECLINE_KEY.Name)}Decline`
			Ui.paint(declineButton, if declined then COLOR.Off else COLOR.Bad, not declined)
			local players = 0
			for _, other in Players:GetPlayers() do
				if other:GetAttribute(ATTR.InMatch) == true then
					players += 1
				end
			end
			local declines = state:GetAttribute(ATTR.BuyInDeclines) :: number? or 0
			statusLabel.Text = `{declines}/{players} declined · Ends in {left}s`
			return
		end
		titleLabel.Text = if won then "VICTORY!" elseif result == "Lost" then "DEFEAT" else "SURRENDERED"
		titleLabel.TextColor3 = if won then COLOR.Health else COLOR.Low
		detailLabel.Text = if won
			then `All {wave} waves cleared`
			elseif result == "Lost" then `The Core fell on wave {wave}`
			else `The team gave up on wave {wave}`
		scoreTag.set("Trophy", tostring(state:GetAttribute(ATTR.Score) or 0))
		returnLabel.Text = `Back to the lobby in {left}`
	end)
end

return EndScreen
