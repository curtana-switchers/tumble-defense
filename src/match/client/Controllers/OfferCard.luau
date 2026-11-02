--!strict
-- The contextual offer card (Offers): a small panel on the left edge while the player's Offer attribute shows
-- one, with a button per product (RequestTakeOffer), a bar running down to OfferEndsAt and an X that hides it.
-- It never takes the cursor or blocks play. Other controllers report the moments an offer may show at
-- (`report`, RequestOfferMoment); the server decides.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local OfferRules = require(ReplicatedStorage.Shared.OfferRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(ReplicatedStorage.Shared.Ui)

local Sounds = require(script.Parent.Parent.Sounds)

local ATTR = OfferRules.ATTR
local COLOR = Ui.COLOR
local WIDTH = 260
local BUTTON_HEIGHT = 40
-- Seconds between two reports of the same moment.
local REPORT_GAP = 1

-- Each offer's title, line, and button text per product (`coins` = OfferRules.pouchCoins for this wave).
type View = { title: string, text: string, buttons: { [string]: (coins: number) -> string } }
local VIEWS: { [string]: View } = {
	CoinPouch = {
		title = "Short on coins?",
		text = "Top up and keep building",
		buttons = {
			CoinPouch = function(coins)
				return `Coin Pouch · +{coins}`
			end,
			TeamPouch = function(coins)
				return `Team Pouch · +{coins} each`
			end,
		},
	},
	SpeedBoots = {
		title = "Speed Boots",
		text = `Walk {math.round((Config.SPEED_BOOTS - 1) * 100)}% faster for the rest of the run`,
		buttons = {
			SpeedBoots = function()
				return "Lace up"
			end,
		},
	},
}
for key, view in VIEWS do
	for _, product in OfferRules.products(key) do
		assert(view.buttons[product], `OfferCard: no button for {product} on offer {key}`)
	end
end

local OfferCard = {}

local reportMoment: RemoteEvent? = nil
local reportedAt: { [string]: number } = {}

-- Tells the server moment `moment` (an OfferRules.MOMENTS key) just happened.
function OfferCard.report(moment: string)
	assert(OfferRules.MOMENTS[moment], `Unknown offer moment {moment}`)
	local at = os.clock()
	if reportMoment and at >= (reportedAt[moment] or -math.huge) + REPORT_GAP then
		reportedAt[moment] = at
		reportMoment:FireServer(moment)
	end
end

function OfferCard.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	reportMoment = Remotes.get("RequestOfferMoment")
	local takeOffer = Remotes.get("RequestTakeOffer")

	local gui = Ui.screen("OfferCard", 6)
	gui.Enabled = false
	-- On the left edge, clear of every menu: the build menu and defense card are on the right, the HUD top centre,
	-- the shop and loadout centred (leaving the left edge free at any scale). Left middle; on touch screens below
	-- the top-left stack (Ui.TOUCH_TOP_LEFT), above the thumbstick. `spot` is scaled, so the gap below it is too.
	local spot = Instance.new("Frame")
	spot.Name = "Spot"
	spot.BackgroundTransparency = 1
	spot.Parent = gui
	Ui.scaled(spot)
	local panel = Ui.panel(spot, "Offer")
	local title = Ui.line(panel, "Title", Ui.PAD, 26)
	title.TextColor3 = COLOR.Coin
	local text = Ui.line(panel, "Text", Ui.PAD + 28, 34)
	text.TextWrapped = true
	local close = Ui.button(panel, "Close", "X")
	Ui.paint(close, COLOR.Bad)
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Position = UDim2.new(1, -4, 0, 4)
	local trough, fill = Ui.bar(panel, "Timer")
	fill.BackgroundColor3 = COLOR.Coin

	-- The products' buttons, made when an offer first shows.
	local buttons: { [string]: TextButton } = {}
	local shown: string? = nil
	local shownEndsAt = 0
	-- The offer the player closed (until it changes).
	local hidden: number? = nil

	local function layout(key: string)
		for _, button in buttons do
			button.Visible = false
		end
		local y = Ui.PAD + 66
		local height = Ui.tap(BUTTON_HEIGHT)
		for _, product in OfferRules.products(key) do
			local button = buttons[product]
			if not button then
				local made = Ui.button(panel, product)
				Ui.paint(made, COLOR.Robux)
				made.Activated:Connect(function()
					local problem = Products.unavailable("Product", product)
					if problem then
						Ui.toast(problem)
						return
					end
					hidden = shownEndsAt
					takeOffer:FireServer(product)
				end)
				buttons[product] = made
				button = made
			end
			button.Position = UDim2.fromOffset(Ui.PAD, y)
			button.Size = UDim2.new(1, -2 * Ui.PAD, 0, height)
			button.Visible = true
			y += height + Ui.GAP
		end
		trough.Position = UDim2.fromOffset(Ui.PAD, y + 2)
		trough.Size = UDim2.new(1, -2 * Ui.PAD, 0, 8)
		panel.Size = UDim2.fromOffset(WIDTH, y + 10 + Ui.PAD)
	end
	Ui.onLayout(function(touch)
		local size = if touch then Ui.TAP else 26
		close.Size = UDim2.fromOffset(size, size)
		spot.AnchorPoint = Vector2.new(0, if touch then 0 else 0.5)
		spot.Position = if touch then UDim2.fromOffset(Ui.MARGIN, Ui.MARGIN) else UDim2.new(0, Ui.MARGIN, 0.5, 0)
		spot.Size = UDim2.fromOffset(WIDTH, if touch then Ui.TOUCH_TOP_LEFT else 0)
		panel.AnchorPoint = Vector2.new(0, if touch then 0 else 0.5)
		panel.Position = if touch then UDim2.new(0, 0, 1, Ui.GAP) else UDim2.fromScale(0, 0.5)
		if shown then
			layout(shown)
		end
	end)
	close.Activated:Connect(function()
		hidden = shownEndsAt
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
	-- Every Robux purchase (offers, shop, buy-in, perks) chimes when it is granted.
	player:GetAttributeChangedSignal(Products.GRANTED_AT):Connect(function()
		Sounds.play("PurchaseGranted")
	end)

	RunService.Heartbeat:Connect(function()
		local key = player:GetAttribute(ATTR.Offer)
		local endsAt = player:GetAttribute(ATTR.OfferEndsAt) :: number? or 0
		local left = endsAt - workspace:GetServerTimeNow()
		local phase = state:GetAttribute(MatchRules.ATTR.Phase)
		local view = if typeof(key) == "string" then VIEWS[key] else nil
		gui.Enabled = view ~= nil
			and left > 0
			and hidden ~= endsAt
			and player:GetAttribute(MatchRules.ATTR.InMatch) == true
			and (phase == "Build" or phase == "Combat")
		if not gui.Enabled or not view then
			return
		end
		local offer = key :: string
		if shown ~= offer or shownEndsAt ~= endsAt then
			shown, shownEndsAt = offer, endsAt
			title.Text = view.title
			text.Text = view.text
			layout(offer)
			Sounds.play("OfferShow")
		end
		local coins = OfferRules.pouchCoins(state:GetAttribute(MatchRules.ATTR.Wave) :: number? or 1)
		for product, button in buttons do
			local label = view.buttons[product]
			if button.Visible and label then
				button.Text = `{label(coins)} · {Products.priceText("Product", product)}`
			end
		end
		fill.Size = UDim2.fromScale(math.clamp(left / OfferRules.timing(offer).duration, 0, 1), 1)
	end)
end

return OfferCard
