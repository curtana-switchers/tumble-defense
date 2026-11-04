--!strict
-- The shop menu (phone-first), over the HUD (Ui.fullScreen) at the loadout menu's size, opened at a shop stall: its prompt
-- (Components/ShopStall) opens the Offers tab, C or the trap bar's weapon slot (BuildController, `toggleLoadout`)
-- the Loadout tab, and only near a stall (`addStall`, Config.SHOP_RANGE) in the build phase. The header holds the
-- two tabs, the player's coins and the X; the loadout bar (LoadoutBar) runs along the bottom.
-- Offers: this build phase's offers (ShopRules.readOffers): each the item's icon (as big as the bar's, an eye badge
-- on a Preview: a form not unlocked, for this run only), its name (two lines if it needs them) and rows of icon tags
-- (Codex): a trap's family, price and place cost, a weapon's type (Swap: it replaces yours) and price; short offers
-- (a phone) one row, the price and the family or Swap icon. Then the reroll button (a
-- die over its price; RequestRerollShop; after the gold reroll, a Robux one through RequestRobuxReroll where
-- ShopRules.ATTR.PaidRandom allows it) and a "?" under it (beside it on short screens) that shows the reroll's odds
-- (required before the Robux reroll). Tapping an offer buys it (RequestBuyOffer) and it flies
-- into its slot: a weapon replaces the current one, a trap goes into the first empty slot, and with all full the
-- slots wiggle until one is tapped to replace (or a slot tapped first, an empty one too, is where it goes).
-- Loadout: swaps the weapon and starter traps (LoadoutSwap) for LoadoutRules.swapCost coins.
-- Refusals show a toast (Ui.toast) with the reason. It frees the cursor (CameraController.setMenuOpen) and closes
-- on its X, C on the Loadout tab, when the build phase ends, the player walks Config.SHOP_RANGE studs from the
-- stall or dies, or the loadout menu (the sandbox's) opens. While it's open there's no placing (BuildController
-- puts the picked defense away) and no attacking (WeaponController). The server checks everything again.
-- Listeners (onEvent) hear what happens at the menu, for the stall's shopkeeper.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local CameraController = require(script.Parent.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LoadoutBar = require(ReplicatedStorage.Shared.LoadoutBar)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local LoadoutSwap = require(ReplicatedStorage.Shared.LoadoutSwap)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local OfferCard = require(script.Parent.OfferCard)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local Sounds = require(script.Parent.Parent.Sounds)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local COLOR = Ui.COLOR
-- Over the top right bar (its buttons would sit on the X) and the offer card's screen under it.
local ORDER = 7
local TAB_WIDTH = 120
local REROLL_WIDTH = 96
-- The die on the reroll button at most, and the price line under it.
local DICE_MAX = 36
local REROLL_LINE = 22
-- Offer buttons are this tall at most (they share the room left between the header and the bar).
local OFFER_MAX = 130
-- Offers shorter than this get one row of tags under the name (`tagsFor`).
local COMPACT_BELOW = 90
-- A row of tags on an offer, the gap between tags, the eye badge (a share of the icon) and faded text.
local TAG_ROW = 22
local TAG_GAP = 8
local PREVIEW_BADGE = 0.46
local OFF_TEXT = 0.45

local ShopMenu = {}

-- Opened; a buy or reroll sent; a buy or reroll refused for lack of coins.
export type ShopEvent = "Open" | "Buy" | "Reroll" | "Refused"
export type Tab = "Offers" | "Loadout"
type Listener = (at: BasePart, event: ShopEvent) -> ()

local TABS: { Tab } = { "Offers" :: Tab, "Loadout" :: Tab }

local gui: ScreenGui? = nil
-- Shows tab `tab` (set by start).
local showTab: (tab: Tab) -> () = function() end
local tab: Tab = "Offers"
-- The stall marker the menu was opened at, and every stall on the map.
local stall: BasePart? = nil
local stalls: { [BasePart]: true } = {}
local listeners: { Listener } = {}

local function emit(event: ShopEvent)
	local at = stall
	if at then
		for _, listener in listeners do
			listener(at, event)
		end
	end
end

-- An icon tag on an offer: its icon (none: text alone), text and colour (default cream).
type Tag = { icon: Icons.Kind?, text: string, color: Color3? }

-- An offer's tag rows, top to bottom: full, a trap's family over its price and place cost, a weapon's type
-- (Swap) over its price; `compact`, one row: the price and the family or Swap icon alone.
local function tagsFor(id: string, compact: boolean): { { Tag } }
	local defense = Config.DEFENSES[id]
	local weapon = Config.WEAPONS[id]
	local price: Tag = {
		icon = "Coin",
		text = tostring(if defense then defense.price else weapon.price),
		color = COLOR.Coin,
	}
	local family = defense and defense.family
	local familyIcon: Icons.Kind? = if family then Icons.family(family) else nil
	if compact then
		local marker: Tag = if defense
			then { icon = familyIcon, text = if familyIcon then "" else family }
			else { icon = "Swap", text = "" }
		return { { price, marker } }
	end
	if defense then
		return { { { icon = familyIcon, text = family } }, { price, { icon = "Place", text = tostring(defense.cost) } } }
	end
	return { { { icon = "Swap", text = WeaponRules.framework(weapon).displayName } }, { price } }
end

export type Offer = {
	button: TextButton,
	-- Shows item `id` (nil: bought, `name` alone) with `rows` of tags, the eye badge on a `preview`; faded unless
	-- `usable`, rimmed while `rimmed`.
	set: (id: string?, name: string, rows: { { Tag } }, preview: boolean, usable: boolean, rimmed: boolean) -> (),
	-- Its icon `icon` across, with room for `rows` rows of tags under the name.
	layout: (icon: number, rows: number) -> (),
}

-- An offer button in `panel`; place and size it yourself.
local function makeOffer(panel: Instance, name: string): Offer
	local button = Ui.button(panel, name)
	local icon = LoadoutBar.icon(button)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.fromScale(0, 0.5)
	local badge = Instance.new("Frame")
	badge.Name = "PreviewBadge"
	badge.BackgroundColor3 = COLOR.Ink
	badge.BackgroundTransparency = 0.15
	badge.Position = UDim2.fromOffset(-4, -4)
	badge.Size = UDim2.fromScale(PREVIEW_BADGE, PREVIEW_BADGE)
	badge.ZIndex = 5
	local badgeCorner = Instance.new("UICorner")
	badgeCorner.CornerRadius = UDim.new(0.5, 0)
	badgeCorner.Parent = badge
	local eye = Icons.make(badge, "Preview", 10)
	eye.Position = UDim2.fromScale(0.5, 0.5)
	eye.Size = UDim2.fromScale(0.86, 0.86)
	badge.Parent = icon
	local title = Ui.label(button, "ItemName", "", "Body")
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextYAlignment = Enum.TextYAlignment.Top
	-- Two rows of up to two tags.
	local rowFrames: { Frame } = {}
	local tags: { { Icons.Tag } } = {}
	for row = 1, 2 do
		local frame = Instance.new("Frame")
		frame.Name = `Tags{row}`
		frame.BackgroundTransparency = 1
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		list.Padding = UDim.new(0, TAG_GAP)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = frame
		frame.Parent = button
		rowFrames[row] = frame
		tags[row] = {}
		for column = 1, 2 do
			local tag = Icons.tag(frame, `Tag{column}`, "Small")
			tag.frame.LayoutOrder = column
			tags[row][column] = tag
		end
	end
	local shown: string? | false = false

	local function set(
		id: string?,
		nameText: string,
		rows: { { Tag } },
		preview: boolean,
		usable: boolean,
		rimmed: boolean
	)
		if shown ~= id then
			shown = id
			LoadoutBar.paintIcon(icon, id)
		end
		badge.Visible = preview
		title.Text = nameText
		local faded = if usable or rimmed then 0 else OFF_TEXT
		title.TextTransparency = faded
		for row, frame in rowFrames do
			local wanted = rows[row]
			frame.Visible = wanted ~= nil
			for column, tag in tags[row] do
				local spec = wanted and wanted[column]
				tag.frame.Visible = spec ~= nil
				if spec then
					tag.set(spec.icon, spec.text)
					tag.label.TextColor3 = spec.color or COLOR.Cream
					tag.label.TextTransparency = faded
				end
			end
		end
		Ui.paint(button, if usable or rimmed then nil else COLOR.Off)
		Ui.highlight(button, rimmed)
	end

	local function layout(iconSize: number, rows: number)
		icon.Size = UDim2.fromOffset(iconSize, iconSize)
		local textX = iconSize + Ui.GAP
		title.Position = UDim2.fromOffset(textX, 0)
		title.Size = UDim2.new(1, -textX, 1, -rows * TAG_ROW)
		for row, frame in rowFrames do
			frame.Position = UDim2.new(0, textX, 1, -(rows - row + 1) * TAG_ROW)
			frame.Size = UDim2.new(1, -textX, 0, TAG_ROW)
		end
	end

	return { button = button, set = set, layout = layout }
end

-- Calls `listener` with the stall marker and each ShopEvent there; returns a function that stops it.
function ShopMenu.onEvent(listener: Listener): () -> ()
	table.insert(listeners, listener)
	return function()
		local index = table.find(listeners, listener)
		if index then
			table.remove(listeners, index)
		end
	end
end

-- Lists stall marker `marker` for `toggleLoadout`; returns a function that unlists it.
function ShopMenu.addStall(marker: BasePart): () -> ()
	stalls[marker] = true
	return function()
		stalls[marker] = nil
	end
end

function ShopMenu.isOpen(): boolean
	return gui ~= nil and gui.Enabled
end

function ShopMenu.close()
	if gui then
		gui.Enabled = false
	end
	stall = nil
	CameraController.setMenuOpen("Shop", false)
end

-- Opens the menu at stall marker `at` on tab `which`, closing the loadout menu.
function ShopMenu.open(at: BasePart, which: Tab)
	if not gui then
		return
	end
	local opening = not gui.Enabled
	stall = at
	LoadoutMenu.setOpen(false)
	gui.Enabled = true
	showTab(which)
	if opening then
		OfferCard.report("ShopOpened")
		CameraController.setMenuOpen("Shop", true)
		emit("Open")
	end
end

-- C and the trap bar's weapon slot: the Loadout tab at the nearest stall in range (a toast says to go there when
-- none is), the Loadout tab from the Offers tab, or closed from the Loadout tab.
function ShopMenu.toggleLoadout()
	if ShopMenu.isOpen() then
		if tab == "Loadout" then
			ShopMenu.close()
		else
			showTab("Loadout")
		end
		return
	end
	local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
	if not state or state:GetAttribute(MatchRules.ATTR.Phase) ~= "Build" then
		Ui.toast("Swap your loadout in the build phase")
		Sounds.play("PlaceDenied")
		return
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local nearest, best = nil, Config.SHOP_RANGE
	if root and root:IsA("BasePart") then
		for marker in stalls do
			local distance = (marker.Position - root.Position).Magnitude
			if distance <= best then
				nearest, best = marker, distance
			end
		end
	end
	if nearest then
		ShopMenu.open(nearest, "Loadout")
	else
		Ui.toast("Swap your loadout at the shop stall")
		Sounds.play("PlaceDenied")
	end
end

-- Builds the menu, closed. Call once.
function ShopMenu.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local buyOffer = Remotes.get("RequestBuyOffer")
	local reroll = Remotes.get("RequestRerollShop")
	local robuxReroll = Remotes.get("RequestRobuxReroll")
	local sandbox = state:GetAttribute(MatchRules.ATTR.Sandbox) == true

	local screen = Ui.screen("ShopMenu", ORDER)
	screen.Enabled = false

	local panel = Ui.menu(screen, "Shop", "SHOP")
	Ui.scaled(panel)

	local close = Ui.closeButton(panel)
	close.Activated:Connect(ShopMenu.close)
	local tabButtons: { [Tab]: TextButton } = {}
	for index = 1, #TABS do
		local name: Tab = TABS[index]
		local button = Ui.button(panel, `{name}Tab`, string.upper(name))
		button.Position = UDim2.fromOffset(Ui.PAD + (index - 1) * (TAB_WIDTH + Ui.GAP), Ui.PAD)
		button.Size = UDim2.fromOffset(TAB_WIDTH, Ui.TOUCH)
		button.Activated:Connect(function()
			showTab(name)
		end)
		tabButtons[name] = button
	end
	local coinsTag = Icons.tag(panel, "Coins", "Heading")
	coinsTag.frame.AnchorPoint = Vector2.new(1, 0.5)
	coinsTag.label.TextColor3 = COLOR.Coin

	-- The offer waiting for a slot to be tapped (all were full), and a slot tapped first.
	local pending: { index: number, id: string }? = nil
	local picked: number? = nil

	local function deny(text: string)
		Ui.toast(text)
		Sounds.play("PlaceDenied")
	end

	local offerItems: { Offer } = {}
	local swap: LoadoutSwap.Swap
	local bar: LoadoutBar.Bar

	-- Buys offer `index` (item `id`) into trap slot `slot` (ignored for a weapon), or says why not.
	local function buy(index: number, id: string, slot: number)
		pending, picked = nil, nil
		local attributes = player:GetAttributes()
		local slots = LoadoutRules.readSlots(attributes)
		local weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon])
		local coins = attributes[BuildRules.ATTR.Coins] :: number? or 0
		local problem = ShopRules.buyProblem(id, slots, weapon, slot, coins)
		if problem == "TooPoor" then
			deny(`Not enough coins · need {ShopRules.price(id)}`)
			emit("Refused")
			OfferCard.report("ShortCoins")
		elseif problem == "BadSlot" then
			deny("Fill your empty slots first")
		elseif problem then
			deny(if problem == "Owned" then "You already have it" else "Already bought")
		else
			buyOffer:FireServer(index, slot)
			Sounds.play("ShopBuy")
			emit("Buy")
			bar.fly(offerItems[index].button, id, if ShopRules.isWeapon(id) then LoadoutBar.WEAPON else slot)
		end
	end

	bar = LoadoutBar.new(panel, function(slot)
		if tab == "Loadout" then
			swap.onSlot(slot)
			return
		end
		local slots = LoadoutRules.readSlots(player:GetAttributes())
		if pending then
			buy(pending.index, pending.id, slot)
		elseif ShopRules.emptySlot(slots) and slots[slot] then
			deny("Fill your empty slots first")
		else
			picked = if picked == slot then nil else slot
		end
	end)
	swap = LoadoutSwap.new(panel, bar, {
		swapCost = function()
			local wave = state:GetAttribute(MatchRules.ATTR.Wave)
			return if sandbox then 0 else LoadoutRules.swapCost(if typeof(wave) == "number" then wave else 0)
		end,
		sandbox = sandbox,
		onDenied = function()
			Sounds.play("PlaceDenied")
		end,
		onTooPoor = function()
			emit("Refused")
			OfferCard.report("ShortCoins")
		end,
	})

	for index = 1, Config.SHOP_OFFERS do
		local item = makeOffer(panel, `Offer{index}`)
		item.button.Activated:Connect(function()
			local attributes = player:GetAttributes()
			local id = ShopRules.readOffers(attributes)[index]
			if not id then
				deny("Already bought")
				return
			end
			if pending and pending.index == index then
				pending = nil
				return
			end
			local slots = LoadoutRules.readSlots(attributes)
			local slot = picked or ShopRules.emptySlot(slots)
			if slot or ShopRules.isWeapon(id) then
				buy(index, id, slot or 1)
				return
			end
			-- All slots full: refuse now if it can't be bought into any of them, else wait for a slot tap.
			local weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon])
			local coins = attributes[BuildRules.ATTR.Coins] :: number? or 0
			if ShopRules.buyProblem(id, slots, weapon, 1, coins) then
				buy(index, id, 1)
			else
				pending = { index = index, id = id }
			end
		end)
		offerItems[index] = item
	end

	local rerollButton = Ui.button(panel, "Reroll")
	local dice = Icons.make(rerollButton, "Dice", DICE_MAX)
	local rerollPrice = Icons.tag(rerollButton, "Price", "Body")
	-- Hovered or held: what a reroll does and what the next one costs.
	IconTips.hold(rerollButton, function()
		local cost = ShopRules.rerollCost(player:GetAttribute(ShopRules.ATTR.Rerolls) :: number? or 0)
		local paid = player:GetAttribute(ShopRules.ATTR.PaidRandom) == true
		local lines: { { text: string, color: Color3? } } = { { text = "New random offers in the shop" } }
		if cost then
			table.insert(lines, { text = `This build phase's first reroll: {cost} coins`, color = COLOR.Coin })
			if paid then
				table.insert(lines, { text = `More: {Products.priceText("Product", "ShopReroll")} each` })
			end
		elseif paid then
			table.insert(lines, { text = `Price: {Products.priceText("Product", "ShopReroll")}`, color = COLOR.Coin })
			table.insert(lines, { text = "Random: the odds are under the ?" })
		else
			table.insert(lines, { text = "No rerolls left this build phase", color = COLOR.Warn })
		end
		return { icon = "Dice", title = "Reroll", lines = lines }
	end, true)
	rerollPrice.frame.AnchorPoint = Vector2.new(0.5, 1)
	rerollPrice.frame.Position = UDim2.new(0.5, 0, 1, -2)
	rerollButton.Activated:Connect(function()
		local rerolls = player:GetAttribute(ShopRules.ATTR.Rerolls) :: number? or 0
		local cost = ShopRules.rerollCost(rerolls)
		local coins = player:GetAttribute(BuildRules.ATTR.Coins) :: number? or 0
		if not cost and player:GetAttribute(ShopRules.ATTR.PaidRandom) == true then
			local problem = Products.unavailable("Product", "ShopReroll")
			if problem then
				deny(problem)
			else
				robuxReroll:FireServer()
			end
			return
		end
		if not cost then
			deny("No rerolls left this wave")
		elseif coins < cost then
			deny(`Not enough coins · need {cost}`)
			emit("Refused")
			OfferCard.report("ShortCoins")
		else
			pending = nil
			reroll:FireServer()
			emit("Reroll")
		end
	end)
	local infoButton = Ui.button(panel, "OddsInfo", "?", "Title")
	-- The reroll's odds over the offers while shown; a tap anywhere on them hides them.
	local oddsCard = Ui.button(panel, "Odds")
	Ui.paint(oddsCard, COLOR.WoodDark)
	oddsCard.ZIndex = 6
	oddsCard.TextXAlignment = Enum.TextXAlignment.Left
	oddsCard.TextYAlignment = Enum.TextYAlignment.Top
	oddsCard.Visible = false
	infoButton.Activated:Connect(function()
		oddsCard.Visible = not oddsCard.Visible
	end)
	oddsCard.Activated:Connect(function()
		oddsCard.Visible = false
	end)

	showTab = function(which: Tab)
		if which ~= tab then
			pending, picked = nil, nil
		end
		swap.reset()
		tab = which
		oddsCard.Visible = false
		for name, button in tabButtons do
			Ui.paint(button, if name == which then COLOR.Blue else nil)
			Ui.highlight(button, name == which)
		end
		local offers = which == "Offers"
		for _, item in offerItems do
			item.button.Visible = offers
		end
		rerollButton.Visible = offers
		infoButton.Visible = offers
		local list = panel:FindFirstChild("Swaps") :: GuiObject
		list.Visible = not offers
		if not offers then
			swap.opened()
		end
	end

	-- Lays the menu out `size` panel pixels big: the header row, the bar along the bottom and the tab's body
	-- between them.
	local size = Vector2.new(736, 276)
	-- Offers too short for more than one line under the name.
	local compact = false
	local function layout()
		local width = size.X
		coinsTag.frame.Position = UDim2.fromOffset(width - Ui.PAD - Ui.TOUCH - Ui.GAP, Ui.PAD + Ui.TOUCH / 2)
		local top = Ui.PAD + Ui.TOUCH + Ui.GAP
		local barHeight = bar.layout(width, 0)
		local barY = size.Y - Ui.PAD - barHeight
		bar.layout(width, barY)
		local body = barY - Ui.GAP - top
		swap.place(0, top, width, body)
		-- Offers in a row, then the reroll with its "?" under it (beside it when there's no room), a gap apart.
		local offerHeight = math.min(OFFER_MAX, body)
		local y = top + math.floor((body - offerHeight) / 2)
		local stacked = offerHeight >= 2 * Ui.TOUCH + Ui.GAP
		compact = offerHeight < COMPACT_BELOW
		local columnWidth = if stacked then REROLL_WIDTH else REROLL_WIDTH + Ui.GAP + Ui.TOUCH
		local x = width - Ui.PAD - columnWidth
		-- placeInRow insets by PAD: the offers end a gap before the column.
		local offersWidth = x - Ui.GAP + Ui.PAD
		local icon = bar.iconSize()
		for index, item in offerItems do
			Ui.placeInRow(item.button, offersWidth, index, Config.SHOP_OFFERS, y, offerHeight)
			item.layout(icon, if compact then 1 else 2)
		end
		local rerollHeight = if stacked then offerHeight - Ui.GAP - Ui.TOUCH else offerHeight
		rerollButton.Position = UDim2.fromOffset(x, y)
		rerollButton.Size = UDim2.fromOffset(REROLL_WIDTH, rerollHeight)
		local diceSize = math.min(DICE_MAX, rerollHeight - REROLL_LINE - 8)
		dice.Size = UDim2.fromOffset(diceSize, diceSize)
		dice.Position = UDim2.new(0.5, 0, 0, 2 + diceSize / 2)
		infoButton.Position = if stacked
			then UDim2.fromOffset(x, y + rerollHeight + Ui.GAP)
			else UDim2.fromOffset(x + REROLL_WIDTH + Ui.GAP, y)
		infoButton.Size =
			UDim2.fromOffset(if stacked then REROLL_WIDTH else Ui.TOUCH, if stacked then Ui.TOUCH else offerHeight)
		oddsCard.Position = UDim2.fromOffset(Ui.PAD, top)
		oddsCard.Size = UDim2.fromOffset(width - 2 * Ui.PAD, body)
	end
	Ui.fullScreen(panel, function(fill)
		size = fill
		layout()
	end, LoadoutMenu.SIZE)
	Ui.onLayout(layout)
	showTab("Offers")

	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen

	RunService.Heartbeat:Connect(function()
		if not screen.Enabled then
			pending, picked = nil, nil
			swap.reset()
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local near = stall ~= nil
			and root ~= nil
			and root:IsA("BasePart")
			and (root.Position - stall.Position).Magnitude <= Config.SHOP_RANGE
		local alive = humanoid ~= nil and humanoid.Health > 0
		local phase = state:GetAttribute(MatchRules.ATTR.Phase)
		local building = phase == "Build" and player:GetAttribute(MatchRules.ATTR.InMatch) == true
		if not near or not alive or not building or LoadoutMenu.isOpen() then
			ShopMenu.close()
			if phase == "Combat" and alive then
				Ui.toast("Shop closed · the wave started")
			end
			return
		end

		local attributes = player:GetAttributes()
		local coins = attributes[BuildRules.ATTR.Coins] :: number? or 0
		coinsTag.set("Coin", tostring(coins))
		if tab == "Loadout" then
			bar.update(swap.update())
			return
		end

		local weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon])
		local slots = LoadoutRules.readSlots(attributes)
		local offers = ShopRules.readOffers(attributes)
		local unlocks = UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks])
		local empty = ShopRules.emptySlot(slots)
		if picked and empty and slots[picked] then
			picked = nil
		end
		if pending and (offers[pending.index] ~= pending.id or empty) then
			pending = nil
		end

		for index, item in offerItems do
			local id = offers[index]
			if not id then
				item.set(nil, "Bought", {}, false, false, false)
				continue
			end
			local problem = ShopRules.buyProblem(id, slots, weapon, picked or empty or 1, coins)
			local owned = problem == "Owned"
			local usable = not owned and problem ~= "TooPoor"
			item.set(
				id,
				ShopRules.displayName(id),
				if owned then { { { text = "You have it" } } } else tagsFor(id, compact),
				not UnlockRules.has(unlocks, id),
				usable,
				pending ~= nil and pending.index == index
			)
		end

		local wiggle: { [number]: boolean } = {}
		for index = 1, Config.LOADOUT_SLOTS do
			wiggle[index] = pending ~= nil
		end
		local status, warn = "Tap an item to buy it", false
		if pending then
			status, warn = `Pick a slot for {ShopRules.displayName(pending.id)}`, true
		elseif picked then
			status = if slots[picked]
				then `A bought trap replaces slot {picked}`
				else `A bought trap goes in slot {picked}`
		elseif not empty then
			status = "Slots full · a bought trap replaces one you pick"
		end
		bar.update({
			weapon = weapon,
			slots = slots,
			status = status,
			warn = warn,
			starterNote = "starter · swap in LOADOUT",
			shopNote = "from offers",
			wiggle = wiggle,
			picked = picked,
		})

		local cost = ShopRules.rerollCost(attributes[ShopRules.ATTR.Rerolls] :: number? or 0)
		local robux = cost == nil and attributes[ShopRules.ATTR.PaidRandom] == true
		rerollPrice.set(
			if cost then "Coin" else nil,
			if cost then tostring(cost) elseif robux then Products.priceText("Product", "ShopReroll") else "None"
		)
		rerollPrice.label.TextColor3 = if cost then COLOR.Coin else COLOR.Cream
		dice.Visible = cost ~= nil or robux
		local canReroll = robux or (cost ~= nil and coins >= cost)
		Ui.paint(rerollButton, if robux then COLOR.Robux elseif canReroll then COLOR.Blue else COLOR.Off, canReroll)
		Ui.paint(infoButton, nil, cost ~= nil or robux)

		-- The odds of what a reroll brings (required before the Robux reroll): items with the same chance grouped,
		-- highest first.
		local byChance: { [number]: { string } } = {}
		local chances: { number } = {}
		if cost or robux then
			local current = {}
			for _, id in offers do
				table.insert(current, id)
			end
			for _, entry in ShopRules.rerollOdds(ShopRules.owned(slots, weapon), current, unlocks, Config.SHOP_OFFERS) do
				local percent = math.floor(entry.chance * 100 + 0.5)
				if entry.chance > 0 then
					if not byChance[percent] then
						byChance[percent] = {}
						table.insert(chances, percent)
					end
					table.insert(byChance[percent], ShopRules.displayName(entry.id))
				end
			end
		end
		table.sort(chances, function(a, b)
			return a > b
		end)
		local odds = {}
		for _, percent in chances do
			table.insert(odds, `{percent}% each: {table.concat(byChance[percent], ", ")}`)
		end
		oddsCard.Text = if not (cost or robux)
			then "No rerolls left this wave"
			elseif #odds > 0 then `REROLL ODDS, per item\n{table.concat(odds, "\n")}\n\nTap to close`
			else "Reroll odds: nothing left to offer\n\nTap to close"
	end)
end

return ShopMenu
