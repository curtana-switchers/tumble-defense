--!strict
-- Shows the match result (win, loss or surrender), the wave it ended on, and the countdown back to the lobby.
-- While the defeat buy-in is on offer (phase BuyIn) it shows the offer instead: buy ([Y], RequestBuyIn true)
-- or decline ([N]), the declines so far and the offer's timer. Reads the attributes MatchService sets (MatchRules.ATTR).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)

local ATTR = MatchRules.ATTR
local FONT = Enum.Font.FredokaOne
local WON_COLOR = Color3.fromRGB(110, 220, 120)
local LOST_COLOR = Color3.fromRGB(240, 90, 90)
local BUY_COLOR = Color3.fromRGB(70, 160, 90)
local DECLINE_COLOR = Color3.fromRGB(150, 70, 70)
local IDLE_COLOR = Color3.fromRGB(60, 60, 80)
local BUY_KEY = Enum.KeyCode.Y
local DECLINE_KEY = Enum.KeyCode.N
local RESULT_HEIGHT = 200
local OFFER_HEIGHT = 270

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

local function makeButton(parent: Instance, name: string, x: number, width: number): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Position = UDim2.fromOffset(x, 186)
	button.Size = UDim2.fromOffset(width, 40)
	button.Font = FONT
	button.TextScaled = true
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Parent = parent
	Instance.new("UICorner").Parent = button
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 6)
	padding.Parent = button
	return button
end

function EndScreen.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local buyIn = Remotes.get("RequestBuyIn")

	local gui = Instance.new("ScreenGui")
	gui.Name = "EndScreen"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.Enabled = false

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.45)
	panel.Size = UDim2.fromOffset(420, RESULT_HEIGHT)
	panel.BackgroundColor3 = Color3.fromRGB(30, 30, 45)
	panel.BackgroundTransparency = 0.2
	panel.Parent = gui
	Instance.new("UICorner").Parent = panel

	local titleLabel = makeLabel(panel, "Title", 16, 72)
	local detailLabel = makeLabel(panel, "Detail", 98, 32)
	local returnLabel = makeLabel(panel, "Return", 148, 26)
	local offerLabel = makeLabel(panel, "Offer", 140, 28)
	local buyButton = makeButton(panel, "Buy", 20, 236)
	local declineButton = makeButton(panel, "Decline", 268, 132)
	local statusLabel = makeLabel(panel, "Status", 234, 24)
	buyButton.BackgroundColor3 = BUY_COLOR
	buyButton.Text = `[Y] Second Chance · {Config.PRODUCTS.BuyIn.robux} Robux`

	gui.Parent = player:WaitForChild("PlayerGui")

	local function offering(): boolean
		return gui.Enabled and state:GetAttribute(ATTR.Phase) == "BuyIn"
	end
	local function choose(buy: boolean)
		if offering() then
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
		local won = result == "Won"
		local wave = state:GetAttribute(ATTR.Wave) :: number? or 0
		local endsAt = state:GetAttribute(ATTR.PhaseEndsAt) :: number? or 0
		local left = MatchRules.secondsLeft(endsAt, workspace:GetServerTimeNow())
		panel.Size = UDim2.fromOffset(420, if offer then OFFER_HEIGHT else RESULT_HEIGHT)
		returnLabel.Visible = not offer
		offerLabel.Visible = offer
		buyButton.Visible = offer
		declineButton.Visible = offer
		statusLabel.Visible = offer
		if offer then
			titleLabel.Text = "THE CORE FELL"
			titleLabel.TextColor3 = LOST_COLOR
			detailLabel.Text = `Retry wave {wave} from its start?`
			offerLabel.Text = "One purchase saves the whole team"
			local declined = player:GetAttribute(ATTR.BuyInDeclined) == true
			declineButton.Text = if declined then "Declined" else "[N] Decline"
			declineButton.BackgroundColor3 = if declined then IDLE_COLOR else DECLINE_COLOR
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
		titleLabel.TextColor3 = if won then WON_COLOR else LOST_COLOR
		detailLabel.Text = if won
			then `All {wave} waves cleared`
			elseif result == "Lost" then `The Core fell on wave {wave}`
			else `The team gave up on wave {wave}`
		returnLabel.Text = `Back to the lobby in {left}`
	end)
end

return EndScreen
