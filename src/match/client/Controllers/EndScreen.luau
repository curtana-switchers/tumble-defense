--!strict
-- Shows the match result (win, loss or surrender), the wave it ended on, the team's score, the match stats'
-- highlights (StatsRules.highlights), the rewards: the player's rewards inbox (RewardRules.ATTR.Rewards: this run's
-- banked XP, Cogs and levels, plus any older ones not seen in the lobby yet), already saved, shown straight away
-- with no Accept (user 2026-11-05; RewardsView, "FORMS x2" with an XP multiplier, BoostRules.ATTR.XpMultiplier),
-- what banks later (an XP Boost bought here) added as it comes. The lobby's rewards panel (RewardsPanel) shows them
-- again behind its Accept, which empties the inbox. A Stats button opens all the stats (StatsView), and the
-- countdown back to the lobby, over a row of choices (user 2026-11-06): Lobby (go back now), after a won run below
-- the last stage the next stage (the leader picks it for the team, MatchRules.ATTR.NextStage/Leader,
-- RequestEndChoice; no countdown then, playtest 2026-11-12: players follow the leader or leave), and after a first lost match since the tutorial Play the tutorial again (TutorialRules.ATTR.Offer).
-- Above that, one offer row (phones have room for one): the XP Boost and Party XP Boost (RequestXpBoost), which count
-- for this run too. Keep It (user 2026-11-14: try, then buy) is a pop-up over the result instead (user 2026-11-15),
-- Config.KEEP_IT_DELAY after it shows, once a run: the locked form used most this run (BoostRules.ATTR.KeepIt: a
-- rented trap, a Challenge kit form) with its tile, its run stats (kills, damage, combos, from the stats
-- snapshot) and two buttons: its Cog price (a confirm, then RequestKeepIt) and its Robux unlock (RobuxUnlock); its X
-- or keeping the form closes it.
-- While the defeat buy-in is on offer (phase BuyIn) it shows the offer instead: buy ([Y], RequestBuyIn true)
-- or decline ([N]); a player with a Second Chance in stock or its Cogs gets that first ([Y], RequestSecondChance;
-- Robux moves to [R]), the declines so far and the offer's timer. Reads the attributes MatchService sets (MatchRules.ATTR).
-- The score shares its line with the run's kind (Casual or Competitive, MatchRules.ATTR.RunKind; hold its icon for why).
-- When the result shows, its score tallies up with ticks, then the rewards' XP and Cogs, then their bars fill
-- (RewardsView, UiJuice.tally). Phone-first: the result and highlights on the left, the XP on the right, the countdown and Stats along the bottom.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local BoostRules = require(ReplicatedStorage.Shared.BoostRules)
local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local StockRules = require(ReplicatedStorage.Shared.StockRules)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local ConfirmBox = require(ReplicatedStorage.Shared.ConfirmBox)
local FormTile = require(ReplicatedStorage.Shared.FormTile)
local Icons = require(ReplicatedStorage.Shared.Icons)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RewardRules = require(ReplicatedStorage.Shared.RewardRules)
local RewardsView = require(ReplicatedStorage.Shared.RewardsView)
local RobuxUnlock = require(ReplicatedStorage.Shared.RobuxUnlock)
local StatsRules = require(ReplicatedStorage.Shared.StatsRules)
local StatsView = require(script.Parent.StatsView)
local TutorialWin = require(script.Parent.TutorialWin)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local UiJuice = require(ReplicatedStorage.Shared.UiJuice)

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
-- The right column: the rewards (RewardsView, at most XP_ROWS form bars).
local XP_Y = Ui.PAD
local XP_ROWS = 4
-- The buy-in offer (title and detail across the panel): its line and buttons under the detail line.
local OFFER_Y = SCORE_Y + 2
local OFFER_BUTTONS_Y = OFFER_Y + 30
local BUY_WIDTH = 330
local DECLINE_WIDTH = 170
-- With the free path shown (a stocked Second Chance, or the Cogs for one) the row is free, Robux, Decline.
local FREE_WIDTH = 250
local ROBUX_WIDTH = 230
local DECLINE_SMALL_WIDTH = 150
local ROBUX_KEY = Enum.KeyCode.R
local STATS_WIDTH = 180
-- The Keep It pop-up: its width, the form's tile, the stats row, and its Cog and Robux buttons.
local KEEP_WIDTH = 420
local KEEP_TILE = 96
local KEEP_TAGS_HEIGHT = 26
local KEEP_COGS_WIDTH = 150
local KEEP_ROBUX_WIDTH = 110
-- Seconds the score takes to tally, and the pause before the rewards' tally follows.
local SCORE_TALLY = 0.8
local TALLY_PAUSE = 0.15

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
	-- The world behind blurs, so the result reads over a bright map.
	Ui.blurs(panel)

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
	-- The score and the run's kind, centred on one line.
	local scoreRow = Instance.new("Frame")
	scoreRow.Name = "ScoreRow"
	scoreRow.BackgroundTransparency = 1
	scoreRow.Position = UDim2.fromOffset(Ui.PAD, SCORE_Y)
	scoreRow.Size = UDim2.fromOffset(COLUMN, SCORE_HEIGHT)
	scoreRow.Parent = panel
	local scoreList = Instance.new("UIListLayout")
	scoreList.FillDirection = Enum.FillDirection.Horizontal
	scoreList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	scoreList.VerticalAlignment = Enum.VerticalAlignment.Center
	scoreList.SortOrder = Enum.SortOrder.LayoutOrder
	scoreList.Padding = UDim.new(0, 3 * Ui.GAP)
	scoreList.Parent = scoreRow
	local scoreTag = Icons.tag(scoreRow, "Score", "Title")
	scoreTag.label.TextColor3 = COLOR.Coin
	local kindTag = Icons.tag(scoreRow, "RunKind", "Body")
	kindTag.frame.LayoutOrder = 1
	local kind = state:GetAttribute(ATTR.RunKind)
	local kindInfo = if type(kind) == "string" then MatchRules.KINDS[kind] else nil
	kindTag.frame.Visible = kindInfo ~= nil
	if kindInfo then
		kindTag.set(kindInfo.icon :: any, kind :: string)
		kindTag.label.TextColor3 = if kind == "Competitive" then COLOR.Coin else COLOR.Cream
	end
	local highlightTags: { Icons.Tag } = {}
	for i = 1, 3 do
		highlightTags[i] =
			columnTag(`Highlight{i}`, Ui.PAD, HIGHLIGHT_Y + (i - 1) * HIGHLIGHT_HEIGHT, HIGHLIGHT_HEIGHT, "Small")
	end
	-- A lost run's game tip (GameTip "Loss", TipService): what broke the Core and its counter, across the panel over
	-- the buttons; the server hears once it shows (RequestTipSeen).
	local lossTip = Icons.tag(panel, "LossTip", "Body")
	lossTip.frame.AnchorPoint = Vector2.new(0.5, 0)
	lossTip.frame.Visible = false
	lossTip.label.TextColor3 = COLOR.Coin
	local lossTipShown: boolean? = nil
	local rewardsView = RewardsView.new(panel, RIGHT_X, XP_Y, COLUMN, XP_ROWS)
	-- The inbox as it arrives; whether its fills have played; the right column's height.
	local inbox = RewardRules.empty()
	local revealed = false
	local rightHeight = 0
	-- The row over the return line: the two XP Boosts.
	local requestKeep, requestBoost = Remotes.get("RequestKeepIt"), Remotes.get("RequestXpBoost")
	-- Keep It's form (nil: none) and its pop-up over the result: title, X, tile, stats, Cog and Robux buttons.
	local keepForm: string? = nil
	local keepGui = Ui.screen("KeepIt", 11)
	keepGui.Enabled = false
	local keepPanel = Ui.panel(keepGui, "KeepIt")
	keepPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	keepPanel.Position = UDim2.fromScale(0.5, 0.5)
	Ui.scaled(keepPanel)
	Ui.backdrop(keepPanel)
	local keepTitle = Ui.label(keepPanel, "Title", nil, "Heading")
	-- Centred, clear of the X on both sides.
	keepTitle.Size = UDim2.fromOffset(KEEP_WIDTH - 2 * (Ui.PAD + Ui.TOUCH + Ui.GAP), Ui.TOUCH)
	keepTitle.Position = UDim2.fromOffset(Ui.PAD + Ui.TOUCH + Ui.GAP, Ui.PAD)
	local keepClose = Ui.closeButton(keepPanel)
	local keepTileY = Ui.HEADER
	local keepTile = FormTile.new(keepPanel, "KeepTile")
	keepTile.button.Position = UDim2.fromOffset((KEEP_WIDTH - KEEP_TILE) / 2, keepTileY)
	keepTile.button.Size = UDim2.fromOffset(KEEP_TILE, KEEP_TILE)
	local keepTagsY = keepTileY + KEEP_TILE + Ui.GAP
	local keepTags = Icons.tagList(keepPanel, "KeepStats", "Body", true)
	keepTags.frame.Position = UDim2.fromOffset(Ui.PAD, keepTagsY)
	keepTags.frame.Size = UDim2.fromOffset(KEEP_WIDTH - 2 * Ui.PAD, 0)
	local keepList = keepTags.frame:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	keepList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local keepButtonsY = keepTagsY + KEEP_TAGS_HEIGHT + Ui.GAP
	local keepButtonsX = (KEEP_WIDTH - KEEP_COGS_WIDTH - Ui.GAP - KEEP_ROBUX_WIDTH) / 2
	local keepCogs = Ui.button(keepPanel, "KeepCogs")
	keepCogs.Position = UDim2.fromOffset(keepButtonsX, keepButtonsY)
	keepCogs.Size = UDim2.fromOffset(KEEP_COGS_WIDTH, Ui.TOUCH)
	local keepRobux = Ui.button(keepPanel, "KeepRobux")
	keepRobux.Position = UDim2.fromOffset(keepButtonsX + KEEP_COGS_WIDTH + Ui.GAP, keepButtonsY)
	keepRobux.Size = UDim2.fromOffset(KEEP_ROBUX_WIDTH, Ui.TOUCH)
	keepPanel.Size = UDim2.fromOffset(KEEP_WIDTH, keepButtonsY + Ui.TOUCH + Ui.PAD)
	-- Closed with its X (once a run), and when the result first showed (the pop-up waits Config.KEEP_IT_DELAY).
	local keepClosed = false
	local resultSince: number? = nil
	-- The score as tallied so far (nil: the real one).
	local scoreShown: number? = nil
	keepClose.Activated:Connect(function()
		keepClosed = true
		keepGui.Enabled = false
	end)
	-- The local player's record of this run, once the stats snapshot arrives (for Keep It's stats).
	local ownRecord: StatsRules.PlayerRecord? = nil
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
	-- Whether this is the tutorial match (TutorialRules.MATCH_ATTR).
	local function tutorial(): boolean
		return state:GetAttribute(TutorialRules.MATCH_ATTR) == true
	end
	-- The choices row: Lobby, the next stage and the tutorial, those that apply (`choices`).
	local endChoice = Remotes.get("RequestEndChoice")
	local lobbyButton = Ui.button(panel, "Lobby", "Lobby")
	-- Pressed Lobby: the teleport takes a few seconds, so say it's on its way instead of the countdown
	-- (playtest 2026-11-07: it looked like the button waited for the timer).
	local leaving = false
	lobbyButton.Activated:Connect(function()
		-- Not once the team is on its way to the next run: the server takes no pick then.
		if leaving or state:GetAttribute(ATTR.NextRun) ~= nil then
			return
		end
		leaving = true
		lobbyButton.Text = "Going..."
		Ui.paint(lobbyButton, COLOR.Grey)
		endChoice:FireServer("Lobby")
	end)
	local nextButton = Ui.button(panel, "NextStage")
	nextButton.Activated:Connect(function()
		local nextStage = state:GetAttribute(ATTR.NextStage)
		if state:GetAttribute(ATTR.NextRun) ~= nil then
			return
		elseif state:GetAttribute(ATTR.Leader) ~= player.UserId then
			Ui.toast(`Your party leader picks whether to play stage {nextStage}`)
		else
			endChoice:FireServer("NextStage")
		end
	end)
	-- After a first lost match: the tutorial again (TutorialRules.ATTR.Offer, set by the server once).
	local tutorialButton = Ui.button(panel, "Tutorial", "Play the tutorial again")
	Ui.paint(tutorialButton, COLOR.Blue)
	tutorialButton.Activated:Connect(function()
		endChoice:FireServer("Tutorial")
	end)
	local function choices(): { TextButton }
		local list = { lobbyButton }
		if state:GetAttribute(ATTR.NextStage) ~= nil then
			table.insert(list, nextButton)
		end
		if player:GetAttribute(TutorialRules.ATTR.Offer) == true then
			table.insert(list, tutorialButton)
		end
		return list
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
	-- The free path (user 2026-11-17): a stocked Second Chance, or one bought with Cogs and used at once.
	local freeButton = Ui.button(panel, "Free")
	-- Coloured as Keep It's Cog button.
	Ui.paint(freeButton, COLOR.Good)
	freeButton.Size = UDim2.fromOffset(FREE_WIDTH, Ui.TOUCH)
	-- Lays the offer's buttons out in a centred row: with the free path first, or Robux and Decline alone.
	local function placeOfferButtons(free: boolean)
		local row: { { button: TextButton, width: number } } = if free
			then {
				{ button = freeButton, width = FREE_WIDTH },
				{ button = buyButton, width = ROBUX_WIDTH },
				{ button = declineButton, width = DECLINE_SMALL_WIDTH },
			}
			else { { button = buyButton, width = BUY_WIDTH }, { button = declineButton, width = DECLINE_WIDTH } }
		local total = (#row - 1) * Ui.GAP
		for _, entry in row do
			total += entry.width
		end
		local x = (WIDTH - total) / 2
		for _, entry in row do
			entry.button.Position = UDim2.fromOffset(x, OFFER_BUTTONS_Y)
			entry.button.Size = UDim2.fromOffset(entry.width, Ui.TOUCH)
			x += entry.width + Ui.GAP
		end
		freeButton.Visible = free
	end
	placeOfferButtons(false)
	local statusLabel = Ui.line(panel, "Status", OFFER_BUTTONS_Y + Ui.TOUCH + 6, 22, nil, "Small")
	local offerHeight = OFFER_BUTTONS_Y + Ui.TOUCH + 6 + 22 + Ui.PAD
	local resultHeight = 0
	local function owned(id: string): boolean
		return UnlockRules.has(UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks)), id)
	end
	-- Whether XP banks (not in the test range or the tutorial match), so the XP Boosts are offered.
	local function banks(): boolean
		return state:GetAttribute(ATTR.Range) ~= true and not tutorial()
	end
	-- Whether Keep It is on offer: a form this run may keep that isn't owned yet.
	local function keeping(): boolean
		return keepForm ~= nil and not owned(keepForm)
	end
	-- Lays out the form XP rows under the account XP (right column), then the return line and Stats button along
	-- the bottom, under the taller column.
	local function layoutResult()
		local right = XP_Y + rightHeight
		local rowY = math.max(right, HIGHLIGHT_Y + 3 * HIGHLIGHT_HEIGHT) + Ui.GAP
		-- One offer row: the XP Boosts (not where XP doesn't bank).
		if banks() then
			for i, key in BOOSTS do
				Ui.placeInRow(boostButtons[key], WIDTH, i, #BOOSTS, rowY, Ui.TOUCH)
			end
			rowY += Ui.TOUCH + Ui.GAP
		end
		if lossTipShown ~= nil then
			lossTip.frame.Position = UDim2.fromOffset(WIDTH / 2, rowY)
			rowY += lossTip.frame.Size.Y.Offset + Ui.GAP
		end
		local shown = choices()
		for i, button in shown do
			Ui.placeInRow(button, WIDTH, i, #shown, rowY, Ui.TOUCH)
		end
		rowY += Ui.TOUCH + Ui.GAP
		returnLabel.Position = UDim2.fromOffset(Ui.PAD, rowY)
		returnLabel.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - STATS_WIDTH - Ui.GAP, Ui.TOUCH)
		statsButton.Position = UDim2.fromOffset(WIDTH - Ui.PAD, rowY)
		statsButton.Size = UDim2.fromOffset(STATS_WIDTH, Ui.TOUCH)
		resultHeight = rowY + Ui.TOUCH + Ui.PAD
	end

	gui.Parent = player:WaitForChild("PlayerGui")
	keepGui.Parent = gui.Parent

	Remotes.get("GameTip").OnClientEvent:Connect(function(id: string, icon: string, text: string)
		if id == "Loss" and lossTipShown == nil then
			lossTip.set(icon :: any, text)
			lossTipShown = false
			layoutResult()
		end
	end)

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
	-- Locked form `id`'s Cog price for this player now, its discount note, and whether they can pay it.
	local function keepPrice(id: string): (number, string, boolean)
		local attributes = player:GetAttributes()
		local unlocks = UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks])
		local bought = attributes[UnlockRules.ATTR.Bought] :: number? or 0
		local cogs = attributes[AccountRules.ATTR.Cogs] :: number? or 0
		local deals = UnlockRules.dealsOf(player.UserId, attributes, workspace:GetServerTimeNow())
		local kept = UnlockRules.keptOf(attributes)
		local price = UnlockRules.price(id, bought, unlocks, deals, kept)
		return price, UnlockRules.discountNote(id, unlocks, deals, kept), cogs >= price
	end
	-- Keep It with Cogs: a confirm first (a big spend), or a toast when short.
	local function keepWithCogs(id: string)
		if owned(id) then
			return
		end
		local price, note, affords = keepPrice(id)
		if not affords then
			Ui.toast(`Not enough Cogs · need {price}{note}`)
			return
		end
		ConfirmBox.ask({
			icon = "Cog",
			title = StatsRules.formName(id),
			text = `Keep it for good: {price} Cogs{note}`,
			action = `{price} Cogs`,
			onConfirm = function()
				local _, _, still = keepPrice(id)
				if still and not owned(id) then
					requestKeep:FireServer(id)
				end
			end,
		})
	end
	keepCogs.Activated:Connect(function()
		if keepForm then
			keepWithCogs(keepForm)
		end
	end)
	keepRobux.Activated:Connect(function()
		if keepForm and not owned(keepForm) then
			RobuxUnlock.buy(keepForm)
		end
	end)
	-- The form this run may keep (Config.KEEP_IT_SHOWN is 1).
	local function showKeep()
		keepForm = BoostRules.decode(player:GetAttribute(BoostRules.ATTR.KeepIt))[1]
		local key = keepForm and UnlockRules.robuxProduct(keepForm)
		keepRobux:SetAttribute("Product", key)
		keepTile.button.Name = if keepForm then `Keep{keepForm}` else "KeepTile"
		layoutResult()
	end
	player:GetAttributeChangedSignal(BoostRules.ATTR.KeepIt):Connect(showKeep)
	showKeep()
	-- The forms' title: "FORMS x2" with an XP multiplier (passes and boosts, ProgressService).
	local function formsTitle(): string
		local multiplier = player:GetAttribute(BoostRules.ATTR.XpMultiplier)
		return if type(multiplier) == "number" and multiplier > 1 then `FORMS x{multiplier}` else "FORMS"
	end
	-- The rewards (nothing with an empty inbox); the fills and chimes play the first time they show at the end.
	local function showRewards()
		if RewardRules.isEmpty(inbox) then
			rightHeight = 0
		else
			local reveal = not revealed and state:GetAttribute(ATTR.Phase) == "Ended"
			revealed = revealed or reveal
			-- After the score's tally (it starts when the result shows).
			local after = math.max(0, (resultSince or os.clock()) + SCORE_TALLY + TALLY_PAUSE - os.clock())
			rightHeight = rewardsView.show(inbox, reveal, formsTitle(), after)
		end
		layoutResult()
	end
	local function onInbox()
		inbox = RewardRules.decode(player:GetAttribute(RewardRules.ATTR.Rewards))
		showRewards()
	end
	player:GetAttributeChangedSignal(RewardRules.ATTR.Rewards):Connect(onInbox)
	player:GetAttributeChangedSignal(BoostRules.ATTR.XpMultiplier):Connect(showRewards)
	-- Banked before the phase turned Ended: show (and reveal) them now.
	state:GetAttributeChangedSignal(ATTR.Phase):Connect(showRewards)
	onInbox()
	for _, name in { ATTR.NextStage, ATTR.Result } do
		state:GetAttributeChangedSignal(name):Connect(layoutResult)
	end
	player:GetAttributeChangedSignal(TutorialRules.ATTR.Offer):Connect(layoutResult)
	player:GetAttributeChangedSignal(EmblemRules.ATTR):Connect(layoutResult)
	StatsView.onSnapshot(function(snapshot)
		if state:GetAttribute(ATTR.Phase) == "Ended" then
			showHighlights(snapshot)
			for _, entry in snapshot.players do
				if entry.userId == player.UserId then
					ownRecord = entry.record
				end
			end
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
	-- The free path open to this player: "Stock" with how many are stocked, "Cogs" when they can buy one, or nil.
	local secondChance = Remotes.get("RequestSecondChance")
	local function freePath(): (string?, number)
		local stocked = StockRules.decode(player:GetAttribute(StockRules.ATTR.Stock)).SecondChance or 0
		if stocked > 0 then
			return "Stock", stocked
		end
		local cogs = player:GetAttribute(AccountRules.ATTR.Cogs) :: number? or 0
		return if cogs >= (StockRules.cogPrice("SecondChance") :: number) then "Cogs" else nil, 0
	end
	local function chooseFree()
		if offering() and freePath() then
			secondChance:FireServer()
			Sounds.play("ShopBuy")
		end
	end
	freeButton.Activated:Connect(chooseFree)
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
			-- The first button's key: the free path when shown, else Robux.
			if freePath() then
				chooseFree()
			else
				choose(true)
			end
		elseif input.KeyCode == ROBUX_KEY and freePath() then
			choose(true)
		elseif input.KeyCode == DECLINE_KEY then
			choose(false)
		end
	end)

	RunService.Heartbeat:Connect(function()
		local phase = state:GetAttribute(ATTR.Phase)
		local result = state:GetAttribute(ATTR.Result)
		local offer = phase == "BuyIn"
		-- After the tutorial's win celebration (TutorialWin).
		gui.Enabled = player:GetAttribute(ATTR.InMatch) == true
			and not TutorialWin.showing()
			and (offer or phase == "Ended" and (result == "Won" or result == "Lost" or result == "Surrendered"))
		if not gui.Enabled then
			keepGui.Enabled = false
			resultSince = nil
			scoreShown = nil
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
		local shown = choices()
		for _, button in { lobbyButton, nextButton, tutorialButton } do
			button.Visible = not offer and table.find(shown, button) ~= nil
		end
		local nextStage = state:GetAttribute(ATTR.NextStage)
		local sending = state:GetAttribute(ATTR.NextRun)
		local leads = state:GetAttribute(ATTR.Leader) == player.UserId
		nextButton.Text = if sending then `Starting stage {sending}…` else `Try stage {nextStage}`
		Ui.paint(nextButton, if leads and not sending then COLOR.Good else COLOR.Off, leads and not sending)
		statsButton.Visible = not offer
		statsButton.Text = `{Ui.key(StatsView.KEY.Name)}Stats`
		Ui.highlight(statsButton, StatsView.isOpen())
		for _, tag in highlightTags do
			tag.frame.Visible = not offer and tag.label.Text ~= ""
		end
		rewardsView.setVisible(not offer and not RewardRules.isEmpty(inbox))
		scoreRow.Visible = not offer
		lossTip.frame.Visible = not offer and lossTipShown ~= nil
		if lossTip.frame.Visible and lossTipShown == false then
			lossTipShown = true
			Remotes.get("RequestTipSeen"):FireServer("Loss")
		end
		if offer then
			resultSince = nil
			scoreShown = nil
		elseif not resultSince then
			resultSince = os.clock()
			local since = resultSince
			UiJuice.tally(state:GetAttribute(ATTR.Score) :: number? or 0, SCORE_TALLY, function(value)
				if resultSince == since then
					scoreShown = value
				end
			end, function()
				if resultSince == since then
					scoreShown = nil
				end
			end)
		end
		local keep = not offer
			and keeping()
			and not keepClosed
			and os.clock() - (resultSince or math.huge) >= Config.KEEP_IT_DELAY
		keepGui.Enabled = keep
		if keep and keepForm then
			keepTile.set(keepForm, { preview = true })
			keepTitle.Text = `Keep {StatsRules.formName(keepForm)}?`
			local formRecord = ownRecord and ownRecord.forms[keepForm]
			local tagRows: { Icons.TagRow } = {}
			if formRecord then
				table.insert(tagRows, { icon = "Skull", text = StatsRules.short(formRecord.kills) })
				table.insert(tagRows, { icon = "Damage", text = StatsRules.short(StatsRules.damage(formRecord)) })
				if formRecord.combos > 0 then
					table.insert(tagRows, { icon = "Combo", text = StatsRules.short(formRecord.combos) })
				end
			end
			if #tagRows == 0 then
				table.insert(tagRows, { text = "Yours for good, every run" })
			end
			keepTags.set(tagRows)
			local price, _, affords = keepPrice(keepForm)
			keepCogs.Text = `{price} Cogs`
			Ui.paint(keepCogs, if affords then COLOR.Good else COLOR.Off, affords)
			keepRobux.Text = RobuxUnlock.priceText(keepForm)
			Ui.paint(keepRobux, COLOR.Robux)
		end
		for key, button in boostButtons do
			button.Visible = not offer and banks()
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
		local from, stocked = freePath()
		placeOfferButtons(offer and from ~= nil)
		if offer then
			titleLabel.Text = "THE CORE FELL"
			titleLabel.TextColor3 = COLOR.Low
			detailLabel.Text = `Retry wave {wave} from its start?`
			offerLabel.Text = "One Second Chance saves the whole team"
			local declined = player:GetAttribute(ATTR.BuyInDeclined) == true
			local price = Products.priceText("Product", "BuyIn")
			if from then
				local cogs = CosmeticRules.formatCount(StockRules.cogPrice("SecondChance") :: number)
				freeButton.Text = if from == "Stock"
					then `{Ui.key(BUY_KEY.Name)}Use one · {stocked} left`
					else `{Ui.key(BUY_KEY.Name)}{cogs} Cogs`
				buyButton.Text = `{Ui.key(ROBUX_KEY.Name)}{price}`
			else
				buyButton.Text = `{Ui.key(BUY_KEY.Name)}Second Chance · {price}`
			end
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
		-- A new emblem (ProgressService.EMBLEM_ATTR) takes the won run's line.
		-- A Challenge win's bonus names itself there instead.
		local emblem = player:GetAttribute("EmblemEarned")
		local weekly = state:GetAttribute(ChallengeRules.ATTR) ~= nil
		detailLabel.Text = if won and type(emblem) == "string"
			then (if weekly then `{emblem}!` else `New: {emblem}!`)
			elseif won then `All {wave} waves cleared`
			elseif result == "Lost" then `The Core fell on wave {wave}`
			else `The team gave up on wave {wave}`
		scoreTag.set("Trophy", tostring(scoreShown or state:GetAttribute(ATTR.Score) or 0))
		-- With the next stage on offer there's no countdown: say who picks it.
		local leader = Players:GetPlayerByUserId(state:GetAttribute(ATTR.Leader) :: number? or 0)
		returnLabel.Text = if leaving
			then "Going to the lobby..."
			elseif sending then "Off to the next stage..."
			elseif nextStage == nil then `Back to the lobby in {left}`
			elseif leads then "Play on or head back"
			else `{if leader then leader.DisplayName else "The leader"} picks the next stage`
	end)
end

return EndScreen
