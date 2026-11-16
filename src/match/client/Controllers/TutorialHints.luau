--!strict
-- New player hints (DESIGN: New player hints, Config.NEW_PLAYER_HINTS): below account level
-- ACCOUNT_LEVEL.earlyLevels the player sees their own level's hints, one at a time, each when its wave and phase come
-- up, for SHOW_TIME or until tapped; a hint or card `only` for Skipped or Taught players goes by whether they hold the
-- tutorial's emblem (EmblemRules.wonTutorial). In a build phase the cards for what the coming wave brings in first
-- (MatchRules.ATTR.TutorialNew, Config.TUTORIAL_CARDS) go first, for those players too; tapping a card opens the Codex. A phase change drops what is left of the last
-- phase's hints. Not in the range, nor the tutorial match (TutorialGuide). Hidden (time paused) while a menu is open. They show just over the
-- loadout bar's stack, clear of its text (BuildController.barTop; at the top they were in the way: user 2026-11-11),
-- else at the bottom (over the perk pick too).
-- Game tips (GameTip, TipService) show here too, for every player, after the coming wave's cards and before the
-- level's hints; the server hears when one shows (RequestTipSeen). The Loss tip is the end screen's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local BuildController = require(script.Parent.BuildController)
local CameraController = require(ReplicatedStorage.Shared.CameraController)
local CodexMenu = require(ReplicatedStorage.Shared.CodexMenu)
local Config = require(ReplicatedStorage.Shared.Config)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local Icons = require(ReplicatedStorage.Shared.Icons)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PerkMenu = require(script.Parent.PerkMenu)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SettingsMenu = require(ReplicatedStorage.Shared.SettingsMenu)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)

local ATTR = MatchRules.ATTR
local COLOR = Ui.COLOR
local SHOW_TIME = 9
local FADE_TIME = 0.25
-- In panel pixels: the hint's size and its icon's.
local WIDTH = 380
local HEIGHT = 60
local ICON = 36
-- Over the perk pick, under the stats and end screens.
local ORDER = 9

-- `tip`: a game tip's id (TipRules), reported once it shows.
type Hint = { key: string, icon: string, text: string, codex: boolean, tip: string? }

local TutorialHints = {}

-- The hint (set by `start`).
local hintPanel: Frame? = nil

-- The top of the hint on screen while it shows, else nil.
function TutorialHints.top(): number?
	local frame = hintPanel
	if frame and frame.Visible then
		return frame.AbsolutePosition.Y
	end
	return nil
end

function TutorialHints.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	if state:GetAttribute(ATTR.Range) == true or state:GetAttribute(TutorialRules.MATCH_ATTR) == true then
		return
	end

	local gui = Ui.screen("TutorialHints", ORDER)
	local panel = Ui.panel(gui, "Hint")
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	panel.BackgroundColor3 = COLOR.Ink
	panel.Visible = false
	hintPanel = panel
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR.Coin
	stroke.Thickness = 2
	stroke.Parent = panel
	Ui.scaled(panel)
	local icon = Icons.make(panel, "Coin", ICON)
	icon.Position = UDim2.fromOffset(Ui.PAD + ICON / 2, HEIGHT / 2)
	local label = Ui.label(panel, "Text", nil, "Body")
	label.Position = UDim2.fromOffset(2 * Ui.PAD + ICON, 0)
	label.Size = UDim2.fromOffset(WIDTH - 3 * Ui.PAD - ICON, HEIGHT)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextWrapped = true
	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.BackgroundTransparency = 1
	tap.Text = ""
	tap.Size = UDim2.fromScale(1, 1)
	tap.ZIndex = 5
	tap.Parent = panel
	gui.Parent = player:WaitForChild("PlayerGui")

	local queue: { Hint } = {}
	local queued: { [string]: true } = {}
	local shown: Hint? = nil
	local shownAt = 0

	local function push(hint: Hint)
		if not queued[hint.key] then
			queued[hint.key] = true
			table.insert(queue, hint)
		end
	end

	local function nextHint()
		shown = table.remove(queue, 1)
		shownAt = os.clock()
		if shown then
			if shown.tip then
				Remotes.get("RequestTipSeen"):FireServer(shown.tip)
			end
			Icons.paint(icon, shown.icon :: any)
			label.Text = if shown.codex then `{shown.text} · tap for the Codex` else shown.text
			Sounds.play("UiClick")
		end
		panel.Visible = shown ~= nil
	end

	local function phase(): string
		return state:GetAttribute(ATTR.Phase) :: string? or ""
	end

	-- The player's account level, or nil while their profile loads.
	local function level(): number?
		local xp = player:GetAttribute(AccountRules.ATTR.Xp)
		return if typeof(xp) == "number" then AccountRules.level(xp) else nil
	end

	-- Who the player is to `only` hints and cards: Taught once they won the tutorial (its emblem), else Skipped; nil
	-- while their profile loads.
	local function audience(): Types.HintAudience?
		local progress = player:GetAttribute(EmblemRules.ATTR)
		if progress == nil then
			return nil
		end
		return if EmblemRules.wonTutorial(EmblemRules.decode(progress)) then "Taught" else "Skipped"
	end

	-- Whether a hint or card `only` for some players is for this one (never while the profile loads).
	local function forMe(only: Types.HintAudience?): boolean
		return only == nil or only == audience()
	end

	-- The cards for what the coming wave brings in, below account level ACCOUNT_LEVEL.earlyLevels.
	local function pushCards()
		local ids = state:GetAttribute(ATTR.TutorialNew)
		local mine = level()
		if phase() ~= "Build" or typeof(ids) ~= "string" or not mine or mine >= Config.ACCOUNT_LEVEL.earlyLevels then
			return
		end
		-- Cards go first, before this phase's hints.
		local at = 1
		for _, id in string.split(ids, ",") do
			local card = Config.TUTORIAL_CARDS[id]
			local key = `card:{id}`
			if card and forMe(card.only) and not queued[key] then
				queued[key] = true
				table.insert(queue, at, { key = key, icon = card.icon, text = card.text, codex = true })
				at += 1
			end
		end
	end

	-- This phase's hints for the player's level (again once the profile loads: queued ones aren't repeated).
	local function pushHints()
		local now, wave = phase(), state:GetAttribute(ATTR.Wave) :: number? or 0
		local at = level()
		local run = at and Config.NEW_PLAYER_HINTS[at]
		if not run then
			return
		end
		for index, hint in run.hints do
			if hint.wave == wave and hint.phase == now and forMe(hint.only) then
				push({ key = `{at}:{index}:{wave}`, icon = hint.icon, text = hint.text, codex = false })
			end
		end
	end

	-- Phase and Wave change one after the other, so a new phase is a new pair of the two.
	local lastPair = ""
	local function onPhase()
		local pair = `{phase()}:{state:GetAttribute(ATTR.Wave)}`
		if pair == lastPair then
			return
		end
		lastPair = pair
		-- Dropped unseen, so they may come again: the Wave change right after Phase would lose this phase's cards.
		for _, item in queue do
			queued[item.key] = nil
		end
		table.clear(queue)
		shown = nil
		panel.Visible = false
		pushCards()
		pushHints()
	end

	-- A game tip goes after the cards queued (they lead the build phase), before the level's hints.
	Remotes.get("GameTip").OnClientEvent:Connect(function(id: string, tipIcon: string, text: string)
		local key = `tip:{id}`
		if id == "Loss" or queued[key] then
			return
		end
		local at = 1
		while queue[at] and string.sub(queue[at].key, 1, 5) == "card:" do
			at += 1
		end
		queued[key] = true
		table.insert(queue, at, { key = key, icon = tipIcon, text = text, codex = false, tip = id })
	end)
	state:GetAttributeChangedSignal(ATTR.Phase):Connect(onPhase)
	state:GetAttributeChangedSignal(ATTR.Wave):Connect(onPhase)
	state:GetAttributeChangedSignal(ATTR.TutorialNew):Connect(pushCards)
	for _, attribute in { AccountRules.ATTR.Xp, EmblemRules.ATTR } do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			pushCards()
			pushHints()
		end)
	end
	onPhase()

	tap.Activated:Connect(function()
		if shown and shown.codex then
			CodexMenu.setOpen(true)
		end
		nextHint()
	end)

	RunService.RenderStepped:Connect(function(dt)
		local clock = os.clock()
		-- Hidden, its time paused, while a menu is open (it covered the shop: playtest 2026-11-05).
		if CameraController.isAnyMenuOpen() or SettingsMenu.isOpen() then
			panel.Visible = false
			shownAt += dt
			return
		end
		panel.Visible = shown ~= nil
		if (shown and clock - shownAt > SHOW_TIME) or (not shown and #queue > 0) then
			nextHint()
		end
		if not shown then
			return
		end
		local fade = math.clamp((SHOW_TIME - (clock - shownAt)) / FADE_TIME, 0, 1)
		panel.BackgroundTransparency = 0.1 + 0.9 * (1 - fade)
		label.TextTransparency = 1 - fade
		stroke.Transparency = 1 - fade
		-- Over the loadout bar's stack (centred on it: it moves left of the touch controls), else at the bottom
		-- (over the full-screen perk pick too). Never past the screen's edges.
		local offset, size = gui.AbsolutePosition, gui.AbsoluteSize
		local barTop, barMiddle = BuildController.barTop()
		local over = barTop ~= nil and not CameraController.isMenuOpen("Perk")
		-- Over the perk pick's bar too while it shows over the loadout bar.
		local perkTop = PerkMenu.barTop()
		if over and perkTop then
			barTop = math.min(barTop :: number, perkTop)
		end
		local bottom = if over then (barTop :: number) - Ui.GAP else offset.Y + size.Y - Ui.MARGIN
		local half = panel.AbsoluteSize.X / 2
		local middle = math.clamp(
			if over then barMiddle - offset.X else size.X / 2,
			math.min(half + Ui.MARGIN, size.X / 2),
			math.max(size.X - half - Ui.MARGIN, size.X / 2)
		)
		panel.AnchorPoint = Vector2.new(0.5, 1)
		panel.Position = UDim2.fromOffset(middle, bottom - offset.Y)
	end)
end

return TutorialHints
