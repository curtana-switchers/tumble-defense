--!strict
-- The perk card pick (phase Perk), full screen (phone-first, Ui.fullScreen): the threads PerkService dealt this player
-- (PerkOffers) as trading cards, each with its rarity (Common or Rare: the ribbon, rim and colour), what it goes on and
-- its slots, a picture, a big number, a plain sentence and the numbers it changes on that item, before and after.
-- Every card is CARD_ASPECT (5:3, playtest 2026-11-09) at every screen size, as wide as the window allows (or as
-- tall); bigger cards show more of their rows. The window fills the screen like the other full-screen menus, but
-- only as tall as its biggest row of cards needs.
-- The Flip button under each card turns it over to the Dare on its back (PerkBacks) and back again; a card with no
-- Dare left has none (a Dare the team already holds shows how many times). A pick takes the side showing. Click or
-- tap a card, or press 1-3 (RequestPickPerk); only a press that starts after the cards open counts; on a touch
-- screen a tap only marks a card and a Confirm button beside its Flip picks it. After the pick it shows the chosen card, "Waiting for other
-- players" and who is still picking (their PerkPicked attribute); picking another card or side changes the choice
-- until the timer ends: once everyone has picked (solo too) a Config.PERK_LOCK_TIME countdown shows in the title and
-- the timer bar (PerkLockAt) before the picks are taken. When a party's timer runs out first, the server picks a
-- random thread for whoever hasn't (PerkChoice) and it shows as their pick, changeable in that countdown. A timer bar shows how long is left (a random thread is taken then) and
-- how many have picked; the bottom row lists the player's perks when there's room for it under the cards (not on a
-- phone). Nothing is sold here (2026-11-04 review). A card's
-- lines stack from its top and are cut at its bottom on a small card. Holding a card shows all of it (IconTips; the
-- hold doesn't pick it).
-- The menu closes once a pick is made (checkpoint playtest 2026-11-11), leaving a bar at the bottom with the pick and
-- the time left; its Change button (or REOPEN_KEY) opens the menu again until the picks are taken, and clicking the
-- chosen card again (or the key) closes it. While it is closed the team builds, sells and shops (user 2026-11-11):
-- the bar sits over the loadout bar. The character can't move or jump while the menu is open (the default
-- PlayerModule's controls are off), so nobody walks into a pit behind it. The open menu frees the cursor
-- (CameraController.setMenuOpen); closing it puts the cursor back locked or free, as the player had it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local CameraController = require(ReplicatedStorage.Shared.CameraController)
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

local BuildController = require(script.Parent.BuildController)
local PerkRows = require(script.Parent.Parent.PerkRows)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Thumbnail = require(ReplicatedStorage.Shared.Thumbnail)

local ATTR = MatchRules.ATTR
local PERK = PerkRules.ATTR
local COLOR = Ui.COLOR
local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three }
local REOPEN_KEY = Enum.KeyCode.V
-- The bottom bar's size, in panel pixels.
local BAR_SIZE = Vector2.new(360, Ui.TOUCH + 2 * Ui.PAD)
local BAR_BUTTON = 120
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
-- A card's picture.
local ART = 40
-- A card's height over its width (5:3).
local CARD_ASPECT = 3 / 5
-- The window's widest, in panel pixels: the default full-screen cap, without its spacer. Its tallest is what a full
-- row of cards at that width needs, with their Flips and the bottom row (user 2026-11-15: no empty bands).
local MOST_WIDTH = 980
local MOST_CARD = math.floor((MOST_WIDTH - 2 * Ui.PAD - (MAX_CARDS - 1) * Ui.GAP) / MAX_CARDS)
local MOST = Vector2.new(MOST_WIDTH, CARDS_Y + math.ceil(MOST_CARD * CARD_ASPECT) + 2 * (Ui.GAP + Ui.TOUCH) + Ui.PAD)
-- Room kept at a card's bottom for its "…".
local MORE_HEIGHT = 18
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
-- A card faded while another is marked or chosen.
local FADED_CARD = 0.6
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
}

local PerkMenu = {}

-- The bottom bar left while the menu is closed (set by `start`).
local barFrame: Frame? = nil

-- The top of the bottom bar on screen while it shows (the menu closed in the Perk phase), else nil.
function PerkMenu.barTop(): number?
	local frame = barFrame
	local screen = frame and frame:FindFirstAncestorOfClass("ScreenGui")
	if frame and screen and screen.Enabled then
		return frame.AbsolutePosition.Y
	end
	return nil
end

-- Each perk kind's colour, for its ribbon and badge (PerksView too).
PerkMenu.KIND_COLOR = KIND_COLOR

local function makeCard(panel: Frame, index: number): CardView
	local button = Ui.button(panel, `Card{index}`)
	button.Text = ""
	Ui.fill(button, COLOR.Wood)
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
	Ui.fill(art, COLOR.WoodLight)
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
	-- Under the card, in the window (so it isn't squeezed by a flip and a press on it never picks the card).
	local flip = Ui.button(panel, `Flip{index}`, "Flip")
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
	}
end

-- A card's insides, laid out once (they stretch with the card): the picture with the name and what it goes on beside
-- it, then the big number, the sentence and the rows, cut at the card's bottom.
local function arrange(view: CardView)
	local pad = Ui.PAD
	local top = RIBBON + 4
	local right = pad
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
	local all = PerkRules.rows(card, weapon, specs, tier, PerkRows.killPay())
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

-- Turns the default character controls (moving and jumping, keys and touch) on or off; false when they can't be
-- reached (a custom PlayerModule).
local controls: any = nil
local function setControls(on: boolean): boolean
	if controls == nil then
		local scripts = Players.LocalPlayer:FindFirstChildOfClass("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		if not (module and module:IsA("ModuleScript")) then
			return false
		end
		local ok, found = pcall(function()
			return (require :: any)(module):GetControls()
		end)
		if not ok or found == nil then
			return false
		end
		controls = found
	end
	if on then
		controls:Enable()
	else
		controls:Disable()
	end
	return true
end

function PerkMenu.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local pickPerk = Remotes.get("RequestPickPerk")

	local gui = Ui.screen("PerkMenu", 8)
	gui.Enabled = false
	local panel = Ui.menu(gui, "Perks", "Pick a perk")
	Icons.menuIcon(panel, "Boon")
	Ui.scaled(panel)
	local title = Ui.line(panel, "Round", TITLE_Y, TITLE_HEIGHT, nil, "Heading")
	title.TextColor3 = COLOR.Coin
	local cards: { CardView } = {}
	for index = 1, MAX_CARDS do
		local view = makeCard(panel, index)
		arrange(view)
		table.insert(cards, view)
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

	-- Lays the panel out (`size` panel pixels) for `count` 5:3 cards in a row, each with its Flip button under it: as
	-- wide as the window allows, or as tall when that's shorter. The bottom row (the player's perks) shows only when
	-- the cards have their full width with room to spare; the cards and Flips sit in the middle of what's left.
	local size = Vector2.new(736, 268)
	local laidOut = 0
	-- Whether the bottom row has room.
	local rowRoom = false
	local function layout(count: number)
		laidOut = count
		local width = size.X
		local flipRow = Ui.GAP + Ui.TOUCH
		local bottomRow = Ui.GAP + Ui.TOUCH
		local free = size.Y - CARDS_Y - Ui.PAD - flipRow
		local cardWidth = (width - 2 * Ui.PAD - (count - 1) * Ui.GAP) / count
		local cardHeight = cardWidth * CARD_ASPECT
		rowRoom = cardHeight + bottomRow <= free
		if not rowRoom then
			cardHeight = math.min(cardHeight, free)
			cardWidth = cardHeight / CARD_ASPECT
		end
		cardWidth, cardHeight = math.floor(cardWidth), math.floor(cardHeight)
		local block = if rowRoom then free - bottomRow else free
		local cardsY = CARDS_Y + math.floor((block - cardHeight) / 2)
		trough.Size = UDim2.fromOffset(width - 2 * Ui.PAD, TIMER_HEIGHT)
		local rowWidth = count * cardWidth + (count - 1) * Ui.GAP
		for index, view in cards do
			local x = math.floor((width - rowWidth) / 2 + (index - 1) * (cardWidth + Ui.GAP))
			view.place = UDim2.fromOffset(x, cardsY)
			view.size = UDim2.fromOffset(cardWidth, cardHeight)
			view.button.Position, view.button.Size = view.place, view.size
			view.flip.Position = UDim2.fromOffset(x, cardsY + cardHeight + Ui.GAP)
			view.flip.Size = UDim2.fromOffset(cardWidth, Ui.TOUCH)
		end
		waiting.Position = UDim2.fromOffset(Ui.PAD, CARDS_Y)
		waiting.Size = UDim2.fromOffset(width - 2 * Ui.PAD, block)
		-- The perks line, and the hint or who is still picking over it.
		local rowY = size.Y - Ui.PAD - Ui.TOUCH
		local lineWidth = width - 2 * Ui.PAD
		hint.Position = UDim2.fromOffset(Ui.PAD, rowY)
		hint.Size = UDim2.fromOffset(lineWidth, Ui.TOUCH / 2)
		owned.Position = UDim2.fromOffset(Ui.PAD, rowY + Ui.TOUCH / 2)
		owned.Size = UDim2.fromOffset(lineWidth, Ui.TOUCH / 2)
		stillPicking.Position = UDim2.fromOffset(Ui.PAD, rowY)
		stillPicking.Size = UDim2.fromOffset(lineWidth, Ui.TOUCH / 2)
	end
	Ui.fullScreen(panel, function(room)
		size = room
		layout(laidOut)
	end, MOST)
	layout(Config.PERK_CARDS)

	gui.Parent = player:WaitForChild("PlayerGui")

	-- The bar left at the bottom once the menu closes on a pick: the pick and time left, and Change to reopen it.
	local barGui = Ui.screen("PerkBar", 7)
	barGui.Enabled = false
	local bar = Ui.panel(barGui, "Bar")
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -Ui.MARGIN)
	bar.Size = UDim2.fromOffset(BAR_SIZE.X, BAR_SIZE.Y)
	Ui.scaled(bar)
	local barText = Ui.label(bar, "Pick", nil, "Small")
	barText.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD)
	barText.Size = UDim2.fromOffset(BAR_SIZE.X - 3 * Ui.PAD - BAR_BUTTON, Ui.TOUCH)
	barText.TextXAlignment = Enum.TextXAlignment.Left
	local reopen = Ui.button(bar, "Change", "Change")
	reopen.AnchorPoint = Vector2.new(1, 0)
	reopen.Position = UDim2.new(1, -Ui.PAD, 0, Ui.PAD)
	reopen.Size = UDim2.fromOffset(BAR_BUTTON, Ui.TOUCH)
	Ui.paint(reopen, COLOR.Blue)
	barGui.Parent = gui.Parent
	barFrame = bar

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
	-- True once the menu closed on a pick (the bottom bar shows); a new hand opens it again.
	local shut = false
	-- Whether the controls are off for the open menu.
	local frozen = false
	local function setShut(on: boolean)
		if shut ~= on then
			shut, marked = on, nil
			if not on then
				Sounds.menu(true)
			end
		end
	end
	reopen.Activated:Connect(function()
		setShut(false)
	end)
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
			setShut(true)
		elseif gui.Enabled and chosen == index and chosenBack == back then
			-- The pick already made, again: keep it and close.
			setShut(true)
			Sounds.menu(false)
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
			if Ui.touchOnly() and (index ~= chosen or (flipped[index] == true) ~= chosenBack) then
				marked = index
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
		if processed then
			return
		elseif index then
			choose(index)
		elseif input.KeyCode == REOPEN_KEY and state:GetAttribute(ATTR.Phase) == "Perk" then
			if shut then
				setShut(false)
			elseif chosen ~= nil or player:GetAttribute(PERK.PerkPicked) == true then
				setShut(true)
				Sounds.menu(false)
			end
		end
	end)
	-- A new hand: all cards face up. (PerkBacks is set first, with PerkOffers just after.)
	player:GetAttributeChangedSignal(PERK.PerkOffers):Connect(function()
		local offers = PerkRules.decodeCards(player:GetAttribute(PERK.PerkOffers))
		if #offers > 0 then
			dealt, dealtWave, chosen = offers, state:GetAttribute(ATTR.Wave) :: number? or 0, nil
			backs = PerkRules.decodeBacks(player:GetAttribute(PERK.PerkBacks), #offers)
			flipped = {}
			chosenBack, marked, shut = false, nil, false
			Sounds.play("PerkDeal")
		end
	end)

	RunService.Heartbeat:Connect(function()
		local phase = state:GetAttribute(ATTR.Phase)
		local inPerk = player:GetAttribute(ATTR.InMatch) == true and phase == "Perk"
		gui.Enabled = inPerk and not shut
		barGui.Enabled = inPerk and shut
		-- Over the loadout bar's stack while the team builds (centred on it), else at the bottom.
		local barTop, barMiddle = BuildController.barTop()
		if barGui.Enabled and barTop then
			local offset = barGui.AbsolutePosition
			bar.Position = UDim2.fromOffset(barMiddle - offset.X, barTop - Ui.GAP - offset.Y)
		else
			bar.Position = UDim2.new(0.5, 0, 1, -Ui.MARGIN)
		end
		if CameraController.isMenuOpen("Perk") ~= gui.Enabled then
			CameraController.setMenuOpen("Perk", gui.Enabled)
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local freeze = gui.Enabled and humanoid ~= nil and humanoid.Health > 0
		if freeze ~= frozen and setControls(not freeze) then
			frozen = freeze
		end
		if not gui.Enabled then
			armed = false
		end
		if not inPerk then
			chosen, marked, chosenBack, shut = nil, nil, false, false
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
		-- No timer solo; in a party it starts at the first pick (MatchRules.perkEndsAt).
		local endsAt = state:GetAttribute(ATTR.PhaseEndsAt) :: number? or 0
		local time = if lockLeft
			then `locking in {math.ceil(lockLeft)}s`
			elseif endsAt > 0 then `{math.ceil(math.max(0, endsAt - workspace:GetServerTimeNow()))}s left`
			elseif (state:GetAttribute(ATTR.PlayerCount) :: number? or 0) > 1 then "waiting for others"
			else "locking in"
		barText.Text = if chosenCard
			then `Picked {Config.PERKS[chosenCard.perk].displayName} · {time}`
			elseif done then `Picked · {time}`
			else "Pick a thread"
		reopen.Text = `{Ui.key(REOPEN_KEY.Name)}{if done then "Change" else "Pick"}`
		if shut then
			return
		end
		local hasCards = current and (chosen ~= nil or not picked)
		local count = math.max(#dealt, Config.PERK_CARDS)
		if count ~= laidOut then
			layout(count)
		end
		hint.Visible = rowRoom and hasCards and not done
		owned.Visible = rowRoom
		confirm.Visible = markedCard ~= nil and hasCards
		for index, view in cards do
			local card, onBack = shownOn(index)
			view.button.Visible = hasCards and card ~= nil
			view.flip.Visible = view.button.Visible and backs[index] ~= nil
			if not card or not hasCards then
				continue
			end
			-- Under the marked card, Confirm shares the row with Flip (or takes it).
			local under = view.place + UDim2.fromOffset(0, view.size.Y.Offset + Ui.GAP)
			local width = view.size.X.Offset
			local half = math.floor((width - Ui.GAP) / 2)
			local confirming = confirm.Visible and marked == index
			view.flip.Size = UDim2.fromOffset(if confirming then half else width, Ui.TOUCH)
			if confirming then
				local beside = if view.flip.Visible then width - half else 0
				confirm.Position = under + UDim2.fromOffset(beside, 0)
				confirm.Size = UDim2.fromOffset(width - beside, Ui.TOUCH)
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
			-- A Dare's back shows its costs and pay (its numbers) in place of the big number and sentence.
			view.big.Visible = not onBack
			view.line.Visible = not onBack
			view.rows.frame.Position = UDim2.fromOffset(Ui.PAD, RIBBON + 4 + ART + (if onBack then 2 else 66))
			local all, shown = cardRows(card, set, weapon)
			shownRows[index] = all
			view.rows.set(shown)
			local bottom = view.button.AbsolutePosition.Y + view.button.AbsoluteSize.Y
			view.more.Visible = view.rows.fit(bottom - view.more.AbsoluteSize.Y)
			-- The Flip button says what's on the other side.
			view.flip.Text = if onBack then "Flip back" else "Flip to Dare"
			Ui.paint(view.flip, if onBack then COLOR.WoodLight else COLOR.Bad)
			-- The marked or chosen side gets the bright rim and the others fade.
			local isMarked = marked == index
			local isChosen = chosen == index and chosenBack == onBack
			local rim = isMarked or isChosen
			local anyRim = marked ~= nil or chosen ~= nil
			Ui.highlight(view.button, rim)
			Ui.fill(view.button, CARD_COLOR[stats.kind])
			if anyRim and not rim then
				view.button.BackgroundTransparency = FADED_CARD
			end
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
		stillPicking.Visible = rowRoom and #names > 0
		stillPicking.Text = `Still picking: {table.concat(names, ", ")}`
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
