--!strict
-- Match HUD for players in a match. Top middle: wave and phase, the build countdown (clock) or enemies left
-- (skull), and a Core HP bar that flashes on hits; beside it the coin counter with a "+N" pop on gains and the team's score under it,
-- which turns gold with a "COMBO xN +score" line under it on Combo Multiplier kills (the first one of a match also
-- shows a hint under the panel); on its other side, while the team's Overclock has time left (OfferRules), its
-- combat time left and buyer (paused outside combat); below it the Ready button
-- (with the ready count, key F) in the build phase, and under it a warning when the coming wave brings a boss
-- (BossNext); in its place in combat, the boss's name and HP bar while one is out. The shop opens below this
-- stack (`bottom`). A banner announces each wave and each cleared wave.
-- Bottom right (top left on touch screens): the Stats button (key Tab held, StatsView), the Perks button (key Z,
-- PerksView) and Surrender (key P), which needs a second press within
-- CONFIRM_TIME to start a vote (RequestSurrender). While a vote runs, a panel in its place shows the tally and
-- time left with Yes/No buttons (keys Y and N). Each button shows its key with a keyboard, since the mouse is usually locked.
-- On touch screens the Ready button is the big one in the touch controls instead (TouchControls, with the ready
-- count, not while placing), Surrender is fingertip-tall and the vote panel is a row with big Yes/No buttons.
-- Hidden once the match ends (EndScreen takes over). Reads the attributes MatchService sets (MatchRules.ATTR).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local BossRules = require(ReplicatedStorage.Shared.BossRules)
local BuildController = require(script.Parent.BuildController)
local Config = require(ReplicatedStorage.Shared.Config)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local OfferRules = require(ReplicatedStorage.Shared.OfferRules)
local PerksView = require(script.Parent.PerksView)
local StatsView = require(script.Parent.StatsView)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(script.Parent.Parent.Sounds)
local TouchControls = require(script.Parent.TouchControls)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)

local ATTR = MatchRules.ATTR
local COLOR = Ui.COLOR
local FLASH_TIME = 0.3
local POP_TIME = 1
local BANNER_TIME = 2.5
local CONFIRM_TIME = 3
-- Combo Multiplier kills within COMBO_TIME of each other add up on one line; its sound plays at most every
-- COMBO_SOUND_GAP; the first one's hint shows for HINT_TIME.
local COMBO_TIME = 2
local COMBO_SOUND_GAP = 0.15
local HINT_TIME = 6
local BOSS_COLOR = Color3.fromRGB(255, 120, 60)
-- How often the HUD looks for a boss while none is known.
local BOSS_SCAN = 0.5
local READY_KEY = Enum.KeyCode.F
local SURRENDER_KEY = Enum.KeyCode.P
local YES_KEY = Enum.KeyCode.Y
local NO_KEY = Enum.KeyCode.N
-- The vote panel on touch screens: its width and the width of its text, in panel pixels.
local TOUCH_VOTE_WIDTH = 420
local TOUCH_VOTE_TEXT = 190

local MatchHud = {}

local comboAt, comboBest, comboScore, comboSoundAt = -math.huge, 1, 0, -math.huge
local hintAt: number? = nil
-- The top-middle stack: the status panel (coins and score beside it), the Ready button under it.
local topStack: { GuiObject } = {}

-- The screen y in pixels where the top-middle stack ends, for menus to open below it (ShopMenu); 0 while hidden.
function MatchHud.bottom(): number
	local bottom = 0
	for _, object in topStack do
		local gui = object:FindFirstAncestorWhichIsA("ScreenGui")
		if object.Visible and gui and gui.Enabled then
			bottom = math.max(bottom, object.AbsolutePosition.Y + object.AbsoluteSize.Y)
		end
	end
	return bottom
end

-- A kill with Combo Multiplier `multiplier` (from the Enemy component).
function MatchHud.comboMultiplier(multiplier: number)
	local clock = os.clock()
	if clock - comboAt < COMBO_TIME then
		comboBest = math.max(comboBest, multiplier)
		comboScore += EnemyRules.killScore(multiplier)
	else
		comboBest, comboScore = multiplier, EnemyRules.killScore(multiplier)
	end
	comboAt = clock
	hintAt = hintAt or clock
	if clock >= comboSoundAt + COMBO_SOUND_GAP then
		comboSoundAt = clock
		Sounds.play("ComboMultiplier")
	end
end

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
	Ui.legacyScaled(panel)
	local function centered(tag: Icons.Tag, y: number)
		tag.frame.AnchorPoint = Vector2.new(0.5, 0)
		tag.frame.Position = UDim2.new(0.5, 0, 0, y)
	end
	local phaseTag = Icons.tag(panel, "Phase", "Heading")
	centered(phaseTag, 6)
	local timerTag = Icons.tag(panel, "Timer", "Title")
	centered(timerTag, 32)

	local coreGem = Icons.make(panel, "Core", 26)
	coreGem.Position = UDim2.fromOffset(24, 85)
	local coreBar, coreFill, coreLabel = Ui.bar(panel, "CoreBar")
	coreBar.Position = UDim2.fromOffset(42, 72)
	coreBar.Size = UDim2.new(1, -54, 0, 26)

	-- Beside the status panel, clear of the player list in the top right.
	local coinsPanel = Ui.panel(panel, "Coins")
	coinsPanel.Position = UDim2.new(1, 8, 0, 0)
	coinsPanel.Size = UDim2.fromOffset(140, 44)
	Icons.make(coinsPanel, "Coin", 26).Position = UDim2.new(0, 24, 0.5, 0)
	local coinsLabel = Ui.label(coinsPanel, "Amount", nil, "Title")
	coinsLabel.Position = UDim2.fromOffset(42, 6)
	coinsLabel.Size = UDim2.new(1, -50, 0, 32)
	coinsLabel.TextColor3 = COLOR.Coin
	local popLabel = Ui.line(coinsPanel, "Gain", 48, 24)
	popLabel.TextColor3 = COLOR.Coin

	local scorePanel = Ui.panel(panel, "Score")
	scorePanel.Position = UDim2.new(1, 8, 0, 76)
	scorePanel.Size = UDim2.fromOffset(140, 36)
	local scoreTag = Icons.tag(scorePanel, "Amount", "Heading")
	centered(scoreTag, 4)
	local comboLabel = Ui.label(scorePanel, "Combo", nil, "Heading")
	comboLabel.AnchorPoint = Vector2.new(0.5, 0)
	comboLabel.Position = UDim2.new(0.5, 0, 1, 4)
	comboLabel.Size = UDim2.fromOffset(240, 26)
	comboLabel.TextColor3 = COLOR.Coin
	-- Grows a combo's line as it lands.
	local comboGrow = Instance.new("UIScale")
	comboGrow.Parent = comboLabel
	-- Opposite the coins and score.
	local overclockPanel = Ui.panel(panel, "Overclock")
	overclockPanel.AnchorPoint = Vector2.new(1, 0)
	overclockPanel.Position = UDim2.fromOffset(-8, 0)
	overclockPanel.Size = UDim2.fromOffset(140, 60)
	local overclockTime = Ui.line(overclockPanel, "Time", 4, 28)
	overclockTime.TextColor3 = COLOR.Coin
	local overclockBy = Ui.line(overclockPanel, "By", 32, 22, nil, "Small")

	local hintLabel =
		Ui.label(panel, "ComboHint", "More statuses on an enemy when it dies = more coins and score!", "Small")
	hintLabel.AnchorPoint = Vector2.new(0.5, 0)
	hintLabel.Position = UDim2.new(0.5, 0, 1, 56)
	hintLabel.Size = UDim2.fromOffset(360, 34)
	hintLabel.TextColor3 = COLOR.Coin

	local readyButton = Ui.button(panel, "Ready")
	readyButton.AnchorPoint = Vector2.new(0.5, 0)
	readyButton.Position = UDim2.new(0.5, 0, 1, 8)
	readyButton.Size = UDim2.fromOffset(180, 40)
	-- In the build phase before a boss wave (BossNext), under the Ready button.
	local bossWarning = Ui.label(panel, "BossWarning")
	bossWarning.AnchorPoint = Vector2.new(0.5, 0)
	bossWarning.Position = UDim2.new(0.5, 0, 1, 54)
	bossWarning.Size = UDim2.fromOffset(460, 40)
	bossWarning.TextColor3 = BOSS_COLOR
	-- In combat while a boss is out, where the Ready button was.
	local bossPanel = Ui.panel(panel, "Boss")
	bossPanel.AnchorPoint = Vector2.new(0.5, 0)
	bossPanel.Position = UDim2.new(0.5, 0, 1, 8)
	bossPanel.Size = UDim2.fromOffset(360, 64)
	local bossLabel = Ui.line(bossPanel, "Name", 4, 26, nil, "Heading")
	bossLabel.TextColor3 = BOSS_COLOR
	local bossBar, bossFill, bossHp = Ui.bar(bossPanel, "HpBar")
	bossBar.Position = UDim2.fromOffset(12, 32)
	bossBar.Size = UDim2.new(1, -24, 0, 22)
	topStack = { panel, scorePanel, readyButton, bossWarning, bossPanel }

	local banner = Ui.label(gui, "Banner", nil, "Hero")
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.3)
	banner.Size = UDim2.new(1, 0, 0, 70)
	Ui.legacyScaled(banner)
	local bannerSub = Ui.label(banner, "Sub", nil, "Title")
	bannerSub.Position = UDim2.fromOffset(0, 72)
	bannerSub.Size = UDim2.new(1, 0, 0, 32)

	-- The corner row: the Perks button (PerksView), then Surrender or the vote panel.
	local corner = Instance.new("Frame")
	corner.Name = "Corner"
	corner.BackgroundTransparency = 1
	corner.AutomaticSize = Enum.AutomaticSize.XY
	corner.Parent = gui
	Ui.legacyScaled(corner)
	local cornerLayout = Instance.new("UIListLayout")
	cornerLayout.FillDirection = Enum.FillDirection.Horizontal
	cornerLayout.SortOrder = Enum.SortOrder.LayoutOrder
	cornerLayout.Padding = UDim.new(0, Ui.GAP)
	cornerLayout.Parent = corner
	local perksButton = Ui.button(corner, "Perks")
	local statsButton = Ui.button(corner, "Stats")
	local surrenderButton = Ui.button(corner, "Surrender")
	surrenderButton.LayoutOrder = 2

	local votePanel = Ui.panel(corner, "SurrenderVote")
	votePanel.LayoutOrder = 2
	local voteTitle = Ui.line(votePanel, "Title", 6, 30, "SURRENDER?", "Heading")
	local voteLabel = Ui.line(votePanel, "Tally", 38, 24)
	local yesButton = Ui.button(votePanel, "Yes")
	local noButton = Ui.button(votePanel, "No")

	-- Bottom right; top left on touch screens, whose bottom corners are for touch controls.
	Ui.onLayout(function(touch)
		surrenderButton.Size = UDim2.fromOffset(170, Ui.tap(36))
		perksButton.Size = UDim2.fromOffset(if touch then 120 else 140, Ui.tap(36))
		-- Perks first (left) in the bottom right; after Surrender in the top left.
		perksButton.LayoutOrder = if touch then 3 else 1
		statsButton.Size = UDim2.fromOffset(if touch then 100 else 130, Ui.tap(36))
		statsButton.LayoutOrder = if touch then 4 else 0
		cornerLayout.VerticalAlignment = if touch then Enum.VerticalAlignment.Top else Enum.VerticalAlignment.Bottom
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
		corner.AnchorPoint = if touch then Vector2.zero else Vector2.one
		corner.Position = if touch
			then UDim2.fromOffset(Ui.MARGIN, Ui.MARGIN)
			else UDim2.new(1, -Ui.MARGIN, 1, -Ui.MARGIN)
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
	perksButton.Activated:Connect(PerksView.toggle)
	statsButton.Activated:Connect(StatsView.toggle)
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
			bannerSub.Text = if state:GetAttribute(ATTR.BossNext)
				then "Build phase · A boss is coming!"
				else "Build phase"
			Sounds.play("WaveCleared")
		else
			return
		end
		bannerAt = os.clock()
	end)

	-- The boss out now (its enemy Folder), and when to look for one next while there is none.
	local boss: Instance? = nil
	local bossScanAt = 0
	local function findBoss(clock: number): Instance?
		if boss and boss.Parent and number(boss, EnemyRules.ATTR.Hp) > 0 then
			return boss
		end
		boss = nil
		if clock < bossScanAt then
			return nil
		end
		bossScanAt = clock + BOSS_SCAN
		local enemies = ReplicatedStorage:FindFirstChild(EnemyRules.FOLDER)
		local children: { Instance } = if enemies then enemies:GetChildren() else {}
		for _, enemy in children do
			if enemy:GetAttribute(EnemyRules.ATTR.Boss) and number(enemy, EnemyRules.ATTR.Hp) > 0 then
				boss = enemy
				break
			end
		end
		return boss
	end

	RunService.Heartbeat:Connect(function()
		local phase = state:GetAttribute(ATTR.Phase)
		gui.Enabled = player:GetAttribute(ATTR.InMatch) == true and (phase == "Build" or phase == "Combat")
		-- The test range: always building, no waves, Core or ready-up.
		local inRange = state:GetAttribute(ATTR.Range) == true
		touchReady.Visible = gui.Enabled and phase == "Build" and not inRange and not BuildController.isPlacing()
		if not gui.Enabled then
			return
		end
		local time = workspace:GetServerTimeNow()
		local clock = os.clock()
		local wave, waveCount = number(state, ATTR.Wave), number(state, ATTR.WaveCount)
		local endsAt = number(state, ATTR.PhaseEndsAt)
		local isBuild = phase == "Build"

		if inRange then
			phaseTag.set(nil, "TEST RANGE")
		else
			phaseTag.set("Wave", `{wave}/{waveCount} · {if isBuild then "BUILD" else "COMBAT"}`)
		end
		phaseTag.label.TextColor3 = if isBuild then COLOR.Build else COLOR.Combat
		coreBar.Visible = not inRange
		coreGem.Visible = not inRange
		if inRange then
			timerTag.set(nil, "Dummies: loadout menu")
		elseif isBuild then
			if endsAt > 0 then
				timerTag.set("Clock", MatchRules.formatTime(MatchRules.secondsLeft(endsAt, time)))
			else
				timerTag.set(nil, "Ready up!")
			end
		else
			timerTag.set("Skull", `{number(state, ATTR.EnemiesLeft)} left`)
		end

		local hp, maxHp = number(state, ATTR.CoreHp), number(state, ATTR.CoreMaxHp)
		local share = if maxHp > 0 then math.clamp(hp / maxHp, 0, 1) else 0
		local flash = 1 - math.clamp((clock - flashAt) / FLASH_TIME, 0, 1)
		coreFill.Size = UDim2.fromScale(share, 1)
		coreFill.Visible = share > 0
		coreFill.BackgroundColor3 = COLOR.Low:Lerp(COLOR.Health, share):Lerp(Color3.new(1, 1, 1), flash)
		coreLabel.Text = `{math.ceil(hp)}/{maxHp}`

		coinsLabel.Text = tostring(number(player, BuildRules.ATTR.Coins))
		scoreTag.set("Trophy", tostring(number(state, ATTR.Score)))
		local combo = math.clamp((clock - comboAt) / COMBO_TIME, 0, 1)
		scoreTag.label.TextColor3 = COLOR.Coin:Lerp(COLOR.Cream, math.clamp(combo * 2 - 1, 0, 1))
		comboLabel.Visible = combo < 1
		comboLabel.Text = `COMBO x{string.format("%g", comboBest)} +{comboScore}`
		local grow = 1 + 0.5 * math.max(0, 1 - (clock - comboAt) * 6)
		comboGrow.Scale = grow
		local comboFade = math.clamp(combo * 3 - 2, 0, 1)
		comboLabel.TextTransparency = comboFade
		comboLabel.TextStrokeTransparency = 0.2 + 0.8 * comboFade
		local hint = if hintAt then math.clamp((clock - hintAt) / HINT_TIME, 0, 1) else 1
		hintLabel.Visible = hint < 1
		hintLabel.TextTransparency = math.clamp(hint * 4 - 3, 0, 1)
		local pop = math.clamp((clock - popAt) / POP_TIME, 0, 1)
		popLabel.Visible = pop < 1
		popLabel.Text = `+{gained}`
		popLabel.TextTransparency = pop
		popLabel.TextStrokeTransparency = 0.35 + 0.65 * pop

		local overclockLeft, overclockRunning = OfferRules.shownOverclock(state, time)
		overclockPanel.Visible = overclockLeft > 0
		overclockTime.Text = `OVERCLOCK {MatchRules.formatTime(math.ceil(overclockLeft))}`
		overclockTime.TextTransparency = if overclockRunning then 0.3 * (1 - math.abs(math.sin(clock * 4))) else 0
		local by = state:GetAttribute(OfferRules.ATTR.OverclockBy)
		overclockBy.Text = if not overclockRunning
			then "paused until combat"
			elseif typeof(by) == "string" then `thanks, {by}!`
			else ""

		local bossNext = state:GetAttribute(ATTR.BossNext)
		bossWarning.Visible = isBuild and typeof(bossNext) == "string"
		bossWarning.Text = if state:GetAttribute(ATTR.BossNextMini)
			then `{bossNext} leads the next wave · watch the ground for its attacks`
			else `{bossNext} leads the next wave · it smashes through Barricades`
		bossWarning.TextTransparency = 0.25 * (1 - math.abs(math.sin(clock * 3)))
		local shownBoss = if isBuild then nil else findBoss(clock)
		bossPanel.Visible = shownBoss ~= nil
		if shownBoss then
			local bossHpNow, bossMax = number(shownBoss, EnemyRules.ATTR.Hp), number(shownBoss, EnemyRules.ATTR.MaxHp)
			local bossShare = if bossMax > 0 then math.clamp(bossHpNow / bossMax, 0, 1) else 0
			local kind = shownBoss:GetAttribute(EnemyRules.ATTR.Boss)
			local mini = shownBoss:GetAttribute(EnemyRules.ATTR.Mini) == true
			bossLabel.Text = if typeof(kind) == "string" and (Config.BOSSES :: any)[kind]
				then string.upper(BossRules.displayName(kind :: Types.BossId, if mini then "Mini" else "Full"))
				else "BOSS"
			bossFill.Size = UDim2.fromScale(bossShare, 1)
			bossFill.Visible = bossShare > 0
			bossFill.BackgroundColor3 = BOSS_COLOR
			bossHp.Text = `{math.ceil(bossHpNow)}/{bossMax}`
		end

		local ready = player:GetAttribute(ATTR.Ready) == true
		readyButton.Visible = isBuild and not inRange and not Ui.touchOnly()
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
		-- Beside the wide touch vote row it would reach the status panel.
		perksButton.Visible = not (voting and Ui.touchOnly())
		perksButton.Text = `{Ui.key(PerksView.KEY.Name)}Perks {PerksView.count()}`
		Ui.highlight(perksButton, PerksView.isOpen())
		statsButton.Visible = perksButton.Visible
		statsButton.Text = `{Ui.key(StatsView.KEY.Name)}Stats`
		Ui.highlight(statsButton, StatsView.isOpen())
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
			local word = if inRange then "Leave" else "Surrender"
			surrenderButton.Text = if wait > 0
				then `{key}{word} {MatchRules.formatTime(wait)}`
				elseif confirming then `{key}Again to confirm`
				else `{key}{word}`
			Ui.paint(surrenderButton, if confirming then COLOR.Bad else nil, wait == 0)
			surrenderButton.AutoButtonColor = wait == 0
		end
	end)
end

return MatchHud
