--!strict
-- The perk card pick (phase Perk): the cards PerkService dealt this player (PerkOffers), side by side, each with
-- its kind, what it goes on, its effect and tradeoff and the slot it takes. Click or tap a card, or press 1-3
-- (RequestPickPerk). After the pick it shows the chosen card, "Waiting for other players" and who is still
-- picking (their PerkPicked attribute). A timer bar shows how
-- long is left (a random card is taken then) and how many have picked; the bottom line lists the player's perks.
-- Where paid random items are allowed (ShopRules.ATTR.PaidRandom), a row under the timer sells a Perk Reroll and
-- a 4th card (RequestPerkProduct, once each per pick) with their odds; a 4th card widens the panel.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local Sounds = require(script.Parent.Parent.Sounds)

local ATTR = MatchRules.ATTR
local PERK = PerkRules.ATTR
local COLOR = Ui.COLOR
local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three, Enum.KeyCode.Four }
local MAX_CARDS = Config.PERK_CARDS + 1
-- A pick the server hasn't confirmed (PerkPicked) this long after sending can be made again.
local PICK_CONFIRM_TIME = 1.5
assert(#KEYS >= MAX_CARDS, "PerkMenu needs a key per card")
-- Panel width with 3 cards; each card past that adds CARD_WIDTH.
local WIDTH = 660
local CARD_WIDTH = 200
local CARDS_Y = 56
local CARD_HEIGHT = 250
local PRODUCTS_Y = CARDS_Y + CARD_HEIGHT + 44
local PRODUCTS_HEIGHT = 34
local HEIGHT = 432

local KIND_COLOR: { [Types.PerkKind]: Color3 } = {
	Technique = COLOR.Blue,
	Infusion = COLOR.Combat,
	Synergy = Color3.fromRGB(120, 80, 160),
	Specialization = COLOR.Good,
	Boon = COLOR.BrassDark,
	Dare = COLOR.Bad,
}

type CardView = {
	button: TextButton,
	ribbon: TextLabel,
	slot: TextLabel,
	badge: TextLabel,
	name: TextLabel,
	target: TextLabel,
	text: TextLabel,
	tradeoff: TextLabel,
	footer: TextLabel,
}

local PerkMenu = {}

-- A wrapping label `height` tall, `y` down a card, inset each side.
local function cardLine(card: Instance, name: string, y: number, height: number): TextLabel
	local label = Ui.line(card, name, y, height)
	label.TextWrapped = true
	return label
end

-- The panel's width for `count` cards.
local function widthFor(count: number): number
	return WIDTH + math.max(0, count - Config.PERK_CARDS) * CARD_WIDTH
end

local function makeCard(panel: Frame, index: number): CardView
	local button = Ui.button(panel, `Card{index}`)
	button.Text = ""
	button.BackgroundColor3 = COLOR.Wood
	local padding = button:FindFirstChildOfClass("UIPadding")
	if padding then
		padding:Destroy()
	end
	local ribbon = Ui.label(button, "Ribbon")
	ribbon.Size = UDim2.new(1, 0, 0, 24)
	ribbon.BackgroundTransparency = 0
	ribbon.TextXAlignment = Enum.TextXAlignment.Left
	local ribbonPadding = Instance.new("UIPadding")
	ribbonPadding.PaddingLeft = UDim.new(0, 8)
	ribbonPadding.PaddingTop = UDim.new(0, 3)
	ribbonPadding.PaddingBottom = UDim.new(0, 3)
	ribbonPadding.Parent = ribbon
	local slot = Ui.label(ribbon, "Slot")
	slot.AnchorPoint = Vector2.new(1, 0)
	slot.Position = UDim2.new(1, -8, 0, 0)
	slot.Size = UDim2.fromScale(0.5, 1)
	slot.TextXAlignment = Enum.TextXAlignment.Right
	local badge = Ui.label(button, "Badge")
	badge.AnchorPoint = Vector2.new(0.5, 0)
	badge.Position = UDim2.new(0.5, 0, 0, 32)
	badge.Size = UDim2.fromOffset(48, 48)
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = COLOR.WoodLight
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = badge
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR.Brass
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = badge
	local badgePadding = Instance.new("UIPadding")
	badgePadding.PaddingTop = UDim.new(0, 10)
	badgePadding.PaddingBottom = UDim.new(0, 10)
	badgePadding.Parent = badge
	local name = cardLine(button, "Name", 86, 28)
	local target = cardLine(button, "Target", 114, 18)
	target.TextColor3 = COLOR.Brass
	local text = cardLine(button, "Text", 138, 44)
	local tradeoff = cardLine(button, "Tradeoff", 184, 32)
	local footer = cardLine(button, "Footer", 222, 20)
	footer.TextXAlignment = Enum.TextXAlignment.Left
	footer.TextColor3 = COLOR.Cream
	footer.TextTransparency = 0.3
	return {
		button = button,
		ribbon = ribbon,
		slot = slot,
		badge = badge,
		name = name,
		target = target,
		text = text,
		tradeoff = tradeoff,
		footer = footer,
	}
end

-- "Hair Trigger" -> "HT", "Cleave" -> "CL".
local function initials(name: string): string
	local letters = ""
	for word in string.gmatch(name, "%a+") do
		letters ..= string.sub(word, 1, 1)
	end
	return if #letters >= 2 then string.sub(letters, 1, 2) else string.upper(string.sub(name, 1, 2))
end

-- What a card goes on and the slot line under it, for a player with `set` and `weapon`.
local function describe(card: Types.PerkCard, set: Types.PerkSet, weapon: Types.WeaponId?): (string, string, string)
	local stats = Config.PERKS[card.perk]
	local weaponStats = weapon and Config.WEAPONS[weapon]
	if stats.kind == "Specialization" and card.form then
		local count = #(set.specs[card.form] or {})
		return "Trap", Config.DEFENSES[card.form].displayName, `Specializations {count}/{Config.PERK_SPECS_PER_FORM}`
	elseif stats.kind == "Boon" then
		return "You", "Run boon", "Lasts the run"
	elseif stats.kind == "Dare" then
		return "Team", "Everyone faces it", "Lasts the run"
	end
	local slot = if stats.kind == "Technique" then "Technique slot" else "Infusion or Synergy slot"
	return "Weapon", if weaponStats then weaponStats.displayName else "Weapon", slot
end

-- The player's perks in a line; threads their weapon can't use are marked idle.
local function perkLine(set: Types.PerkSet, weapon: Types.WeaponId?): string
	local names = {}
	for _, card in PerkRules.cardsOf(set) do
		local stats = Config.PERKS[card.perk]
		local name = stats.displayName
		if card.form then
			name = `{name} ({Config.DEFENSES[card.form].displayName})`
		elseif weapon and stats.kind ~= "Boon" and not PerkRules.fitsWeapon(card.perk, weapon) then
			name = `{name} (idle)`
		end
		table.insert(names, name)
	end
	return if #names > 0 then `Your perks: {table.concat(names, " · ")}` else "Your perks: none yet"
end

function PerkMenu.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local pickPerk = Remotes.get("RequestPickPerk")
	local perkProduct = Remotes.get("RequestPerkProduct")

	local gui = Ui.screen("PerkMenu", 8)
	gui.Enabled = false
	local panel = Ui.menu(gui, "Perks", "Pick a perk")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	Ui.scaled(panel)
	local title = Ui.line(panel, "Round", 22, 26)
	title.TextColor3 = COLOR.Coin
	local cards: { CardView } = {}
	for index = 1, MAX_CARDS do
		table.insert(cards, makeCard(panel, index))
	end
	-- Lays the panel out for `count` cards.
	local laidOut = 0
	local rerollButton: TextButton, extraButton: TextButton, odds: TextLabel
	local function layout(count: number)
		laidOut = count
		local width = widthFor(count)
		panel.Size = UDim2.fromOffset(width, HEIGHT)
		for index, view in cards do
			Ui.placeInRow(view.button, width, index, count, CARDS_Y, CARD_HEIGHT)
		end
		Ui.placeInRow(rerollButton, width, 1, 3, PRODUCTS_Y, PRODUCTS_HEIGHT)
		Ui.placeInRow(odds, width, 2, 3, PRODUCTS_Y, PRODUCTS_HEIGHT)
		Ui.placeInRow(extraButton, width, 3, 3, PRODUCTS_Y, PRODUCTS_HEIGHT)
	end
	local waiting = Ui.line(panel, "Waiting", CARDS_Y + CARD_HEIGHT / 2 - 20, 40)
	local trough, fill, timerLabel = Ui.bar(panel, "Timer")
	trough.Position = UDim2.fromOffset(Ui.PAD, CARDS_Y + CARD_HEIGHT + 10)
	trough.Size = UDim2.new(1, -2 * Ui.PAD, 0, 26)
	fill.BackgroundColor3 = COLOR.Coin
	local owned = Ui.line(panel, "Owned", HEIGHT - 36, 22)
	owned.TextColor3 = COLOR.Cream
	rerollButton = Ui.button(panel, "Reroll")
	extraButton = Ui.button(panel, "Extra")
	for _, button in { rerollButton, extraButton } do
		Ui.paint(button, COLOR.Robux)
	end
	odds = Ui.label(panel, "Odds", "Random: every perk that fits is equally likely")
	odds.TextWrapped = true
	odds.TextTransparency = 0.25
	-- After the pick, in the products row: the teammates still picking.
	local stillPicking = Ui.line(panel, "StillPicking", PRODUCTS_Y, PRODUCTS_HEIGHT)
	stillPicking.TextWrapped = true
	stillPicking.TextColor3 = COLOR.Coin
	layout(Config.PERK_CARDS)

	gui.Parent = player:WaitForChild("PlayerGui")

	-- The cards last dealt (kept after a pick, which clears PerkOffers), the round they were for, and the one
	-- this player chose.
	local dealt: { Types.PerkCard } = {}
	local dealtWave = 0
	local chosen: number? = nil
	local chosenAt = 0

	local function choose(index: number)
		local wave = state:GetAttribute(ATTR.Wave) :: number? or 0
		if
			gui.Enabled
			and dealtWave == wave
			and dealt[index]
			and not chosen
			and player:GetAttribute(PERK.PerkPicked) ~= true
		then
			chosen, chosenAt = index, os.clock()
			pickPerk:FireServer(index)
			Sounds.play("PerkPick")
		end
	end
	for index, view in cards do
		view.button.Activated:Connect(function()
			choose(index)
		end)
	end
	local function buy(product: string)
		local problem = Products.unavailable("Product", product)
		if problem then
			Ui.toast(problem)
		else
			perkProduct:FireServer(product)
		end
	end
	rerollButton.Activated:Connect(function()
		buy("PerkReroll")
	end)
	extraButton.Activated:Connect(function()
		buy("PerkCard")
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		local index = table.find(KEYS, input.KeyCode)
		if not processed and index then
			choose(index)
		end
	end)
	player:GetAttributeChangedSignal(PERK.PerkOffers):Connect(function()
		local offers = PerkRules.decodeCards(player:GetAttribute(PERK.PerkOffers))
		if #offers > 0 then
			dealt, dealtWave, chosen = offers, state:GetAttribute(ATTR.Wave) :: number? or 0, nil
			Sounds.play("PerkDeal")
		end
	end)

	RunService.Heartbeat:Connect(function()
		local phase = state:GetAttribute(ATTR.Phase)
		gui.Enabled = player:GetAttribute(ATTR.InMatch) == true and phase == "Perk"
		if not gui.Enabled then
			chosen = nil
			return
		end
		local set = PerkRules.decodeSet(player:GetAttribute(PERK.Perks))
		local weapon = WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon))
		local picked = player:GetAttribute(PERK.PerkPicked) == true
		if chosen and not picked and os.clock() - chosenAt > PICK_CONFIRM_TIME then
			chosen = nil
		end
		local wave = state:GetAttribute(ATTR.Wave) :: number? or 0
		local current = #dealt > 0 and dealtWave == wave
		local done = picked or chosen ~= nil
		local chosenCard = if chosen and current then dealt[chosen] else nil
		title.Text = if chosenCard
			then `You picked {Config.PERKS[chosenCard.perk].displayName}! Waiting for other players`
			elseif done then "Waiting for other players"
			else `Round {wave} cleared! Pick a perk for the rest of the run`
		local hasCards = current and (chosen ~= nil or not picked)
		local count = math.max(#dealt, Config.PERK_CARDS)
		if count ~= laidOut then
			layout(count)
		end
		local buying = hasCards and not chosen and not picked and player:GetAttribute(ShopRules.ATTR.PaidRandom) == true
		rerollButton.Visible = buying and player:GetAttribute(PERK.PerkRerolled) ~= true
		extraButton.Visible = buying and player:GetAttribute(PERK.PerkExtra) ~= true and #dealt <= Config.PERK_CARDS
		odds.Visible = rerollButton.Visible or extraButton.Visible
		rerollButton.Text = `Reroll · {Products.priceText("Product", "PerkReroll")}`
		extraButton.Text = `4th card · {Products.priceText("Product", "PerkCard")}`
		for index, view in cards do
			local card = dealt[index]
			view.button.Visible = hasCards and card ~= nil
			if not card or not hasCards then
				continue
			end
			local stats = Config.PERKS[card.perk]
			local side, target, slot = describe(card, set, weapon)
			view.ribbon.Text = stats.kind
			view.ribbon.BackgroundColor3 = KIND_COLOR[stats.kind]
			view.slot.Text = side
			view.badge.Text = initials(stats.displayName)
			view.badge.BackgroundColor3 = KIND_COLOR[stats.kind]
			view.name.Text = stats.displayName
			view.target.Text = target
			view.text.Text = stats.text
			view.tradeoff.Text = stats.tradeoff or ""
			view.tradeoff.TextColor3 = if stats.kind == "Dare" then COLOR.Coin else COLOR.Warn
			view.footer.Text = `{Ui.key(tostring(index))}{slot}`
			local isChosen = chosen == index
			Ui.highlight(view.button, isChosen)
			view.button.BackgroundColor3 = if isChosen then COLOR.WoodLight else COLOR.Wood
			view.button.BackgroundTransparency = if chosen and not isChosen then 0.5 else 0
			view.button.AutoButtonColor = chosen == nil
		end
		waiting.Visible = not hasCards
		waiting.Text = if current then "Waiting for other players..." else "Nothing left to pick this round"
		local names = {}
		if done then
			for _, other in Players:GetPlayers() do
				if
					other ~= player
					and other:GetAttribute(ATTR.InMatch) == true
					and other:GetAttribute(PERK.PerkPicked) ~= true
				then
					table.insert(names, other.DisplayName)
				end
			end
			table.sort(names)
		end
		stillPicking.Visible = #names > 0
		stillPicking.Text = `Still picking: {table.concat(names, ", ")}`
		local endsAt = state:GetAttribute(ATTR.PhaseEndsAt) :: number? or 0
		local left = math.max(0, endsAt - workspace:GetServerTimeNow())
		fill.Size = UDim2.fromScale(math.clamp(left / Config.PERK_PICK_TIME, 0, 1), 1)
		local picks = state:GetAttribute(PERK.PerkPicks) :: number? or 0
		local players = state:GetAttribute(ATTR.PlayerCount) :: number? or 0
		timerLabel.Text = `{math.ceil(left)}s · Picked {picks}/{players}`
		owned.Text = perkLine(set, weapon)
	end)
end

return PerkMenu
