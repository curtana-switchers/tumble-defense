--!strict
-- Match HUD for players in a match (phone-first, Ui.scaled). The top bar, centred (up in Roblox's top bar strip
-- where it clears its buttons, Ui.topLift) and as wide as the left column and the top right bar leave room for: the wave on the left, the Core's HP bar wide in the middle (flashing
-- on hits), the phase over the build countdown (clock) or enemies left (skull) on the right. The left column, at the screen's left edge
-- just under Roblox's top bar (user 2026-11-13): the purse:
-- coins with a "+N" pop on gains, and the team's score (both count up to a gain, drop at once on a spend), which turns gold with a "COMBO xN +score" line in the left
-- column under it on Combo Multiplier kills (the first one of a match also shows a hint under the top bar), and
-- flashes red with a "-N" pop when a player's down costs score (MatchRules.ATTR.ScoreLost). The
-- left column also holds the current map's name after the run's kind's icon (Casual or Competitive,
-- MatchRules.ATTR.RunKind; hold the icon for why) and the player's HP (`healthSpot`, WeaponController). Under the top bar, a small prompt
-- stack: the Ready button (with the ready count, key F) and beside it the AUTO check (Auto Ready, MatchRules.ATTR.AutoReady:
-- readies you shortly into each build phase, its seconds left after AUTO; not in the tutorial), on touch screens too
-- (2026-11-16: off the right side, where the thumb looks around); the surrender vote's tally and time left with Yes/No (keys Y and N), a warning in
-- the build phase when the coming wave brings a boss (BossNext), and in combat the boss's name and HP bar while
-- one is out, and while the team's Overclock has time left (OfferRules) its combat time left and buyer (paused
-- outside combat). The shop opens below all that (`bottom`); other menus stay under the top bar (Ui.setTopReserve).
-- A banner announces each wave and each cleared wave (on its own screen over the menus, BANNER_ORDER), the cleared one with the run's account and form XP so far
-- (AccountRules.ATTR.RunXp, LevelRules.ATTR.RunXp, ProgressService) under it. The build phase's last Config.BUILD_ALL_READY_COUNTDOWN seconds
-- count down in big text over it: "Match starting in 3..." before wave 1, "Wave N starting in 3..." later (user
-- 2026-11-07).
-- The Menu button in the top right bar opens the match menu: Perks (key Z, PerksView), Stats (key Tab held,
-- StatsView), the Codex (CodexMenu: what every icon means), Surrender (key P), which asks in the confirm box before it
-- starts a vote (RequestSurrender), and Leave match (no key), which asks once and goes back to the lobby (RequestLeave).
-- With a keyboard (and the Key hints setting on) the same three are listed with their keys in the bottom right
-- corner, as text, so every key shows on screen, with the emote wheel's (EmoteWheel.keyHint) above Surrender.
-- Hidden once the match ends (EndScreen takes over). Reads the attributes MatchService sets (MatchRules.ATTR).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local BossRules = require(ReplicatedStorage.Shared.BossRules)
local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local CameraController = require(ReplicatedStorage.Shared.CameraController)
local CodexMenu = require(ReplicatedStorage.Shared.CodexMenu)
local Config = require(ReplicatedStorage.Shared.Config)
local ConfirmBox = require(ReplicatedStorage.Shared.ConfirmBox)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local EmoteWheel = require(ReplicatedStorage.Shared.EmoteWheel)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local IconInfo = require(ReplicatedStorage.Shared.IconInfo)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LevelRules = require(ReplicatedStorage.Shared.LevelRules)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PracticeRules = require(ReplicatedStorage.Shared.PracticeRules)
local ModifierRules = require(ReplicatedStorage.Shared.ModifierRules)
local OfferRules = require(ReplicatedStorage.Shared.OfferRules)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local PerksView = require(script.Parent.PerksView)
local StatsView = require(script.Parent.StatsView)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)

local ATTR = MatchRules.ATTR
local COLOR = Ui.COLOR
local FLASH_TIME = 0.3
-- How fast the purse and score count up to a gain (higher is faster; a gain is mostly shown in 1 / COUNT_RATE s).
local COUNT_RATE = 6
local POP_TIME = 1
-- Seconds a down's "-N" score pop shows (longer than a coin pop: it should be noticed).
local LOSS_TIME = 3
local BANNER_TIME = 2.5
-- Combo Multiplier kills within COMBO_TIME of each other add up on one line; its sound plays at most every
-- COMBO_SOUND_GAP; the first one's hint shows for HINT_TIME.
local COMBO_TIME = 2
local COMBO_SOUND_GAP = 0.15
local HINT_TIME = 6
local BOSS_COLOR = Color3.fromRGB(255, 120, 60)
-- The new-lane warning: its width (the top bar's), height, text size and black outline, and how long it pops.
local LANE_WIDTH = 440
local LANE_HEIGHT = 40
-- Narrower than this, the warning takes two lines.
local LANE_ONE_LINE = 400
local LANE_TEXT = 28
local LANE_OUTLINE = 3
local LANE_POP = 0.5
-- How often the HUD looks for a boss while none is known.
local BOSS_SCAN = 0.5
-- Seconds the Auto Ready check shows its tapped value before falling back to the server's.
local AUTO_PENDING_MAX = 1.5
local READY_KEY = Enum.KeyCode.F
local SURRENDER_KEY = Enum.KeyCode.P
local YES_KEY = Enum.KeyCode.Y
local NO_KEY = Enum.KeyCode.N
-- In panel pixels: the top bar's height and width range, its wave and timer columns, the purse's width.
local TOP_HEIGHT = Ui.TOUCH
local TOP_MIN = 300
-- The AUTO check's width beside the Ready button, and over the round touch Ready button (screen pixels).
local AUTO_WIDTH = 120
local TOP_MAX = 440
local WAVE_WIDTH = 78
local TIMER_WIDTH = 92
local PURSE_WIDTH = 136
-- The active buffs row (under the HP): each kind's icon, its size and the width of one entry.
local BUFF_ICON = 22
local BUFF_WIDTH = 62
local BUFF_ICONS: { { buff: Types.BuffKind, icon: Icons.Kind } } = {
	{ buff = "Speed", icon = "Speed" },
	{ buff = "Resistance", icon = "Shield" },
	{ buff = "Damage", icon = "Damage" },
	{ buff = "Regen", icon = "Heart" },
}
-- The vote prompt's width and the width of its text.
local VOTE_WIDTH = 380
local VOTE_TEXT = 176
local MENU_WIDTH = 320
-- The keyboard corner's width and line height; the gap over Surrender in the match menu.
local KEYS_WIDTH = 200
local KEYS_LINE = 22
local MENU_SPACER = 14
local MENU_ORDER = 7
-- The wave banner and the build countdown: over the menus (Shop and Loadout 7, Testing and Perk 8; bug 2026-11-15:
-- the banner hid under an open menu), under the end screen (10). They take no input.
local BANNER_ORDER = 9

local MatchHud = {}

local comboAt, comboBest, comboScore, comboSoundAt = -math.huge, 1, 0, -math.huge
local hintAt: number? = nil
local healthFrame: Frame? = nil
local promptFrame: Frame? = nil

-- The left column's spot for the player's HP bar and weapon name (WeaponController fills it; it grows to fit).
function MatchHud.healthSpot(): Frame
	return healthFrame :: Frame
end

-- The column under the top bar (Ready, the vote, boss warnings, hints); TutorialHints shows its hints under it.
function MatchHud.promptSpot(): Frame
	return promptFrame :: Frame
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

-- A shown whole number moved `step` (0..1) of the way up to `target`, at least 1; down to it at once.
local function countUp(shown: number, target: number, step: number): number
	target = math.floor(target)
	if target <= shown then
		return target
	end
	return math.min(target, shown + math.max(1, math.floor((target - shown) * step)))
end

-- Wave 1's banner line: the stage, its waves and its Dares always on (Config.STAGES; a Challenge's, its own too:
-- the state's StageDares; the perks view lists them).
local function stageLine(stage: number, waveCount: number, state: Instance): string
	local info = Config.STAGES[stage]
	local kind = state:GetAttribute(ChallengeRules.ATTR)
	local challenge = ChallengeRules.isKind(kind)
	local dares: { Types.PerkId } = if challenge
		then PerkRules.decodeIds(state:GetAttribute(PerkRules.ATTR.StageDares))
		elseif info then info.dares
		else {}
	local line = if challenge
		then `{ChallengeRules.title(kind :: Types.ChallengeKind)} · Stage {stage}`
		else `Stage {stage} · {waveCount} waves`
	return if #dares > 0 then `{line} · {ChallengeRules.dareText(dares)}` else line
end

function MatchHud.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local setReady = Remotes.get("RequestSetReady")
	local setAutoReady = Remotes.get("RequestSetAutoReady")
	local surrender = Remotes.get("RequestSurrender")
	local leave = Remotes.get("RequestLeave")

	local gui = Ui.screen("MatchHud")
	gui.Enabled = false
	-- The Sandbox (the test range; set before the state folder replicates): no waves, Core, ready-up, purse,
	-- trophies or perks.
	local inRange = state:GetAttribute(ATTR.Range) == true
	-- The Practice Yard (a range with strangers in it): its Leave is each player's own, no vote.
	local inPractice = state:GetAttribute(PracticeRules.ATTR.Practice) == true

	local top = Ui.panel(gui, "Top")
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, Ui.MARGIN)
	top.Size = UDim2.fromOffset(TOP_MAX, TOP_HEIGHT)
	local topScale = Ui.scaled(top)
	local waveTag = Icons.tag(top, "Wave", "Heading")
	waveTag.frame.AnchorPoint = Vector2.new(0, 0.5)
	waveTag.frame.Position = UDim2.new(0, Ui.PAD, 0.5, 0)
	local coreLeft = Ui.PAD + WAVE_WIDTH
	local coreRight = Ui.PAD + TIMER_WIDTH + Ui.GAP
	local coreGem = Icons.make(top, "Core", 24)
	coreGem.Position = UDim2.new(0, coreLeft + 10, 0.5, 0)
	local coreBar, coreFill, coreLabel = Ui.bar(top, "CoreBar")
	coreBar.AnchorPoint = Vector2.new(0, 0.5)
	coreBar.Position = UDim2.new(0, coreLeft + 24, 0.5, 0)
	coreBar.Size = UDim2.new(1, -(coreLeft + 24) - coreRight, 0, 30)
	-- The Testing Range's name where the Core bar would be.
	local rangeLabel = Ui.label(top, "Range", if inPractice then "PRACTICE YARD" else "TESTING RANGE", "Heading")
	rangeLabel.Position = UDim2.fromOffset(Ui.PAD, 0)
	rangeLabel.Size = UDim2.new(1, -2 * Ui.PAD, 1, 0)
	rangeLabel.TextColor3 = COLOR.Build
	local phaseLabel = Ui.label(top, "Phase", nil, "Small")
	phaseLabel.AnchorPoint = Vector2.new(1, 0)
	phaseLabel.Position = UDim2.new(1, -Ui.PAD, 0, 3)
	phaseLabel.Size = UDim2.fromOffset(TIMER_WIDTH, 18)
	local timerTag = Icons.tag(top, "Timer", "Heading")
	timerTag.frame.AnchorPoint = Vector2.new(0.5, 0)
	timerTag.frame.Position = UDim2.new(1, -Ui.PAD - TIMER_WIDTH / 2, 0, 22)

	-- The left column (user 2026-11-13): at the screen's left edge just under Roblox's top bar, lined up with its
	-- buttons (MARGIN in), PURSE_WIDTH wide: coins over score, then the map, the player's HP, buffs and combo.
	local side = Instance.new("Frame")
	side.Name = "Side"
	side.BackgroundTransparency = 1
	side.Position = UDim2.fromOffset(Ui.MARGIN, Ui.GAP)
	side.Size = UDim2.fromOffset(PURSE_WIDTH, 0)
	side.AutomaticSize = Enum.AutomaticSize.Y
	side.Parent = gui
	local sideScale = Ui.scaled(side)
	-- Bare outlined text on the world, no panel (user 2026-11-16).
	local purse = Instance.new("Frame")
	purse.Name = "Purse"
	purse.BackgroundTransparency = 1
	purse.Size = UDim2.fromOffset(PURSE_WIDTH, TOP_HEIGHT)
	purse.Parent = side
	local coinIcon = Icons.make(purse, "Coin", 22)
	coinIcon.Name = "CoinIcon"
	coinIcon.Position = UDim2.fromOffset(Ui.PAD + 11, 16)
	local coinsLabel = Ui.label(purse, "Amount", nil, "Title")
	coinsLabel.Position = UDim2.fromOffset(Ui.PAD + 26, 2)
	coinsLabel.Size = UDim2.new(1, -Ui.PAD * 2 - 26, 0, 28)
	coinsLabel.TextXAlignment = Enum.TextXAlignment.Left
	coinsLabel.TextColor3 = COLOR.Coin
	local popLabel = Ui.label(purse, "Gain")
	popLabel.AnchorPoint = Vector2.new(1, 0)
	popLabel.Position = UDim2.new(1, -Ui.PAD, 0, 2)
	popLabel.Size = UDim2.fromOffset(48, 28)
	popLabel.TextXAlignment = Enum.TextXAlignment.Right
	popLabel.TextColor3 = COLOR.Coin
	local scoreTag = Icons.tag(purse, "Score", "Body")
	scoreTag.frame.Position = UDim2.fromOffset(Ui.PAD, 29)
	-- A down's "-N" (MatchRules ScoreLost), on the score's row like the coins' "+N".
	local lossLabel = Ui.label(purse, "ScoreLoss")
	lossLabel.AnchorPoint = Vector2.new(1, 0)
	lossLabel.Position = UDim2.new(1, -Ui.PAD, 0, 29)
	lossLabel.Size = UDim2.fromOffset(56, scoreTag.frame.Size.Y.Offset)
	lossLabel.TextXAlignment = Enum.TextXAlignment.Right
	lossLabel.TextColor3 = COLOR.Low
	lossLabel.Visible = false
	purse.Visible = not inRange

	-- Under the purse (in its place in the Sandbox): the player's HP, the combo line.
	local left = Instance.new("Frame")
	left.Name = "Left"
	left.BackgroundTransparency = 1
	left.Position = UDim2.fromOffset(0, if inRange then 0 else TOP_HEIGHT + Ui.GAP)
	left.Size = UDim2.fromOffset(PURSE_WIDTH, 0)
	left.AutomaticSize = Enum.AutomaticSize.Y
	left.Parent = side
	local leftLayout = Instance.new("UIListLayout")
	leftLayout.SortOrder = Enum.SortOrder.LayoutOrder
	leftLayout.Padding = UDim.new(0, Ui.GAP)
	leftLayout.Parent = left
	-- The map's name after the run's kind's icon, on one line (user 2026-11-16; no icon off a Survival run), gold on
	-- a Competitive run.
	local mapTag = Icons.tag(left, "Map", "Small")
	mapTag.frame.LayoutOrder = -1
	local function showMap()
		local map = if inRange then nil else MapRules.get(state:GetAttribute(ATTR.Map))
		local kind = state:GetAttribute(ATTR.RunKind)
		local info = if type(kind) == "string" and not inRange then MatchRules.KINDS[kind] else nil
		mapTag.frame.Visible = map ~= nil
		if map then
			mapTag.set(if info then info.icon :: any else nil, map.title)
			mapTag.label.TextColor3 = if kind == "Competitive" then COLOR.Coin else COLOR.Brass
		end
	end
	showMap()
	state:GetAttributeChangedSignal(ATTR.Map):Connect(showMap)
	state:GetAttributeChangedSignal(ATTR.RunKind):Connect(showMap)
	local health = Instance.new("Frame")
	health.Name = "Health"
	health.BackgroundTransparency = 1
	health.Size = UDim2.fromScale(1, 0)
	health.AutomaticSize = Enum.AutomaticSize.Y
	health.LayoutOrder = 1
	health.Parent = left
	healthFrame = health
	-- Active buffs under the HP: one icon and amount per kind (ModifierRules, strongest counts); debuffs in red.
	local buffRow = Instance.new("Frame")
	buffRow.Name = "Buffs"
	buffRow.BackgroundTransparency = 1
	buffRow.Size = UDim2.fromScale(1, 0)
	buffRow.AutomaticSize = Enum.AutomaticSize.Y
	buffRow.LayoutOrder = 2
	buffRow.Parent = left
	local buffLayout = Instance.new("UIListLayout")
	buffLayout.FillDirection = Enum.FillDirection.Horizontal
	buffLayout.Wraps = true
	buffLayout.Padding = UDim.new(0, Ui.PAD)
	buffLayout.SortOrder = Enum.SortOrder.LayoutOrder
	buffLayout.Parent = buffRow
	-- Room between the row and the HP above and the combo line below.
	local buffPad = Instance.new("UIPadding")
	buffPad.PaddingTop = UDim.new(0, Ui.GAP)
	buffPad.PaddingBottom = UDim.new(0, Ui.GAP)
	buffPad.Parent = buffRow
	for order, kind in BUFF_ICONS do
		local tag = Instance.new("Frame")
		tag.Name = kind.buff
		tag.BackgroundTransparency = 1
		tag.Size = UDim2.fromOffset(BUFF_WIDTH, BUFF_ICON)
		tag.LayoutOrder = order
		tag.Visible = false
		tag.Parent = buffRow
		Icons.make(tag, kind.icon, BUFF_ICON)
		local amount = Ui.label(tag, "Amount", nil, "Small")
		amount.Position = UDim2.fromOffset(BUFF_ICON + 2, 0)
		amount.Size = UDim2.new(1, -(BUFF_ICON + 2), 1, 0)
		amount.TextXAlignment = Enum.TextXAlignment.Left
		amount.TextWrapped = false
		local name = ModifierRules.ATTR[kind.buff]
		local function show()
			local value = player:GetAttribute(name)
			tag.Visible = typeof(value) == "number"
			if typeof(value) == "number" then
				local percent = math.floor((if kind.buff == "Resistance" then value else value - 1) * 100 + 0.5)
				amount.Text = `{if percent >= 0 then "+" else ""}{percent}%`
				amount.TextColor3 = if percent >= 0 then COLOR.Cream else COLOR.Low
			end
		end
		show()
		player:GetAttributeChangedSignal(name):Connect(show)
		-- Hovered or held: the kind, then each source behind it (strongest buff, strongest debuff) and how long it
		-- lasts (ModifierRules.detailAttr).
		IconTips.hold(tag, function()
			local info = IconInfo.get(kind.icon)
			local lines: { { text: string, color: Color3? } } = {}
			if info then
				table.insert(lines, { text = info.text })
			end
			local time = workspace:GetServerTimeNow()
			for _, lead in ModifierRules.decodeLeads(player:GetAttribute(ModifierRules.detailAttr(kind.buff))) do
				local percent =
					math.floor((if kind.buff == "Resistance" then lead.value else lead.value - 1) * 100 + 0.5)
				table.insert(lines, {
					text = `{ModifierRules.sourceName(lead.source)}: {if percent >= 0 then "+" else ""}{percent}%`,
					color = if percent >= 0 then COLOR.Health else COLOR.Low,
				})
				table.insert(lines, { text = ModifierRules.lastsText(lead, time) })
			end
			local tip: IconTips.Tip = {
				icon = kind.icon :: string,
				title = `{if info then info.name else kind.buff} {amount.Text}`,
				lines = lines,
			}
			return tip
		end, true)
	end
	local comboLabel = Ui.label(left, "Combo", nil, "Heading")
	comboLabel.Size = UDim2.new(1, 60, 0, 26)
	comboLabel.TextXAlignment = Enum.TextXAlignment.Left
	comboLabel.TextColor3 = COLOR.Coin
	comboLabel.LayoutOrder = 3
	-- Grows a combo's line as it lands.
	local comboGrow = Instance.new("UIScale")
	comboGrow.Parent = comboLabel

	-- Under the top bar: Ready, the vote, the boss warning or bar, the combo hint, the Overclock.
	local prompt = Instance.new("Frame")
	prompt.Name = "Prompt"
	prompt.BackgroundTransparency = 1
	prompt.AnchorPoint = Vector2.new(0.5, 0)
	prompt.Position = UDim2.new(0.5, 0, 1, Ui.GAP)
	prompt.Size = UDim2.fromOffset(TOP_MIN, 0)
	prompt.AutomaticSize = Enum.AutomaticSize.Y
	prompt.Parent = top
	promptFrame = prompt
	local promptLayout = Instance.new("UIListLayout")
	promptLayout.SortOrder = Enum.SortOrder.LayoutOrder
	promptLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	promptLayout.Padding = UDim.new(0, Ui.GAP)
	promptLayout.Parent = prompt

	-- Ready and the AUTO check side by side.
	local readyRow = Instance.new("Frame")
	readyRow.Name = "ReadyRow"
	readyRow.BackgroundTransparency = 1
	readyRow.AutomaticSize = Enum.AutomaticSize.XY
	readyRow.LayoutOrder = 1
	readyRow.Parent = prompt
	local readyRowLayout = Instance.new("UIListLayout")
	readyRowLayout.FillDirection = Enum.FillDirection.Horizontal
	readyRowLayout.SortOrder = Enum.SortOrder.LayoutOrder
	readyRowLayout.Padding = UDim.new(0, Ui.GAP)
	readyRowLayout.Parent = readyRow
	local readyButton = Ui.button(readyRow, "Ready", nil, "Heading")
	readyButton.Size = UDim2.fromOffset(220, Ui.TOUCH)
	readyButton.LayoutOrder = 1
	local autoCheck = Ui.check(readyRow, "AutoReady", "AUTO", "Heading")
	autoCheck.button.Size = UDim2.fromOffset(AUTO_WIDTH, Ui.TOUCH)
	autoCheck.button.LayoutOrder = 2

	local votePanel = Ui.panel(prompt, "SurrenderVote")
	votePanel.Size = UDim2.fromOffset(VOTE_WIDTH, Ui.TOUCH + 2 * Ui.PAD)
	votePanel.LayoutOrder = 2
	local voteTitle = Ui.label(votePanel, "Title", "SURRENDER?", "Heading")
	voteTitle.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD)
	voteTitle.Size = UDim2.fromOffset(VOTE_TEXT, 26)
	local voteLabel = Ui.label(votePanel, "Tally", nil, "Small")
	voteLabel.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD + 28)
	voteLabel.Size = UDim2.fromOffset(VOTE_TEXT, 22)
	local voteEach = (VOTE_WIDTH - VOTE_TEXT - 3 * Ui.PAD - Ui.GAP) / 2
	local yesButton = Ui.button(votePanel, "Yes")
	yesButton.Position = UDim2.fromOffset(VOTE_TEXT + 2 * Ui.PAD, Ui.PAD)
	yesButton.Size = UDim2.fromOffset(voteEach, Ui.TOUCH)
	local noButton = Ui.button(votePanel, "No")
	noButton.Position = UDim2.fromOffset(VOTE_TEXT + 2 * Ui.PAD + voteEach + Ui.GAP, Ui.PAD)
	noButton.Size = yesButton.Size

	-- In the build phase before a boss wave (BossNext).
	local bossWarning = Ui.label(prompt, "BossWarning")
	bossWarning.Size = UDim2.fromOffset(420, 42)
	bossWarning.TextColor3 = BOSS_COLOR
	bossWarning.LayoutOrder = 3
	-- In the build phase before a wave that opens a new enemy portal (NewLane).
	local laneWarning = Ui.label(prompt, "LaneWarning", "NEW PORTAL NEXT WAVE!", "Title")
	laneWarning.Size = UDim2.fromOffset(LANE_WIDTH, LANE_HEIGHT)
	laneWarning.TextSize = LANE_TEXT
	laneWarning.TextColor3 = COLOR.Coin
	-- A heavy black outline in place of the thin text stroke.
	laneWarning.TextStrokeTransparency = 1
	local laneOutline = Instance.new("UIStroke")
	laneOutline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	laneOutline.Color = Color3.new(0, 0, 0)
	laneOutline.Thickness = LANE_OUTLINE
	laneOutline.Parent = laneWarning
	local laneGrow = Instance.new("UIScale")
	laneGrow.Parent = laneWarning
	laneWarning.LayoutOrder = 0
	-- In combat while a boss is out.
	local bossPanel = Ui.panel(prompt, "Boss")
	bossPanel.Size = UDim2.fromOffset(340, 62)
	bossPanel.LayoutOrder = 4
	local bossLabel = Ui.line(bossPanel, "Name", 4, 26, nil, "Heading")
	bossLabel.TextColor3 = BOSS_COLOR
	local bossBar, bossFill, bossHp = Ui.bar(bossPanel, "HpBar")
	bossBar.Position = UDim2.fromOffset(Ui.PAD, 32)
	bossBar.Size = UDim2.new(1, -2 * Ui.PAD, 0, 22)

	local hintLabel = Ui.label(prompt, "ComboHint", "More statuses on an enemy when it dies = more coins and score!")
	hintLabel.Size = UDim2.fromOffset(360, 42)
	hintLabel.TextColor3 = COLOR.Coin
	hintLabel.LayoutOrder = 5
	local overclockPanel = Ui.panel(prompt, "Overclock")
	overclockPanel.Size = UDim2.fromOffset(PURSE_WIDTH, 50)
	overclockPanel.LayoutOrder = 6
	local overclockTime = Ui.line(overclockPanel, "Time", 3, 24)
	overclockTime.TextColor3 = COLOR.Coin
	local overclockBy = Ui.line(overclockPanel, "By", 27, 20, nil, "Small")

	local bannerGui = Ui.screen("WaveBanner", BANNER_ORDER)
	bannerGui.Enabled = false
	local banner = Ui.label(bannerGui, "Banner", nil, "Hero")
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(0.5, 0.42)
	banner.Size = UDim2.fromOffset(700, 60)
	Ui.scaled(banner)
	local countdown = Ui.label(bannerGui, "Countdown", nil, "Hero")
	countdown.AnchorPoint = Vector2.new(0.5, 0.5)
	countdown.Position = UDim2.fromScale(0.5, 0.28)
	countdown.Size = UDim2.fromOffset(700, 60)
	countdown.TextColor3 = COLOR.Build
	countdown.Visible = false
	Ui.scaled(countdown)
	local bannerSub = Ui.label(banner, "Sub", nil, "Title")
	bannerSub.Position = UDim2.fromOffset(0, 60)
	bannerSub.Size = UDim2.new(1, 0, 0, 32)
	-- A cleared wave's XP so far, centred under the sub line; shown while the banner is mostly opaque.
	local bannerXp = Icons.tagList(banner, "Xp", "Heading", true)
	bannerXp.frame.Position = UDim2.fromOffset(0, 94)
	bannerXp.frame.Size = UDim2.fromScale(1, 0)
	local bannerXpList = bannerXp.frame:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	bannerXpList.HorizontalAlignment = Enum.HorizontalAlignment.Center
	bannerXpList.Padding = UDim.new(0, 18)
	local showXp = false

	-- Menus stay under the top bar while it shows.
	Ui.setTopReserve(function()
		if not gui.Enabled then
			return 0
		end
		return top.AbsolutePosition.Y + top.AbsoluteSize.Y - gui.AbsolutePosition.Y + Ui.GAP
	end)

	-- The match menu, opened by the Menu button in the top right bar: the close X alone in the header row, Perks
	-- Stats and Codex each on a row under it, then a spacer and Surrender (no Perks in the Sandbox).
	local menuGui = Ui.screen("MatchMenu", MENU_ORDER)
	menuGui.Enabled = false
	local menu = Ui.menu(menuGui, "Menu", "MENU")
	Icons.menuIcon(menu, "Menu")
	local menuRow = Ui.TOUCH + Ui.GAP
	local perksRows = if inRange then 0 else 1
	-- No Leave row in the range, whose Surrender already leaves.
	local leaveRows = if inRange then 0 else 1
	menu.Size = UDim2.fromOffset(MENU_WIDTH, 2 * Ui.PAD + (4 + perksRows + leaveRows) * menuRow - Ui.GAP + MENU_SPACER)
	Ui.scaled(menu)
	-- Centred on the screen: its backdrop hides the top bar (user 2026-11-07).
	Ui.centred(menu)
	Ui.backdrop(menu)
	local menuClose = Ui.closeButton(menu)
	local perksButton = Ui.rowButton(menu, "Perks", MENU_WIDTH, 1, 1, Ui.PAD + menuRow, Ui.TOUCH)
	perksButton.Visible = not inRange
	local statsButton = Ui.rowButton(menu, "Stats", MENU_WIDTH, 1, 1, Ui.PAD + (1 + perksRows) * menuRow, Ui.TOUCH)
	local codexButton = Ui.rowButton(menu, "Codex", MENU_WIDTH, 1, 1, Ui.PAD + (2 + perksRows) * menuRow, Ui.TOUCH)
	codexButton.Text = "Codex"
	local surrenderButton =
		Ui.rowButton(menu, "Surrender", MENU_WIDTH, 1, 1, Ui.PAD + (3 + perksRows) * menuRow + MENU_SPACER, Ui.TOUCH)
	local leaveButton =
		Ui.rowButton(menu, "Leave", MENU_WIDTH, 1, 1, Ui.PAD + (4 + perksRows) * menuRow + MENU_SPACER, Ui.TOUCH)
	leaveButton.Text = "Leave match"
	leaveButton.Visible = not inRange
	CodexMenu.start({
		onOpen = function(open)
			CameraController.setMenuOpen("Codex", open)
		end,
	})
	menuGui.Parent = player:WaitForChild("PlayerGui")

	-- With a keyboard: the same three in the bottom right corner as text, each with its key (no Perks line in the
	-- Sandbox).
	local keys = Instance.new("Frame")
	keys.Name = "Keys"
	keys.BackgroundTransparency = 1
	keys.AnchorPoint = Vector2.one
	keys.Position = UDim2.new(1, -Ui.MARGIN, 1, -Ui.MARGIN)
	keys.Size = UDim2.fromOffset(KEYS_WIDTH, 4 * KEYS_LINE)
	keys.Parent = gui
	Ui.scaled(keys)
	local keyLines: { TextLabel } = {}
	for index, name in { "Perks", "Stats", "Emotes", "Surrender" } do
		local line = Ui.label(keys, name)
		line.Visible = not (inRange and name == "Perks")
		line.Position = UDim2.fromOffset(0, (index - 1) * KEYS_LINE)
		line.Size = UDim2.fromOffset(KEYS_WIDTH, KEYS_LINE)
		line.TextXAlignment = Enum.TextXAlignment.Right
		keyLines[index] = line
	end
	local perksKey, statsKey, emotesKey, surrenderKey = keyLines[1], keyLines[2], keyLines[3], keyLines[4]
	local menuButton = Ui.button(Ui.topRight(), "Menu")
	menuButton.Size = UDim2.fromOffset(Ui.TOUCH, Ui.TOUCH)
	menuButton.LayoutOrder = 0
	menuButton.Visible = false
	Icons.make(menuButton, "Menu", 26).Position = UDim2.fromScale(0.5, 0.5)
	local function setMenu(open: boolean)
		if menuGui.Enabled ~= open then
			menuGui.Enabled = open
			CameraController.setMenuOpen("Match", open)
		end
	end
	menuButton.Activated:Connect(function()
		setMenu(not menuGui.Enabled)
	end)
	menuClose.Activated:Connect(function()
		setMenu(false)
	end)

	local function toggleReady()
		-- The tutorial says why while Ready is locked.
		local locked = TutorialRules.lockedText(player:GetAttributes(), "Ready")
		if locked then
			Ui.toast(locked)
			return
		end
		setReady:FireServer(player:GetAttribute(ATTR.Ready) ~= true)
	end
	-- Asks in the confirm box, then starts the vote (in the test range: leaves).
	local function pressSurrender()
		setMenu(false)
		if inPractice then
			CameraController.setMenuOpen("Confirm", true)
			ConfirmBox.ask({
				icon = "Skull",
				title = "Leave the Practice Yard?",
				text = "Back to the lobby.",
				action = "Leave",
				color = COLOR.Bad,
				onConfirm = function()
					CameraController.setMenuOpen("Confirm", false)
					leave:FireServer()
				end,
				onCancel = function()
					CameraController.setMenuOpen("Confirm", false)
				end,
			})
			return
		end
		-- The server takes a vote only in a build or combat phase (not the thread pick).
		local phase = state:GetAttribute(ATTR.Phase)
		if phase ~= "Build" and phase ~= "Combat" then
			Ui.toast("Can't surrender right now")
			Sounds.play("PlaceDenied")
			return
		end
		local wait = MatchRules.secondsLeft(number(state, ATTR.SurrenderReadyAt), workspace:GetServerTimeNow())
		if number(state, ATTR.SurrenderEndsAt) > 0 then
			return
		elseif wait > 0 then
			Ui.toast(`Surrender opens in {MatchRules.formatTime(wait)}`)
			Sounds.play("PlaceDenied")
			return
		end
		CameraController.setMenuOpen("Confirm", true)
		local function closed()
			CameraController.setMenuOpen("Confirm", false)
		end
		ConfirmBox.ask({
			icon = "Skull",
			title = if inRange then "Leave the Testing Range?" else "Surrender?",
			text = if inRange then "Back to the lobby." else "Starts a team vote. If it passes, the run ends now.",
			action = if inRange then "Leave" else "Surrender",
			color = COLOR.Bad,
			onConfirm = function()
				closed()
				surrender:FireServer(true)
			end,
			onCancel = closed,
		})
	end
	-- Back to the lobby alone after one confirm, any time (a refused surrender no longer traps anyone).
	local leaving = false
	local function pressLeave()
		setMenu(false)
		if leaving then
			return
		end
		CameraController.setMenuOpen("Confirm", true)
		local function closed()
			CameraController.setMenuOpen("Confirm", false)
		end
		ConfirmBox.ask({
			icon = "Xp",
			title = "Leave the match?",
			text = "Back to the lobby. Your team plays on, and you keep this run's XP so far.",
			action = "Leave",
			color = COLOR.Bad,
			onConfirm = function()
				closed()
				leaving = true
				leaveButton.Text = "Leaving..."
				leave:FireServer()
			end,
			onCancel = closed,
		})
	end
	local function castVote(yes: boolean)
		surrender:FireServer(yes)
	end
	readyButton.Activated:Connect(toggleReady)
	-- Shown ticked at once; the server's attribute settles it.
	local autoPending: boolean? = nil
	local autoSends = 0
	-- What the checks show now (set only on a change).
	local shownAuto = false
	local function toggleAuto()
		local on = if autoPending ~= nil then autoPending else player:GetAttribute(ATTR.AutoReady) == true
		autoPending = not on
		setAutoReady:FireServer(not on)
		-- A request the server dropped (its rate limit) never changes the attribute: show the server's value again.
		autoSends += 1
		local sent = autoSends
		task.delay(AUTO_PENDING_MAX, function()
			if autoSends == sent then
				autoPending = nil
			end
		end)
	end
	player:GetAttributeChangedSignal(ATTR.AutoReady):Connect(function()
		autoPending = nil
	end)
	autoCheck.button.Activated:Connect(toggleAuto)
	surrenderButton.Activated:Connect(pressSurrender)
	leaveButton.Activated:Connect(pressLeave)
	perksButton.Activated:Connect(function()
		setMenu(false)
		PerksView.toggle()
	end)
	statsButton.Activated:Connect(function()
		setMenu(false)
		StatsView.toggle()
	end)
	codexButton.Activated:Connect(function()
		setMenu(false)
		CodexMenu.setOpen(true)
	end)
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
		elseif input.KeyCode == SURRENDER_KEY and not votePanel.Visible and not ConfirmBox.isOpen() then
			pressSurrender()
		elseif input.KeyCode == YES_KEY and yesButton.Visible and votePanel.Visible then
			castVote(true)
		elseif input.KeyCode == NO_KEY and noButton.Visible and votePanel.Visible then
			castVote(false)
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
	bannerGui.Parent = gui.Parent

	-- As wide as the room between the left column (or Roblox's buttons, the top bar being up beside them) and the
	-- top right bar allows, centred.
	local topRight = Ui.topRight()
	local function fitTop()
		local s = topScale.Scale
		local width = gui.AbsoluteSize.X
		if s <= 0 or width <= 0 then
			return
		end
		local leftEdge = math.max(
			Ui.MARGIN + (PURSE_WIDTH + Ui.GAP) * sideScale.Scale,
			GuiService.TopbarInset.Min.X - gui.AbsolutePosition.X + Ui.MARGIN
		)
		local half = math.min(width / 2 - Ui.MARGIN - topRight.AbsoluteSize.X - Ui.GAP * s, width / 2 - leftEdge) / s
		local wanted = math.clamp(math.floor(2 * half), TOP_MIN, TOP_MAX)
		-- Up into Roblox's top bar strip where it clears Roblox's buttons (Ui.topLift).
		local x = top.AbsolutePosition.X
		local lift = Ui.topLift(x, x + top.AbsoluteSize.X)
		if top.Position.Y.Offset ~= Ui.MARGIN - lift then
			top.Position = UDim2.new(0.5, 0, 0, Ui.MARGIN - lift)
		end
		if top.Size.X.Offset ~= wanted then
			top.Size = UDim2.fromOffset(wanted, TOP_HEIGHT)
			-- As wide as the top bar, so it clears the left column: two lines on the narrowest phones.
			laneWarning.Size =
				UDim2.fromOffset(wanted, if wanted < LANE_ONE_LINE then 2 * LANE_HEIGHT - 4 else LANE_HEIGHT)
		end
	end

	local flashAt, popAt, bannerAt = -math.huge, -math.huge, -math.huge
	local lastPhase = state:GetAttribute(ATTR.Phase)
	local lastCore = number(state, ATTR.CoreHp)
	local lastCoins = number(player, BuildRules.ATTR.Coins)
	local gained = 0
	local lossAt, lost = -math.huge, 0
	local lastLost = number(state, ATTR.ScoreLost)
	-- The purse and score as shown: they count up to a gain (COUNT_RATE) and drop at once on a spend or loss.
	local shownCoins, shownScore = lastCoins, number(state, ATTR.Score)
	local lastFrame = os.clock()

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
	state:GetAttributeChangedSignal(ATTR.ScoreLost):Connect(function()
		local total = number(state, ATTR.ScoreLost)
		if total > lastLost then
			lost = if os.clock() - lossAt < LOSS_TIME then lost + total - lastLost else total - lastLost
			lossAt = os.clock()
		end
		lastLost = total
	end)
	-- Fills the XP row from the run's XP so far (none before the first wave's end, the tutorial or the range).
	local function setXp()
		local account, forms = player:GetAttribute(AccountRules.ATTR.RunXp), player:GetAttribute(LevelRules.ATTR.RunXp)
		if typeof(account) ~= "number" or typeof(forms) ~= "number" then
			bannerXp.set({})
			return
		end
		-- The account's is what leaving now would bank: nothing yet in a run's first waves (ACCOUNT_LEVEL.lossWaves).
		local formsRow: Icons.TagRow = { icon = "Xp", text = `Forms +{math.floor(forms)}`, color = COLOR.Health }
		local accountRow: Icons.TagRow = { icon = "Xp", text = `Account +{math.floor(account)}`, color = COLOR.Health }
		bannerXp.set(if account > 0 then { accountRow, formsRow } else { formsRow })
	end
	player:GetAttributeChangedSignal(AccountRules.ATTR.RunXp):Connect(setXp)
	player:GetAttributeChangedSignal(LevelRules.ATTR.RunXp):Connect(setXp)
	setXp()

	state:GetAttributeChangedSignal(ATTR.Phase):Connect(function()
		local phase = state:GetAttribute(ATTR.Phase)
		local wave, waveCount = number(state, ATTR.Wave), number(state, ATTR.WaveCount)
		local wasBuyIn = lastPhase == "BuyIn"
		lastPhase = phase
		showXp = false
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
			local stage = state:GetAttribute(ATTR.Stage)
			bannerSub.Text = if wave >= waveCount
				then "Final wave!"
				elseif wave == 1 and type(stage) == "number" then stageLine(stage, waveCount, state)
				else ""
			Sounds.play("WaveStart")
		elseif phase == "Build" and wave > 1 then
			banner.Text = `WAVE {wave - 1} CLEARED`
			banner.TextColor3 = COLOR.Build
			bannerSub.Text = if state:GetAttribute(ATTR.BossNext)
				then "Build phase · A boss is coming!"
				elseif state:GetAttribute(ATTR.NewLane) then "Build phase · A new portal is opening!"
				else "Build phase"
			showXp = true
			Sounds.play("WaveCleared")
		else
			return
		end
		bannerAt = os.clock()
	end)

	-- A sub-core fell: its portals open from the next wave.
	state:GetAttributeChangedSignal(ATTR.SubCoreFell):Connect(function()
		if typeof(state:GetAttribute(ATTR.SubCoreFell)) ~= "number" then
			return
		end
		banner.Text = "THE CRYSTAL SHATTERED"
		banner.TextColor3 = COLOR.Combat
		bannerSub.Text = "More portals open next wave!"
		showXp = false
		Sounds.play("BossWarn")
		bannerAt = os.clock()
	end)

	local laneAt = -math.huge
	state:GetAttributeChangedSignal(ATTR.NewLane):Connect(function()
		if state:GetAttribute(ATTR.NewLane) == true then
			laneAt = os.clock()
			Sounds.play("BossWarn")
		end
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
		-- The Perk phase too once its full-screen pick is closed: the team builds while it waits.
		gui.Enabled = player:GetAttribute(ATTR.InMatch) == true
			and (phase == "Build" or phase == "Combat" or (phase == "Perk" and not CameraController.isMenuOpen("Perk")))
		bannerGui.Enabled = gui.Enabled
		menuButton.Visible = gui.Enabled
		if not gui.Enabled then
			setMenu(false)
		end
		if not gui.Enabled then
			return
		end
		fitTop()
		local time = workspace:GetServerTimeNow()
		local clock = os.clock()
		local waveCount = number(state, ATTR.WaveCount)
		local wave = MatchRules.buildWave(phase, number(state, ATTR.Wave))
		local endsAt = number(state, ATTR.PhaseEndsAt)
		local isBuild = MatchRules.isBuildTime(phase)
		local picking = phase == "Perk"

		waveTag.frame.Visible = not inRange
		waveTag.set("Wave", `{wave}/{waveCount}`)
		phaseLabel.Visible = not inRange
		phaseLabel.Text = if isBuild then "BUILD" else "COMBAT"
		phaseLabel.TextColor3 = if isBuild then COLOR.Build else COLOR.Combat
		coreBar.Visible = not inRange
		coreGem.Visible = not inRange
		rangeLabel.Visible = inRange
		if inRange then
			timerTag.set(nil, "")
		elseif isBuild then
			if endsAt > 0 then
				timerTag.set("Clock", MatchRules.formatTime(MatchRules.secondsLeft(endsAt, time)))
			else
				timerTag.set(nil, if picking then "Picking threads" else "Ready up!")
			end
		else
			timerTag.set("Skull", tostring(number(state, ATTR.EnemiesLeft)))
		end
		local secondsLeft = MatchRules.secondsLeft(endsAt, time)
		countdown.Visible = isBuild
			and not picking
			and not inRange
			and endsAt > 0
			and secondsLeft > 0
			and secondsLeft <= Config.BUILD_ALL_READY_COUNTDOWN
		if countdown.Visible then
			countdown.Text = if wave <= 1
				then `Match starting in {secondsLeft}...`
				else `Wave {wave} starting in {secondsLeft}...`
		end

		local hp, maxHp = number(state, ATTR.CoreHp), number(state, ATTR.CoreMaxHp)
		local share = if maxHp > 0 then math.clamp(hp / maxHp, 0, 1) else 0
		local flash = 1 - math.clamp((clock - flashAt) / FLASH_TIME, 0, 1)
		coreFill.Size = UDim2.fromScale(share, 1)
		coreFill.Visible = share > 0
		coreFill.BackgroundColor3 = COLOR.Low:Lerp(COLOR.Core, share):Lerp(Color3.new(1, 1, 1), flash)
		coreLabel.Text = `{math.ceil(hp)}/{maxHp}`

		local step = 1 - math.exp(-COUNT_RATE * (clock - lastFrame))
		lastFrame = clock
		shownCoins = countUp(shownCoins, number(player, BuildRules.ATTR.Coins), step)
		shownScore = countUp(shownScore, number(state, ATTR.Score), step)
		coinsLabel.Text = tostring(shownCoins)
		scoreTag.set("Trophy", tostring(shownScore))
		local combo = math.clamp((clock - comboAt) / COMBO_TIME, 0, 1)
		local loss = math.clamp((clock - lossAt) / LOSS_TIME, 0, 1)
		scoreTag.label.TextColor3 = COLOR.Coin
			:Lerp(COLOR.Cream, math.clamp(combo * 2 - 1, 0, 1))
			:Lerp(COLOR.Low, math.clamp(2 - loss * 2, 0, 1))
		lossLabel.Visible = loss < 1
		lossLabel.Text = `-{lost}`
		lossLabel.TextTransparency = loss * loss
		lossLabel.TextStrokeTransparency = 0.35 + 0.65 * loss * loss
		comboLabel.Visible = combo < 1 and not inRange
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
		laneWarning.Visible = isBuild and state:GetAttribute(ATTR.NewLane) == true
		-- Pops in, then keeps pulsing.
		laneGrow.Scale = 1 + 0.35 * math.max(0, 1 - (clock - laneAt) / LANE_POP) + 0.04 * math.abs(math.sin(clock * 4))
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
		-- Not in the Perk phase: the wave readies up in its build phase only.
		readyButton.Visible = phase == "Build" and not inRange
		readyRow.Visible = readyButton.Visible
		local readyWord = if ready then "UNREADY" else "READY"
		local readyCount = `{number(state, ATTR.ReadyCount)}/{number(state, ATTR.PlayerCount)}`
		readyButton.Text = `{Ui.key(READY_KEY.Name)}{readyWord} {readyCount}`
		-- Auto Ready: hidden in the tutorial (its steps lock Ready); the seconds until it readies you after AUTO.
		local tutorial = player:GetAttribute(TutorialRules.ATTR.Step) ~= nil
		local autoOn = if autoPending ~= nil then autoPending else player:GetAttribute(ATTR.AutoReady) == true
		local autoAt = player:GetAttribute(ATTR.AutoReadyAt)
		local autoText = if autoOn
				and not ready
				and typeof(autoAt) == "number"
			then `AUTO {math.max(1, math.ceil(autoAt - time))}`
			else "AUTO"
		if autoOn ~= shownAuto then
			shownAuto = autoOn
			autoCheck.set(autoOn)
		end
		autoCheck.button.Visible = not tutorial
		autoCheck.button.Text = autoText
		-- Greyed out while the tutorial locks it.
		local readyLive = TutorialRules.isLive(player:GetAttributes(), "Ready")
		local readyColor = if not readyLive then COLOR.Off elseif ready then COLOR.Bad else COLOR.Good
		Ui.paint(readyButton, readyColor, readyLive)

		local fade = math.clamp((clock - bannerAt) / BANNER_TIME, 0, 1) ^ 3
		banner.Visible = fade < 1
		banner.TextTransparency = fade
		banner.TextStrokeTransparency = 0.35 + 0.65 * fade
		bannerSub.TextTransparency = fade
		bannerSub.TextStrokeTransparency = 0.35 + 0.65 * fade
		bannerXp.frame.Visible = showXp and fade < 0.6

		local voteEndsAt = number(state, ATTR.SurrenderEndsAt)
		local voting = voteEndsAt > 0
		votePanel.Visible = voting
		if voting then
			local vote = player:GetAttribute(ATTR.SurrenderVote)
			voteLabel.Text = `Yes {number(state, ATTR.SurrenderYes)}/{MatchRules.surrenderNeeded(
				number(state, ATTR.PlayerCount)
			)} · No {number(state, ATTR.SurrenderNo)} · {MatchRules.secondsLeft(voteEndsAt, time)}s`
			-- The proposer's yes is already in: no buttons, just the tally.
			local proposer = state:GetAttribute(ATTR.SurrenderBy) == player.UserId
			yesButton.Visible, noButton.Visible = not proposer, not proposer
			votePanel.Size =
				UDim2.fromOffset(if proposer then VOTE_TEXT + 2 * Ui.PAD else VOTE_WIDTH, Ui.TOUCH + 2 * Ui.PAD)
			yesButton.Text = `{Ui.key(YES_KEY.Name)}YES`
			noButton.Text = `{Ui.key(NO_KEY.Name)}NO`
			Ui.paint(yesButton, if vote == true then COLOR.Bad else nil)
			Ui.paint(noButton, if vote == false then COLOR.Blue else nil)
		end

		-- The keyboard corner hides while a menu covers the screen.
		keys.Visible = Ui.key(SURRENDER_KEY.Name) ~= "" and not CameraController.isAnyMenuOpen()
		if menuGui.Enabled or keys.Visible then
			local perksText = `{Ui.key(PerksView.KEY.Name)}Perks · {PerksView.count()}`
			local statsText = `{Ui.key(StatsView.KEY.Name)}Stats`
			local wait = MatchRules.secondsLeft(number(state, ATTR.SurrenderReadyAt), time)
			local key = Ui.key(SURRENDER_KEY.Name)
			local word = if inRange then "Leave" else "Surrender"
			local surrenderText = if voting
				then "Vote under way"
				elseif wait > 0 then `{key}{word} {MatchRules.formatTime(wait)}`
				else `{key}{word}`
			local usable = not voting and wait == 0
			perksButton.Text, perksKey.Text = perksText, perksText
			statsButton.Text, statsKey.Text = statsText, statsText
			-- Shown while the emote wheel can open (not while placing, down or on the end screen).
			local emotesText = EmoteWheel.keyHint()
			emotesKey.Visible = emotesText ~= nil
			emotesKey.Text = emotesText or ""
			-- The shown lines close up from the bottom, so a hidden one leaves no gap (emotes off, placing).
			local slot = #keyLines
			for index = #keyLines, 1, -1 do
				local line = keyLines[index]
				if line.Visible then
					line.Position = UDim2.fromOffset(0, (slot - 1) * KEYS_LINE)
					slot -= 1
				end
			end
			surrenderButton.Text, surrenderKey.Text = surrenderText, surrenderText
			Ui.paint(surrenderButton, if usable then COLOR.Bad else COLOR.Off, usable)
			surrenderButton.AutoButtonColor = usable
			surrenderKey.TextColor3 = if usable then COLOR.Warn else COLOR.Cream
			surrenderKey.TextTransparency = if usable then 0 else 0.45
		end
	end)
end

return MatchHud
