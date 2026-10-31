--!strict
-- Match HUD for players in a match. Top middle: wave and phase, the build countdown or enemies left, and a Core
-- HP bar that flashes on hits; beside it the coin counter with a "+N" pop on gains; below it the Ready button
-- (with the ready count, key F) in the build phase. A banner announces each wave and each cleared wave.
-- Bottom right: Surrender (key P), which needs a second press within
-- CONFIRM_TIME to start a vote (RequestSurrender). While a vote runs, a panel in its place shows the tally and
-- time left with Yes/No buttons (keys Y and N). Each button shows its key, since the mouse is usually locked.
-- Hidden once the match ends (EndScreen takes over). Reads the attributes MatchService sets (MatchRules.ATTR).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(script.Parent.Parent.Sounds)

local ATTR = MatchRules.ATTR
local FONT = Enum.Font.FredokaOne
local PANEL_COLOR = Color3.fromRGB(30, 30, 45)
local BUILD_COLOR = Color3.fromRGB(120, 200, 255)
local COMBAT_COLOR = Color3.fromRGB(255, 150, 70)
local COIN_COLOR = Color3.fromRGB(255, 220, 90)
local CORE_FULL_COLOR = Color3.fromRGB(110, 220, 120)
local CORE_LOW_COLOR = Color3.fromRGB(240, 70, 70)
local YES_COLOR = Color3.fromRGB(150, 70, 70)
local NO_COLOR = Color3.fromRGB(70, 110, 160)
local IDLE_COLOR = Color3.fromRGB(60, 60, 80)
local FLASH_TIME = 0.3
local POP_TIME = 1
local BANNER_TIME = 2.5
local CONFIRM_TIME = 3
local READY_KEY = Enum.KeyCode.F
local SURRENDER_KEY = Enum.KeyCode.P
local YES_KEY = Enum.KeyCode.Y
local NO_KEY = Enum.KeyCode.N

local MatchHud = {}

local function makeLabel(parent: Instance, name: string, y: number, height: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(0, y)
	label.Size = UDim2.new(1, 0, 0, height)
	label.Font = FONT
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.5
	label.Text = ""
	label.Parent = parent
	return label
end

local function makePanel(parent: Instance, name: string): Frame
	local panel = Instance.new("Frame")
	panel.Name = name
	panel.BackgroundColor3 = PANEL_COLOR
	panel.BackgroundTransparency = 0.3
	panel.Parent = parent
	Instance.new("UICorner").Parent = panel
	return panel
end

local function makeButton(parent: Instance, name: string): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Font = FONT
	button.TextScaled = true
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Parent = parent
	Instance.new("UICorner").Parent = button
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 5)
	padding.PaddingBottom = UDim.new(0, 5)
	padding.Parent = button
	return button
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

	local gui = Instance.new("ScreenGui")
	gui.Name = "MatchHud"
	gui.ResetOnSpawn = false
	gui.Enabled = false

	local panel = makePanel(gui, "Status")
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.new(0.5, 0, 0, 12)
	panel.Size = UDim2.fromOffset(320, 108)
	local phaseLabel = makeLabel(panel, "Phase", 6, 24)
	local timerLabel = makeLabel(panel, "Timer", 32, 34)

	local coreBar = Instance.new("Frame")
	coreBar.Name = "CoreBar"
	coreBar.Position = UDim2.fromOffset(12, 72)
	coreBar.Size = UDim2.new(1, -24, 0, 26)
	coreBar.BackgroundColor3 = Color3.fromRGB(15, 15, 25)
	coreBar.Parent = panel
	Instance.new("UICorner").Parent = coreBar
	local coreFill = Instance.new("Frame")
	coreFill.Size = UDim2.fromScale(1, 1)
	coreFill.Parent = coreBar
	Instance.new("UICorner").Parent = coreFill
	local coreLabel = makeLabel(coreBar, "Core", 2, 22)
	coreLabel.ZIndex = 2

	-- Beside the status panel, clear of the player list in the top right.
	local coinsPanel = makePanel(gui, "Coins")
	coinsPanel.Position = UDim2.new(0.5, 168, 0, 12)
	coinsPanel.Size = UDim2.fromOffset(150, 44)
	local coinsLabel = makeLabel(coinsPanel, "Amount", 6, 32)
	coinsLabel.TextColor3 = COIN_COLOR
	local popLabel = makeLabel(coinsPanel, "Gain", 48, 24)
	popLabel.TextColor3 = COIN_COLOR

	local readyButton = makeButton(panel, "Ready")
	readyButton.AnchorPoint = Vector2.new(0.5, 0)
	readyButton.Position = UDim2.new(0.5, 0, 1, 8)
	readyButton.Size = UDim2.fromOffset(180, 40)

	local banner = makeLabel(gui, "Banner", 0, 70)
	banner.AnchorPoint = Vector2.new(0, 0.5)
	banner.Position = UDim2.fromScale(0, 0.3)
	local bannerSub = makeLabel(banner, "Sub", 72, 32)

	local surrenderButton = makeButton(gui, "Surrender")
	surrenderButton.AnchorPoint = Vector2.new(1, 1)
	surrenderButton.Position = UDim2.new(1, -16, 1, -16)
	surrenderButton.Size = UDim2.fromOffset(170, 36)

	local votePanel = makePanel(gui, "SurrenderVote")
	votePanel.AnchorPoint = Vector2.new(1, 1)
	votePanel.Position = UDim2.new(1, -16, 1, -16)
	votePanel.Size = UDim2.fromOffset(240, 124)
	makeLabel(votePanel, "Title", 6, 30).Text = "SURRENDER?"
	local voteLabel = makeLabel(votePanel, "Tally", 38, 24)
	local yesButton = makeButton(votePanel, "Yes")
	yesButton.Position = UDim2.fromOffset(10, 72)
	yesButton.Size = UDim2.new(0.5, -15, 0, 40)
	yesButton.Text = "[Y] YES"
	local noButton = makeButton(votePanel, "No")
	noButton.Position = UDim2.new(0.5, 5, 0, 72)
	noButton.Size = UDim2.new(0.5, -15, 0, 40)
	noButton.Text = "[N] NO"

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
			banner.TextColor3 = BUILD_COLOR
			bannerSub.Text = if typeof(by) == "string"
				then `{by} saved the team · Rebuild for wave {wave}`
				else `Rebuild for wave {wave}`
			Sounds.play("WaveCleared")
		elseif phase == "Combat" then
			banner.Text = `WAVE {wave}`
			banner.TextColor3 = COMBAT_COLOR
			bannerSub.Text = if wave >= waveCount then "Final wave!" else ""
			Sounds.play("WaveStart")
		elseif phase == "Build" and wave > 1 then
			banner.Text = `WAVE {wave - 1} CLEARED`
			banner.TextColor3 = BUILD_COLOR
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
		if not gui.Enabled then
			return
		end
		local time = workspace:GetServerTimeNow()
		local clock = os.clock()
		local wave, waveCount = number(state, ATTR.Wave), number(state, ATTR.WaveCount)
		local endsAt = number(state, ATTR.PhaseEndsAt)
		local isBuild = phase == "Build"

		phaseLabel.Text = `WAVE {wave}/{waveCount} · {if isBuild then "BUILD" else "COMBAT"}`
		phaseLabel.TextColor3 = if isBuild then BUILD_COLOR else COMBAT_COLOR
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
		coreFill.BackgroundColor3 = CORE_LOW_COLOR:Lerp(CORE_FULL_COLOR, share):Lerp(Color3.new(1, 1, 1), flash)
		coreLabel.Text = `CORE {math.ceil(hp)}/{maxHp}`

		coinsLabel.Text = `Coins {number(player, BuildRules.ATTR.Coins)}`
		local pop = math.clamp((clock - popAt) / POP_TIME, 0, 1)
		popLabel.Visible = pop < 1
		popLabel.Text = `+{gained}`
		popLabel.TextTransparency = pop
		popLabel.TextStrokeTransparency = 0.5 + pop / 2

		local ready = player:GetAttribute(ATTR.Ready) == true
		readyButton.Visible = isBuild
		local readyWord = if ready then "UNREADY" else "READY"
		readyButton.Text = `[F] {readyWord} {number(state, ATTR.ReadyCount)}/{number(state, ATTR.PlayerCount)}`
		readyButton.BackgroundColor3 = if ready then Color3.fromRGB(150, 70, 70) else Color3.fromRGB(70, 160, 90)

		local fade = math.clamp((clock - bannerAt) / BANNER_TIME, 0, 1) ^ 3
		banner.Visible = fade < 1
		banner.TextTransparency = fade
		banner.TextStrokeTransparency = 0.5 + fade / 2
		bannerSub.TextTransparency = fade
		bannerSub.TextStrokeTransparency = 0.5 + fade / 2

		local voteEndsAt = number(state, ATTR.SurrenderEndsAt)
		local voting = voteEndsAt > 0
		votePanel.Visible = voting
		surrenderButton.Visible = not voting
		if voting then
			local vote = player:GetAttribute(ATTR.SurrenderVote)
			voteLabel.Text = `Yes {number(state, ATTR.SurrenderYes)}/{MatchRules.surrenderNeeded(
				number(state, ATTR.PlayerCount)
			)} · No {number(state, ATTR.SurrenderNo)} · {MatchRules.secondsLeft(voteEndsAt, time)}s`
			yesButton.BackgroundColor3 = if vote == true then YES_COLOR else IDLE_COLOR
			noButton.BackgroundColor3 = if vote == false then NO_COLOR else IDLE_COLOR
			confirmUntil = 0
		else
			local wait = MatchRules.secondsLeft(number(state, ATTR.SurrenderReadyAt), time)
			local confirming = clock < confirmUntil
			surrenderButton.Text = if wait > 0
				then `[P] Surrender {MatchRules.formatTime(wait)}`
				elseif confirming then "[P] again to confirm"
				else "[P] Surrender"
			surrenderButton.BackgroundColor3 = if confirming then YES_COLOR else IDLE_COLOR
			surrenderButton.AutoButtonColor = wait == 0
			surrenderButton.TextTransparency = if wait > 0 then 0.5 else 0
		end
	end)
end

return MatchHud
