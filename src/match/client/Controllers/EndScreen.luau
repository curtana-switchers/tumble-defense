--!strict
-- Shows the match result (win, loss or surrender), the wave it ended on, the team's score and the countdown back
-- to the lobby.
-- While the defeat buy-in is on offer (phase BuyIn) it shows the offer instead: buy ([Y], RequestBuyIn true)
-- or decline ([N]), the declines so far and the offer's timer; fingertip-tall buttons on touch screens. Reads the attributes MatchService sets (MatchRules.ATTR).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(ReplicatedStorage.Shared.Ui)

local ATTR = MatchRules.ATTR
local COLOR = Ui.COLOR
local BUY_KEY = Enum.KeyCode.Y
local DECLINE_KEY = Enum.KeyCode.N
local WIDTH = 420
local RESULT_HEIGHT = 230
local OFFER_HEIGHT = 270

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
	panel.Size = UDim2.fromOffset(WIDTH, RESULT_HEIGHT)
	Ui.scaled(panel)

	local titleLabel = Ui.line(panel, "Title", 16, 72, nil, "Hero")
	local detailLabel = Ui.line(panel, "Detail", 98, 32, nil, "Heading")
	local scoreLabel = Ui.line(panel, "Score", 136, 30, nil, "Title")
	scoreLabel.TextColor3 = COLOR.Coin
	local returnLabel = Ui.line(panel, "Return", 178, 26)
	local offerLabel = Ui.line(panel, "Offer", 140, 28)
	local buyButton = Ui.button(panel, "Buy")
	buyButton.Position = UDim2.fromOffset(20, 186)
	Ui.paint(buyButton, COLOR.Robux)
	local declineButton = Ui.button(panel, "Decline")
	declineButton.Position = UDim2.fromOffset(268, 186)
	local statusLabel = Ui.line(panel, "Status", 0, 24, nil, "Small")
	local offerHeight = OFFER_HEIGHT
	Ui.onLayout(function()
		local height = Ui.tap(40)
		buyButton.Size = UDim2.fromOffset(236, height)
		declineButton.Size = UDim2.fromOffset(132, height)
		statusLabel.Position = UDim2.fromOffset(Ui.PAD, 186 + height + 8)
		offerHeight = OFFER_HEIGHT + height - 40
	end)

	gui.Parent = player:WaitForChild("PlayerGui")

	local function offering(): boolean
		return gui.Enabled and state:GetAttribute(ATTR.Phase) == "BuyIn"
	end
	local function choose(buy: boolean)
		local problem = if buy then Products.unavailable("Product", "BuyIn") else nil
		if problem then
			Ui.toast(problem)
		elseif offering() then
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
		panel.Size = UDim2.fromOffset(WIDTH, if offer then offerHeight else RESULT_HEIGHT)
		returnLabel.Visible = not offer
		scoreLabel.Visible = not offer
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
		titleLabel.Text = if won then "VICTORY!" elseif result == "Lost" then "DEFEAT" else "SURRENDERED"
		titleLabel.TextColor3 = if won then COLOR.Health else COLOR.Low
		detailLabel.Text = if won
			then `All {wave} waves cleared`
			elseif result == "Lost" then `The Core fell on wave {wave}`
			else `The team gave up on wave {wave}`
		scoreLabel.Text = `Score {state:GetAttribute(ATTR.Score) or 0}`
		returnLabel.Text = `Back to the lobby in {left}`
	end)
end

return EndScreen
