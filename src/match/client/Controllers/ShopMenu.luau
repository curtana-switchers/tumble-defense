--!strict
-- The shop menu (phone-first), over the HUD (Ui.fullScreen) at the loadout menu's size, opened at a shop stall: its prompt
-- (Components/ShopStall) opens the Offers tab, C or the trap bar's weapon slot (BuildController, `toggleLoadout`)
-- the Loadout tab, and only near a stall (`addStall`, Config.SHOP_RANGE) in the build phase. The header holds the
-- two tabs, the player's coins and the X; the loadout bar (LoadoutBar) runs along the bottom. On the Offers tab the
-- row over the bar holds the status pill and, at its right, the Tray: its spots (bought traps waiting to be placed,
-- their tier top right) after a "Tray" label (user 2026-11-07).
-- Offers: this build phase's one-time traps (ShopRules.readOffers): each card is the form's picture (FormTile, its
-- price in a corner, an eye badge on a Preview: a form not unlocked, try it this run) with its name on a dark strip
-- across its top and rows of icon tags (Codex) across its bottom: its family and tier; short offers (a phone) one
-- row of both. Then the
-- Core Patch (the Core icon over its price: once a build phase for the team, ShopRules.patchProblem;
-- RequestCorePatch) and the reroll button (a die over its coin price, rising each time: ShopRules.rerollCost;
-- RequestRerollShop). Tapping an offer buys it into the tray (RequestBuyOffer; the trap bar shows the tray,
-- BuildController); a full tray refuses. Tapping a Preview (where the match sells unlocks) asks first (ConfirmBox):
-- buy it once, or unlock it for good with Cogs into the loadout (RequestBuyUnlock); the header shows the Cogs.
-- Loadout: swaps the weapon and traps (LoadoutSwap: Traps and Weapons subtabs, details on hover or tap, drag onto a
-- slot or tap a slot then a form) for LoadoutRules.swapCost coins; tapping a locked trap asks to unlock it for good
-- with Cogs (same confirm, RequestBuyUnlock; elsewhere a toast sends to the lobby), the cost on the bar's status pill; tapping a
-- slot of the bar on the Offers tab goes there with that slot picked.
-- Refusals show a toast (Ui.toast) with the reason. It frees the cursor (CameraController.setMenuOpen) and closes
-- on its X, C on the Loadout tab, when the build phase ends, the player walks Config.SHOP_RANGE studs from the
-- stall or dies, or the loadout menu (the sandbox's) opens. While it's open there's no placing (BuildController
-- puts the picked defense away) and no attacking (WeaponController). The server checks everything again.
-- Listeners (onEvent) hear what happens at the menu, for the stall's shopkeeper.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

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
local OfferCard = require(script.Parent.OfferCard)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local TestRules = require(ReplicatedStorage.Shared.TestRules)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local COLOR = Ui.COLOR
-- Over the top right bar (its buttons would sit on the X) and the offer card's screen under it.
local ORDER = 7
local TAB_WIDTH = 120
local REROLL_WIDTH = 96
-- The die on the reroll button at most, and the price line under it.
local DICE_MAX = 36
local REROLL_LINE = 22
-- Extra room between the offers and the Core Patch and reroll columns.
local COLUMN_SPACER = 12
-- Offer buttons are this tall at most (they share the room left between the header and the bar).
local OFFER_MAX = 130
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
-- The tray's pictures (only shown, so smaller than a touch target) and its label's width.
local TRAY_TILE = 40
local TRAY_LABEL = 46
local TAG_ROW = 20
-- The Cog counter's room left of the coins.
local COGS_ROOM = 110
local TAG_GAP = 8
local OFF_TEXT = 0.45

local ShopMenu = {}

-- Opened; a buy, reroll or Core Patch sent; one refused for lack of coins.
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

-- An offer's tag rows (its price is on its picture), top to bottom: full, its family over its tier; `compact`,
-- one row: the family icon and the tier.
local function tagsFor(item: ShopRules.Item, compact: boolean): { { Tag } }
	local family = Config.DEFENSES[item.id].family
	local familyIcon: Icons.Kind? = Icons.family(family)
	local tier: Tag = { icon = "Tier", text = `{item.tier}/{UpgradeRules.MAX_TIER}`, color = COLOR.Brass }
	if compact then
		return { { { icon = familyIcon, text = if familyIcon then "" else family }, tier } }
	end
	return { { { icon = familyIcon, text = family } }, { tier } }
end

export type Offer = {
	button: TextButton,
	-- Shows `item` (nil: bought, `name` alone) with `rows` of tags, the eye badge on a `preview`; faded unless
	-- `usable`.
	set: (item: ShopRules.Item?, name: string, rows: { { Tag } }, preview: boolean, usable: boolean) -> (),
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
	local function set(item: ShopRules.Item?, nameText: string, rows: { { Tag } }, preview: boolean, usable: boolean)
		local price = if item then ShopRules.price(item.id, item.tier) else nil
		tile.set(if item then item.id else nil, {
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
	local corePatch = Remotes.get("RequestCorePatch")
	local sandbox = state:GetAttribute(MatchRules.ATTR.Sandbox) == true
	-- Swaps cost nothing in the sandbox and in training.
	local free = sandbox or state:GetAttribute(MatchRules.ATTR.Training) == true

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
		button.Position = UDim2.fromOffset(Ui.PAD + (index - 1) * (TAB_WIDTH + Ui.GAP), Ui.TAB_Y)
		button.Size = UDim2.fromOffset(TAB_WIDTH, Ui.TOUCH)
		button.Activated:Connect(function()
			showTab(name)
		end)
		tabButtons[name] = button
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
		OfferCard.report("ShortCoins")
	end

	local offerItems: { Offer } = {}
	local buyUnlock = Remotes.get("RequestBuyUnlock")
	-- The trap for good, for Cogs.
	local function unlockIt(id: string, cost: number)
		local attributes = player:GetAttributes()
		local unlocks = UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks])
		local bought = attributes[UnlockRules.ATTR.Bought] :: number? or 0
		local cogs = attributes[AccountRules.ATTR.Cogs] :: number? or 0
		if UnlockRules.problem(id, unlocks, cogs, bought) == "TooPoor" then
			deny(`Not enough Cogs · need {cost}`)
		else
			buyUnlock:FireServer(id)
			Sounds.play("ShopBuy")
			emit("Buy")
		end
	end
	-- Asks before unlocking `id` for good (`lead` before the Cog price; `buyOnce`: the offer's other choice).
	local function askUnlock(id: string, lead: string, buyOnce: (() -> ())?)
		local attributes = player:GetAttributes()
		local cost = UnlockRules.price(id, attributes[UnlockRules.ATTR.Bought] :: number? or 0)
		local slots = LoadoutRules.readSlots(attributes)
		local open = LoadoutRules.openSlots(attributes, sandbox or TestRules.cheating(player))
		local replaced = LoadoutRules.replacedSlot(slots, open)
		local out = replaced and slots[replaced]
		ConfirmBox.ask({
			icon = "Cog",
			title = ShopRules.displayName(id),
			text = `{lead}Unlock for good: {cost} Cogs, `
				.. (if out then `replacing {ShopRules.displayName(out)}` else "into your loadout"),
			action = "Unlock",
			alt = if buyOnce then { text = "Buy once", onPick = buyOnce } else nil,
			onConfirm = function()
				unlockIt(id, cost)
			end,
		})
	end
	local swap: LoadoutSwap.Swap
	local bar: LoadoutBar.Bar

	-- Any slot tapped: the Loadout tab, swapping that slot.
	bar = LoadoutBar.new(panel, function(slot)
		if tab ~= "Loadout" then
			showTab("Loadout")
		end
		swap.onSlot(slot)
	end)
	swap = LoadoutSwap.new(panel, bar, {
		swapCost = function()
			local wave = state:GetAttribute(MatchRules.ATTR.Wave)
			return if free or TestRules.cheating(player)
				then 0
				else LoadoutRules.swapCost(if typeof(wave) == "number" then wave else 0)
		end,
		sandbox = sandbox,
		-- A locked trap: unlock it for good with Cogs, where the match sells unlocks (user 2026-11-09).
		onLocked = function(id)
			if player:GetAttribute(ShopRules.ATTR.SellsUnlocks) ~= true or not table.find(ShopRules.UNLOCKABLE, id) then
				deny("Unlock it in the lobby")
			else
				askUnlock(id, "")
			end
		end,
		onDenied = function()
			Sounds.play("PlaceDenied")
		end,
		onTooPoor = function()
			emit("Refused")
			OfferCard.report("ShortCoins")
		end,
	})

	-- The tray: its label and a picture per spot, over the bar's right end (Offers tab).
	local trayLabel = Ui.label(panel, "TrayLabel", "Tray", "Body")
	trayLabel.TextXAlignment = Enum.TextXAlignment.Right
	local trayTiles: { FormTile.Tile } = {}
	for spot = 1, Config.SHOP_TRAY do
		local tile = FormTile.new(panel, `Tray{spot}`)
		tile.button.Size = UDim2.fromOffset(TRAY_TILE, TRAY_TILE)
		trayTiles[spot] = tile
	end
	local trayWidth = TRAY_LABEL + Ui.GAP + Config.SHOP_TRAY * (TRAY_TILE + Ui.GAP) - Ui.GAP
	local layout: () -> () = function() end

	for index = 1, Config.SHOP_OFFERS do
		local item = makeOffer(panel, `Offer{index}`)
		-- One placement into the tray, for coins.
		local function buyOnce()
			local attributes = player:GetAttributes()
			local offer = ShopRules.readOffers(attributes)[index]
			local coins = attributes[BuildRules.ATTR.Coins] :: number? or 0
			local problem = ShopRules.buyProblem(offer, ShopRules.readTray(attributes), coins)
			if problem == "Sold" or not offer then
				deny("Already bought")
			elseif problem == "TrayFull" then
				deny("Tray full · place a bought trap first")
			elseif problem == "TooPoor" then
				short(ShopRules.price(offer.id, offer.tier))
			else
				buyOffer:FireServer(index)
				Sounds.play("ShopBuy")
				emit("Buy")
			end
		end
		item.button.Activated:Connect(function()
			local attributes = player:GetAttributes()
			local offer = ShopRules.readOffers(attributes)[index]
			local unlocks = UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks])
			if not offer or attributes[ShopRules.ATTR.SellsUnlocks] ~= true or UnlockRules.has(unlocks, offer.id) then
				buyOnce()
				return
			end
			askUnlock(offer.id, `Buy once: {ShopRules.price(offer.id, offer.tier)} coins. `, buyOnce)
		end)
		offerItems[index] = item
	end

	-- The Core Patch: the Core icon over its price.
	local patchButton = Ui.button(panel, "CorePatch")
	local patchIcon = Icons.make(patchButton, "Core", DICE_MAX)
	local patchPrice = Icons.tag(patchButton, "Price", "Body")
	patchPrice.frame.AnchorPoint = Vector2.new(0.5, 1)
	patchPrice.frame.Position = UDim2.new(0.5, 0, 1, -2)
	local function patchState(): (ShopRules.PatchProblem?, number)
		local patches = state:GetAttribute(ShopRules.ATTR.Patches) :: number? or 0
		local wave = state:GetAttribute(MatchRules.ATTR.Wave) :: number? or 0
		local problem: ShopRules.PatchProblem? = ShopRules.patchProblem(
			wave,
			state:GetAttribute(ShopRules.ATTR.PatchWave) :: number?,
			state:GetAttribute(MatchRules.ATTR.CoreHp) :: number? or 0,
			state:GetAttribute(MatchRules.ATTR.CoreMaxHp) :: number? or 0,
			player:GetAttribute(BuildRules.ATTR.Coins) :: number? or 0,
			patches
		)
		return problem, ShopRules.patchCost(patches)
	end
	IconTips.hold(patchButton, function()
		local problem, cost = patchState()
		return {
			icon = "Core",
			title = "Core Patch",
			lines = {
				{ text = `Restores {Config.CORE_PATCH.hp} Core HP` },
				{ text = `{cost} coins · {Config.CORE_PATCH.step} more each one this run`, color = COLOR.Coin },
				{
					text = if problem == "Patched"
						then "Already patched this build phase"
						else "Once a build phase, for the whole team",
				},
			},
		}
	end, true)
	patchButton.Activated:Connect(function()
		local problem, cost = patchState()
		if problem == "Patched" then
			deny("The Core was patched this build phase")
		elseif problem == "FullHp" then
			deny("The Core is at full HP")
		elseif problem == "TooPoor" then
			short(cost)
		else
			corePatch:FireServer()
			Sounds.play("ShopBuy")
			emit("Buy")
		end
	end)

	local rerollButton = Ui.button(panel, "Reroll")
	local dice = Icons.make(rerollButton, "Dice", DICE_MAX)
	local rerollPrice = Icons.tag(rerollButton, "Price", "Body")
	-- Hovered or held: what a reroll does and what the next one costs.
	IconTips.hold(rerollButton, function()
		local cost = ShopRules.rerollCost(player:GetAttribute(ShopRules.ATTR.Rerolls) :: number? or 0)
		return {
			icon = "Dice",
			title = "Reroll",
			lines = {
				{ text = "New random offers in the shop" },
				{ text = `Next reroll: {cost} coins`, color = COLOR.Coin },
				{ text = `Each one costs {Config.SHOP_REROLL_STEP} more this build phase` },
			},
		}
	end, true)
	rerollPrice.frame.AnchorPoint = Vector2.new(0.5, 1)
	rerollPrice.frame.Position = UDim2.new(0.5, 0, 1, -2)
	rerollButton.Activated:Connect(function()
		local rerolls = player:GetAttribute(ShopRules.ATTR.Rerolls) :: number? or 0
		local cost = ShopRules.rerollCost(rerolls)
		local coins = player:GetAttribute(BuildRules.ATTR.Coins) :: number? or 0
		if coins < cost then
			short(cost)
		else
			reroll:FireServer()
			emit("Reroll")
		end
	end)
	showTab = function(which: Tab)
		swap.reset()
		tab = which
		for name, button in tabButtons do
			Ui.paint(button, if name == which then COLOR.Blue else nil)
			Ui.highlight(button, name == which)
		end
		local offers = which == "Offers"
		for _, item in offerItems do
			item.button.Visible = offers
		end
		rerollButton.Visible = offers
		patchButton.Visible = offers
		trayLabel.Visible = offers
		for _, tile in trayTiles do
			tile.button.Visible = offers
		end
		layout()
		swap.setVisible(not offers)
		if not offers then
			swap.opened()
		end
	end

	-- Lays the menu out `size` panel pixels big: the header row, the bar along the bottom and the tab's body
	-- between them.
	local size = Vector2.new(736, 276)
	-- Offers too short for more than one line under the name.
	local compact = false
	layout = function()
		local width = size.X
		coinsTag.frame.Position = UDim2.fromOffset(width - Ui.PAD - Ui.TOUCH - Ui.GAP, Ui.TAB_Y + Ui.TOUCH / 2)
		cogsTag.frame.Position =
			UDim2.fromOffset(width - Ui.PAD - Ui.TOUCH - Ui.GAP - COGS_ROOM, Ui.TAB_Y + Ui.TOUCH / 2)
		local top = Ui.TAB_HEADER
		-- The Offers tab's status row makes room for the tray at its right.
		local offersTab = tab == "Offers"
		local room = if offersTab then trayWidth + Ui.GAP else nil
		local row = if offersTab then TRAY_TILE else nil
		local barHeight = bar.layout(width, 0, false, room, row)
		local barY = size.Y - Ui.PAD - barHeight
		bar.layout(width, barY, false, room, row)
		local trayX = width - Ui.PAD - trayWidth
		trayLabel.Position = UDim2.fromOffset(trayX, barY)
		trayLabel.Size = UDim2.fromOffset(TRAY_LABEL, TRAY_TILE)
		for spot, tile in trayTiles do
			tile.button.Position =
				UDim2.fromOffset(trayX + TRAY_LABEL + Ui.GAP + (spot - 1) * (TRAY_TILE + Ui.GAP), barY)
		end
		local body = barY - Ui.GAP - top
		swap.place(0, top, width, body)
		-- Offers in a row, then the reroll, a gap apart.
		local offerHeight = math.min(OFFER_MAX, body)
		local y = top + math.floor((body - offerHeight) / 2)
		compact = offerHeight < COMPACT_BELOW
		local x = width - Ui.PAD - 2 * REROLL_WIDTH - Ui.GAP
		-- placeInRow insets by PAD: the offers end a gap and a spacer before the columns (Core Patch, reroll).
		local offersWidth = x - Ui.GAP - COLUMN_SPACER + Ui.PAD
		for index, item in offerItems do
			Ui.placeInRow(item.button, offersWidth, index, Config.SHOP_OFFERS, y, offerHeight)
			item.layout(if compact then 1 else 2)
		end
		local iconSize = math.min(DICE_MAX, offerHeight - REROLL_LINE - 8)
		local function column(button: GuiObject, picture: GuiObject, index: number)
			button.Position = UDim2.fromOffset(x + (index - 1) * (REROLL_WIDTH + Ui.GAP), y)
			button.Size = UDim2.fromOffset(REROLL_WIDTH, offerHeight)
			picture.Size = UDim2.fromOffset(iconSize, iconSize)
			-- Centred in the button, but kept above the price line.
			local middle = math.min(offerHeight / 2, offerHeight - REROLL_LINE - 4 - iconSize / 2)
			picture.Position = UDim2.new(0.5, 0, 0, middle)
		end
		column(patchButton, patchIcon, 1)
		column(rerollButton, dice, 2)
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
		local cogs = attributes[AccountRules.ATTR.Cogs]
		cogsTag.frame.Visible = typeof(cogs) == "number"
		if typeof(cogs) == "number" then
			cogsTag.set("Cog", tostring(cogs))
		end
		local tray = ShopRules.readTray(attributes)
		for spot, tile in trayTiles do
			local item = tray[spot]
			tile.set(if item then item.id else nil, {
				key = if Ui.touchOnly() then nil else tostring(Config.LOADOUT_SLOTS + spot),
				mark = if item and item.tier > 0 then `T{item.tier}` else nil,
				faded = item == nil,
				level = false,
				empty = "",
			})
		end
		if tab == "Loadout" then
			bar.update(swap.update())
			return
		end

		local weapon = WeaponRules.toWeapon(attributes[WeaponRules.ATTR.Weapon])
		local slots = LoadoutRules.readSlots(attributes)
		local offers = ShopRules.readOffers(attributes)
		local unlocks = UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks])
		local open = LoadoutRules.openSlots(attributes, sandbox or TestRules.cheating(player))
		local full = ShopRules.freeSpot(tray) == nil

		for index, item in offerItems do
			local offer = offers[index]
			if not offer then
				item.set(nil, "Bought", {}, false, false)
				continue
			end
			item.set(
				offer,
				ShopRules.displayName(offer.id),
				tagsFor(offer, compact),
				not UnlockRules.has(unlocks, offer.id),
				ShopRules.buyProblem(offer, tray, coins) == nil
			)
		end

		local closed: { [number]: boolean } = {}
		for index = 1, Config.LOADOUT_SLOTS do
			closed[index] = index > open
		end
		bar.update({
			weapon = weapon,
			slots = slots,
			status = if full
				then "Tray full · place a bought trap first"
				else "One-time traps: each places once · bought ones wait in your Tray",
			warn = full,
			closed = closed,
		})

		local patchProblem, patchCost = patchState()
		patchPrice.set("Coin", tostring(patchCost))
		patchPrice.label.TextColor3 = COLOR.Coin
		Ui.paint(patchButton, if patchProblem then COLOR.Off else COLOR.Good, patchProblem == nil)

		local cost = ShopRules.rerollCost(attributes[ShopRules.ATTR.Rerolls] :: number? or 0)
		rerollPrice.set("Coin", tostring(cost))
		rerollPrice.label.TextColor3 = COLOR.Coin
		local canReroll = coins >= cost
		Ui.paint(rerollButton, if canReroll then COLOR.Blue else COLOR.Off, canReroll)
	end)
end

return ShopMenu
