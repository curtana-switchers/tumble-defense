--!strict
-- Match HUD for players in a match. Top middle: wave and phase, the build countdown or enemies left, and a Core
-- HP bar that flashes on hits; beside it the coin counter with a "+N" pop on gains and the team's score under it;
-- below it the Ready button
-- (with the ready count, key F) in the build phase. A banner announces each wave and each cleared wave.
-- Bottom right (top left on touch screens): Surrender (key P), which needs a second press within
-- CONFIRM_TIME to start a vote (RequestSurrender). While a vote runs, a panel in its place shows the tally and
-- time left with Yes/No buttons (keys Y and N). Each button shows its key with a keyboard, since the mouse is usually locked.
-- On touch screens the Ready button is the big one in the touch controls instead (TouchControls, with the ready
-- count, not while placing), Surrender is fingertip-tall and the vote panel is a row with big Yes/No buttons.
-- Hidden once the match ends (EndScreen takes over). Reads the attributes MatchService sets (MatchRules.ATTR).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local BuildController = require(script.Parent.BuildController)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(script.Parent.Parent.Sounds)
local TouchControls = require(script.Parent.TouchControls)
local Ui = require(ReplicatedStorage.Shared.Ui)

local ATTR = MatchRules.ATTR
local COLOR = Ui.COLOR
local FLASH_TIME = 0.3
local POP_TIME = 1
local BANNER_TIME = 2.5
local CONFIRM_TIME = 3
local READY_KEY = Enum.KeyCode.F
local SURRENDER_KEY = Enum.KeyCode.P
local YES_KEY = Enum.KeyCode.Y
local NO_KEY = Enum.KeyCode.N
-- The vote panel on touch screens: its width and the width of its text, in panel pixels.
local TOUCH_VOTE_WIDTH = 420
local TOUCH_VOTE_TEXT = 190

local MatchHud = {}

local function number(instance: Instance, name: string): number
	local value = instance:GetAttribute(name)
	return if typeof(value) == "number" then value else 0
end

function MatchHud.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local setReady = Remotes.get("RequestSetReady")
	local surrender = Remotes.get("RequestSurrender")

	local gui = Ui.screen("MatchHud")
	gui.Enabled = false

	local panel = Ui.panel(gui, "Status")
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.new(0.5, 0, 0, Ui.MARGIN)
	panel.Size = UDim2.fromOffset(320, 108)
	Ui.scaled(panel)
	local phaseLabel = Ui.line(panel, "Phase", 6, 24)
	local timerLabel = Ui.line(panel, "Timer", 32, 34)

	Ui.gem(panel, UDim.new(0, 24), UDim.new(0, 85), 26)
	local coreBar, coreFill, coreLabel = Ui.bar(panel, "CoreBar")
	coreBar.Position = UDim2.fromOffset(42, 72)
	coreBar.Size = UDim2.new(1, -54, 0, 26)

	-- Beside the status panel, clear of the player list in the top right.
	local coinsPanel = Ui.panel(panel, "Coins")
	coinsPanel.Position = UDim2.new(1, 8, 0, 0)
	coinsPanel.Size = UDim2.fromOffset(140, 44)
	Ui.coin(coinsPanel, UDim.new(0, 24), UDim.new(0.5, 0), 26)
	local coinsLabel = Ui.label(coinsPanel, "Amount")
	coinsLabel.Position = UDim2.fromOffset(42, 6)
	coinsLabel.Size = UDim2.new(1, -50, 0, 32)
	coinsLabel.TextColor3 = COLOR.Coin
	local popLabel = Ui.line(coinsPanel, "Gain", 48, 24)
	popLabel.TextColor3 = COLOR.Coin

	local scorePanel = Ui.panel(panel, "Score")
	scorePanel.Position = UDim2.new(1, 8, 0, 76)
	scorePanel.Size = UDim2.fromOffset(140, 36)
	local scoreLabel = Ui.line(scorePanel, "Amount", 4, 28)

	local readyButton = Ui.button(panel, "Ready")
	readyButton.AnchorPoint = Vector2.new(0.5, 0)
	readyButton.Position = UDim2.new(0.5, 0, 1, 8)
	readyButton.Size = UDim2.fromOffset(180, 40)

	local banner = Ui.label(gui, "Banner")
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.3)
	banner.Size = UDim2.new(1, 0, 0, 70)
	Ui.scaled(banner)
	local bannerSub = Ui.label(banner, "Sub")
	bannerSub.Position = UDim2.fromOffset(0, 72)
	bannerSub.Size = UDim2.new(1, 0, 0, 32)

	local surrenderButton = Ui.button(gui, "Surrender")
	Ui.scaled(surrenderButton)

	local votePanel = Ui.panel(gui, "SurrenderVote")
	Ui.scaled(votePanel)
	local voteTitle = Ui.line(votePanel, "Title", 6, 30, "SURRENDER?")
	local voteLabel = Ui.line(votePanel, "Tally", 38, 24)
	local yesButton = Ui.button(votePanel, "Yes")
	local noButton = Ui.button(votePanel, "No")

	-- Bottom right; top left on touch screens, whose bottom corners are for touch controls.
	Ui.onLayout(function(touch)
		surrenderButton.Size = UDim2.fromOffset(170, Ui.tap(36))
		if touch then
			-- Title and tally on the left, Yes and No beside them.
			votePanel.Size = UDim2.fromOffset(TOUCH_VOTE_WIDTH, Ui.TAP + 2 * Ui.PAD)
			voteTitle.Size = UDim2.fromOffset(TOUCH_VOTE_TEXT, 40)
			voteTitle.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD)
			voteLabel.Size = UDim2.fromOffset(TOUCH_VOTE_TEXT, 30)
			voteLabel.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD + 44)
			local each = (TOUCH_VOTE_WIDTH - TOUCH_VOTE_TEXT - 3 * Ui.PAD - Ui.GAP) / 2
			local x = TOUCH_VOTE_TEXT + 2 * Ui.PAD
			yesButton.Position = UDim2.fromOffset(x, Ui.PAD)
			noButton.Position = UDim2.fromOffset(x + each + Ui.GAP, Ui.PAD)
			yesButton.Size = UDim2.fromOffset(each, Ui.TAP)
			noButton.Size = yesButton.Size
		else
			votePanel.Size = UDim2.fromOffset(240, 124)
			voteTitle.Size = UDim2.new(1, -2 * Ui.PAD, 0, 30)
			voteTitle.Position = UDim2.fromOffset(Ui.PAD, 6)
			voteLabel.Size = UDim2.new(1, -2 * Ui.PAD, 0, 24)
			voteLabel.Position = UDim2.fromOffset(Ui.PAD, 38)
			yesButton.Position = UDim2.fromOffset(10, 72)
			yesButton.Size = UDim2.new(0.5, -15, 0, 40)
			noButton.Position = UDim2.new(0.5, 5, 0, 72)
			noButton.Size = UDim2.new(0.5, -15, 0, 40)
		end
		for _, corner in { surrenderButton, votePanel } :: { GuiObject } do
			corner.AnchorPoint = if touch then Vector2.zero else Vector2.one
			corner.Position = if touch
				then UDim2.fromOffset(Ui.MARGIN, Ui.MARGIN)
				else UDim2.new(1, -Ui.MARGIN, 1, -Ui.MARGIN)
		end
	end)

	local confirmUntil = 0
	local function toggleReady()
		setReady:FireServer(player:GetAttribute(ATTR.Ready) ~= true)
	end
	local function pressSurrender()
		if workspace:GetServerTimeNow() < number(state, ATTR.SurrenderReadyAt) then
			return
		end
		if os.clock() < confirmUntil then
			confirmUntil = 0
			surrender:FireServer(true)
		else
			confirmUntil = os.clock() + CONFIRM_TIME
		end
	end
	local function castVote(yes: boolean)
		surrender:FireServer(yes)
	end
	readyButton.Activated:Connect(toggleReady)
	local touchReady = TouchControls.add("Ready", "UpperSecond")
	touchReady.Activated:Connect(toggleReady)
	surrenderButton.Activated:Connect(pressSurrender)
	yesButton.Activated:Connect(function()
		castVote(true)
	end)
	noButton.Activated:Connect(function()
		castVote(false)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not gui.Enabled then
			return
		end
		if input.KeyCode == READY_KEY and readyButton.Visible then
			toggleReady()
		elseif input.KeyCode == SURRENDER_KEY and surrenderButton.Visible then
			pressSurrender()
		elseif input.KeyCode == YES_KEY and votePanel.Visible then
			castVote(true)
		elseif input.KeyCode == NO_KEY and votePanel.Visible then
			castVote(false)
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")

	local flashAt, popAt, bannerAt = -math.huge, -math.huge, -math.huge
	local lastPhase = state:GetAttribute(ATTR.Phase)
	local lastCore = number(state, ATTR.CoreHp)
	local lastCoins = number(player, BuildRules.ATTR.Coins)
	local gained = 0

	state:GetAttributeChangedSignal(ATTR.CoreHp):Connect(function()
		local hp = number(state, ATTR.CoreHp)
		if hp < lastCore then
			flashAt = os.clock()
		end
		lastCore = hp
	end)
	player:GetAttributeChangedSignal(BuildRules.ATTR.Coins):Connect(function()
		local coins = number(player, BuildRules.ATTR.Coins)
		if coins > lastCoins then
			gained = if os.clock() - popAt < POP_TIME then gained + coins - lastCoins else coins - lastCoins
			popAt = os.clock()
		end
		lastCoins = coins
	end)
	state:GetAttributeChangedSignal(ATTR.Phase):Connect(function()
		local phase = state:GetAttribute(ATTR.Phase)
		local wave, waveCount = number(state, ATTR.Wave), number(state, ATTR.WaveCount)
		local wasBuyIn = lastPhase == "BuyIn"
		lastPhase = phase
		if phase == "Build" and wasBuyIn then
			local by = state:GetAttribute(ATTR.BuyInBy)
			banner.Text = "SECOND CHANCE"
			banner.TextColor3 = COLOR.Build
			bannerSub.Text = if typeof(by) == "string"
				then `{by} saved the team · Rebuild for wave {wave}`
				else `Rebuild for wave {wave}`
			Sounds.play("WaveCleared")
		elseif phase == "Combat" then
			banner.Text = `WAVE {wave}`
			banner.TextColor3 = COLOR.Combat
			bannerSub.Text = if wave >= waveCount then "Final wave!" else ""
			Sounds.play("WaveStart")
		elseif phase == "Build" and wave > 1 then
			banner.Text = `WAVE {wave - 1} CLEARED`
			banner.TextColor3 = COLOR.Build
			bannerSub.Text = "Build phase"
			Sounds.play("WaveCleared")
		else
			return
		end
		bannerAt = os.clock()
	end)

	RunService.Heartbeat:Connect(function()
		local phase = state:GetAttribute(ATTR.Phase)
		gui.Enabled = player:GetAttribute(ATTR.InMatch) == true and (phase == "Build" or phase == "Combat")
		touchReady.Visible = gui.Enabled and phase == "Build" and not BuildController.isPlacing()
		if not gui.Enabled then
			return
		end
		local time = workspace:GetServerTimeNow()
		local clock = os.clock()
		local wave, waveCount = number(state, ATTR.Wave), number(state, ATTR.WaveCount)
		local endsAt = number(state, ATTR.PhaseEndsAt)
		local isBuild = phase == "Build"

		phaseLabel.Text = `WAVE {wave}/{waveCount} · {if isBuild then "BUILD" else "COMBAT"}`
		phaseLabel.TextColor3 = if isBuild then COLOR.Build else COLOR.Combat
		if isBuild then
			timerLabel.Text = if endsAt > 0
				then MatchRules.formatTime(MatchRules.secondsLeft(endsAt, time))
				else "Ready up!"
		else
			local left = number(state, ATTR.EnemiesLeft)
			timerLabel.Text = `{left} {if left == 1 then "enemy" else "enemies"} left`
		end

		local hp, maxHp = number(state, ATTR.CoreHp), number(state, ATTR.CoreMaxHp)
		local share = if maxHp > 0 then math.clamp(hp / maxHp, 0, 1) else 0
		local flash = 1 - math.clamp((clock - flashAt) / FLASH_TIME, 0, 1)
		coreFill.Size = UDim2.fromScale(share, 1)
		coreFill.Visible = share > 0
		coreFill.BackgroundColor3 = COLOR.Low:Lerp(COLOR.Health, share):Lerp(Color3.new(1, 1, 1), flash)
		coreLabel.Text = `CORE {math.ceil(hp)}/{maxHp}`

		coinsLabel.Text = tostring(number(player, BuildRules.ATTR.Coins))
		scoreLabel.Text = `SCORE {number(state, ATTR.Score)}`
		local pop = math.clamp((clock - popAt) / POP_TIME, 0, 1)
		popLabel.Visible = pop < 1
		popLabel.Text = `+{gained}`
		popLabel.TextTransparency = pop
		popLabel.TextStrokeTransparency = 0.35 + 0.65 * pop

		local ready = player:GetAttribute(ATTR.Ready) == true
		readyButton.Visible = isBuild and not Ui.touchOnly()
		local readyWord = if ready then "UNREADY" else "READY"
		readyButton.Text =
			`{Ui.key(READY_KEY.Name)}{readyWord} {number(state, ATTR.ReadyCount)}/{number(state, ATTR.PlayerCount)}`
		Ui.paint(readyButton, if ready then COLOR.Bad else COLOR.Good)
		touchReady.Text = `{readyWord}\n{number(state, ATTR.ReadyCount)}/{number(state, ATTR.PlayerCount)}`
		Ui.paint(touchReady, if ready then COLOR.Bad else COLOR.Good)

		local fade = math.clamp((clock - bannerAt) / BANNER_TIME, 0, 1) ^ 3
		banner.Visible = fade < 1
		banner.TextTransparency = fade
		banner.TextStrokeTransparency = 0.35 + 0.65 * fade
		bannerSub.TextTransparency = fade
		bannerSub.TextStrokeTransparency = 0.35 + 0.65 * fade

		local voteEndsAt = number(state, ATTR.SurrenderEndsAt)
		local voting = voteEndsAt > 0
		votePanel.Visible = voting
		surrenderButton.Visible = not voting
		if voting then
			local vote = player:GetAttribute(ATTR.SurrenderVote)
			voteLabel.Text = `Yes {number(state, ATTR.SurrenderYes)}/{MatchRules.surrenderNeeded(
				number(state, ATTR.PlayerCount)
			)} · No {number(state, ATTR.SurrenderNo)} · {MatchRules.secondsLeft(voteEndsAt, time)}s`
			yesButton.Text = `{Ui.key(YES_KEY.Name)}YES`
			noButton.Text = `{Ui.key(NO_KEY.Name)}NO`
			Ui.paint(yesButton, if vote == true then COLOR.Bad else nil)
			Ui.paint(noButton, if vote == false then COLOR.Blue else nil)
			confirmUntil = 0
		else
			local wait = MatchRules.secondsLeft(number(state, ATTR.SurrenderReadyAt), time)
			local confirming = clock < confirmUntil
			local key = Ui.key(SURRENDER_KEY.Name)
			surrenderButton.Text = if wait > 0
				then `{key}Surrender {MatchRules.formatTime(wait)}`
				elseif confirming then `{key}Again to confirm`
				else `{key}Surrender`
			Ui.paint(surrenderButton, if confirming then COLOR.Bad else nil, wait == 0)
			surrenderButton.AutoButtonColor = wait == 0
		end
	end)
end

return MatchHud
