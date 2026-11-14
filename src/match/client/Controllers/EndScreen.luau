--!strict
-- Shows the match result (win, loss or surrender), the wave it ended on, the team's score, the match stats'
-- highlights (StatsRules.highlights), the rewards: the player's rewards inbox (RewardRules.ATTR.Rewards: this run's
-- banked XP, Cogs and levels, plus any older ones not seen in the lobby yet), already saved, shown straight away
-- with no Accept (user 2026-11-05; RewardsView, "FORMS x2" with an XP multiplier, BoostRules.ATTR.XpMultiplier),
-- what banks later (an XP Boost bought here) added as it comes. The lobby's rewards panel (RewardsPanel) shows them
-- again behind its Accept, which empties the inbox. A Stats button opens all the stats (StatsView), and the
-- countdown back to the lobby, over a row of choices (user 2026-11-06): Lobby (go back now), after a won run below
-- the last stage the next stage (the leader picks it for the team, MatchRules.ATTR.NextStage/Leader,
-- RequestEndChoice; no countdown then, playtest 2026-11-12: players follow the leader or leave), after a win on a
-- map's last stage Endless when the leader has it open (EndlessRules.ATTR.Offer; the leader picks it, RequestEndChoice),
-- and after a first lost match since the tutorial Play the tutorial again (TutorialRules.ATTR.Offer).
-- Above that, Robux buttons: Keep It for each rented form placed this run (BoostRules.ATTR.KeepIt, RequestKeepIt;
-- "kept" once unlocked) and the XP Boost and Party XP Boost (RequestXpBoost), which count for this run too.
-- While the defeat buy-in is on offer (phase BuyIn) it shows the offer instead: buy ([Y], RequestBuyIn true)
-- or decline ([N]), the declines so far and the offer's timer. Reads the attributes MatchService sets (MatchRules.ATTR).
-- A cleared Endless leg shows "MAP CLEARED!", the run's waves and the next map until the team travels there; an
-- Endless run's end counts the waves of every leg.
-- Phone-first: the result and highlights on the left, the XP on the right, the countdown and Stats along the bottom.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local BoostRules = require(ReplicatedStorage.Shared.BoostRules)
local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local EndlessRules = require(ReplicatedStorage.Shared.EndlessRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RewardRules = require(ReplicatedStorage.Shared.RewardRules)
local RewardsView = require(ReplicatedStorage.Shared.RewardsView)
local StatsRules = require(ReplicatedStorage.Shared.StatsRules)
local StatsView = require(script.Parent.StatsView)
local TutorialWin = require(script.Parent.TutorialWin)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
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
-- The right column: the rewards (RewardsView, at most XP_ROWS form bars).
local XP_Y = Ui.PAD
local XP_ROWS = 4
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
	local rewardsView = RewardsView.new(panel, RIGHT_X, XP_Y, COLUMN, XP_ROWS)
	-- The inbox as it arrives; whether its fills have played; the right column's height.
	local inbox = RewardRules.empty()
	local revealed = false
	local rightHeight = 0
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
	-- Whether this is the tutorial match (TutorialRules.MATCH_ATTR).
	local function tutorial(): boolean
		return state:GetAttribute(TutorialRules.MATCH_ATTR) == true
	end
	-- The choices row: Lobby, the next stage and Endless, those that apply (`choices`).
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
	local endlessButton = Ui.button(panel, "Endless", "Endless")
	endlessButton.Activated:Connect(function()
		if state:GetAttribute(ATTR.NextRun) ~= nil then
			return
		elseif state:GetAttribute(ATTR.Leader) ~= player.UserId then
			Ui.toast("Your party leader picks whether to play Endless")
		else
			endChoice:FireServer("Endless")
		end
	end)
	local function choices(): { TextButton }
		local list = { lobbyButton }
		if state:GetAttribute(ATTR.NextStage) ~= nil then
			table.insert(list, nextButton)
		end
		-- After a won last stage whose leader has Endless open (EndlessRules.ATTR.Offer).
		if state:GetAttribute(EndlessRules.ATTR.Offer) == true then
			table.insert(list, endlessButton)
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
		local right = XP_Y + rightHeight
		local rowY = math.max(right, HIGHLIGHT_Y + 3 * HIGHLIGHT_HEIGHT) + Ui.GAP
		for i, button in keepButtons do
			button.Visible = keepForms[i] ~= nil
			Ui.placeInRow(button, WIDTH, i, #keepForms, rowY, Ui.TOUCH)
		end
		if #keepForms > 0 then
			rowY += Ui.TOUCH + Ui.GAP
		end
		if state:GetAttribute(ATTR.Range) ~= true and not tutorial() then
			for i, key in BOOSTS do
				Ui.placeInRow(boostButtons[key], WIDTH, i, #BOOSTS, rowY, Ui.TOUCH)
			end
			rowY += Ui.TOUCH + Ui.GAP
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
	-- The rented forms this run may keep: a button each.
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
			rightHeight = rewardsView.show(inbox, reveal, formsTitle())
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
	for _, name in { ATTR.NextStage, ATTR.Result, EndlessRules.ATTR.Offer } do
		state:GetAttributeChangedSignal(name):Connect(layoutResult)
	end
	player:GetAttributeChangedSignal(TutorialRules.ATTR.Offer):Connect(layoutResult)
	player:GetAttributeChangedSignal(EmblemRules.ATTR):Connect(layoutResult)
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
		-- After the tutorial's win celebration (TutorialWin).
		gui.Enabled = player:GetAttribute(ATTR.InMatch) == true
			and not TutorialWin.showing()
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
		local shown = choices()
		for _, button in { lobbyButton, nextButton, endlessButton, tutorialButton } do
			button.Visible = not offer and table.find(shown, button) ~= nil
		end
		local nextStage = state:GetAttribute(ATTR.NextStage)
		local sending = state:GetAttribute(ATTR.NextRun)
		local leads = state:GetAttribute(ATTR.Leader) == player.UserId
		nextButton.Text = if sending then `Starting stage {sending}…` else `Try stage {nextStage}`
		Ui.paint(nextButton, if leads and not sending then COLOR.Good else COLOR.Off, leads and not sending)
		endlessButton.Text = if sending then "Starting Endless…" else "Play Endless"
		Ui.paint(endlessButton, if leads and not sending then COLOR.Good else COLOR.Off, leads and not sending)
		statsButton.Visible = not offer
		statsButton.Text = `{Ui.key(StatsView.KEY.Name)}Stats`
		Ui.highlight(statsButton, StatsView.isOpen())
		for _, tag in highlightTags do
			tag.frame.Visible = not offer and tag.label.Text ~= ""
		end
		rewardsView.setVisible(not offer and not RewardRules.isEmpty(inbox))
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
		-- The test range and the tutorial match bank no XP.
		local banks = state:GetAttribute(ATTR.Range) ~= true and not tutorial()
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
		-- An Endless leg cleared shows the next map while the team travels; an Endless run's end counts every leg's waves.
		local leg = state:GetAttribute(EndlessRules.ATTR.Leg)
		local nextMap = MapRules.get(state:GetAttribute(EndlessRules.ATTR.Next))
		local before = state:GetAttribute(EndlessRules.ATTR.Waves) :: number? or 0
		local travelling = type(leg) == "number" and won and nextMap ~= nil
		titleLabel.Text = if travelling
			then "MAP CLEARED!"
			elseif won then "VICTORY!"
			elseif result == "Lost" then "DEFEAT"
			else "SURRENDERED"
		titleLabel.TextColor3 = if won then COLOR.Health else COLOR.Low
		-- A new emblem (ProgressService.EMBLEM_ATTR) takes the won run's line.
		-- A Weekly Challenge win's bonus names itself there instead.
		local emblem = player:GetAttribute("EmblemEarned")
		local weekly = state:GetAttribute(ChallengeRules.ATTR) ~= nil
		detailLabel.Text = if travelling and nextMap
			then `Endless · {before + wave} waves · Next: {nextMap.title}`
			elseif
				type(leg) == "number" and not won
			then `Endless over · {before + math.max(0, wave - 1)} waves cleared`
			elseif won and type(emblem) == "string" then (if weekly then `{emblem}!` else `New: {emblem}!`)
			elseif won then `All {wave} waves cleared`
			elseif result == "Lost" then `The Core fell on wave {wave}`
			else `The team gave up on wave {wave}`
		scoreTag.set("Trophy", tostring(state:GetAttribute(ATTR.Score) or 0))
		-- With the next stage on offer there's no countdown: say who picks it.
		local leader = Players:GetPlayerByUserId(state:GetAttribute(ATTR.Leader) :: number? or 0)
		local endlessOffer = state:GetAttribute(EndlessRules.ATTR.Offer) == true
		returnLabel.Text = if leaving
			then "Going to the lobby..."
			elseif travelling and nextMap then `Off to {nextMap.title} in {left}...`
			elseif sending then (if endlessOffer then "Off to Endless..." else "Off to the next stage...")
			elseif nextStage == nil and not endlessOffer then `Back to the lobby in {left}`
			elseif leads then "Play on or head back"
			elseif
				endlessOffer
			then `{if leader then leader.DisplayName else "The leader"} picks whether to play Endless`
			else `{if leader then leader.DisplayName else "The leader"} picks the next stage`
	end)
end

return EndScreen
