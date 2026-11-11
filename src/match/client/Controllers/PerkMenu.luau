--!strict
-- The perk card pick (phase Perk), full screen (phone-first, Ui.fullScreen): the threads PerkService dealt this player
-- (PerkOffers) as trading cards, each with its rarity (Common or Rare: the ribbon, rim and colour), what it goes on and
-- its slots, a picture, a big number, a plain sentence and the numbers it changes on that item, before and after.
-- Touch screens and short ones get horizontal cards; a mouse with room gets vertical trading cards.
-- Each card's Flip button turns it over to the Dare on its back (PerkBacks) and back again; a card with no Dare left
-- has no button (a Dare the team already holds shows how many times). A pick takes the side showing. Click or tap a
-- card, or press 1-3 (RequestPickPerk); only a press that starts after the cards open counts; on a touch screen
-- a tap only marks a card and a Confirm button picks it. After the pick it shows the chosen card, "Waiting for other
-- players" and who is still picking (their PerkPicked attribute); picking another card or side changes the choice
-- until the timer ends: once everyone has picked (solo too) a Config.PERK_LOCK_TIME countdown shows in the title and
-- the timer bar (PerkLockAt) before the picks are taken. When a party's timer runs out first, the server picks a
-- random thread for whoever hasn't (PerkChoice) and it shows as their pick, changeable in that countdown. A timer bar shows how long is left (a random thread is taken then) and
-- how many have picked; the bottom row lists the player's perks. Nothing is sold here (2026-11-04 review). A card's
-- lines stack from its top and are cut at its bottom on a short screen. Holding a card shows all of it (IconTips; the
-- hold doesn't pick it).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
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
local Thumbnail = require(ReplicatedStorage.Shared.Thumbnail)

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
local RIBBON = 24
-- The horizontal card's picture, and how much of a vertical card's height its picture takes.
local ART = 40
local ART_VERTICAL = 0.3
-- The Flip button: down the right of a horizontal card, across the bottom of a vertical one.
local FLIP = 46
-- A vertical card's width over its height, and the least height that gets vertical cards.
local VERTICAL_ASPECT = 0.72
local VERTICAL_MIN_HEIGHT = 250
-- Room kept at a card's bottom for its "…".
local MORE_HEIGHT = 18
-- The touch screen's Confirm button, at the bottom row's right end.
local CONFIRM_WIDTH = 150
-- Half a flip, seconds.
local FLIP_TIME = 0.1

-- Each rarity's ribbon and badge colour; a card's own colour and the words on its ribbon.
local KIND_COLOR: { [Types.PerkKind]: Color3 } = {
	Common = COLOR.Blue,
	Rare = COLOR.Coin,
	Dare = COLOR.Bad,
}
local CARD_COLOR: { [Types.PerkKind]: Color3 } = {
	Common = COLOR.Wood,
	Rare = Color3.fromRGB(104, 76, 24),
	Dare = Color3.fromRGB(86, 34, 28),
}
local KIND_WORD: { [Types.PerkKind]: string } = { Common = "COMMON", Rare = "★ RARE", Dare = "DARE" }

type CardView = {
	button: TextButton,
	-- "…" at the bottom when some rows don't fit (holding shows them).
	more: TextLabel,
	ribbon: TextLabel,
	slot: TextLabel,
	art: Frame,
	picture: ViewportFrame,
	icon: Frame,
	name: TextLabel,
	target: TextLabel,
	big: TextLabel,
	line: TextLabel,
	flip: TextButton,
	rows: PerkRows.View,
	-- Its place from the last layout, to come back to after a flip.
	place: UDim2,
	size: UDim2,
	vertical: boolean,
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
	slot.Size = UDim2.fromScale(0.6, 1)
	slot.TextXAlignment = Enum.TextXAlignment.Right
	local art = Instance.new("Frame")
	art.Name = "Art"
	art.BackgroundColor3 = COLOR.WoodLight
	art.Parent = button
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = art
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR.Brass
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = art
	local picture = Thumbnail.new(art)
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.Size = UDim2.fromScale(1, 1)
	local icon = Icons.make(art, "Common", 26)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	local name = Ui.label(button, "Name", nil, "Heading")
	name.TextWrapped = false
	local target = Ui.label(button, "Target", nil, "Small")
	target.TextWrapped = false
	target.TextColor3 = COLOR.Brass
	local big = Ui.label(button, "Big", nil, "Title")
	big.TextColor3 = COLOR.Coin
	big.TextWrapped = false
	local line = Ui.label(button, "Line", nil, "Small")
	line.TextYAlignment = Enum.TextYAlignment.Top
	line.TextXAlignment = Enum.TextXAlignment.Left
	local rows = PerkRows.new(button, "Rows")
	local more = Ui.label(button, "More", "…", "Heading")
	more.AnchorPoint = Vector2.new(1, 1)
	more.Size = UDim2.fromOffset(30, MORE_HEIGHT)
	more.TextColor3 = COLOR.Brass
	more.TextXAlignment = Enum.TextXAlignment.Right
	local flip = Ui.button(button, "Flip", "Flip")
	Ui.text(flip, "Small")
	return {
		button = button,
		more = more,
		ribbon = ribbon,
		slot = slot,
		art = art,
		picture = picture,
		icon = icon,
		name = name,
		target = target,
		big = big,
		line = line,
		flip = flip,
		rows = rows,
		place = UDim2.new(),
		size = UDim2.new(),
		vertical = false,
	}
end

-- A card's insides for `width` x `height`, sideways (phones) or as a tall trading card.
local function arrange(view: CardView, width: number, height: number, vertical: boolean)
	local pad = Ui.PAD
	local top = RIBBON + 4
	if vertical then
		local artHeight = math.floor(height * ART_VERTICAL)
		local artWidth = math.min(width - 2 * pad, artHeight * 1.6)
		view.art.Position = UDim2.new(0.5, -artWidth / 2, 0, top)
		view.art.Size = UDim2.fromOffset(artWidth, artHeight)
		local y = top + artHeight + 4
		for _, entry in { { view.name, 24 }, { view.target, 18 }, { view.big, 34 } } :: { { any } } do
			local label = entry[1] :: TextLabel
			label.Position = UDim2.fromOffset(pad, y)
			label.Size = UDim2.new(1, -2 * pad, 0, entry[2])
			label.TextXAlignment = Enum.TextXAlignment.Center
			y += entry[2]
		end
		view.line.Position = UDim2.fromOffset(pad, y)
		view.line.Size = UDim2.new(1, -2 * pad, 0, 36)
		view.line.TextXAlignment = Enum.TextXAlignment.Center
		view.rows.frame.Position = UDim2.fromOffset(pad, y + 38)
		view.rows.frame.Size = UDim2.new(1, -2 * pad, 0, 0)
		view.flip.Position = UDim2.new(0, pad, 1, -FLIP - pad)
		view.flip.Size = UDim2.new(1, -2 * pad, 0, FLIP)
		view.more.Position = UDim2.new(1, -pad, 1, -FLIP - pad)
		return
	end
	local right = FLIP + pad
	view.art.Position = UDim2.fromOffset(pad, top)
	view.art.Size = UDim2.fromOffset(ART, ART)
	local besideX = pad + ART + Ui.GAP
	view.name.Position = UDim2.fromOffset(besideX, top - 2)
	view.name.Size = UDim2.new(1, -besideX - right, 0, 22)
	view.name.TextXAlignment = Enum.TextXAlignment.Left
	view.target.Position = UDim2.fromOffset(besideX, top + 20)
	view.target.Size = UDim2.new(1, -besideX - right, 0, 18)
	view.target.TextXAlignment = Enum.TextXAlignment.Left
	view.big.Position = UDim2.fromOffset(pad, top + ART + 2)
	view.big.Size = UDim2.new(1, -pad - right, 0, 28)
	view.big.TextXAlignment = Enum.TextXAlignment.Left
	view.line.Position = UDim2.fromOffset(pad, top + ART + 30)
	view.line.Size = UDim2.new(1, -pad - right, 0, 34)
	view.line.TextXAlignment = Enum.TextXAlignment.Left
	view.rows.frame.Position = UDim2.fromOffset(pad, top + ART + 66)
	view.rows.frame.Size = UDim2.new(1, -pad - right, 0, 0)
	view.flip.Position = UDim2.new(1, -FLIP - 4, 0, RIBBON + 4)
	view.flip.Size = UDim2.new(0, FLIP, 1, -RIBBON - 8)
	view.more.Position = UDim2.new(1, -right, 1, 0)
end

-- What a card goes on and its slot text, for a player with `set` and `weapon`.
local function describe(
	card: Types.PerkCard,
	set: Types.PerkSet,
	weapon: Types.WeaponId?,
	dares: { Types.PerkId }
): (string, string)
	local stats = Config.PERKS[card.perk]
	if stats.kind == "Dare" then
		local held = PerkRules.stacks(dares, card.perk)
		return if held > 0 then `Team has it ×{held}, stacks` else "Everyone faces it", "Team"
	elseif stats.applies == "You" then
		return "For you", "Whole run"
	end
	local slots = Config.THREAD_SLOTS
	if card.form then
		return Config.DEFENSES[card.form].displayName, `{#(set.specs[card.form] or {})}/{slots} slots`
	end
	local used = 0
	for _, owned in set.threads do
		if weapon and PerkRules.fitsWeapon(owned, weapon) then
			used += 1
		end
	end
	return if weapon then Config.WEAPONS[weapon].displayName else "Weapon", `{used}/{slots} slots`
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

-- A card's rows for this player: all of them for its hold tip, and the ones the card itself shows (a thread's numbers
-- before and after, a Dare's costs and pay).
local function cardRows(
	card: Types.PerkCard,
	set: Types.PerkSet,
	weapon: Types.WeaponId?
): ({ PerkRules.Row }, { PerkRules.Row })
	local specs = card.form and set.specs[card.form]
	local tier = if card.form then placedTier(card.form) else nil
	local all = PerkRules.rows(card, weapon, specs, tier)
	local shown = if Config.PERKS[card.perk].kind == "Dare"
		then all
		else PerkRules.changeRows(card, weapon, specs, tier)
	return all, shown
end

-- The player's perks in a line; threads their weapon can't use are marked idle.
local function perkLine(set: Types.PerkSet, weapon: Types.WeaponId?): string
	local names = {}
	for _, card in PerkRules.cardsOf(set) do
		local stats = Config.PERKS[card.perk]
		local name = stats.displayName
		if card.form then
			name = `{name} ({Config.DEFENSES[card.form].displayName})`
		elseif weapon and stats.applies ~= "You" and not PerkRules.fitsWeapon(card.perk, weapon) then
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

	-- Lays the panel out (`size` panel pixels) for `count` cards: vertical trading cards with a mouse and room, else
	-- horizontal ones.
	local size = Vector2.new(736, 276)
	local laidOut = 0
	local function layout(count: number)
		laidOut = count
		local width = size.X
		local rowY = size.Y - Ui.PAD - Ui.TOUCH
		local cardHeight = rowY - Ui.GAP - CARDS_Y
		trough.Size = UDim2.fromOffset(width - 2 * Ui.PAD, TIMER_HEIGHT)
		for index, view in cards do
			local vertical = not Ui.touchOnly() and cardHeight >= VERTICAL_MIN_HEIGHT
			local each = (width - 2 * Ui.PAD - (count - 1) * Ui.GAP) / count
			local cardWidth = if vertical then math.min(each, cardHeight * VERTICAL_ASPECT) else each
			local rowWidth = count * cardWidth + (count - 1) * Ui.GAP
			local x = (width - rowWidth) / 2 + (index - 1) * (cardWidth + Ui.GAP)
			view.place = UDim2.fromOffset(x, CARDS_Y)
			view.size = UDim2.fromOffset(cardWidth, cardHeight)
			view.button.Position, view.button.Size = view.place, view.size
			view.vertical = vertical
			arrange(view, cardWidth, cardHeight, vertical)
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
	-- A mouse plugged into a phone (or the reverse) switches the cards' shape.
	Ui.onLayout(function()
		layout(laidOut)
	end)

	gui.Parent = player:WaitForChild("PlayerGui")

	-- The cards last dealt and the Dares on their backs (kept after a pick, which clears PerkOffers), the round they were
	-- for, the card and side this player chose, and which cards show their backs.
	local dealt: { Types.PerkCard } = {}
	local backs: { [number]: Types.PerkCard } = {}
	local flipped: { [number]: boolean } = {}
	local dealtWave = 0
	local chosen: number? = nil
	local chosenBack = false
	local chosenAt = 0
	-- The card a tap marked, waiting for Confirm (touch screens).
	local marked: number? = nil
	-- False until a click or touch starts after the cards open, so a button already held then can't pick on release.
	local armed = false
	UserInputService.InputBegan:Connect(function(input)
		local press = input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
		if press and gui.Enabled then
			armed = true
		end
	end)

	-- The card or Dare showing on card `index`, if any.
	local function shownOn(index: number): (Types.PerkCard?, boolean)
		local back = backs[index]
		if flipped[index] and back then
			return back, true
		end
		return dealt[index], false
	end

	-- Picks the side showing on card `index`.
	local function choose(index: number)
		local wave = state:GetAttribute(ATTR.Wave) :: number? or 0
		local card, back = shownOn(index)
		if gui.Enabled and dealtWave == wave and card and (chosen ~= index or chosenBack ~= back) then
			chosen, chosenBack, chosenAt = index, back, os.clock()
			pickPerk:FireServer(index, back)
			Sounds.play("PerkPick")
		end
	end
	confirm.Activated:Connect(function()
		if marked then
			choose(marked)
			marked = nil
		end
	end)
	-- Turns card `index` over with a quick squeeze.
	local function flipCard(index: number)
		local view = cards[index]
		if not backs[index] then
			return
		end
		Sounds.play("PerkDeal")
		local half = TweenInfo.new(FLIP_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		local place, wide = view.place, view.size
		local thin = TweenService:Create(view.button, half, {
			Position = place + UDim2.fromOffset(wide.X.Offset / 2, 0),
			Size = UDim2.fromOffset(0, wide.Y.Offset),
		})
		thin.Completed:Once(function()
			flipped[index] = not flipped[index]
			TweenService:Create(view.button, TweenInfo.new(FLIP_TIME), { Position = view.place, Size = view.size })
				:Play()
		end)
		thin:Play()
	end
	-- Each card's rows as last drawn, for its hold tip.
	local shownRows: { { PerkRules.Row } } = {}
	for index, view in cards do
		view.button.Activated:Connect(function()
			if IconTips.wasHold() or not armed then
				return
			end
			if Ui.touchOnly() then
				marked = if index ~= chosen or flipped[index] ~= chosenBack then index else nil
			else
				choose(index)
			end
		end)
		view.flip.Activated:Connect(function()
			flipCard(index)
		end)
		IconTips.hold(view.button, function()
			local card = shownOn(index)
			if not card then
				return nil
			end
			local stats = Config.PERKS[card.perk]
			return PerkRows.tip(stats.kind, stats.displayName, shownRows[index] or {}, stats.line)
		end)
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		local index = table.find(KEYS, input.KeyCode)
		if not processed and index then
			choose(index)
		end
	end)
	-- A new hand: all cards face up. (PerkBacks is set first, with PerkOffers just after.)
	player:GetAttributeChangedSignal(PERK.PerkOffers):Connect(function()
		local offers = PerkRules.decodeCards(player:GetAttribute(PERK.PerkOffers))
		if #offers > 0 then
			dealt, dealtWave, chosen = offers, state:GetAttribute(ATTR.Wave) :: number? or 0, nil
			backs = PerkRules.decodeBacks(player:GetAttribute(PERK.PerkBacks), #offers)
			flipped = {}
			chosenBack, marked = false, nil
			Sounds.play("PerkDeal")
		end
	end)

	RunService.Heartbeat:Connect(function()
		local phase = state:GetAttribute(ATTR.Phase)
		gui.Enabled = player:GetAttribute(ATTR.InMatch) == true and phase == "Perk"
		if not gui.Enabled then
			chosen, marked, chosenBack, armed = nil, nil, false, false
			flipped = {}
			return
		end
		local set = PerkRules.decodeSet(player:GetAttribute(PERK.Perks))
		local dares = PerkRules.decodeIds(state:GetAttribute(PERK.Dares))
		local weapon = WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon))
		local picked = player:GetAttribute(PERK.PerkPicked) == true
		if chosen and not picked and os.clock() - chosenAt > PICK_CONFIRM_TIME then
			chosen = nil
		end
		-- A pick made for this player (the party timer ran out): show it as theirs, its side face up.
		local serverChoice = player:GetAttribute(PERK.PerkChoice)
		if picked and chosen == nil and typeof(serverChoice) == "number" and dealt[math.abs(serverChoice)] then
			local index = math.abs(serverChoice)
			chosen, chosenBack, chosenAt = index, serverChoice < 0, os.clock()
			flipped[index] = serverChoice < 0
		end
		local wave = state:GetAttribute(ATTR.Wave) :: number? or 0
		local current = #dealt > 0 and dealtWave == wave
		local done = picked or chosen ~= nil
		local chosenCard = nil
		if chosen and current then
			local back = backs[chosen]
			chosenCard = if chosenBack and back then back else dealt[chosen]
		end
		local markedCard = nil
		if marked and current then
			markedCard = shownOn(marked)
		end
		-- Everyone has picked: the picks are taken at PerkLockAt, until then any can change.
		local lockAt = state:GetAttribute(PERK.PerkLockAt) :: number? or 0
		local lockLeft = if lockAt > 0 then math.max(0, lockAt - workspace:GetServerTimeNow()) else nil
		title.Text = if markedCard
			then `Tap Confirm to pick {Config.PERKS[markedCard.perk].displayName}`
			elseif chosenCard and lockLeft then `Locking in {Config.PERKS[chosenCard.perk].displayName} in {math.ceil(
				lockLeft
			)}... Pick another to change it`
			elseif chosenCard then `You picked {Config.PERKS[chosenCard.perk].displayName}! Pick another to change it`
			elseif done and lockLeft then `Locking in picks in {math.ceil(lockLeft)}...`
			elseif done then "Waiting for other players"
			else `Round {wave} cleared! Pick a thread, or flip a card for its Dare`
		local hasCards = current and (chosen ~= nil or not picked)
		local count = math.max(#dealt, Config.PERK_CARDS)
		if count ~= laidOut then
			layout(count)
		end
		hint.Visible = hasCards and not done
		confirm.Visible = markedCard ~= nil and hasCards
		for index, view in cards do
			local card, onBack = shownOn(index)
			view.button.Visible = hasCards and card ~= nil
			if not card or not hasCards then
				continue
			end
			local stats = Config.PERKS[card.perk]
			local target, slot = describe(card, set, weapon, dares)
			view.ribbon.Text = `{Ui.key(tostring(index))}{KIND_WORD[stats.kind]}`
			view.ribbon.BackgroundColor3 = KIND_COLOR[stats.kind]
			view.ribbon.TextColor3 = if stats.kind == "Rare" then COLOR.Ink else COLOR.Cream
			view.slot.Text = slot
			view.slot.TextColor3 = view.ribbon.TextColor3
			-- A trap or weapon shows its picture; a Dare or a card for the player its icon.
			local itemId = card.form or (if stats.applies ~= "You" and not onBack then weapon else nil)
			view.picture.Visible = itemId ~= nil and Thumbnail.has(itemId)
			if view.picture:GetAttribute("Shown") ~= itemId then
				view.picture:SetAttribute("Shown", itemId)
				if itemId then
					Thumbnail.show(view.picture, itemId)
				end
			end
			view.icon.Visible = not view.picture.Visible
			local icon: Icons.Kind = if stats.applies == "You" then "Boon" else stats.kind
			if view.icon:GetAttribute("Icon") ~= icon then
				Icons.paint(view.icon, icon)
			end
			view.name.Text = stats.displayName
			view.target.Text = target
			view.big.Text = stats.big or "DARE"
			view.big.TextColor3 = if onBack then COLOR.Warn else COLOR.Coin
			view.line.Text = stats.line
			-- A short card's back has no room for both: its costs and pay are the Dare's numbers.
			local compact = onBack and not view.vertical
			view.big.Visible = not compact
			view.line.Visible = not compact
			if not view.vertical then
				view.rows.frame.Position = UDim2.fromOffset(Ui.PAD, RIBBON + 4 + ART + (if compact then 2 else 66))
			end
			local all, shown = cardRows(card, set, weapon)
			shownRows[index] = all
			view.rows.set(shown)
			local bottom = view.button.AbsolutePosition.Y + view.button.AbsoluteSize.Y
			view.more.Visible = view.rows.fit(bottom - view.more.AbsoluteSize.Y)
			-- The Flip button says what's on the other side.
			view.flip.Visible = backs[index] ~= nil
			view.flip.Text = if onBack then "Back" else "Flip\nDare"
			Ui.paint(view.flip, if onBack then COLOR.WoodLight else COLOR.Bad)
			-- The marked or chosen side gets the bright rim and the others fade.
			local isMarked = marked == index
			local isChosen = chosen == index and chosenBack == onBack
			local rim = isMarked or isChosen
			local anyRim = marked ~= nil or chosen ~= nil
			Ui.highlight(view.button, rim)
			view.button.BackgroundColor3 = if rim then COLOR.WoodLight else CARD_COLOR[stats.kind]
			view.button.BackgroundTransparency = if anyRim and not rim then 0.5 else 0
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
		trough.Visible = players > 1 or lockLeft ~= nil
		if lockLeft then
			fill.Size = UDim2.fromScale(math.clamp(lockLeft / Config.PERK_LOCK_TIME, 0, 1), 1)
			timerLabel.Text = `Locking in · {math.ceil(lockLeft)}s`
		elseif endsAt > 0 then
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
