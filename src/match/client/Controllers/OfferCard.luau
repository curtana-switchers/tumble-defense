--!strict
-- The contextual offer card (Offers): a small panel on the right edge while the player's Offer attribute shows
-- one in the build phase (never in combat, user 2026-11-07), with a button per product (RequestTakeOffer), a bar running down to OfferEndsAt and an X that hides it.
-- While the team's Overclock already runs, its offer says so and its button asks for a second press to extend it.
-- It never takes the cursor or blocks play. Other controllers report the moments an offer may show at
-- (`report`, RequestOfferMoment); the server decides. Phone-first: the title beside the X, the line under them, the
-- product buttons side by side; its screen is over the shop's, so a coin offer shows while shopping.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local OfferRules = require(ReplicatedStorage.Shared.OfferRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(ReplicatedStorage.Shared.Ui)

local Sounds = require(ReplicatedStorage.Shared.Sounds)

local ATTR = OfferRules.ATTR
local COLOR = Ui.COLOR
local WIDTH = 300
-- The line under the title row: two lines of Small text.
local TEXT_HEIGHT = 34
-- Seconds between two reports of the same moment.
local REPORT_GAP = 1
-- Seconds a button waiting for its confirming press stays armed.
local CONFIRM_TIME = 4
local OVERCLOCK_SECONDS = Config.OVERCLOCK.seconds

-- Each offer's title, line, and button text per product (`coins` = OfferRules.pouchCoins for this wave). With
-- `extending`, while that returns a line (the bought effect already runs), it replaces `text` and buying needs a
-- second press, the button reading `confirm` in between.
type View = {
	title: string,
	text: string,
	buttons: { [string]: (coins: number) -> string },
	extending: (() -> string?)?,
	confirm: string?,
}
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
	Overclock = {
		title = "Overclock",
		text = `Team defenses fire {math.round((1 / Config.OVERCLOCK.cooldown - 1) * 100)}% faster for {OVERCLOCK_SECONDS} s of combat`,
		buttons = {
			Overclock = function()
				return "Overclock"
			end,
		},
		confirm = `Press again: +{OVERCLOCK_SECONDS} s`,
	},
	RegenTonic = {
		title = "Regen Tonic",
		text = `Heal {Config.REGEN_TONIC.regen}x as fast for the rest of the run`,
		buttons = {
			RegenTonic = function()
				return "Drink up"
			end,
		},
	},
	AutoRepair = {
		title = "Auto Repair",
		text = "Fix your defenses now and as each build phase starts, this run (repair coins still paid)",
		buttons = {
			AutoRepair = function()
				return "Switch on"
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

-- True while the card shows (it takes the right-edge spot the shop preview uses).
local shownGui: ScreenGui? = nil
function OfferCard.isShowing(): boolean
	return shownGui ~= nil and shownGui.Enabled
end

function OfferCard.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	VIEWS.Overclock.extending = function()
		local left = OfferRules.shownOverclock(state, workspace:GetServerTimeNow())
		return if left > 0 then `Already on: {math.ceil(left)} s left. Buying adds {OVERCLOCK_SECONDS} s` else nil
	end
	reportMoment = Remotes.get("RequestOfferMoment")
	local takeOffer = Remotes.get("RequestTakeOffer")

	local gui = Ui.screen("OfferCard", 8)
	gui.Enabled = false
	-- On the right edge, clear of every menu: the trap bar and defense card are at the bottom, the HUD's top bar top
	-- centre, the shop and loadout centred (leaving the right edge free at any scale). Right middle, but never over
	-- the top right buttons; on touch screens right under them, above the touch buttons (user 2026-11-07: right side).
	local spot = Instance.new("Frame")
	spot.Name = "Spot"
	spot.BackgroundTransparency = 1
	spot.AnchorPoint = Vector2.new(1, 0)
	spot.Parent = gui
	Ui.scaled(spot)
	spot.Size = UDim2.fromOffset(WIDTH, 0)
	local panel = Ui.panel(spot, "Offer")
	local title = Ui.label(panel, "Title", nil, "Heading")
	title.Position = UDim2.fromOffset(Ui.PAD + 2, Ui.PAD)
	title.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - Ui.TOUCH - Ui.GAP, Ui.TOUCH)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextColor3 = COLOR.Coin
	local text = Ui.line(panel, "Text", Ui.PAD + Ui.TOUCH, TEXT_HEIGHT, nil, "Small")
	local close = Ui.closeButton(panel)
	local trough, fill = Ui.bar(panel, "Timer")
	fill.BackgroundColor3 = COLOR.Coin

	-- The products' buttons, made when an offer first shows.
	local buttons: { [string]: TextButton } = {}
	local shown: string? = nil
	local shownEndsAt = 0
	-- The offer the player closed (until it changes).
	local hidden: number? = nil
	-- The product whose button waits for its confirming press, until os.clock() `armedUntil`.
	local armed: string? = nil
	local armedUntil = 0

	local function layout(key: string)
		for _, button in buttons do
			button.Visible = false
		end
		local y = Ui.PAD + Ui.TOUCH + TEXT_HEIGHT + 4
		local products = OfferRules.products(key)
		for index, product in products do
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
					local view = shown and VIEWS[shown]
					local extending = view and view.extending and view.extending()
					if extending and not (armed == product and os.clock() < armedUntil) then
						armed, armedUntil = product, os.clock() + CONFIRM_TIME
						return
					end
					armed = nil
					hidden = shownEndsAt
					takeOffer:FireServer(product)
				end)
				-- Held or hovered, it says what the product does (IconTips).
				made:SetAttribute("Product", product)
				buttons[product] = made
				button = made
			end
			Ui.placeInRow(button, WIDTH, index, #products, y, Ui.TOUCH)
			button.Visible = true
		end
		y += Ui.TOUCH + Ui.GAP
		trough.Position = UDim2.fromOffset(Ui.PAD, y + 2)
		trough.Size = UDim2.new(1, -2 * Ui.PAD, 0, 8)
		panel.Size = UDim2.fromOffset(WIDTH, y + 10 + Ui.PAD)
	end
	close.Activated:Connect(function()
		hidden = shownEndsAt
	end)

	shownGui = gui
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
			and phase == "Build"
		if not gui.Enabled or not view then
			return
		end
		local offer = key :: string
		if shown ~= offer or shownEndsAt ~= endsAt then
			shown, shownEndsAt = offer, endsAt
			title.Text = view.title
			armed = nil
			layout(offer)
			Sounds.play("OfferShow")
		end
		local extending = view.extending and view.extending()
		text.Text = extending or view.text
		local coins = OfferRules.pouchCoins(state:GetAttribute(MatchRules.ATTR.Wave) :: number? or 1)
		local confirming = extending ~= nil and armed ~= nil and os.clock() < armedUntil
		for product, button in buttons do
			local label = view.buttons[product]
			if button.Visible and label then
				button.Text = if confirming
						and armed == product
						and view.confirm
					then `{view.confirm} · {Products.priceText("Product", product)}`
					else `{label(coins)} · {Products.priceText("Product", product)}`
			end
		end
		fill.Size = UDim2.fromScale(math.clamp(left / OfferRules.timing(offer).duration, 0, 1), 1)
		-- Under the top right buttons (right middle with a mouse), but never past the screen's bottom.
		local under = Ui.topRightBottom()
		local middle = (gui.AbsoluteSize.Y - panel.AbsoluteSize.Y) / 2
		local lowest = gui.AbsoluteSize.Y - Ui.MARGIN - panel.AbsoluteSize.Y
		local y = if Ui.touchOnly() then under else math.max(middle, under)
		spot.Position = UDim2.new(1, -Ui.MARGIN, 0, math.floor(math.max(0, math.min(y, lowest))))
	end)
end

return OfferCard
