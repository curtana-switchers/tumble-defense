--!strict
-- The perk card pick (phase Perk), full screen (phone-first, Ui.fullScreen): the cards PerkService dealt this
-- player (PerkOffers), side by side, each with
-- its kind (named on its ribbon, drawn on its badge: Icons), what it goes on, the slot it takes and its rows in
-- words with icons (PerkRules.rows drawn by PerkRows: numbers before and after for the player's weapon or their highest tier of
-- that trap; gains, costs, info, then what it pairs with). Click or tap a card, or press 1-3
-- (RequestPickPerk); on a touch screen a tap only marks a card and a Confirm button picks it. After the pick it shows
-- the chosen card, "Waiting for other players" and who is still picking (their PerkPicked attribute); picking
-- another card changes the choice until the others are done or the timer ends. A timer bar shows how
-- long is left (a random card is taken then) and how many have picked; the bottom row lists the player's perks.
-- Nothing is sold here (2026-11-04 review). A card's lines stack from its top and are cut at its bottom on a short
-- screen. Holding a card shows all its rows (IconTips; the hold doesn't pick it); while picking, the bottom row
-- says so over the player's perks.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local Icons = require(ReplicatedStorage.Shared.Icons)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local PerkRows = require(script.Parent.Parent.PerkRows)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local ATTR = MatchRules.ATTR
local PERK = PerkRules.ATTR
local COLOR = Ui.COLOR
local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three }
local MAX_CARDS = Config.PERK_CARDS
-- A pick the server hasn't confirmed (PerkPicked) this long after sending can be made again.
local PICK_CONFIRM_TIME = 1.5
assert(#KEYS >= MAX_CARDS, "PerkMenu needs a key per card")
-- The title line under the plaque, the timer under it, then the cards; the bottom row's height.
local TITLE_Y = 18
local TITLE_HEIGHT = 24
local TIMER_HEIGHT = 18
local CARDS_Y = TITLE_Y + TITLE_HEIGHT + TIMER_HEIGHT + 8
local RIBBON = 22
local BADGE = 36
-- Room kept at a card's bottom for its "…".
local MORE_HEIGHT = 18
-- The touch screen's Confirm button, at the bottom row's right end.
local CONFIRM_WIDTH = 150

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
	-- "…" at the bottom when some rows don't fit (holding shows them).
	more: TextLabel,
	ribbon: TextLabel,
	slot: TextLabel,
	badge: Frame,
	icon: Frame,
	name: TextLabel,
	target: TextLabel,
	rows: PerkRows.View,
}

local PerkMenu = {}

-- Each perk kind's colour, for its ribbon and badge (PerksView too).
PerkMenu.KIND_COLOR = KIND_COLOR

local function makeCard(panel: Frame, index: number): CardView
	local button = Ui.button(panel, `Card{index}`)
	button.Text = ""
	button.BackgroundColor3 = COLOR.Wood
	button.ClipsDescendants = true
	local padding = button:FindFirstChildOfClass("UIPadding")
	if padding then
		padding:Destroy()
	end
	local ribbon = Ui.label(button, "Ribbon", nil, "Small")
	ribbon.Size = UDim2.new(1, 0, 0, RIBBON)
	ribbon.BackgroundTransparency = 0
	ribbon.TextXAlignment = Enum.TextXAlignment.Left
	local ribbonPadding = Instance.new("UIPadding")
	ribbonPadding.PaddingLeft = UDim.new(0, 8)
	ribbonPadding.Parent = ribbon
	local slot = Ui.label(ribbon, "Slot", nil, "Small")
	slot.AnchorPoint = Vector2.new(1, 0)
	slot.Position = UDim2.new(1, -8, 0, 0)
	slot.Size = UDim2.fromScale(0.5, 1)
	slot.TextXAlignment = Enum.TextXAlignment.Right
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.Position = UDim2.fromOffset(Ui.PAD, RIBBON + 4)
	badge.Size = UDim2.fromOffset(BADGE, BADGE)
	badge.BackgroundColor3 = COLOR.WoodLight
	badge.Parent = button
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = badge
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR.Brass
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = badge
	local icon = Icons.make(badge, "Boon", 26)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	-- Beside the badge: the name over what it goes on and the slot it takes.
	local besideX = Ui.PAD + BADGE + Ui.GAP
	local name = Ui.label(button, "Name", nil, "Heading")
	name.Position = UDim2.fromOffset(besideX, RIBBON + 2)
	name.Size = UDim2.new(1, -besideX - 4, 0, 22)
	name.TextXAlignment = Enum.TextXAlignment.Left
	name.TextWrapped = false
	local target = Ui.label(button, "Target", nil, "Small")
	target.Position = UDim2.fromOffset(besideX, RIBBON + 23)
	target.Size = UDim2.new(1, -besideX - 4, 0, 18)
	target.TextXAlignment = Enum.TextXAlignment.Left
	target.TextWrapped = false
	target.TextColor3 = COLOR.Brass
	-- Under them, its rows.
	local rows = PerkRows.new(button, "Rows")
	rows.frame.Position = UDim2.fromOffset(Ui.PAD, RIBBON + BADGE + 4)
	rows.frame.Size = UDim2.new(1, -2 * Ui.PAD, 0, 0)
	local more = Ui.label(button, "More", "…", "Heading")
	more.AnchorPoint = Vector2.new(1, 1)
	more.Position = UDim2.new(1, -Ui.PAD, 1, 0)
	more.Size = UDim2.fromOffset(30, MORE_HEIGHT)
	more.TextColor3 = COLOR.Brass
	more.TextXAlignment = Enum.TextXAlignment.Right
	return {
		button = button,
		more = more,
		ribbon = ribbon,
		slot = slot,
		badge = badge,
		icon = icon,
		name = name,
		target = target,
		rows = rows,
	}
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

-- The highest tier of this player's placed defenses of `form` (0 = none placed).
local function placedTier(form: Types.DefenseId): number
	local folder = workspace:FindFirstChild(BuildRules.DEFENSES_FOLDER)
	local best = 0
	local defenses: { Instance } = if folder then folder:GetChildren() else {}
	for _, defense in defenses do
		if
			defense:GetAttribute(BuildRules.ATTR.Owner) == Players.LocalPlayer.UserId
			and defense:GetAttribute(BuildRules.ATTR.Defense) == form
		then
			best = math.max(best, UpgradeRules.tier(defense:GetAttribute(BuildRules.ATTR.Tier)))
		end
	end
	return best
end

-- A card's rows for this player.
local function cardRows(card: Types.PerkCard, set: Types.PerkSet, weapon: Types.WeaponId?): { PerkRules.Row }
	local specs = card.form and set.specs[card.form]
	local tier = if card.form then placedTier(card.form) else nil
	return PerkRules.rows(card, weapon, specs, tier)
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

	local gui = Ui.screen("PerkMenu", 8)
	gui.Enabled = false
	local panel = Ui.menu(gui, "Perks", "Pick a perk")
	Ui.scaled(panel)
	local title = Ui.line(panel, "Round", TITLE_Y, TITLE_HEIGHT, nil, "Heading")
	title.TextColor3 = COLOR.Coin
	local cards: { CardView } = {}
	for index = 1, MAX_CARDS do
		table.insert(cards, makeCard(panel, index))
	end
	local waiting = Ui.label(panel, "Waiting", nil, "Heading")
	local trough, fill, timerLabel = Ui.bar(panel, "Timer")
	trough.Position = UDim2.fromOffset(Ui.PAD, TITLE_Y + TITLE_HEIGHT + 2)
	Ui.text(timerLabel, "Small")
	fill.BackgroundColor3 = COLOR.Coin
	-- The bottom row: the player's perks, under the hold hint while picking or who is still picking after.
	local owned = Ui.label(panel, "Owned", nil, "Small")
	owned.TextColor3 = COLOR.Cream
	local hint = Ui.label(panel, "Hint", "Hold a card to read all of it", "Small")
	hint.TextColor3 = COLOR.Brass
	local stillPicking = Ui.label(panel, "StillPicking", nil, "Small")
	stillPicking.TextColor3 = COLOR.Coin
	local confirm = Ui.button(panel, "Confirm", "Confirm")
	Ui.paint(confirm, COLOR.Good)
	confirm.Visible = false

	-- Lays the panel out (`size` panel pixels) for `count` cards.
	local size = Vector2.new(736, 276)
	local laidOut = 0
	local function layout(count: number)
		laidOut = count
		local width = size.X
		local rowY = size.Y - Ui.PAD - Ui.TOUCH
		local cardHeight = rowY - Ui.GAP - CARDS_Y
		trough.Size = UDim2.fromOffset(width - 2 * Ui.PAD, TIMER_HEIGHT)
		for index, view in cards do
			Ui.placeInRow(view.button, width, index, count, CARDS_Y, cardHeight)
		end
		waiting.Position = UDim2.fromOffset(Ui.PAD, CARDS_Y)
		waiting.Size = UDim2.fromOffset(width - 2 * Ui.PAD, cardHeight)
		-- The perks line, and the hint or who is still picking over it, clear of Confirm.
		local lineWidth = width - 2 * Ui.PAD - (if Ui.touchOnly() then CONFIRM_WIDTH + Ui.GAP else 0)
		hint.Position = UDim2.fromOffset(Ui.PAD, rowY)
		hint.Size = UDim2.fromOffset(lineWidth, Ui.TOUCH / 2)
		owned.Position = UDim2.fromOffset(Ui.PAD, rowY + Ui.TOUCH / 2)
		owned.Size = UDim2.fromOffset(lineWidth, Ui.TOUCH / 2)
		stillPicking.Position = UDim2.fromOffset(Ui.PAD, rowY)
		stillPicking.Size = UDim2.fromOffset(lineWidth, Ui.TOUCH / 2)
		confirm.Position = UDim2.fromOffset(width - Ui.PAD - CONFIRM_WIDTH, rowY)
		confirm.Size = UDim2.fromOffset(CONFIRM_WIDTH, Ui.TOUCH)
	end
	Ui.fullScreen(panel, function(room)
		size = room
		layout(laidOut)
	end)
	layout(Config.PERK_CARDS)

	gui.Parent = player:WaitForChild("PlayerGui")

	-- The cards last dealt (kept after a pick, which clears PerkOffers), the round they were for, and the one
	-- this player chose.
	local dealt: { Types.PerkCard } = {}
	local dealtWave = 0
	local chosen: number? = nil
	local chosenAt = 0
	-- The card a tap marked, waiting for Confirm (touch screens).
	local marked: number? = nil

	local function choose(index: number)
		local wave = state:GetAttribute(ATTR.Wave) :: number? or 0
		if gui.Enabled and dealtWave == wave and dealt[index] and chosen ~= index then
			chosen, chosenAt = index, os.clock()
			pickPerk:FireServer(index)
			Sounds.play("PerkPick")
		end
	end
	confirm.Activated:Connect(function()
		if marked then
			choose(marked)
			marked = nil
		end
	end)
	-- Each card's rows as last drawn, for its hold tip.
	local shownRows: { { PerkRules.Row } } = {}
	for index, view in cards do
		view.button.Activated:Connect(function()
			if IconTips.wasHold() then
				return
			end
			if Ui.touchOnly() then
				marked = if index ~= chosen then index else nil
			else
				choose(index)
			end
		end)
		IconTips.hold(view.button, function()
			local card = dealt[index]
			if not card then
				return nil
			end
			local stats = Config.PERKS[card.perk]
			return PerkRows.tip(stats.kind, stats.displayName, shownRows[index] or {})
		end)
	end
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
			marked = nil
			Sounds.play("PerkDeal")
		end
	end)

	RunService.Heartbeat:Connect(function()
		local phase = state:GetAttribute(ATTR.Phase)
		gui.Enabled = player:GetAttribute(ATTR.InMatch) == true and phase == "Perk"
		if not gui.Enabled then
			chosen, marked = nil, nil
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
		local markedCard = if marked and current then dealt[marked] else nil
		title.Text = if markedCard
			then `Tap Confirm to pick {Config.PERKS[markedCard.perk].displayName}`
			elseif chosenCard then `You picked {Config.PERKS[chosenCard.perk].displayName}! Pick another to change it`
			elseif done then "Waiting for other players"
			else `Round {wave} cleared! Pick a perk for the rest of the run`
		local hasCards = current and (chosen ~= nil or not picked)
		local count = math.max(#dealt, Config.PERK_CARDS)
		if count ~= laidOut then
			layout(count)
		end
		hint.Visible = hasCards and not done
		confirm.Visible = markedCard ~= nil and hasCards
		local rimmed = marked or chosen
		for index, view in cards do
			local card = dealt[index]
			view.button.Visible = hasCards and card ~= nil
			if not card or not hasCards then
				continue
			end
			local stats = Config.PERKS[card.perk]
			local side, target, slot = describe(card, set, weapon)
			view.ribbon.Text = `{Ui.key(tostring(index))}{stats.kind}`
			view.ribbon.BackgroundColor3 = KIND_COLOR[stats.kind]
			view.slot.Text = side
			if view.icon:GetAttribute("Icon") ~= stats.kind then
				Icons.paint(view.icon, stats.kind)
			end
			view.badge.BackgroundColor3 = KIND_COLOR[stats.kind]
			view.name.Text = stats.displayName
			view.target.Text = `{target} · {slot}`
			shownRows[index] = cardRows(card, set, weapon)
			view.rows.set(shownRows[index])
			local bottom = view.button.AbsolutePosition.Y + view.button.AbsoluteSize.Y
			view.more.Visible = view.rows.fit(bottom - view.more.AbsoluteSize.Y)
			local isChosen = rimmed == index
			Ui.highlight(view.button, isChosen)
			view.button.BackgroundColor3 = if isChosen then COLOR.WoodLight else COLOR.Wood
			view.button.BackgroundTransparency = if rimmed and not isChosen then 0.5 else 0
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
		-- No timer solo; in a party it starts at the first pick (MatchRules.perkEndsAt).
		local endsAt = state:GetAttribute(ATTR.PhaseEndsAt) :: number? or 0
		local picks = state:GetAttribute(PERK.PerkPicks) :: number? or 0
		local players = state:GetAttribute(ATTR.PlayerCount) :: number? or 0
		trough.Visible = players > 1
		if endsAt > 0 then
			local left = math.max(0, endsAt - workspace:GetServerTimeNow())
			fill.Size = UDim2.fromScale(math.clamp(left / Config.PERK_PICK_TIME, 0, 1), 1)
			timerLabel.Text = `{math.ceil(left)}s · Picked {picks}/{players}`
		else
			fill.Size = UDim2.fromScale(1, 1)
			timerLabel.Text = `Picked {picks}/{players}`
		end
		owned.Text = perkLine(set, weapon)
	end)
end

return PerkMenu
