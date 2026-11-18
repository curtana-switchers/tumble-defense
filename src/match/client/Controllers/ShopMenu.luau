--!strict
-- The shop menu (phone-first), over the HUD (Ui.fullScreen) at the loadout menu's width (LoadoutMenu.WIDE) and only as tall as its content, opened at a shop stall: its prompt
-- (Components/ShopStall) opens the Offers tab, C or the trap bar's weapon slot (BuildController, `toggleLoadout`)
-- the Loadout tab (anywhere: away from a stall it's the Loadout tab alone), and the rest only near a stall (`addStall`,
-- Config.SHOP_RANGE), all run (MatchRules.isShopTime; the Loadout tab's swaps in the build phase only). The header holds the tabs as icons (a tip names each on a hold or hover),
-- on the Loadout tab its subtabs after them (LoadoutSwap.placeKinds), the player's Cogs and coins and the X; under
-- it the loadout bar (LoadoutBar) is a block of slots on the left (user 2026-11-15: phones gave the grid no room)
-- showing the slots the tab can change (`blockShows`: the weapon over the traps on Offers and Deals, the traps on
-- Traps, the weapon on Weapons, the tray's slots on Stock, no block on Robux), centred in the room under the header;
-- right of it the tab's body centred level with it, a status line just over it. On the Loadout tab the line says what
-- to do, with what a swap costs at its right end.
-- Offers: this round's offers (ShopRules.readOffers), each a trap rental (a form the player doesn't own) or a
-- good (Config.GOODS: a potion or kit for the tray, or the team's Core Patch): each card is its picture (FormTile,
-- the price in a corner, an eye badge on a rental: try it this run) with its name on a dark strip across its top
-- and rows of icon tags (Codex) across its bottom: a rental's family and "This run", a good's kind and where it
-- goes; short offers (a phone) one row of both. Then the reroll button (a die over its coin price, rising each
-- time: ShopRules.rerollCost; RequestRerollShop). The player always picks a rental's slot (user 2026-11-15): tapping
-- a rental makes the open slots wiggle and tapping one rents the form into it for the run (RequestRentOffer,
-- ShopRules.rentProblem; tapping the offer again cancels), or the offer is dragged onto a slot. Tapping a rented slot
-- on the Offers tab asks to discard that rental (RequestDiscardRental), freeing the slot. Where the match sells
-- unlocks, once the slot is picked the box asks (ConfirmBox): rent it there, or unlock it for good with Cogs into
-- that slot (RequestBuyUnlock); the header shows the Cogs. Tapping a good buys it (RequestBuyGood,
-- ShopRules.goodProblem): a potion or kit flies into the tray (BuildController's trap bar, keys 7-8), the Core
-- Patch heals the Core at once (once a round for the team).
-- Loadout: swaps the weapon and traps (LoadoutSwap: Traps, Weapons and, where the match sells unlocks, Deals subtabs, details on hover or tap, drag onto a
-- slot or tap a slot then a form) for LoadoutRules.swapCost coins; tapping a locked trap asks to unlock it for good
-- with Cogs or Robux (same confirm, RequestBuyUnlock or RobuxUnlock; elsewhere a toast sends to the lobby), the cost on the bar's status pill; tapping a
-- slot of the bar on the Offers tab goes there with that slot picked.
-- Stock (not in the tutorial; user 2026-11-14): the tray's slots (in the slot block's place) beside the saved stock
-- (StockView). Tapping a good
-- asks: take one into the tray (RequestWithdrawStock; it leaves the stock only when used) or buy one more with Cogs
-- (RequestBuyStock; it goes straight into the tray while there's room). Tapping a stocked good in the tray puts it back (RequestDepositStock); ones bought with coins
-- stay for the run.
-- Robux (a narrow tab, the Robux glyph; only where the match sells helpers: OfferRules.ATTR.Helpers, so not in the
-- tutorial, the Testing Range or a Competitive run; user 2026-11-14): the in-run helpers (OfferRules.HELPERS), a card
-- each (icon, name, price; held or hovered, IconTips says what it does), tapped to prompt (RequestBuyHelper). One the
-- run already has for the player reads On; a running Overclock shows its seconds and asks before adding more. While
-- an offer is badged (OfferBadge) a glowing dot sits on the tab and on its products' cards, which are rimmed.
-- Refusals show a toast (Ui.toast) with the reason. It frees the cursor (CameraController.setMenuOpen) and closes
-- on its X, C on the Loadout tab, when the run's shop time ends (a buy-in or the end), the player walks Config.SHOP_RANGE studs from the
-- stall or dies, or the loadout menu (the sandbox's) opens. While it's open there's no placing (BuildController
-- puts the picked defense away) and no attacking (WeaponController). The server checks everything again.
-- Listeners (onEvent) hear what happens at the menu, for the stall's shopkeeper.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local CameraController = require(ReplicatedStorage.Shared.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local ConfirmBox = require(ReplicatedStorage.Shared.ConfirmBox)
local FormTile = require(ReplicatedStorage.Shared.FormTile)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LoadoutBar = require(ReplicatedStorage.Shared.LoadoutBar)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local LoadoutSwap = require(ReplicatedStorage.Shared.LoadoutSwap)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local OfferBadge = require(script.Parent.OfferBadge)
local OfferRules = require(ReplicatedStorage.Shared.OfferRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local RobuxUnlock = require(ReplicatedStorage.Shared.RobuxUnlock)
local ShopReport = require(ReplicatedStorage.Shared.ShopReport)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local StockRules = require(ReplicatedStorage.Shared.StockRules)
local StockView = require(ReplicatedStorage.Shared.StockView)
local TestRules = require(ReplicatedStorage.Shared.TestRules)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local UiJuice = require(ReplicatedStorage.Shared.UiJuice)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local COLOR = Ui.COLOR
-- Over the top right bar (its buttons would sit on the X).
local ORDER = 7
-- The menu's width at most, in panel pixels (the loadout menu's: the bar's block sits beside the tabs' bodies); its
-- height at most is what the block and the offers need (`start`; user 2026-11-15: no empty bands over and under them).
local WIDE = LoadoutMenu.WIDE.X
-- The block's height when it has all the room it wants.
local BLOCK_ROOM = 10000
-- The tabs' icons, and the gap between the tabs and the Loadout tab's subtabs (LoadoutSwap.placeKinds) in the header.
local TAB_ICON = 34
local KINDS_GAP = 12
-- The status line's room kept at its right for the swap cost on the Loadout tab.
local COST_ROOM = 90
-- A press on a trap offer that moves further than DRAG_SLOP pixels (a finger: TOUCH_DRAG_SLOP) drags it toward a
-- slot (the offers don't scroll, so no hold first).
local DRAG_SLOP = 10
local TOUCH_DRAG_SLOP = 14
-- A helper card's icon at most, and its name and price lines.
local HELPER_ICON = 40
local HELPER_LINE = 22
local REROLL_WIDTH = 96
local REROLL_HEIGHT = 96
-- The die on the reroll button at most, and the price line under it.
local DICE_MAX = 36
local REROLL_LINE = 22
-- Extra room between the offers and the reroll column.
local COLUMN_SPACER = 12
-- Offer buttons are this tall at most (they share the room right of the bar's block).
local OFFER_MAX = 170
-- Offers shorter than this get one row of tags (`tagsFor`).
local COMPACT_BELOW = 90
-- An offer's picture inside its rim; the strips (name, tags) inside the picture, their shade, the name row, and
-- the room kept clear on the right for the top right badge (eye, stars) and the price badge.
local PICTURE_INSET = 3
local STRIP_INSET = 3
local STRIP_SHADE = 0.35
local NAME_ROW = 22
local EYE_ROOM = 30
local PRICE_ROOM = 58
-- A row of tags on an offer, the gap between tags and faded text.
local TAG_ROW = 20
-- The Cog counter's room left of the coins.
local COGS_ROOM = 110
local TAG_GAP = 8
local OFF_TEXT = 0.45

local ShopMenu = {}

-- Opened; a rental, good or reroll sent; one refused for lack of coins.
export type ShopEvent = "Open" | "Buy" | "Reroll" | "Refused"
export type Tab = "Offers" | "Loadout" | "Stock" | "Robux"
type Listener = (at: BasePart, event: ShopEvent) -> ()

local TABS: { Tab } = { "Offers" :: Tab, "Loadout" :: Tab, "Stock" :: Tab, "Robux" :: Tab }
-- Each tab's icon (none: the Robux glyph) and tip.
local TAB_TIPS: { [Tab]: { icon: Icons.Kind?, title: string, text: string } } = {
	Offers = { icon = "Shop", title = "Offers", text = "Rent a trap for this run, or buy a potion or kit" },
	Loadout = { icon = "Loadout", title = "Loadout", text = "Swap your weapon and traps in the build phase" },
	Stock = { icon = "Satchel", title = "Stock", text = "Goods saved between runs, to take into your tray" },
	Robux = { title = "Helpers", text = "Helpers for this run, for Robux" },
}
-- The Stock tab's tray tiles at most, and the satchel before them.
local TRAY_TILE_MAX = 64
local SATCHEL = 32
-- A tray slot is this share of the body at most (the stock's row was sized beside it); the tray's slots in the
-- block go this many a row.
local TRAY_SHARE = 0.35
local TRAY_COLUMNS = 2

local gui: ScreenGui? = nil
-- Shows tab `tab` (set by start).
local showTab: (tab: Tab) -> () = function() end
local tab: Tab = "Offers"
-- The Loadout tab's swap (LoadoutSwap), once built.
local loadoutSwap: LoadoutSwap.Swap? = nil
-- The stall marker the menu was opened at, and every stall on the map.
local stall: BasePart? = nil
-- True while the menu's own confirm box (Unlock or Rent) is up: it closes with the menu.
local asking = false
local stalls: { [BasePart]: true } = {}
local listeners: { Listener } = {}

-- True in the Build phase (the Loadout tab's swaps happen only there: not in combat, nor in the Perk phase, whose
-- threads were dealt for the loadout as it stands); else a toast says so.
local function swapTime(): boolean
	local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
	if not state or state:GetAttribute(MatchRules.ATTR.Phase) ~= "Build" then
		Ui.toast("Swap your loadout in the build phase")
		Sounds.play("PlaceDenied")
		return false
	end
	return true
end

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

-- An offer's tag rows (its price is on its picture), top to bottom: full, a rental's family (and the Setup icon)
-- over "This run" (a good's kind over where it goes); `compact`, one row of both, a rental's family as its icon.
local function tagsFor(id: string, compact: boolean): { { Tag } }
	local good = Config.GOODS[id]
	if good then
		local kind: Tag = { text = good.kind }
		local term: Tag = { text = if good.kind == "Patch" then "Whole team" else "To tray", color = COLOR.Brass }
		return if compact then { { term } } else { { kind }, { term } }
	end
	local family = Config.DEFENSES[id].family
	local familyIcon: Icons.Kind? = Icons.family(family)
	local term: Tag = { text = "This run", color = COLOR.Brass }
	if compact then
		return { { { icon = familyIcon, text = if familyIcon then "" else family }, term } }
	end
	-- A Setup form's icon beside its family (DefenseStats.setup); a compact row has no room for it.
	local top: { Tag } = { { icon = familyIcon, text = family } }
	if Config.DEFENSES[id].setup then
		table.insert(top, { icon = "Setup", text = "" })
	end
	return { top, { term } }
end

export type Offer = {
	button: TextButton,
	-- Shows trap form or good `item` (nil: bought, `name` alone) at `price` coins with `rows` of tags, the eye badge
	-- on a `preview`; faded unless `usable`.
	set: (item: string?, name: string, rows: { { Tag } }, preview: boolean, usable: boolean, price: number?) -> (),
	-- Room for `rows` rows of tags.
	layout: (rows: number) -> (),
}

-- A dark strip over an offer's picture (`picture`), under its badges; holds the name or the tags.
local function strip(picture: GuiObject, name: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = COLOR.Ink
	frame.BackgroundTransparency = STRIP_SHADE
	frame.BorderSizePixel = 0
	frame.ZIndex = 4
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = frame
	frame.Parent = picture
	return frame
end

-- An offer button in `panel`; place and size it yourself. Its picture fills it; the name runs across the
-- picture's top on a dark strip (clear of the eye badge), the tags across its bottom (clear of the price badge).
local function makeOffer(panel: Instance, name: string): Offer
	local button = Ui.button(panel, name)
	local padding = button:FindFirstChildOfClass("UIPadding")
	if padding then
		padding:Destroy()
	end
	local tile = FormTile.new(button, "Picture")
	tile.button.Active = false
	-- Clicks pass through to the offer's button (a button inside a button takes them otherwise: the offers
	-- couldn't be bought, user 2026-11-07).
	tile.button.Interactable = false
	tile.button.Position = UDim2.fromOffset(PICTURE_INSET, PICTURE_INSET)
	tile.button.Size = UDim2.new(1, -2 * PICTURE_INSET, 1, -2 * PICTURE_INSET)
	local nameStrip = strip(tile.button, "NameStrip")
	nameStrip.Position = UDim2.fromOffset(STRIP_INSET, STRIP_INSET)
	local title = LoadoutBar.caption(nameStrip, "ItemName")
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Position = UDim2.fromOffset(4, 0)
	title.Size = UDim2.new(1, -8, 1, 0)
	title.ZIndex = 4
	local fit = title:FindFirstChildOfClass("UITextSizeConstraint")
	if fit then
		fit.MaxTextSize = Ui.TEXT.Body
	end
	local tagStrip = strip(tile.button, "TagStrip")
	-- Two rows of up to two tags.
	local rowFrames: { Frame } = {}
	local tags: { { Icons.Tag } } = {}
	for row = 1, 2 do
		local frame = Instance.new("Frame")
		frame.Name = `Tags{row}`
		frame.BackgroundTransparency = 1
		frame.ZIndex = 4
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		list.Padding = UDim.new(0, TAG_GAP)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = frame
		frame.Parent = tagStrip
		rowFrames[row] = frame
		tags[row] = {}
		for column = 1, 2 do
			local tag = Icons.tag(frame, `Tag{column}`, "Small")
			tag.frame.LayoutOrder = column
			tags[row][column] = tag
		end
	end
	local function set(
		item: string?,
		nameText: string,
		rows: { { Tag } },
		preview: boolean,
		usable: boolean,
		price: number?
	)
		tile.set(item, {
			preview = preview,
			price = if price then { icon = "Coin", text = tostring(price) } else nil,
			faded = not usable,
			empty = "",
		})
		title.Text = nameText
		local faded = if usable then 0 else OFF_TEXT
		title.TextTransparency = faded
		tagStrip.Visible = #rows > 0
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
		Ui.paint(button, if usable then nil else COLOR.Off)
	end

	-- Room for `rows` rows of tags.
	local function layout(rows: number)
		nameStrip.Size = UDim2.new(1, -2 * STRIP_INSET - EYE_ROOM, 0, NAME_ROW)
		tagStrip.AnchorPoint = Vector2.new(0, 1)
		tagStrip.Position = UDim2.new(0, STRIP_INSET, 1, -STRIP_INSET)
		tagStrip.Size = UDim2.new(1, -2 * STRIP_INSET - PRICE_ROOM, 0, rows * TAG_ROW)
		for row, frame in rowFrames do
			frame.Position = UDim2.fromOffset(4, (row - 1) * TAG_ROW)
			frame.Size = UDim2.new(1, -8, 0, TAG_ROW)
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

-- True while the menu shows its Loadout tab.
function ShopMenu.loadoutOpen(): boolean
	return ShopMenu.isOpen() and tab == "Loadout"
end

function ShopMenu.close()
	if gui then
		gui.Enabled = false
	end
	stall = nil
	ShopReport.set("Shop", false)
	if asking then
		asking = false
		ConfirmBox.cancel()
	end
	CameraController.setMenuOpen("Shop", false)
end

-- Opens the menu at stall marker `at` on tab `which`, closing the loadout menu. `at` nil (C away from every
-- stall, user 2026-11-16): the Loadout tab alone, for the build phase; the other tabs need a stall.
function ShopMenu.open(at: BasePart?, which: Tab)
	if not gui then
		return
	end
	-- The tutorial keeps it shut until its shop step (a toast says so).
	local locked =
		TutorialRules.lockedText(Players.LocalPlayer:GetAttributes(), if which == "Loadout" then "Loadout" else "Shop")
	if locked and not gui.Enabled then
		Ui.toast(locked)
		return
	end
	local opening = not gui.Enabled
	stall = at
	LoadoutMenu.setOpen(false)
	gui.Enabled = true
	showTab(which)
	if opening then
		OfferBadge.report("ShopOpened")
		ShopReport.set("Shop", true)
		CameraController.setMenuOpen("Shop", true)
		emit("Open")
	end
end

-- C, the trap bar's loadout button and weapon slot: the Loadout tab, at the nearest stall in range or (none) on its
-- own; the Loadout tab from the Offers tab, or closed from the Loadout tab. With `kind` (the weapon slot: Weapons)
-- it opens on that subtab, and switches to it rather than closing when another shows.
function ShopMenu.toggleLoadout(kind: LoadoutSwap.Kind?)
	local swap = loadoutSwap
	if ShopMenu.isOpen() then
		if tab == "Loadout" and kind and swap and swap.shown() ~= kind then
			swap.showKind(kind)
		elseif tab == "Loadout" then
			ShopMenu.close()
		elseif swapTime() then
			showTab("Loadout")
			if kind and swap then
				swap.showKind(kind)
			end
		end
		return
	end
	if not swapTime() then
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
	ShopMenu.open(nearest, "Loadout")
	if kind and swap and ShopMenu.loadoutOpen() then
		swap.showKind(kind)
	end
end

-- Builds the menu, closed. Call once.
function ShopMenu.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local rentOffer = Remotes.get("RequestRentOffer")
	local discardRental = Remotes.get("RequestDiscardRental")
	local reroll = Remotes.get("RequestRerollShop")
	local buyGood = Remotes.get("RequestBuyGood")
	local sandbox = state:GetAttribute(MatchRules.ATTR.Sandbox) == true
	-- No stock in the tutorial.
	local tutorial = state:GetAttribute(TutorialRules.MATCH_ATTR) == true
	-- A Competitive run (MatchRules.kindOf) has no Robux in it: no Stock tab, Robux unlocks or Starter Pack.
	local competitive = state:GetAttribute(MatchRules.ATTR.RunKind) == "Competitive"
	-- Swaps cost nothing in the sandbox.
	local free = sandbox

	local screen = Ui.screen("ShopMenu", ORDER)
	screen.Enabled = false

	local panel = Ui.menu(screen, "Shop", "SHOP")
	Icons.menuIcon(panel, "Shop")
	Ui.scaled(panel)

	local close = Ui.closeButton(panel)
	close.Activated:Connect(ShopMenu.close)
	local tabButtons: { [Tab]: TextButton } = {}
	for index = 1, #TABS do
		local name: Tab = TABS[index]
		local robux = name == "Robux"
		-- An icon each (the Robux glyph for Robux), a fingertip square; held or hovered, its tip names it.
		local button = Ui.button(panel, `{name}Tab`, if robux then "\u{E002}" else "", "Title")
		button.Position = UDim2.fromOffset(Ui.PAD + (index - 1) * (Ui.TOUCH + Ui.GAP), Ui.TAB_Y)
		button.Size = UDim2.fromOffset(Ui.TOUCH, Ui.TOUCH)
		local tip = TAB_TIPS[name]
		if tip.icon then
			local icon = Icons.make(button, tip.icon, TAB_ICON)
			icon.Position = UDim2.fromScale(0.5, 0.5)
		end
		local shown: IconTips.Tip = { icon = tip.icon, title = tip.title, lines = { { text = tip.text } } }
		IconTips.hold(button, function()
			return shown
		end, true)
		button.Activated:Connect(function()
			if name == "Loadout" and not swapTime() then
				return
			elseif name ~= "Loadout" and not stall then
				Ui.toast("Walk to the shop stall to shop")
				Sounds.play("PlaceDenied")
				return
			end
			showTab(name)
		end)
		-- Nor in the test range, whose goods are free: a stocked one would be spent for nothing.
		button.Visible = name ~= "Stock"
			or not (tutorial or competitive or state:GetAttribute(ShopRules.ATTR.Free) == true)
		tabButtons[name] = button
	end
	local robuxTab = tabButtons["Robux" :: Tab]
	local robuxDot = Ui.dot(robuxTab)
	-- Whether the match sells helpers (set by the server as the match starts).
	local function sellsHelpers(): boolean
		return state:GetAttribute(OfferRules.ATTR.Helpers) == true
	end
	local coinsTag = Icons.tag(panel, "Coins", "Heading")
	coinsTag.frame.AnchorPoint = Vector2.new(1, 0.5)
	coinsTag.label.TextColor3 = COLOR.Coin
	local cogsTag = Icons.tag(panel, "Cogs", "Heading")
	cogsTag.frame.AnchorPoint = Vector2.new(1, 0.5)
	cogsTag.label.TextColor3 = COLOR.Brass

	local function deny(text: string)
		Ui.toast(text)
		Sounds.play("PlaceDenied")
	end
	local function short(cost: number)
		deny(`Not enough coins · need {cost}`)
		emit("Refused")
		OfferBadge.report("ShortCoins")
	end

	local offerItems: { Offer } = {}
	local swap: LoadoutSwap.Swap
	local bar: LoadoutBar.Bar
	local buyUnlock = Remotes.get("RequestBuyUnlock")
	-- Where an unlock from an offer goes: the slot the player picked, and the offer's card (the form flies from it).
	type Into = { slot: number, from: GuiObject }
	-- The trap for good, for Cogs (into `into`'s slot when given).
	local function unlockIt(id: string, cost: number, into: Into?)
		local attributes = player:GetAttributes()
		local unlocks = UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks])
		local bought = attributes[UnlockRules.ATTR.Bought] :: number? or 0
		local cogs = attributes[AccountRules.ATTR.Cogs] :: number? or 0
		-- The tutorial's shop lesson pays from its own Cogs.
		local lesson = TutorialRules.staged(attributes)[id]
		local lessonCogs = attributes[TutorialRules.ATTR.Cogs] :: number? or 0
		if
			(lesson and lessonCogs < lesson)
			or (
				not lesson
				and UnlockRules.problem(
						id,
						unlocks,
						cogs,
						bought,
						UnlockRules.dealsOf(player.UserId, attributes, workspace:GetServerTimeNow()),
						UnlockRules.keptOf(attributes)
					)
					== "TooPoor"
			)
		then
			deny(`Not enough Cogs · need {cost}`)
		else
			buyUnlock:FireServer(id, into and into.slot)
			if into then
				bar.fly(into.from, id, into.slot)
			end
			Sounds.play("ShopBuy")
			emit("Buy")
		end
	end
	-- Asks before unlocking `id` for good (`lead` before the Cog price; `rent`: the offer's other choice; `into`: the
	-- slot an offer goes in, which the player picked).
	local function askUnlock(id: string, lead: string, rent: (() -> ())?, into: Into?)
		local attributes = player:GetAttributes()
		local staged = TutorialRules.staged(attributes)[id]
		local unlocks = UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks])
		local deals = UnlockRules.dealsOf(player.UserId, attributes, workspace:GetServerTimeNow())
		local kept = UnlockRules.keptOf(attributes)
		local cost = staged
			or UnlockRules.price(id, attributes[UnlockRules.ATTR.Bought] :: number? or 0, unlocks, deals, kept)
		local slots = LoadoutRules.readSlots(attributes)
		local open = LoadoutRules.openSlots(attributes, sandbox or TestRules.cheat(player, "Slots"))
		-- The tutorial's shop lesson puts its trap in a new slot (LoadoutService.give), replacing nothing.
		local replaced = if staged then nil elseif into then into.slot else LoadoutRules.replacedSlot(slots, open)
		-- A weapon goes in hand, replacing the one held.
		local held = attributes[WeaponRules.ATTR.Weapon]
		local out = if Config.WEAPONS[id]
			then (if type(held) == "string" and held ~= id then held else nil)
			else replaced and slots[replaced]
		asking = true
		ConfirmBox.ask({
			icon = "Cog",
			title = ShopRules.displayName(id),
			text = `{lead}Unlock for good: {cost} Cogs{if staged
				then ""
				else UnlockRules.discountNote(id, unlocks, deals, kept)}`
				.. (
					if into
						then "" -- `lead` names the slot.
						elseif out then `, replacing {ShopRules.displayName(out)}`
						else ", into your loadout"
				),
			action = if rent or staged then "Unlock" else `{cost} Cogs`,
			-- The offer's Rent, or (not in the tutorial's lesson) the Robux unlock (RobuxUnlock, user 2026-11-14).
			alt = if rent
				then {
					text = "Rent",
					onPick = function()
						asking = false
						rent()
					end,
				}
				elseif staged or competitive then nil
				else {
					text = RobuxUnlock.priceText(id),
					color = Ui.COLOR.Robux,
					onPick = function()
						asking = false
						RobuxUnlock.buy(id)
					end,
				},
			onConfirm = function()
				asking = false
				unlockIt(id, cost, into)
			end,
			onCancel = function()
				asking = false
			end,
		})
	end
	-- The offer waiting for a slot (tapped, or being dragged), or nil.
	local renting: number? = nil

	-- Whether trap offer `offer` can also be unlocked for good here (the box asks: unlock or rent).
	local function unlockable(offer: string): boolean
		local attributes = player:GetAttributes()
		return attributes[ShopRules.ATTR.SellsUnlocks] == true
			and not UnlockRules.has(UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks]), offer)
	end

	-- Trap offer `index` into slot `slot`, the player's pick (user 2026-11-15: never one picked for them): rented, or
	-- where unlocks sell (and not `asked` yet) the box asks first, unlock for good or rent, naming the slot.
	local function chooseSlot(index: number, slot: number, asked: boolean?)
		renting = nil
		local attributes = player:GetAttributes()
		local offer = ShopRules.readOffers(attributes)[index]
		local slots = LoadoutRules.readSlots(attributes)
		local open = LoadoutRules.openSlots(attributes, sandbox or TestRules.cheat(player, "Slots"))
		local coins = attributes[BuildRules.ATTR.Coins] :: number? or 0
		local problem = ShopRules.rentProblem(offer, slots, slot, open, coins)
		if problem == "Sold" or not offer then
			deny("Already rented")
		elseif problem == "InLoadout" then
			deny(`{ShopRules.displayName(offer)} is already in your loadout`)
		elseif problem == "Closed" then
			deny(LoadoutRules.closedText(slot))
		elseif not asked and unlockable(offer) then
			local held = slots[slot]
			local lead = `Into slot {slot}{if held then `, replacing {ShopRules.displayName(held)}` else ""}. `
				.. `Rent for this run: {ShopRules.rentCost(offer)} coins. `
			askUnlock(offer, lead, function()
				chooseSlot(index, slot, true)
			end, { slot = slot, from = offerItems[index].button :: GuiObject })
		elseif problem == "TooPoor" then
			short(ShopRules.rentCost(offer))
		else
			rentOffer:FireServer(index, slot)
			bar.fly(offerItems[index].button, offer, slot)
			Sounds.play("ShopBuy")
			emit("Buy")
		end
	end

	-- Asks before ending the rental in slot `slot` (user 2026-11-15): the slot goes back to what it held before, or
	-- empty (LoadoutService.discard).
	local function askDiscard(slot: number, id: string)
		asking = true
		ConfirmBox.ask({
			icon = "Preview",
			title = ShopRules.displayName(id),
			text = `Free slot {slot} for this run? Placed ones stay; the rent isn't paid back`,
			action = "Discard",
			color = Ui.COLOR.Bad,
			onConfirm = function()
				asking = false
				discardRental:FireServer(slot)
				Sounds.play("UiClick")
			end,
			onCancel = function()
				asking = false
			end,
		})
	end

	-- Any slot tapped: renting into it; on the Offers tab a rented one asks to discard it; else the Loadout tab,
	-- swapping that slot.
	bar = LoadoutBar.new(panel, function(slot)
		if renting and tab == "Offers" and slot ~= LoadoutBar.WEAPON then
			chooseSlot(renting, slot)
			return
		end
		local attributes = player:GetAttributes()
		local held = LoadoutRules.readSlots(attributes)[slot]
		if tab == "Offers" and held and LoadoutRules.readRented(attributes)[slot] then
			renting = nil
			askDiscard(slot, held)
			return
		end
		renting = nil
		if tab ~= "Loadout" then
			if not swapTime() then
				return
			end
			showTab("Loadout")
		end
		swap.onSlot(slot)
	end)
	local function swapCostNow(): number
		local wave = state:GetAttribute(MatchRules.ATTR.Wave)
		return if free or TestRules.cheat(player, "Swaps")
			then 0
			else LoadoutRules.swapCost(if typeof(wave) == "number" then wave else 0)
	end
	swap = LoadoutSwap.new(panel, bar, {
		swapCost = swapCostNow,
		sandbox = sandbox,
		sellsUnlocks = function()
			return player:GetAttribute(ShopRules.ATTR.SellsUnlocks) == true
		end,
		sellsRobux = function()
			return not competitive
		end,
		-- A locked trap or weapon: unlock it for good with Cogs, where the match sells unlocks (user 2026-11-09;
		-- weapons since 0.7.10.2).
		onLocked = function(id)
			-- The tutorial's shop lesson forms always ask.
			local lesson = TutorialRules.staged(player:GetAttributes())[id] ~= nil
			local sells = player:GetAttribute(ShopRules.ATTR.SellsUnlocks) == true
				and table.find(ShopRules.UNLOCKABLE, id) ~= nil
			if lesson or sells then
				askUnlock(id, "")
			else
				deny("Unlock it in the lobby")
			end
		end,
		onDenied = function()
			Sounds.play("PlaceDenied")
		end,
		onTooPoor = function()
			emit("Refused")
			OfferBadge.report("ShortCoins")
		end,
	})
	loadoutSwap = swap
	-- The Loadout tab's subtabs go in the header after the tabs.
	swap.placeKinds(Ui.PAD + #TABS * (Ui.TOUCH + Ui.GAP) - Ui.GAP + KINDS_GAP, Ui.TAB_Y)
	-- What a swap costs, at the status line's right end on the Loadout tab.
	local swapCost = Icons.tag(panel, "SwapCost", "Body")
	swapCost.frame.AnchorPoint = Vector2.new(1, 0.5)
	-- What the bar's block shows now (`blockShows`).
	local blockShown: LoadoutBar.BlockShow = "All"

	local layout: () -> () = function() end
	-- What the block shows (user 2026-11-15): every slot on the Offers tab and Deals, the traps on Traps, the
	-- weapon on Weapons; on the Stock tab the tray's slots in place of the slots; on the Robux tab no block.
	local function blockShows(): LoadoutBar.BlockShow
		if tab == "Loadout" then
			local kind = swap.shown()
			return if kind == "Traps" then "Traps" elseif kind == "Weapons" then "Weapon" else "All"
		end
		return if tab == "Stock" then "Empty" elseif tab == "Robux" then "Hidden" else "All"
	end

	-- Why good offer `offer` can't be bought now (ShopRules.goodProblem), and its price.
	local function goodState(offer: string?): (ShopRules.GoodProblem?, number)
		local attributes = player:GetAttributes()
		local patches = state:GetAttribute(ShopRules.ATTR.Patches) :: number? or 0
		local freeShop = state:GetAttribute(ShopRules.ATTR.Free) == true
		local problem: ShopRules.GoodProblem? = ShopRules.goodProblem(
			offer,
			ShopRules.readTray(attributes),
			if freeShop then math.huge else attributes[BuildRules.ATTR.Coins] :: number? or 0,
			MatchRules.buildWave(
				state:GetAttribute(MatchRules.ATTR.Phase),
				state:GetAttribute(MatchRules.ATTR.Wave) :: number? or 0
			),
			state:GetAttribute(ShopRules.ATTR.PatchWave) :: number?,
			state:GetAttribute(MatchRules.ATTR.CoreHp) :: number? or 0,
			state:GetAttribute(MatchRules.ATTR.CoreMaxHp) :: number? or 0,
			patches
		)
		return problem, if offer then ShopRules.price(offer, patches, freeShop) else 0
	end
	-- The Stock tab's tray tiles (filled further down).
	local stockTray: { FormTile.Tile } = {}
	-- Juice: good `id`'s icon flies from `from` into the tray slot it lands in, which pulses: the Stock tab's tile
	-- while it shows, else the HUD's (UiJuice's "Tray" target), which the open shop hides: then the Stock tab's button.
	local function flyToTray(from: GuiObject, id: string)
		local good = Config.GOODS[id]
		if not good or id == "CorePatch" then
			return
		end
		local tray = ShopRules.readTray(player:GetAttributes())
		for slot = 1, Config.TRAY_SLOTS do
			if tray[slot] == nil then
				local here = stockTray[slot] and stockTray[slot].button
				local stockTab = tabButtons["Stock" :: Tab]
				local to = if here and UiJuice.shown(here)
					then here
					else UiJuice.target("Tray", slot) or (if stockTab and UiJuice.shown(stockTab)
						then stockTab
						else nil)
				if to then
					UiJuice.fly(from, to, good.icon :: Icons.Kind)
				end
				return
			end
		end
	end
	-- Buys good offer `index`: a potion or kit into the tray, the Core Patch on the Core.
	local function buyIt(index: number, offer: string)
		local problem, cost = goodState(offer)
		if problem == "Sold" then
			deny("Already bought")
		elseif problem == "TrayFull" then
			deny("Your tray is full · use something first")
		elseif problem == "Patched" then
			deny("The Core was patched this round")
		elseif problem == "FullHp" then
			deny("The Core is at full HP")
		elseif problem == "TooPoor" then
			short(cost)
		else
			buyGood:FireServer(index)
			flyToTray(offerItems[index].button :: GuiObject, offer)
			Sounds.play("ShopBuy")
			emit("Buy")
		end
	end

	-- Whether trap offer `index` may wait for a slot: still there, and the rent affordable or (where unlocks sell) the
	-- box's unlock still open; a refusal says why.
	local function canPick(index: number): boolean
		local attributes = player:GetAttributes()
		local offer = ShopRules.readOffers(attributes)[index]
		local coins = attributes[BuildRules.ATTR.Coins] :: number? or 0
		if not offer then
			deny("Already bought")
			return false
		elseif coins < ShopRules.rentCost(offer) and not unlockable(offer) then
			short(ShopRules.rentCost(offer))
			return false
		end
		return true
	end

	-- Dragging a trap offer onto a slot (user 2026-11-15; tapping it then a slot works too): the press on an offer
	-- now (which one, where it began), the ghost following the pointer and the slot under it. The last press became a
	-- drag (its offer's Activated is skipped).
	local press: InputObject? = nil
	local pressIndex = 0
	local pressStart = Vector2.zero
	local ghost: FormTile.Tile? = nil
	local dropSlot: number? = nil
	local dragged = false
	local function pointOf(input: InputObject): Vector2
		if input.UserInputType == Enum.UserInputType.Touch then
			return Vector2.new(input.Position.X, input.Position.Y)
		end
		return UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
	end
	-- `point` (screen pixels) in panel pixels.
	local function inPanel(point: Vector2): Vector2
		local scale = if panel.Size.X.Offset > 0 then panel.AbsoluteSize.X / panel.Size.X.Offset else 1
		return (point - panel.AbsolutePosition) / scale
	end
	-- A trap slot under `point` (screen pixels), or nil.
	local function trapSlotAt(point: Vector2): number?
		local slot = bar.slotAt(point)
		return if slot ~= LoadoutBar.WEAPON then slot else nil
	end
	local function endDrag()
		press, dropSlot = nil, nil
		if ghost then
			ghost.button:Destroy()
			ghost = nil
		end
	end
	local function startDrag(point: Vector2)
		local offer = ShopRules.readOffers(player:GetAttributes())[pressIndex]
		if not offer or not canPick(pressIndex) then
			press = nil
			return
		end
		IconTips.hide()
		dragged = true
		renting = pressIndex
		local from = offerItems[pressIndex].button
		-- A slot tile's size, so it doesn't hide the slots it's dropped on.
		local side = math.min(bar.iconSize(), from.Size.X.Offset, from.Size.Y.Offset)
		local made = FormTile.new(panel, "DragOffer")
		made.set(offer, { level = false, rimmed = true })
		made.button.Active = false
		made.button.Interactable = false
		made.button.AnchorPoint = Vector2.new(0.5, 0.5)
		made.button.Size = UDim2.fromOffset(side, side)
		made.button.ZIndex = 10
		local at = inPanel(point)
		made.button.Position = UDim2.fromOffset(at.X, at.Y)
		ghost = made
	end
	RunService.Heartbeat:Connect(function()
		local input = press
		if not input then
			return
		end
		if not screen.Enabled or tab ~= "Offers" or asking then
			if ghost then
				renting = nil
			end
			endDrag()
			return
		end
		local point = pointOf(input)
		if not ghost then
			local slop = if input.UserInputType == Enum.UserInputType.Touch then TOUCH_DRAG_SLOP else DRAG_SLOP
			if (point - pressStart).Magnitude > slop then
				startDrag(point)
			end
		end
		local shown = ghost
		if shown then
			local at = inPanel(point)
			shown.button.Position = UDim2.fromOffset(at.X, at.Y)
			dropSlot = trapSlotAt(point)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		local current = press
		if not current then
			return
		end
		local mouse = Enum.UserInputType.MouseButton1
		if input ~= current and not (input.UserInputType == mouse and current.UserInputType == mouse) then
			return
		end
		if ghost then
			-- Dropped on a slot: that's the pick; anywhere else drops the offer back.
			local slot = trapSlotAt(pointOf(current))
			local index = pressIndex
			endDrag()
			if slot then
				chooseSlot(index, slot)
			else
				renting = nil
			end
			return
		end
		endDrag()
	end)

	for index = 1, Config.SHOP_OFFERS do
		local item = makeOffer(panel, `Offer{index}`)
		item.button.InputBegan:Connect(function(input)
			local kind = input.UserInputType
			if kind ~= Enum.UserInputType.MouseButton1 and kind ~= Enum.UserInputType.Touch then
				return
			end
			local offer = ShopRules.readOffers(player:GetAttributes())[index]
			dragged = false
			endDrag()
			if offer and not ShopRules.isGood(offer) then
				press, pressIndex, pressStart = input, index, pointOf(input)
			end
		end)
		-- A trap offer waits for a slot tap (a second tap on it cancels); a good is bought.
		item.button.Activated:Connect(function()
			if dragged then
				dragged = false
				return
			end
			local offer = ShopRules.readOffers(player:GetAttributes())[index]
			if offer and ShopRules.isGood(offer) then
				renting = nil
				buyIt(index, offer)
			elseif renting == index then
				renting = nil
			elseif canPick(index) then
				renting = index
				Sounds.play("UiClick")
			end
		end)
		offerItems[index] = item
	end

	-- The Stock tab: the tray's slots (a satchel before them), then the stock.
	local buyStock = Remotes.get("RequestBuyStock")
	local withdraw = Remotes.get("RequestWithdrawStock")
	local deposit = Remotes.get("RequestDepositStock")
	local stockSatchel = Icons.make(panel, "Satchel", SATCHEL)
	stockSatchel.AnchorPoint = Vector2.new(0.5, 0.5)
	for slot = 1, Config.TRAY_SLOTS do
		local tile = FormTile.new(panel, `StockTray{slot}`)
		tile.button.Activated:Connect(function()
			local attributes = player:GetAttributes()
			local good = ShopRules.readTray(attributes)[slot]
			if ShopRules.readTrayStock(attributes)[slot] then
				deposit:FireServer(slot)
				Sounds.play("UiClick")
			elseif good then
				deny("Bought with coins · it stays in your tray this run")
			end
		end)
		stockTray[slot] = tile
	end
	local function stockState(id: string): (number, number, number)
		local attributes = player:GetAttributes()
		local stock = StockRules.decode(attributes[StockRules.ATTR.Stock])
		local left = StockRules.left(stock, id, ShopRules.readTrayStock(attributes))
		return left, StockRules.cogPrice(id) :: number, attributes[AccountRules.ATTR.Cogs] :: number? or 0
	end
	local stockView = StockView.new(panel, "Stock", function(id, from)
		local good = Config.GOODS[id]
		local left, price, cogs = stockState(id)
		local function buy()
			asking = false
			if cogs < price then
				deny(`Not enough Cogs · need {price}`)
			else
				buyStock:FireServer(id)
				-- Second Chance stays in the stock for the defeat screen.
				if not good.secondChance then
					flyToTray(from, id)
				end
				Sounds.play("ShopBuy")
			end
		end
		local function take()
			asking = false
			local attributes = player:GetAttributes()
			local problem = StockRules.withdrawProblem(
				id,
				StockRules.decode(attributes[StockRules.ATTR.Stock]),
				ShopRules.readTray(attributes),
				ShopRules.readTrayStock(attributes)
			)
			if problem == "TrayFull" then
				deny("Your tray is full · use something first")
			elseif problem then
				deny(`No {good.displayName} left in your stock`)
			else
				withdraw:FireServer(id)
				flyToTray(from, id)
				Sounds.play("ShopBuy")
				emit("Buy")
			end
		end
		asking = true
		-- Second Chance only buys here: it never goes in the tray.
		local trayable = left > 0 and not good.secondChance
		ConfirmBox.ask({
			icon = good.icon :: Icons.Kind,
			title = good.displayName,
			text = `{good.text}. In your stock: {left}`,
			action = if trayable then "To tray" else `{price} Cogs`,
			onConfirm = if trayable then take else buy,
			alt = if trayable then { text = `Buy · {price} Cogs`, color = COLOR.Brass, onPick = buy } else nil,
			onCancel = function()
				asking = false
			end,
		})
	end)

	-- The Robux tab's helper cards.
	local buyHelper = Remotes.get("RequestBuyHelper")
	type HelperCard = { button: TextButton, icon: Frame, name: TextLabel, price: TextLabel, dot: Frame }
	local helperCards: { [string]: HelperCard } = {}
	local function askHelper(product: string)
		local unavailable = Products.unavailable("Product", product)
		local name = Products.describe(product)
		if unavailable then
			deny(unavailable)
		elseif OfferRules.helperProblem(product, player:GetAttributes(), ShopRules.ATTR.AutoRepair) then
			deny(`{name} is on for you this run`)
		else
			local left = if product == "Overclock"
				then OfferRules.shownOverclock(state, workspace:GetServerTimeNow())
				else 0
			if left <= 0 then
				buyHelper:FireServer(product)
				Sounds.play("UiClick")
				return
			end
			-- Already running: buying adds to it, so it asks first.
			asking = true
			ConfirmBox.ask({
				icon = "Clock",
				title = name,
				text = `On for {math.ceil(left)} more seconds of combat. Buying adds {Config.OVERCLOCK.seconds} s`,
				action = `+{Config.OVERCLOCK.seconds} s · {Products.priceText("Product", product)}`,
				color = COLOR.Robux,
				onConfirm = function()
					asking = false
					buyHelper:FireServer(product)
				end,
				onCancel = function()
					asking = false
				end,
			})
		end
	end
	for _, product in OfferRules.HELPERS do
		local button = Ui.button(panel, `Helper{product}`, "")
		-- Held or hovered, it says what the product does and its price (IconTips).
		button:SetAttribute("Product", product)
		local icon = Icons.make(button, (OfferRules.HELPER_ICONS :: any)[product] :: Icons.Kind, HELPER_ICON)
		local name = Ui.label(button, "ItemName", (Products.describe(product)), "Small")
		name.Size = UDim2.new(1, -4, 0, HELPER_LINE)
		name.Position = UDim2.fromOffset(2, 0)
		local price = Ui.label(button, "Price", "", "Body")
		price.AnchorPoint = Vector2.new(0, 1)
		price.Size = UDim2.new(1, -4, 0, HELPER_LINE)
		price.Position = UDim2.new(0, 2, 1, -4)
		button.Activated:Connect(function()
			askHelper(product)
		end)
		helperCards[product] = { button = button, icon = icon, name = name, price = price, dot = Ui.dot(button) }
	end

	local rerollButton = Ui.button(panel, "Reroll")
	local dice = Icons.make(rerollButton, "Dice", DICE_MAX)
	local rerollPrice = Icons.tag(rerollButton, "Price", "Body")
	-- Hovered or held: what a reroll does and what the next one costs.
	IconTips.hold(rerollButton, function()
		if state:GetAttribute(ShopRules.ATTR.Free) == true then
			return {
				icon = "Dice",
				title = "Reroll",
				lines = {
					{ text = "The next goods in the shop" },
					{ text = "Free in the Testing Range", color = COLOR.Coin },
				},
			}
		end
		local cost = ShopRules.rerollCost(player:GetAttribute(ShopRules.ATTR.Rerolls) :: number? or 0)
		return {
			icon = "Dice",
			title = "Reroll",
			lines = {
				{ text = "New random offers in the shop" },
				{ text = `Next reroll: {cost} coins`, color = COLOR.Coin },
				{ text = `Each one costs {Config.SHOP_REROLL_STEP} more this round` },
			},
		}
	end, true)
	rerollPrice.frame.AnchorPoint = Vector2.new(0.5, 1)
	rerollPrice.frame.Position = UDim2.new(0.5, 0, 1, -2)
	rerollButton.Activated:Connect(function()
		local rerolls = player:GetAttribute(ShopRules.ATTR.Rerolls) :: number? or 0
		local cost = ShopRules.rerollCost(rerolls, state:GetAttribute(ShopRules.ATTR.Free) == true)
		local coins = player:GetAttribute(BuildRules.ATTR.Coins) :: number? or 0
		if coins < cost then
			short(cost)
		else
			-- The offer picked for renting is about to be another one.
			renting = nil
			reroll:FireServer()
			emit("Reroll")
		end
	end)
	showTab = function(which: Tab)
		swap.reset()
		renting = nil
		tab = which
		for name, button in tabButtons do
			Ui.select(button, name == which)
		end
		local offers = which == "Offers"
		for _, item in offerItems do
			item.button.Visible = offers
		end
		rerollButton.Visible = offers
		for _, card in helperCards do
			card.button.Visible = which == "Robux"
		end
		local stock = which == "Stock"
		stockView.frame.Visible = stock
		stockSatchel.Visible = stock
		for _, tile in stockTray do
			tile.button.Visible = stock
		end
		layout()
		swap.setVisible(which == "Loadout")
		if which == "Loadout" then
			swap.opened()
		end
	end

	-- Lays the menu out `size` panel pixels big: the header row (tabs, the Loadout tab's subtabs, counters, X), the
	-- loadout bar as a block on the left under it, and right of the block the status line over the tab's body.
	local size = Vector2.new(736, 268)
	-- Offers too short for more than one line under the name.
	local compact = false
	layout = function()
		local width = size.X
		coinsTag.frame.Position = UDim2.fromOffset(width - Ui.PAD - Ui.TOUCH - Ui.GAP, Ui.TAB_Y + Ui.TOUCH / 2)
		cogsTag.frame.Position =
			UDim2.fromOffset(width - Ui.PAD - Ui.TOUCH - Ui.GAP - COGS_ROOM, Ui.TAB_Y + Ui.TOUCH / 2)
		local top = Ui.TAB_HEADER
		blockShown = blockShows()
		-- The block centred in the room under the header; its middle is the line the tab's body centres on too.
		local room = size.Y - Ui.PAD - top
		local blockWidth, blockHeight = bar.layoutBlock(Ui.PAD, top, room, blockShown)
		local blockY = top + math.floor((room - blockHeight) / 2)
		if blockY ~= top then
			bar.layoutBlock(Ui.PAD, blockY, room, blockShown)
		end
		local centre = top + room / 2
		-- The tab's body: right of the block (the whole width without one), under the status line (the swap cost at
		-- its right end).
		local left = if blockWidth > 0 then Ui.PAD + blockWidth + COLUMN_SPACER else Ui.PAD
		local right = width - Ui.PAD
		local loadout = tab == "Loadout"
		swapCost.frame.Visible = loadout
		swapCost.frame.Position = UDim2.fromOffset(right, top + LoadoutBar.SLIM_STATUS / 2)
		local y0 = top + LoadoutBar.SLIM_STATUS + 4
		local body = size.Y - Ui.PAD - y0
		-- The grid's scroller keeps PAD inside its edges: it reaches back over the spacer.
		swap.place(left - Ui.PAD, y0, right - left + Ui.PAD, body)
		-- Offers in a row centred level with the block (under the status line), then the reroll, a gap apart (user
		-- 2026-11-15).
		local offerHeight = math.min(OFFER_MAX, body)
		local y = math.max(y0, math.floor(centre - offerHeight / 2))
		compact = offerHeight < COMPACT_BELOW
		local x = right - REROLL_WIDTH
		-- The offers end a gap and a spacer before the reroll column.
		local offerWidth = (x - COLUMN_SPACER - left - (Config.SHOP_OFFERS - 1) * Ui.GAP) / Config.SHOP_OFFERS
		for index, item in offerItems do
			item.button.Position = UDim2.fromOffset(left + (index - 1) * (offerWidth + Ui.GAP), y)
			item.button.Size = UDim2.fromOffset(offerWidth, offerHeight)
			item.layout(if compact then 1 else 2)
		end
		-- Stock: the satchel over the tray's slots, TRAY_COLUMNS a row, in the middle of the block; the stock right
		-- of it at the size it had under the tray (user 2026-11-15: a good size).
		local traySize = math.floor(math.min(TRAY_TILE_MAX, body * TRAY_SHARE))
		local trayRows = math.ceil(Config.TRAY_SLOTS / TRAY_COLUMNS)
		local trayWidth = TRAY_COLUMNS * traySize + (TRAY_COLUMNS - 1) * Ui.GAP
		local trayHeight = SATCHEL + Ui.GAP + trayRows * traySize + (trayRows - 1) * Ui.GAP
		local trayX = Ui.PAD + (blockWidth - trayWidth) / 2
		local trayY = blockY + (blockHeight - trayHeight) / 2
		stockSatchel.Position = UDim2.fromOffset(Ui.PAD + blockWidth / 2, trayY + SATCHEL / 2)
		for slot, tile in stockTray do
			local column, row = (slot - 1) % TRAY_COLUMNS, (slot - 1) // TRAY_COLUMNS
			tile.button.Position = UDim2.fromOffset(
				trayX + column * (traySize + Ui.GAP),
				trayY + SATCHEL + Ui.GAP + row * (traySize + Ui.GAP)
			)
			tile.button.Size = UDim2.fromOffset(traySize, traySize)
		end
		local stockHeight = body - traySize - Ui.GAP
		local stockUsed = stockView.place(left, y0, right - left, stockHeight)
		local stockY = math.max(y0, math.floor(centre - stockUsed / 2))
		stockView.frame.Position = UDim2.fromOffset(left, stockY)
		-- The status line sits just over the tab's content (user 2026-11-15); over the Loadout tab's grid, which
		-- fills the body, that's the body's top.
		local contentY = if tab == "Stock" then stockY elseif loadout then y0 else y
		bar.placeStatus(
			left,
			contentY - LoadoutBar.SLIM_STATUS - 4,
			right - left - (if loadout then COST_ROOM else 0),
			true
		)
		-- Robux: the helpers in a row, each its icon over its name, the price along the bottom.
		local helperIcon = math.max(math.min(HELPER_ICON, offerHeight - 2 * HELPER_LINE - 12), 16)
		local helperWidth = (right - left - (#OfferRules.HELPERS - 1) * Ui.GAP) / #OfferRules.HELPERS
		for index, product in OfferRules.HELPERS do
			local card = helperCards[product]
			card.button.Position = UDim2.fromOffset(left + (index - 1) * (helperWidth + Ui.GAP), y)
			card.button.Size = UDim2.fromOffset(helperWidth, offerHeight)
			local textTop = math.floor((offerHeight - HELPER_LINE - 4 - helperIcon - HELPER_LINE) / 2)
			card.icon.Size = UDim2.fromOffset(helperIcon, helperIcon)
			card.icon.Position = UDim2.new(0.5, 0, 0, textTop + helperIcon / 2)
			card.name.Position = UDim2.fromOffset(2, textTop + helperIcon)
		end
		-- A button, shorter than the offers (user 2026-11-15: it stands out from them), level with their middle.
		local rerollHeight = math.min(REROLL_HEIGHT, offerHeight)
		local iconSize = math.min(DICE_MAX, rerollHeight - REROLL_LINE - 8)
		rerollButton.Position = UDim2.fromOffset(x, y + math.floor((offerHeight - rerollHeight) / 2))
		rerollButton.Size = UDim2.fromOffset(REROLL_WIDTH, rerollHeight)
		dice.Size = UDim2.fromOffset(iconSize, iconSize)
		-- Centred in the button, but kept above the price line.
		local middle = math.min(rerollHeight / 2, rerollHeight - REROLL_LINE - 4 - iconSize / 2)
		dice.Position = UDim2.new(0.5, 0, 0, middle)
	end
	-- Only as tall as the block (at its biggest) or the status line over the tallest offers.
	local _, blockMost = bar.layoutBlock(Ui.PAD, Ui.TAB_HEADER, BLOCK_ROOM, "All")
	local tallest = math.max(blockMost, LoadoutBar.SLIM_STATUS + 4 + OFFER_MAX)
	Ui.fullScreen(panel, function(fill)
		size = fill
		layout()
	end, Vector2.new(WIDE, Ui.TAB_HEADER + tallest + Ui.PAD))
	Ui.onLayout(layout)
	showTab("Offers")

	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen

	RunService.Heartbeat:Connect(function()
		if not screen.Enabled then
			swap.reset()
			renting = nil
			return
		end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local phase = state:GetAttribute(MatchRules.ATTR.Phase)
		-- Opened away from a stall (C), it lasts the build phase.
		local near = if stall
			then root ~= nil and root:IsA("BasePart") and (root.Position - stall.Position).Magnitude <= Config.SHOP_RANGE
			else phase == "Build"
		local alive = humanoid ~= nil and humanoid.Health > 0
		local shopping = MatchRules.isShopTime(phase) and player:GetAttribute(MatchRules.ATTR.InMatch) == true
		if not near or not alive or not shopping or LoadoutMenu.isOpen() then
			ShopMenu.close()
			return
		end
		-- Swaps are build-phase only: a wave starting (or its thread pick) moves the Loadout tab to the Offers.
		if tab == "Loadout" and phase ~= "Build" then
			showTab("Offers")
			Ui.toast("Swap your loadout in the build phase")
		end
		local helpers = sellsHelpers()
		robuxTab.Visible = helpers
		robuxDot.Visible = helpers and OfferBadge.showing() ~= nil
		if tab == "Robux" and not helpers then
			showTab("Offers")
		end

		local attributes = player:GetAttributes()
		local coins = attributes[BuildRules.ATTR.Coins] :: number? or 0
		coinsTag.set("Coin", tostring(coins))
		local cogs = attributes[TutorialRules.ATTR.Cogs] or attributes[AccountRules.ATTR.Cogs]
		cogsTag.frame.Visible = typeof(cogs) == "number"
		if typeof(cogs) == "number" then
			cogsTag.set("Cog", tostring(cogs))
		end
		if tab == "Loadout" then
			-- The status line says what to do, the swap's cost at its end.
			local swapState = swap.update()
			local cost = swapCostNow()
			swapCost.set("Swap", if cost == 0 then "Free" else tostring(cost))
			swapCost.label.TextColor3 = if cost == 0 then COLOR.Good else COLOR.Coin
			swapState.status = swap.hint()
			swapState.rented = LoadoutRules.readRented(attributes)
			-- A tap on a slot or a subtab changes what the block shows.
			if blockShows() ~= blockShown then
				layout()
			end
			bar.update(swapState)
			return
		end
		if tab == "Robux" then
			local overclock = OfferRules.shownOverclock(state, workspace:GetServerTimeNow())
			for product, card in helperCards do
				local on = OfferRules.helperProblem(product, attributes, ShopRules.ATTR.AutoRepair) ~= nil
				local glowing = OfferBadge.highlights(product)
				card.dot.Visible = glowing
				Ui.highlight(card.button, glowing)
				Ui.paint(card.button, if on then COLOR.Off else nil)
				if on then
					card.price.Text = "On"
					card.price.TextColor3 = COLOR.Good
				elseif product == "Overclock" and overclock > 0 then
					card.price.Text = `On · {math.ceil(overclock)} s`
					card.price.TextColor3 = COLOR.Good
				else
					card.price.Text = Products.priceText("Product", product)
					card.price.TextColor3 = COLOR.Cream
				end
			end
			bar.update({
				weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon]),
				slots = LoadoutRules.readSlots(attributes),
				status = "Helpers for this run, for Robux · hold one to see what it does",
				warn = false,
			})
			return
		end
		if tab == "Stock" then
			local stock = StockRules.decode(attributes[StockRules.ATTR.Stock])
			local stocked = ShopRules.readTrayStock(attributes)
			local tray = ShopRules.readTray(attributes)
			local counts = {}
			for _, id in StockRules.STOCKABLE do
				counts[id] = StockRules.left(stock, id, stocked)
			end
			local myCogs = attributes[AccountRules.ATTR.Cogs] :: number? or 0
			stockView.update(counts, function(id)
				return counts[id] == 0 and myCogs < (StockRules.cogPrice(id) or 0)
			end)
			-- Their keys only with a keyboard, as on the build bar.
			local keys = Ui.key("7") ~= ""
			for slot, tile in stockTray do
				tile.set(tray[slot], {
					key = if keys then tostring((Config.LOADOUT_SLOTS + slot) % 10) else nil,
					rimmed = stocked[slot] ~= nil,
					faded = tray[slot] ~= nil and stocked[slot] == nil,
					level = false,
					empty = "",
				})
			end
			bar.update({
				weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon]),
				slots = LoadoutRules.readSlots(attributes),
				status = "Take goods from your stock into your tray · they leave it only when used",
				warn = false,
			})
			return
		end

		local weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon])
		local slots = LoadoutRules.readSlots(attributes)
		local offers = ShopRules.readOffers(attributes)
		local unlocks = UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks])
		local open = LoadoutRules.openSlots(attributes, sandbox or TestRules.cheat(player, "Slots"))
		if renting and not offers[renting] then
			renting = nil
		end

		for index, item in offerItems do
			local offer = offers[index]
			if not offer then
				item.set(nil, "Bought", {}, false, false)
				continue
			end
			local good = ShopRules.isGood(offer)
			local usable, price
			if good then
				local problem, cost = goodState(offer)
				usable, price = problem == nil and renting == nil, cost
			else
				price = ShopRules.rentCost(offer)
				usable = coins >= price and (renting == nil or renting == index)
			end
			item.set(
				offer,
				ShopRules.displayName(offer),
				tagsFor(offer, compact),
				not good and not UnlockRules.has(unlocks, offer),
				usable,
				price
			)
			Ui.highlight(item.button, renting == index)
		end

		local closed: { [number]: boolean } = {}
		local wiggle: { [number]: boolean } = {}
		for index = 1, Config.LOADOUT_SLOTS do
			closed[index] = index > open
			wiggle[index] = renting ~= nil and index <= open
		end
		local pick = renting and offers[renting]
		local rented = LoadoutRules.readRented(attributes)
		bar.update({
			weapon = weapon,
			slots = slots,
			picked = if ghost then dropSlot else nil,
			status = if pick and ghost
				then `Drop {ShopRules.displayName(pick)} on a slot · it stays there this run`
				elseif pick then `Tap a slot for {ShopRules.displayName(pick)} · it stays there this run`
				elseif next(rented) then "Rent a trap or buy a potion or kit · tap a rented slot to discard it"
				else "Rent a trap for this run, or buy a potion or kit for your tray",
			warn = false,
			wiggle = wiggle,
			closed = closed,
			rented = rented,
		})

		local cost = ShopRules.rerollCost(
			attributes[ShopRules.ATTR.Rerolls] :: number? or 0,
			state:GetAttribute(ShopRules.ATTR.Free) == true
		)
		rerollPrice.set("Coin", tostring(cost))
		rerollPrice.label.TextColor3 = COLOR.Coin
		local canReroll = coins >= cost
		Ui.paint(rerollButton, if canReroll then COLOR.Blue else COLOR.Off, canReroll)
	end)
end

return ShopMenu
