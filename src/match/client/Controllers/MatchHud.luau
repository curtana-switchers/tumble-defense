--!strict
-- Phase HUD for players in a match: phase, wave, timer or enemies left, ready count, Core HP and the Ready button.
-- Hidden once the match ends (EndScreen takes over). Reads the attributes MatchService sets (MatchRules.ATTR).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local ATTR = MatchRules.ATTR
local FONT = Enum.Font.FredokaOne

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

function MatchHud.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local setReady = Remotes.get("RequestSetReady")

	local gui = Instance.new("ScreenGui")
	gui.Name = "MatchHud"
	gui.ResetOnSpawn = false
	gui.Enabled = false

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.Position = UDim2.new(0.5, 0, 0, 12)
	panel.Size = UDim2.fromOffset(320, 96)
	panel.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
	panel.BackgroundTransparency = 0.3
	panel.Parent = gui
	Instance.new("UICorner").Parent = panel

	local phaseLabel = makeLabel(panel, "Phase", 6, 28)
	local timerLabel = makeLabel(panel, "Timer", 34, 32)
	local infoLabel = makeLabel(panel, "Info", 68, 22)

	local readyButton = Instance.new("TextButton")
	readyButton.AnchorPoint = Vector2.new(0.5, 0)
	readyButton.Position = UDim2.new(0.5, 0, 1, 8)
	readyButton.Size = UDim2.fromOffset(160, 40)
	readyButton.Font = FONT
	readyButton.TextScaled = true
	readyButton.TextColor3 = Color3.new(1, 1, 1)
	readyButton.Parent = panel
	Instance.new("UICorner").Parent = readyButton

	readyButton.Activated:Connect(function()
		setReady:FireServer(player:GetAttribute(ATTR.Ready) ~= true)
	end)

	gui.Parent = player:WaitForChild("PlayerGui")

	RunService.Heartbeat:Connect(function()
		local phase = state:GetAttribute(ATTR.Phase)
		gui.Enabled = player:GetAttribute(ATTR.InMatch) == true and phase ~= "Ended"
		if not gui.Enabled then
			return
		end
		local wave = state:GetAttribute(ATTR.Wave) :: number? or 0
		local waveCount = state:GetAttribute(ATTR.WaveCount) :: number? or 0
		local endsAt = state:GetAttribute(ATTR.PhaseEndsAt) :: number? or 0
		local isBuild = phase == "Build"

		phaseLabel.Text = `{if isBuild then "BUILD" else "COMBAT"} · Wave {wave}/{waveCount}`
		local core = `Core {state:GetAttribute(ATTR.CoreHp) or 0}/{state:GetAttribute(ATTR.CoreMaxHp) or 0}`
		if isBuild then
			timerLabel.Text = if endsAt > 0
				then MatchRules.formatTime(MatchRules.secondsLeft(endsAt, workspace:GetServerTimeNow()))
				else "Ready up!"
			infoLabel.Text =
				`Ready {state:GetAttribute(ATTR.ReadyCount) or 0}/{state:GetAttribute(ATTR.PlayerCount) or 0} · {core}`
		else
			timerLabel.Text = `{state:GetAttribute(ATTR.EnemiesLeft) or 0} enemies left`
			infoLabel.Text = core
		end

		local ready = player:GetAttribute(ATTR.Ready) == true
		readyButton.Visible = isBuild
		readyButton.Text = if ready then "UNREADY" else "READY"
		readyButton.BackgroundColor3 = if ready then Color3.fromRGB(150, 70, 70) else Color3.fromRGB(70, 160, 90)
	end)
end

return MatchHud
