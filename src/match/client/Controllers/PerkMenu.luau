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

local CameraController = require(ReplicatedStorage.Shared.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Keys = require(ReplicatedStorage.Shared.Keys)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local BuildController = require(script.Parent.BuildController)
local PerkCard = require(ReplicatedStorage.Shared.PerkCard)
local PerkRows = require(ReplicatedStorage.Shared.PerkRows)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local ATTR = MatchRules.ATTR
local PERK = PerkRules.ATTR
local COLOR = Ui.COLOR
local KEYS = Keys.CARDS
-- The Perks key (PerksView's) shows and hides the cards while they wait.
local REOPEN_KEY = Keys.code("Perks")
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
local CARD_ASPECT = PerkCard.ASPECT
-- The window's widest, in panel pixels: the default full-screen cap, without its spacer. Its tallest is what a full
-- row of cards at that width needs, with their Flips and the bottom row (user 2026-11-15: no empty bands).
local MOST_WIDTH = 980
local MOST_CARD = math.floor((MOST_WIDTH - 2 * Ui.PAD - (MAX_CARDS - 1) * Ui.GAP) / MAX_CARDS)
local MOST = Vector2.new(MOST_WIDTH, CARDS_Y + math.ceil(MOST_CARD * CARD_ASPECT) + 2 * (Ui.GAP + Ui.TOUCH) + Ui.PAD)
-- Half a flip, seconds.
local FLIP_TIME = 0.1

-- A card faded while another is marked or chosen.
local FADED_CARD = 0.6
type CardView = {
	face: PerkCard.View,
	flip: TextButton,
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
PerkMenu.KIND_COLOR = PerkCard.KIND_COLOR

local function makeCard(panel: Frame, index: number): CardView
	-- Its Flip is under the card, in the window (so it isn't squeezed by a flip and a press on it never picks the card).
	return {
		face = PerkCard.make(panel, `Card{index}`),
		flip = Ui.button(panel, `Flip{index}`, "Flip"),
		place = UDim2.new(),
		size = UDim2.new(),
	}
end

-- The player's perks in a line; threads their weapon can't use are marked idle.
local function perkLine(set: Types.PerkSet, weapon: Types.WeaponId?): string
	local names = {}
	for _, card in PerkRules.cardsOf(set) do
		local stats = Config.PERKS[card.perk]
		local name = PerkCard.name(card)
		if card.form then
			name = `{name} ({Config.DEFENSES[card.form].displayName})`
		elseif weapon and stats.applies ~= "You" and not PerkRules.fitsWeapon(card.perk, weapon) then
			name = `{name} (idle)`
		end
		table.insert(names, name)
	end
	return if #names > 0 then `Your perks: {table.concat(names, " · ")}` else "Your perks: none yet"
end

-- A dealt card's name for a player holding `set`: a thread with steps names the step taking it brings
-- (as PerkCard.paint shows it), "Sharpened II".
local function dealtName(card: Types.PerkCard, set: Types.PerkSet): string
	if PerkRules.maxStep(card.perk) <= 1 then
		return Config.PERKS[card.perk].displayName
	end
	return PerkCard.name({ perk = card.perk, form = card.form, step = PerkRules.nextStep(set, card) })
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
			view.face.button.Position, view.face.button.Size = view.place, view.size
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
		local thin = TweenService:Create(view.face.button, half, {
			Position = place + UDim2.fromOffset(wide.X.Offset / 2, 0),
			Size = UDim2.fromOffset(0, wide.Y.Offset),
		})
		thin.Completed:Once(function()
			flipped[index] = not flipped[index]
			TweenService:Create(view.face.button, TweenInfo.new(FLIP_TIME), { Position = view.place, Size = view.size })
				:Play()
		end)
		thin:Play()
	end
	-- Each card's rows as last drawn, for its hold tip.
	local shownRows: { { PerkRules.Row } } = {}
	for index, view in cards do
		view.face.button.Activated:Connect(function()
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
		IconTips.hold(view.face.button, function()
			local card = shownOn(index)
			if not card then
				return nil
			end
			local stats = Config.PERKS[card.perk]
			local set = PerkRules.decodeSet(player:GetAttribute(PERK.Perks))
			return PerkRows.tip(stats.kind, dealtName(card, set), shownRows[index] or {}, stats.line)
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
			then `Tap Confirm to pick {dealtName(markedCard, set)}`
			elseif
				chosenCard and lockLeft
			then `Locking in {dealtName(chosenCard, set)} in {math.ceil(lockLeft)}... Pick another to change it`
			elseif chosenCard then `You picked {dealtName(chosenCard, set)}! Pick another to change it`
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
			then `Picked {dealtName(chosenCard, set)} · {time}`
			elseif done then `Picked · {time}`
			else "Pick a thread"
		reopen.Text = `{Ui.key(Keys.labelOf(REOPEN_KEY))}{if done then "Change" else "Pick"}`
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
			view.face.button.Visible = hasCards and card ~= nil
			view.flip.Visible = view.face.button.Visible and backs[index] ~= nil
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
			shownRows[index] = PerkCard.paint(
				view.face,
				card,
				{ set = set, weapon = weapon, dares = dares },
				Ui.key(Keys.labelOf(KEYS[index])),
				onBack
			)
			PerkCard.fit(view.face)
			-- The Flip button says what's on the other side.
			view.flip.Text = if onBack then "Flip back" else "Flip to Dare"
			Ui.paint(view.flip, if onBack then COLOR.WoodLight else COLOR.Bad)
			-- The marked or chosen side gets the bright rim and the others fade.
			local isMarked = marked == index
			local isChosen = chosen == index and chosenBack == onBack
			local rim = isMarked or isChosen
			local anyRim = marked ~= nil or chosen ~= nil
			Ui.highlight(view.face.button, rim)
			if anyRim and not rim then
				view.face.button.BackgroundTransparency = FADED_CARD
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
