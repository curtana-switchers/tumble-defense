--!strict
-- Shows the match result (win, loss or surrender), the wave it ended on, the team's score, the match stats'
-- highlights (StatsRules.highlights), the account XP and Cogs the match banked (AccountXp: a bar that fills up, and on a
-- level-up a gold LEVEL UP! line with the reward track's payout and a chime), the form XP the match banked (FormXp: each form's bar, level and XP gained,
-- most gained first; past the cap the bar fills toward the next mastery star), a Stats button that opens all the stats (StatsView), and the countdown back to the lobby.
-- While the defeat buy-in is on offer (phase BuyIn) it shows the offer instead: buy ([Y], RequestBuyIn true)
-- or decline ([N]), the declines so far and the offer's timer. Reads the attributes MatchService sets (MatchRules.ATTR).
-- Phone-first: the result and highlights on the left, the XP on the right, the countdown and Stats along the bottom.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local LevelRules = require(ReplicatedStorage.Shared.LevelRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StatsRules = require(ReplicatedStorage.Shared.StatsRules)
local Sounds = require(script.Parent.Parent.Sounds)
local StatsView = require(script.Parent.StatsView)
local Ui = require(ReplicatedStorage.Shared.Ui)

local ATTR = MatchRules.ATTR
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
	local scoreLabel = columnLine("Score", Ui.PAD, SCORE_Y, SCORE_HEIGHT, nil, "Title")
	scoreLabel.TextColor3 = COLOR.Coin
	local highlightLabels = {}
	for i = 1, 3 do
		highlightLabels[i] =
			columnLine(`Highlight{i}`, Ui.PAD, HIGHLIGHT_Y + (i - 1) * HIGHLIGHT_HEIGHT, HIGHLIGHT_HEIGHT, nil, "Small")
	end
	local accountTitle = columnLine("AccountTitle", RIGHT_X, XP_Y, XP_TITLE, "ACCOUNT XP", "Small")
	accountTitle.TextColor3 = COLOR.Brass
	local accountTrough, accountFill, accountLabel = Ui.bar(panel, "AccountXp")
	accountTrough.Position = UDim2.fromOffset(RIGHT_X, XP_Y + XP_TITLE)
	accountTrough.Size = UDim2.fromOffset(COLUMN, XP_HEIGHT)
	Ui.text(accountLabel, "Small")
	local rewardLabel = columnLine("Rewards", RIGHT_X, XP_Y + XP_TITLE + XP_HEIGHT + XP_GAP, REWARD_HEIGHT, "", "Small")
	rewardLabel.TextColor3 = COLOR.Coin
	-- Shown: the account bar, and the rewards line.
	local account, rewarded = false, false
	local xpTitle = columnLine("XpTitle", RIGHT_X, XP_Y, XP_TITLE, "FORM XP", "Small")
	xpTitle.TextColor3 = COLOR.Brass
	local xpBars = {}
	for i = 1, XP_ROWS do
		local trough, fill, label = Ui.bar(panel, `Xp{i}`)
		trough.Size = UDim2.fromOffset(COLUMN, XP_HEIGHT)
		Ui.text(label, "Small")
		xpBars[i] = { trough = trough, fill = fill, label = label }
	end
	local xpRows = 0
	local returnLabel = Ui.label(panel, "Return")
	returnLabel.TextXAlignment = Enum.TextXAlignment.Left
	local statsButton = Ui.button(panel, "Stats")
	statsButton.AnchorPoint = Vector2.new(1, 0)
	statsButton.Activated:Connect(StatsView.toggle)
	local offerLabel = Ui.line(panel, "Offer", OFFER_Y, 26)
	local buyButton = Ui.button(panel, "Buy")
	Ui.paint(buyButton, COLOR.Robux)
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
		local formY = XP_Y
			+ (if account then XP_TITLE + XP_HEIGHT + XP_GAP else 0)
			+ (if account and rewarded then REWARD_HEIGHT else 0)
		xpTitle.Position = UDim2.fromOffset(RIGHT_X, formY)
		for i, bar in xpBars do
			bar.trough.Position = UDim2.fromOffset(RIGHT_X, formY + XP_TITLE + (i - 1) * (XP_HEIGHT + XP_GAP))
		end
		local right = formY + if xpRows > 0 then XP_TITLE + xpRows * (XP_HEIGHT + XP_GAP) else 0
		local rowY = math.max(right, HIGHLIGHT_Y + 3 * HIGHLIGHT_HEIGHT) + Ui.GAP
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
		for i, label in highlightLabels do
			local highlight = highlights[i]
			label.Text = if highlight
				then `{highlight.title}: {highlight.name} · {StatsRules.short(highlight.value)}`
				else ""
		end
	end
	-- The banked form XP, most gained first.
	local function showXp(gains: { LevelRules.Gain })
		table.sort(gains, function(a, b)
			return a.gained > b.gained
		end)
		xpRows = math.min(#gains, XP_ROWS)
		for i, bar in xpBars do
			local gain = gains[i]
			bar.trough.Visible = gain ~= nil
			if gain then
				local before = LevelRules.level(gain.xp - gain.gained)
				local after, into, need = LevelRules.level(gain.xp)
				local levels = if after > before then `Lv {before} → {after}` else `Lv {after}`
				local starsBefore = LevelRules.stars(gain.xp - gain.gained)
				local stars, starInto, starNeed = LevelRules.stars(gain.xp)
				-- Past the cap the bar fills toward the next mastery star instead.
				local mark = ""
				local raised = after > before
				if need == 0 then
					into, need = starInto, starNeed
					raised = raised or stars > starsBefore
					mark = if stars > starsBefore
						then ` · ★{starsBefore} → {stars}`
						elseif stars > 0 then ` · ★{stars}`
						else ""
					mark ..= if starNeed == 0 then " MAX" else ""
				end
				bar.label.Text = `{StatsRules.formName(gain.form)} · {levels}{mark} · +{gain.gained} XP`
				bar.fill.Size = UDim2.fromScale(if need == 0 then 1 else into / need, 1)
				bar.fill.BackgroundColor3 = if raised then COLOR.Coin else COLOR.Build
			end
		end
		xpTitle.Visible = xpRows > 0
		layoutResult()
	end
	showXp({})
	-- The banked account XP: the bar fills from where it was (to the top first on a level-up), and a level-up
	-- shows what the track paid.
	local function showAccount(gain: AccountRules.Gain?)
		account = gain ~= nil
		rewarded = false
		if gain then
			local before, intoBefore, needBefore = AccountRules.level(gain.xp - gain.gained)
			local after, into, need = AccountRules.level(gain.xp)
			rewarded = after > before
			local cogs = if gain.cogs > 0 then ` · +{gain.cogs} Cogs` else ""
			accountLabel.Text = if rewarded
				then `Lv {before} → {after} · +{gain.gained} XP{cogs}`
				else `Lv {after} · {into}/{need} · +{gain.gained} XP{cogs}`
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
		for _, label in highlightLabels do
			label.Visible = not offer
		end
		accountTitle.Visible = not offer and account
		accountTrough.Visible = not offer and account
		rewardLabel.Visible = not offer and account and rewarded
		xpTitle.Visible = not offer and xpRows > 0
		for i, bar in xpBars do
			bar.trough.Visible = not offer and i <= xpRows
		end
		scoreLabel.Visible = not offer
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
		scoreLabel.Text = `Score {state:GetAttribute(ATTR.Score) or 0}`
		returnLabel.Text = `Back to the lobby in {left}`
	end)
end

return EndScreen
