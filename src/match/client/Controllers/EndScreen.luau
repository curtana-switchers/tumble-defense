--!strict
-- Shows the match result (win, loss or surrender), the wave it ended on, and the countdown back to the lobby.
-- Reads the attributes MatchService sets (MatchRules.ATTR).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MatchRules = require(ReplicatedStorage.Shared.MatchRules)

local ATTR = MatchRules.ATTR
local FONT = Enum.Font.FredokaOne
local WON_COLOR = Color3.fromRGB(110, 220, 120)
local LOST_COLOR = Color3.fromRGB(240, 90, 90)

local EndScreen = {}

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

function EndScreen.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)

	local gui = Instance.new("ScreenGui")
	gui.Name = "EndScreen"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.Enabled = false

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.45)
	panel.Size = UDim2.fromOffset(420, 200)
	panel.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
	panel.BackgroundTransparency = 0.2
	panel.Parent = gui
	Instance.new("UICorner").Parent = panel

	local titleLabel = makeLabel(panel, "Title", 16, 72)
	local detailLabel = makeLabel(panel, "Detail", 98, 32)
	local returnLabel = makeLabel(panel, "Return", 148, 26)

	gui.Parent = player:WaitForChild("PlayerGui")

	RunService.Heartbeat:Connect(function()
		local result = state:GetAttribute(ATTR.Result)
		gui.Enabled = player:GetAttribute(ATTR.InMatch) == true
			and state:GetAttribute(ATTR.Phase) == "Ended"
			and (result == "Won" or result == "Lost" or result == "Surrendered")
		if not gui.Enabled then
			return
		end
		local won = result == "Won"
		local wave = state:GetAttribute(ATTR.Wave) :: number? or 0
		titleLabel.Text = if won then "VICTORY!" elseif result == "Lost" then "DEFEAT" else "SURRENDERED"
		titleLabel.TextColor3 = if won then WON_COLOR else LOST_COLOR
		detailLabel.Text = if won
			then `All {wave} waves cleared`
			elseif result == "Lost" then `The Core fell on wave {wave}`
			else `The team gave up on wave {wave}`
		local endsAt = state:GetAttribute(ATTR.PhaseEndsAt) :: number? or 0
		returnLabel.Text = `Back to the lobby in {MatchRules.secondsLeft(endsAt, workspace:GetServerTimeNow())}`
	end)
end

return EndScreen
