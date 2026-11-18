--!strict
-- Lobby: the Shop (phone-first, 0.4.17.0), its tabs in the header row left of the X. Themes: each cosmetic theme
-- (CosmeticRules.THEMES, after a status, its icon by its name) as a row of its products (Config.THEME_PRODUCTS:
-- Bundle, Confetti, Core, Weapon Skins, Trap Skins), each a picture over its name and a Robux button
-- (RequestBuyCosmetic; "Owned" once every cosmetic in it is). Tapping a picture shows what the product gives, as a
-- grid (owned ones ticked) with its own Buy button and Back; an Unlock Everything owner (EverythingRules.ATTR) doesn't
-- see the themes it covers, the rest closing up ("Every theme is yours" when none is left). Shelf tab (CosmeticRules.SHELF) in sections: "Title
-- Effects" while the Cog Shelf is hidden (Config.COG_SHELF.on, 0.10.19.0), only the title effects (TitleLook, drawn
-- on the title you wear); as the Cog Shelf (C1, 2026-11-16) each theme's Confetti and Core skin too. Each a picture
-- over its name and a button: its Robux price (RequestBuyCosmetic), the reward track level that pays it, its Cog
-- price (asks first, ConfirmBox, then RequestBuyShelf, which wears it), or once owned Wear / Worn
-- (RequestEquipCosmetic; Worn takes it off). Emotes: every emote (Config.EMOTES) as a card with its
-- button ("Free" for the free ones, "Owned", or its price); tapping a card says what it is. Passes: the Starter Pack (its button opens the
-- pick screen, StarterPick; "Owned" once bought, StarterPackRules.ATTR.Bought), VIP and Loadout Presets, each a row
-- with what it does and its button (RequestBuyPass; "Owned" while the player attribute Products.passAttr is true), then
-- the shortcut packs All Weapons, All Traps and All Maps while PackRules.shown offers them (or "Owned"), the rows
-- closing up. Unlock Everything first, while EverythingRules.offer offers a tier (its price; RequestBuyEverything) or
-- "Owned"; its owner doesn't see the passes it covers, and nobody sees the Starter Pack while it has nothing to pick.
-- Supplies (user 2026-11-14): the saved consumable stock (StockView; tapping a good asks to buy one for its Cogs,
-- RequestBuyStock), then the supply crates (Config.SUPPLY_CRATES), each a card with its Robux button
-- (RequestBuyCrate); holding a crate lists what's in it. Prices come from Products (Managed Pricing), looked up while
-- the menu is open.
-- LobbyHud opens and closes it (`new`).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local ConfirmBox = require(ReplicatedStorage.Shared.ConfirmBox)
local CosmeticMenu = require(script.Parent.CosmeticMenu)
local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local EverythingRules = require(ReplicatedStorage.Shared.EverythingRules)
local PackRules = require(ReplicatedStorage.Shared.PackRules)
local FormTile = require(ReplicatedStorage.Shared.FormTile)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LoadoutBar = require(ReplicatedStorage.Shared.LoadoutBar)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local StarterPackRules = require(ReplicatedStorage.Shared.StarterPackRules)
local StarterPick = require(ReplicatedStorage.Shared.StarterPick)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local StockRules = require(ReplicatedStorage.Shared.StockRules)
local StockView = require(ReplicatedStorage.Shared.StockView)
local TitleRules = require(ReplicatedStorage.Shared.TitleRules)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UiJuice = require(ReplicatedStorage.Shared.UiJuice)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)

local COLOR = Ui.COLOR
local WIDTH = 620
local MAX_HEIGHT = Ui.MENU_HEIGHT
local TAB_WIDTH = 120
-- A product card: its picture at most PICTURE across, the name line, then its button.
local PICTURE = 76
local NAME_HEIGHT = 18
local THEME_TITLE = 26
-- The detail grid's tiles.
local TILE = 64
local DETAIL_TOP = 84
-- A pass row's height.
local PASS_ROW = 88
local BUTTON_WIDTH = 120
-- The passes the Passes tab sells, in order, after the Starter Pack (a product, STARTER).
local STARTER = "StarterPack"
-- Unlock Everything's row (its products, EverythingRules.PRODUCTS), first.
local EVERYTHING = "Everything"
local PASSES = { "Vip", "LoadoutPresets", "AllWeapons", "AllTraps", "AllMaps" }
local PASS_ROWS = { EVERYTHING, STARTER, "Vip", "LoadoutPresets", "AllWeapons", "AllTraps", "AllMaps" }
-- Emote cards to a row.
local EMOTE_COLUMNS = 4
-- Supplies: the stock row's height, and a crate card's.
local STOCK_ROW = 112
local CRATE_ROW = 104
local CRATE_ICON = 52
-- How far a card's icon badge spills past its corner.
local SPILL = 8
-- Seconds between price refreshes while open (lookups land in the background).
local REFRESH_GAP = 1
-- Cog Shelf cards to a row, and a section heading's height.
local SHELF_COLUMNS = 5
local SHELF_HEADING = 24
-- What each shelf kind is, under its heading.
local SHELF_SECTIONS = {
	{ kind = "TitleLook", title = "TITLE EFFECTS · on any title you wear" },
	{ kind = "Confetti", title = "CONFETTI · bursts from the enemies you defeat" },
	{ kind = "CoreSkin", title = "CORE SKINS · your team's Core wears it" },
}

export type Menu = {
	menu: Frame,
	close: TextButton,
	-- Call when it opens: the Themes tab, scrolled to the top.
	opened: () -> (),
	-- Shows tab "Themes", "Shelf", "Emotes", "Passes" or "Supplies".
	setTab: (tab: string) -> (),
	-- Shows the Emotes tab scrolled to emote `id` (a Config.EMOTES id), its card picked out (an emote NPC's tap).
	showEmote: (id: string) -> (),
}

local ShopMenu = {}

-- Rims an emote card's picture in cream (picked) or back in ink (CosmeticMenu.card's).
local function pickCard(picture: GuiObject, on: boolean)
	local stroke = picture:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = if on then COLOR.Cream else COLOR.Ink
		stroke.Thickness = if on then 4 else 2
	end
end

-- A product's picture: Weapons and Traps show their first skin, Confetti its flakes, Core and Bundle the Core.
local function pictureOf(key: string): string?
	local items = CosmeticRules.productItems(key)
	local _, part = CosmeticRules.productOf(key)
	if not part then
		return nil
	end
	for _, id in items do
		local kind = Config.COSMETICS[id].kind
		if part.suffix == "Bundle" and kind == "CoreSkin" then
			return id
		elseif part.suffix ~= "Bundle" then
			return id
		end
	end
	return items[1]
end

-- Builds the menu (hidden) in `gui`.
function ShopMenu.new(gui: ScreenGui): Menu
	local player = Players.LocalPlayer
	local buyCosmetic, buyPass = Remotes.get("RequestBuyCosmetic"), Remotes.get("RequestBuyPass")
	local buyEverything = Remotes.get("RequestBuyEverything")
	local function hasEverything(): boolean
		return player:GetAttribute(EverythingRules.ATTR) == true
	end
	-- The Unlock Everything product offered now (nil for none).
	local function everythingOffer(): string?
		return EverythingRules.offer(EverythingRules.holdings(player:GetAttributes()), function(product)
			return Products.price("Product", product)
		end)
	end

	local menu = Ui.menu(gui, "Shop", "SHOP")
	Icons.menuIcon(menu, "Shop")
	menu.Visible = false
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)
	-- The tabs left to right, as wide as fits left of the X (at most TAB_WIDTH); the Emotes tab only while emotes
	-- are on (Config.EMOTES_ON), the tabs after it closing up.
	local themesTab = Ui.button(menu, "Themes", "Themes")
	local shelfTab = Ui.button(menu, "Shelf", if Config.COG_SHELF.on then "Cog Shelf" else "Title Effects")
	local emotesTab = Ui.button(menu, "Emotes", "Emotes")
	emotesTab.Visible = Config.EMOTES_ON
	local passesTab = Ui.button(menu, "Passes", "Passes")
	local suppliesTab = Ui.button(menu, "Supplies", "Supplies")
	do
		local shown = { themesTab, shelfTab }
		if Config.EMOTES_ON then
			table.insert(shown, emotesTab)
		end
		table.insert(shown, passesTab)
		table.insert(shown, suppliesTab)
		local room = WIDTH - 2 * Ui.PAD - Ui.TOUCH - Ui.GAP
		local each = math.min(TAB_WIDTH, math.floor((room - (#shown - 1) * Ui.GAP) / #shown))
		for index, tabButton in shown do
			tabButton.Position = UDim2.fromOffset(Ui.PAD + (index - 1) * (each + Ui.GAP), Ui.TAB_Y)
			tabButton.Size = UDim2.fromOffset(each, Ui.TOUCH)
		end
	end

	local function owned(): { string }
		return CosmeticRules.decodeOwned(player:GetAttribute(CosmeticRules.ATTR.Owned))
	end
	-- Paints a buy button for product or pass `key`: "Owned", or its price.
	local function paintBuy(button: TextButton, kind: Products.Kind, key: string, has: boolean)
		button.Text = if has then "Owned" else Products.priceText(kind, key)
		Ui.paint(button, if has then COLOR.Good else COLOR.Robux, not has)
	end
	local function buy(kind: Products.Kind, key: string, has: boolean)
		if has then
			return
		end
		local why = Products.unavailable(kind, key)
		if why then
			Ui.toast(why)
		elseif kind == "Pass" then
			buyPass:FireServer(key)
		else
			buyCosmetic:FireServer(key)
		end
	end

	-- Themes: one section per theme, a card per product.
	local themes = Ui.scroller(menu, "ThemeList")
	themes.Position = UDim2.fromOffset(0, Ui.TAB_HEADER)
	type Card = { key: string, button: TextButton }
	local cards: { Card } = {}
	local showDetail: (key: string) -> ()
	-- Each theme's section, in order (laid out by layoutThemes).
	local themeSections: { { id: string, frame: Frame } } = {}
	local count = #Config.THEME_PRODUCTS
	local each = (WIDTH - 2 * Ui.PAD - (count - 1) * Ui.GAP) / count
	local picture = math.floor(math.min(PICTURE, each - 8))
	for _, themeId in CosmeticRules.THEMES do
		local theme = Config.COSMETIC_THEMES[themeId]
		local section = Instance.new("Frame")
		section.Name = themeId
		section.BackgroundTransparency = 1
		section.Parent = themes
		local y = 0
		local icon = Icons.make(section, (theme.status :: any) :: Icons.Kind, THEME_TITLE - 2)
		icon.AnchorPoint = Vector2.new(0, 0)
		icon.Position = UDim2.fromOffset(Ui.PAD, y + 1)
		local title = Ui.label(
			section,
			`{themeId}Title`,
			`{string.upper(theme.name)} · after {Config.STATUSES[theme.status].displayName}`,
			"Heading"
		)
		title.Position = UDim2.fromOffset(Ui.PAD + THEME_TITLE + 4, y)
		title.Size = UDim2.fromOffset(WIDTH - 3 * Ui.PAD - THEME_TITLE, THEME_TITLE)
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = COLOR.Brass
		y += THEME_TITLE + 4
		for column, part in Config.THEME_PRODUCTS do
			local key = themeId .. part.suffix
			local middle = Ui.PAD + (column - 1) * (each + Ui.GAP) + each / 2
			local shownId = pictureOf(key)
			local shown = if shownId then Config.COSMETICS[shownId] else nil
			local pictureButton: GuiButton
			if shown and shown.form and shownId then
				local tile = FormTile.new(section, `{key}Picture`)
				tile.set(shown.form, { skin = shownId, level = false, mark = "" })
				pictureButton = tile.button
			elseif shown then
				local card = CosmeticMenu.card(section, `{key}Picture`, shown)
				card.set(true, false, if part.suffix == "Bundle" then "All" else nil)
				pictureButton = card.button
			else
				continue
			end
			pictureButton.AnchorPoint = Vector2.new(0.5, 0)
			pictureButton.Position = UDim2.fromOffset(middle, y)
			pictureButton.Size = UDim2.fromOffset(picture, picture)
			pictureButton.Activated:Connect(function()
				showDetail(key)
			end)
			local name = LoadoutBar.caption(section, `{key}Name`)
			name.Text = part.name
			name.AnchorPoint = Vector2.new(0.5, 0)
			name.Position = UDim2.fromOffset(middle, y + picture + 2)
			name.Size = UDim2.fromOffset(each, NAME_HEIGHT)
			local button = Ui.button(section, `{key}Buy`, "", "Body")
			button.AnchorPoint = Vector2.new(0.5, 0)
			button.Position = UDim2.fromOffset(middle, y + picture + 4 + NAME_HEIGHT)
			button.Size = UDim2.fromOffset(each - 4, Ui.TOUCH)
			button.Activated:Connect(function()
				local have, total = CosmeticRules.productCount(owned(), key)
				buy("Product", key, have >= total)
			end)
			table.insert(cards, { key = key, button = button })
		end
		y += picture + 4 + NAME_HEIGHT + Ui.TOUCH + 2 * Ui.GAP
		section.Size = UDim2.fromOffset(WIDTH, y)
		table.insert(themeSections, { id = themeId, frame = section })
	end
	local allOwned = Ui.label(themes, "AllOwned", "Every theme is yours: Unlock Everything", "Body")
	allOwned.Position = UDim2.fromOffset(Ui.PAD, Ui.GAP)
	allOwned.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, 40)
	allOwned.TextColor3 = COLOR.Brass
	-- Lays the shown theme sections out top to bottom: all but those Unlock Everything covers for its owner.
	local function layoutThemes()
		local everything = hasEverything()
		local top = 0
		for _, entry in themeSections do
			entry.frame.Visible = not (everything and EverythingRules.coversTheme(entry.id))
			if entry.frame.Visible then
				entry.frame.Position = UDim2.fromOffset(0, top)
				top += entry.frame.Size.Y.Offset
			end
		end
		allOwned.Visible = top == 0
		themes.CanvasSize = UDim2.fromOffset(0, if top == 0 then 40 + Ui.GAP else top)
	end
	layoutThemes()

	-- The detail view over the Themes list: Back, the product's name, what it does, how much is owned, Buy, and a
	-- grid of what it gives.
	local detail = Instance.new("Frame")
	detail.Name = "Detail"
	detail.BackgroundTransparency = 1
	detail.Position = UDim2.fromOffset(0, Ui.TAB_HEADER)
	detail.Visible = false
	detail.Parent = menu
	local back = Ui.button(detail, "Back", "Back", "Body")
	back.Position = UDim2.fromOffset(Ui.PAD, 0)
	back.Size = UDim2.fromOffset(90, Ui.TOUCH)
	local detailBuy = Ui.button(detail, "Buy", "", "Body")
	detailBuy.AnchorPoint = Vector2.new(1, 0)
	detailBuy.Position = UDim2.new(1, -Ui.PAD, 0, 0)
	detailBuy.Size = UDim2.fromOffset(BUTTON_WIDTH, Ui.TOUCH)
	local detailName = Ui.label(detail, "Name", "", "Heading")
	detailName.Position = UDim2.fromOffset(Ui.PAD + 90 + Ui.GAP, 0)
	detailName.Size = UDim2.new(1, -(2 * Ui.PAD + 90 + BUTTON_WIDTH + 2 * Ui.GAP), 0, 24)
	detailName.TextXAlignment = Enum.TextXAlignment.Left
	local detailOwned = Ui.label(detail, "Owned", "", "Small")
	detailOwned.Position = UDim2.fromOffset(Ui.PAD + 90 + Ui.GAP, 24)
	detailOwned.Size = detailName.Size
	detailOwned.TextXAlignment = Enum.TextXAlignment.Left
	detailOwned.TextColor3 = COLOR.Brass
	local detailText = Ui.label(detail, "Text", "", "Small")
	detailText.Position = UDim2.fromOffset(Ui.PAD, Ui.TOUCH + Ui.GAP)
	detailText.Size = UDim2.new(1, -2 * Ui.PAD, 0, DETAIL_TOP - Ui.TOUCH - 2 * Ui.GAP)
	detailText.TextXAlignment = Enum.TextXAlignment.Left
	detailText.TextYAlignment = Enum.TextYAlignment.Top
	detailText.TextWrapped = true
	local grid = Ui.scroller(detail, "Grid")
	grid.Position = UDim2.fromOffset(0, DETAIL_TOP)

	-- Grid pieces, reused: form tiles by position, confetti and Core cards by cosmetic.
	type Piece = { button: GuiButton, name: TextLabel }
	local tilePool: { { tile: FormTile.Tile, name: TextLabel } } = {}
	local cardPool: { [string]: { card: { button: TextButton, set: (boolean, boolean, string?) -> () }, name: TextLabel } } =
		{}
	local detailKey: string? = nil

	local function layoutDetail(key: string)
		local items = CosmeticRules.productItems(key)
		local has = owned()
		for _, entry in tilePool do
			entry.tile.button.Visible = false
			entry.name.Visible = false
		end
		for _, entry in cardPool do
			entry.card.button.Visible = false
			entry.name.Visible = false
		end
		local inner = WIDTH - 2 * Ui.PAD
		local columns = math.max(1, math.floor((inner + Ui.GAP) / (TILE + 8 + Ui.GAP)))
		local cell = (inner - (columns - 1) * Ui.GAP) / columns
		local row = TILE + 2 + NAME_HEIGHT + Ui.GAP
		local used = 0
		for i, id in items do
			local cosmetic = Config.COSMETICS[id]
			local mine = table.find(has, id) ~= nil
			local piece: Piece
			if cosmetic.form then
				used += 1
				local entry = tilePool[used]
				if not entry then
					entry =
						{ tile = FormTile.new(grid, `Tile{used}`), name = LoadoutBar.caption(grid, `TileName{used}`) }
					tilePool[used] = entry
				end
				entry.tile.set(cosmetic.form, { skin = id, level = false, mark = if mine then "✓" else "" })
				piece = { button = entry.tile.button, name = entry.name }
			else
				local entry = cardPool[id]
				if not entry then
					entry = {
						card = CosmeticMenu.card(grid, `Card{id}`, cosmetic),
						name = LoadoutBar.caption(grid, `CardName{id}`),
					}
					cardPool[id] = entry
				end
				entry.card.set(true, false, if mine then "✓" else nil)
				piece = { button = entry.card.button, name = entry.name }
			end
			local column, at = (i - 1) % columns, (i - 1) // columns
			local middle = Ui.PAD + column * (cell + Ui.GAP) + cell / 2
			piece.button.Visible = true
			piece.button.AnchorPoint = Vector2.new(0.5, 0)
			piece.button.Position = UDim2.fromOffset(middle, at * row)
			piece.button.Size = UDim2.fromOffset(TILE, TILE)
			piece.name.Visible = true
			piece.name.Text = cosmetic.name
			piece.name.AnchorPoint = Vector2.new(0.5, 0)
			piece.name.Position = UDim2.fromOffset(middle, at * row + TILE + 2)
			piece.name.Size = UDim2.fromOffset(cell, NAME_HEIGHT)
		end
		grid.CanvasSize = UDim2.fromOffset(0, math.ceil(#items / columns) * row)
	end

	-- Cog Shelf: a section per kind, SHELF_COLUMNS cards to a row.
	local shelf = Ui.scroller(menu, "ShelfList")
	shelf.Position = UDim2.fromOffset(0, Ui.TAB_HEADER)
	local buyShelf, equipCosmetic = Remotes.get("RequestBuyShelf"), Remotes.get("RequestEquipCosmetic")
	type ShelfCard = { id: string, button: TextButton, price: Icons.Tag, sample: TextLabel? }
	local shelfCards: { ShelfCard } = {}
	local shelfEach = (WIDTH - 2 * Ui.PAD - (SHELF_COLUMNS - 1) * Ui.GAP) / SHELF_COLUMNS
	local shelfRow = PICTURE + 4 + NAME_HEIGHT + Ui.TOUCH + 2 * Ui.GAP
	-- What shelf cosmetic `id` does, in a line.
	local function shelfText(id: string): string
		local cosmetic = Config.COSMETICS[id]
		if cosmetic.kind == "TitleLook" then
			return "Draws the title over your head in it, any title you wear"
		elseif cosmetic.kind == "Confetti" then
			return "Bursts from the enemies you defeat"
		end
		return "Your team's Core wears it"
	end
	local function shelfTap(id: string)
		local cosmetic = Config.COSMETICS[id]
		local has = owned()
		local slot = CosmeticRules.slotOf(id) :: string
		local source, level = CosmeticRules.source(id)
		if table.find(has, id) then
			local worn = CosmeticRules.equippedIn(player:GetAttribute(CosmeticRules.ATTR.Equipped), slot)
			equipCosmetic:FireServer(slot, if worn == id then "" else id)
			return
		elseif source == "track" then
			Ui.toast(`{cosmetic.name} · reach account level {level} for it`)
			return
		elseif cosmetic.product then
			buy("Product", cosmetic.product, false)
			return
		end
		local price = cosmetic.cogs :: number
		ConfirmBox.ask({
			icon = "Palette",
			title = cosmetic.name,
			text = `{shelfText(id)}. Yours for good, worn at once`,
			action = `{CosmeticRules.formatCount(price)} Cogs`,
			onConfirm = function()
				local cogs = player:GetAttribute(AccountRules.ATTR.Cogs) :: number? or 0
				if CosmeticRules.shelfProblem(id, owned(), cogs) then
					Ui.toast(`Not enough Cogs · need {CosmeticRules.formatCount(price)}`)
					Sounds.play("PlaceDenied")
				else
					buyShelf:FireServer(id)
					Sounds.play("ShopBuy")
				end
			end,
		})
	end
	do
		local top = 0
		for _, section in SHELF_SECTIONS do
			local any = false
			for _, id in CosmeticRules.SHELF do
				any = any or Config.COSMETICS[id].kind == section.kind
			end
			if not any then
				continue
			end
			local heading = Ui.label(shelf, `{section.kind}Title`, section.title, "Small")
			heading.Position = UDim2.fromOffset(Ui.PAD, top)
			heading.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, SHELF_HEADING)
			heading.TextXAlignment = Enum.TextXAlignment.Left
			heading.TextColor3 = COLOR.Brass
			top += SHELF_HEADING + 4
			local shown = 0
			for _, id in CosmeticRules.SHELF do
				local cosmetic = Config.COSMETICS[id]
				if cosmetic.kind ~= section.kind then
					continue
				end
				shown += 1
				local column, row = (shown - 1) % SHELF_COLUMNS, (shown - 1) // SHELF_COLUMNS
				local middle = Ui.PAD + column * (shelfEach + Ui.GAP) + shelfEach / 2
				local cardTop = top + row * shelfRow
				local card = CosmeticMenu.card(shelf, `{id}Picture`, cosmetic)
				card.set(true, false, nil)
				card.button.AnchorPoint = Vector2.new(0.5, 0)
				card.button.Position = UDim2.fromOffset(middle, cardTop)
				card.button.Size = UDim2.fromOffset(PICTURE, PICTURE)
				card.button.Activated:Connect(function()
					Ui.toast(`{cosmetic.name} · {shelfText(id)}`)
				end)
				local name = LoadoutBar.caption(shelf, `{id}Name`)
				name.Text = cosmetic.name
				name.AnchorPoint = Vector2.new(0.5, 0)
				name.Position = UDim2.fromOffset(middle, cardTop + PICTURE + 2)
				name.Size = UDim2.fromOffset(shelfEach, NAME_HEIGHT)
				local button = Ui.button(shelf, `{id}Buy`, "", "Body")
				button.AnchorPoint = Vector2.new(0.5, 0)
				button.Position = UDim2.fromOffset(middle, cardTop + PICTURE + 4 + NAME_HEIGHT)
				button.Size = UDim2.fromOffset(math.min(shelfEach - 4, BUTTON_WIDTH), Ui.TOUCH)
				button.Activated:Connect(function()
					shelfTap(id)
				end)
				local price = Icons.tag(button, "Price", "Body")
				price.frame.AnchorPoint = Vector2.new(0.5, 0.5)
				price.frame.Position = UDim2.fromScale(0.5, 0.5)
				price.label.TextColor3 = COLOR.Cream
				if cosmetic.cogs then
					price.set("Cog", CosmeticRules.formatCount(cosmetic.cogs))
				end
				local sample = card.button:FindFirstChild("Sample")
				table.insert(shelfCards, {
					id = id,
					button = button,
					price = price,
					sample = if sample and sample:IsA("TextLabel") then sample else nil,
				})
			end
			top += math.ceil(shown / SHELF_COLUMNS) * shelfRow + Ui.GAP
		end
		shelf.CanvasSize = UDim2.fromOffset(0, top)
	end

	-- Emotes: a card each, EMOTE_COLUMNS to a row.
	local emoteList = Ui.scroller(menu, "EmoteList")
	emoteList.Position = UDim2.fromOffset(0, Ui.TAB_HEADER)
	type EmoteCard = { id: string, button: TextButton, picture: TextButton, top: number }
	local emoteCards: { EmoteCard } = {}
	local emoteEach = (WIDTH - 2 * Ui.PAD - (EMOTE_COLUMNS - 1) * Ui.GAP) / EMOTE_COLUMNS
	local emoteRow = PICTURE + 4 + NAME_HEIGHT + Ui.TOUCH + 2 * Ui.GAP
	for i, id in CosmeticRules.EMOTES do
		local cosmetic = Config.COSMETICS[id]
		local column, row = (i - 1) % EMOTE_COLUMNS, (i - 1) // EMOTE_COLUMNS
		local middle = Ui.PAD + column * (emoteEach + Ui.GAP) + emoteEach / 2
		local top = Ui.GAP + row * emoteRow
		local card = CosmeticMenu.card(emoteList, `{id}Picture`, cosmetic)
		card.set(true, false, nil)
		card.button.AnchorPoint = Vector2.new(0.5, 0)
		card.button.Position = UDim2.fromOffset(middle, top)
		card.button.Size = UDim2.fromOffset(PICTURE, PICTURE)
		card.button.Activated:Connect(function()
			local _, text = Products.describe(cosmetic.product or "")
			Ui.toast(
				if cosmetic.free
					then `{cosmetic.name} · Free for everyone`
					elseif cosmetic.tumblePass then `{cosmetic.name} · {CosmeticRules.howToGet(id)}`
					else `{cosmetic.name} · {text}`
			)
		end)
		local name = LoadoutBar.caption(emoteList, `{id}Name`)
		name.Text = cosmetic.name
		name.AnchorPoint = Vector2.new(0.5, 0)
		name.Position = UDim2.fromOffset(middle, top + PICTURE + 2)
		name.Size = UDim2.fromOffset(emoteEach, NAME_HEIGHT)
		local button = Ui.button(emoteList, `{id}Buy`, "", "Body")
		button.AnchorPoint = Vector2.new(0.5, 0)
		button.Position = UDim2.fromOffset(middle, top + PICTURE + 4 + NAME_HEIGHT)
		button.Size = UDim2.fromOffset(math.min(emoteEach - 4, BUTTON_WIDTH), Ui.TOUCH)
		button.Activated:Connect(function()
			local product = cosmetic.product
			if product then
				buy("Product", product, table.find(owned(), id) ~= nil)
			end
		end)
		table.insert(emoteCards, { id = id, button = button, picture = card.button, top = top })
	end
	emoteList.CanvasSize = UDim2.fromOffset(0, Ui.GAP + math.ceil(#CosmeticRules.EMOTES / EMOTE_COLUMNS) * emoteRow)

	-- Passes: a row each.
	local passes = Ui.scroller(menu, "PassList")
	passes.Position = UDim2.fromOffset(0, Ui.TAB_HEADER)
	local passButtons: { [string]: TextButton } = {}
	local passRows: { [string]: Frame } = {}
	local function starterOwned(): boolean
		return player:GetAttribute(StarterPackRules.ATTR.Bought) == true
	end
	for i, key in PASS_ROWS do
		local top = (i - 1) * (PASS_ROW + Ui.GAP)
		local name, text = Products.describe(if key == EVERYTHING then EverythingRules.PRODUCTS[1] else key)
		local row = Instance.new("Frame")
		row.Name = key
		Ui.fill(row, COLOR.WoodDark)
		row.BorderSizePixel = 0
		row.Position = UDim2.fromOffset(Ui.PAD, top)
		row.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, PASS_ROW)
		row.Parent = passes
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0, 8)
		round.Parent = row
		local title = Ui.label(row, "Name", name, "Heading")
		title.Position = UDim2.fromOffset(Ui.PAD, 4)
		title.Size = UDim2.new(1, -(3 * Ui.PAD + BUTTON_WIDTH), 0, 22)
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.TextColor3 = if key == "Vip" or key == EVERYTHING
			then COLOR.Vip
			elseif key == STARTER then COLOR.Coin
			else COLOR.Cream
		local line = Ui.label(row, "Text", text, "Small")
		line.Position = UDim2.fromOffset(Ui.PAD, 28)
		line.Size = UDim2.new(1, -(3 * Ui.PAD + BUTTON_WIDTH), 0, PASS_ROW - 32)
		line.TextXAlignment = Enum.TextXAlignment.Left
		line.TextYAlignment = Enum.TextYAlignment.Top
		line.TextWrapped = true
		local button = Ui.button(row, "Buy", "", "Body")
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, -Ui.PAD, 0.5, 0)
		button.Size = UDim2.fromOffset(BUTTON_WIDTH, Ui.TOUCH)
		button.Activated:Connect(function()
			if key == STARTER then
				if not starterOwned() then
					StarterPick.open()
				end
			elseif key == EVERYTHING then
				local offer = everythingOffer()
				local why = offer and Products.unavailable("Product", offer)
				if why then
					Ui.toast(why)
				elseif offer and not hasEverything() then
					buyEverything:FireServer()
				end
			else
				buy("Pass", key, player:GetAttribute(Products.passAttr(key)) == true)
			end
		end)
		passButtons[key] = button
		passRows[key] = row
	end
	-- Whether the Passes tab shows row `key`: always, but a shortcut pack only while owned or offered (PackRules.shown).
	local function passShown(key: string): boolean
		local attributes = player:GetAttributes()
		if key == EVERYTHING then
			return hasEverything() or everythingOffer() ~= nil
		elseif key == STARTER then
			return starterOwned()
				or StarterPackRules.hasChoices(UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks]))
		elseif hasEverything() and EverythingRules.covers(key) then
			return false
		elseif not table.find(PackRules.KEYS, key) then
			return true
		end
		if PackRules.owns(attributes, key) then
			return true
		end
		local unlocks = UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks])
		local maps = EmblemRules.decodeOwned(attributes[EmblemRules.OWNED_ATTR])
		return PackRules.shown(key, unlocks, maps, Products.price("Pass", key), function(product)
			return Products.price("Product", product)
		end)
	end
	-- Lays the shown rows out top to bottom.
	local function layoutPasses()
		local top = 0
		for _, key in PASS_ROWS do
			local row = passRows[key]
			row.Visible = passShown(key)
			if row.Visible then
				row.Position = UDim2.fromOffset(Ui.PAD, top)
				top += PASS_ROW + Ui.GAP
			end
		end
		passes.CanvasSize = UDim2.fromOffset(0, top)
	end
	layoutPasses()

	-- Supplies: the stock row, then a card per supply crate.
	local supplies = Ui.scroller(menu, "Supplies")
	supplies.Position = UDim2.fromOffset(0, Ui.TAB_HEADER)
	local buyStock, buyCrate = Remotes.get("RequestBuyStock"), Remotes.get("RequestBuyCrate")
	local stockView = StockView.new(supplies, "Stock", function(id, from)
		local good = Config.GOODS[id]
		local price = StockRules.cogPrice(id) :: number
		local have = StockRules.decode(player:GetAttribute(StockRules.ATTR.Stock))[id] or 0
		ConfirmBox.ask({
			icon = good.icon :: Icons.Kind,
			title = good.displayName,
			text = `{good.text}. In your stock: {have}`,
			action = `{price} Cogs`,
			onConfirm = function()
				local cogs = player:GetAttribute(AccountRules.ATTR.Cogs) :: number? or 0
				if cogs < price then
					Ui.toast(`Not enough Cogs · need {price}`)
					Sounds.play("PlaceDenied")
				else
					buyStock:FireServer(id)
					-- Juice: the good's tile pulses as one more joins the stock.
					UiJuice.pulse(from)
					Sounds.play("ShopBuy")
				end
			end,
		})
	end)
	stockView.place(0, 0, WIDTH - Ui.PAD, STOCK_ROW)
	local crateButtons: { [string]: TextButton } = {}
	local crateCount = #StockRules.CRATES
	local crateEach = (WIDTH - 2 * Ui.PAD - (crateCount - 1) * Ui.GAP) / crateCount
	for index, key in StockRules.CRATES do
		local name = Products.describe(key)
		local card = Ui.card(supplies, key)
		card.Position = UDim2.fromOffset(Ui.PAD + (index - 1) * (crateEach + Ui.GAP), STOCK_ROW + Ui.GAP)
		card.Size = UDim2.fromOffset(crateEach, CRATE_ROW)
		-- Spilling out past the card's top left corner.
		local badge = Icons.badge(card, "SupplyCrate", CRATE_ICON, COLOR.Coin)
		badge.Position = UDim2.fromOffset(Ui.PAD + CRATE_ICON / 2 - SPILL, CRATE_ICON / 2 - SPILL)
		local title = LoadoutBar.caption(card, "Name")
		title.Text = name
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Position = UDim2.fromOffset(Ui.PAD + CRATE_ICON + Ui.GAP, 6)
		title.Size = UDim2.new(1, -(2 * Ui.PAD + CRATE_ICON + Ui.GAP), 0, 20)
		local size = Ui.label(card, "Size", `{StockRules.crateSize(key)} goods`, "Small")
		size.TextXAlignment = Enum.TextXAlignment.Left
		size.TextColor3 = COLOR.Brass
		size.Position = UDim2.fromOffset(Ui.PAD + CRATE_ICON + Ui.GAP, 28)
		size.Size = UDim2.new(1, -(2 * Ui.PAD + CRATE_ICON + Ui.GAP), 0, 18)
		-- Held: every good in it.
		IconTips.hold(card, function()
			local lines = {}
			for _, id in StockRules.STOCKABLE do
				local inCrate = (StockRules.crate(key) or {})[id]
				if inCrate then
					table.insert(lines, { text = `{inCrate} × {Config.GOODS[id].displayName}` })
				end
			end
			return { icon = "SupplyCrate", title = name, lines = lines }
		end)
		local button = Ui.button(card, "Buy", "", "Body")
		button.AnchorPoint = Vector2.new(0.5, 1)
		button.Position = UDim2.new(0.5, 0, 1, -Ui.PAD)
		button.Size = UDim2.fromOffset(math.min(crateEach - 2 * Ui.PAD, BUTTON_WIDTH), Ui.TOUCH)
		button.Activated:Connect(function()
			local why = Products.unavailable("Product", key)
			if why then
				Ui.toast(why)
			else
				buyCrate:FireServer(key)
			end
		end)
		crateButtons[key] = button
	end
	supplies.CanvasSize = UDim2.fromOffset(0, STOCK_ROW + Ui.GAP + CRATE_ROW + Ui.PAD)

	local tab = "Themes"
	local function refresh()
		if tab == "Emotes" and not Config.EMOTES_ON then
			tab = "Themes"
		end
		Ui.select(themesTab, tab == "Themes")
		Ui.select(shelfTab, tab == "Shelf")
		shelf.Visible = tab == "Shelf"
		Ui.select(passesTab, tab == "Passes")
		Ui.select(emotesTab, tab == "Emotes")
		emoteList.Visible = tab == "Emotes"
		themes.Visible = tab == "Themes" and detailKey == nil
		detail.Visible = tab == "Themes" and detailKey ~= nil
		passes.Visible = tab == "Passes"
		Ui.select(suppliesTab, tab == "Supplies")
		supplies.Visible = tab == "Supplies"
		local stock = StockRules.decode(player:GetAttribute(StockRules.ATTR.Stock))
		local cogs = player:GetAttribute(AccountRules.ATTR.Cogs) :: number? or 0
		stockView.update(stock, function(id)
			return cogs < (StockRules.cogPrice(id) or 0)
		end)
		for key, button in crateButtons do
			paintBuy(button, "Product", key, false)
		end
		local has = owned()
		for _, card in cards do
			local have, total = CosmeticRules.productCount(has, card.key)
			paintBuy(card.button, "Product", card.key, have >= total)
		end
		if detailKey then
			local have, total = CosmeticRules.productCount(has, detailKey)
			paintBuy(detailBuy, "Product", detailKey, have >= total)
			detailOwned.Text = `{have} of {total} owned`
		end
		local equipped = CosmeticRules.decodeEquipped(player:GetAttribute(CosmeticRules.ATTR.Equipped))
		local titleText = TitleRules.text(player:GetAttribute(TitleRules.ATTR.Equipped)) or "Title"
		for _, card in shelfCards do
			local cosmetic = Config.COSMETICS[card.id]
			local mine = table.find(has, card.id) ~= nil
			card.price.frame.Visible = not mine and cosmetic.cogs ~= nil
			if card.sample then
				card.sample.Text = titleText
			end
			if mine then
				local worn = equipped[CosmeticRules.slotOf(card.id) or ""] == card.id
				card.button.Text = if worn then "Worn ✓" else "Wear"
				Ui.paint(card.button, if worn then COLOR.Good else nil)
			elseif cosmetic.product then
				paintBuy(card.button, "Product", cosmetic.product, false)
			elseif CosmeticRules.source(card.id) == "track" then
				local _, level = CosmeticRules.source(card.id)
				card.button.Text = `Level {level}`
				Ui.paint(card.button, COLOR.WoodDark)
			else
				card.button.Text = ""
				Ui.paint(card.button, COLOR.WoodDark)
			end
		end
		for _, card in emoteCards do
			local cosmetic = Config.COSMETICS[card.id]
			if cosmetic.free then
				card.button.Text = "Free"
				Ui.paint(card.button, COLOR.Good, false)
			elseif cosmetic.tumblePass then
				local got = table.find(has, card.id) ~= nil
				card.button.Text = if got then "Owned" else "Pass"
				Ui.paint(card.button, if got then COLOR.Good else nil, false)
			elseif cosmetic.product then
				paintBuy(card.button, "Product", cosmetic.product, table.find(has, card.id) ~= nil)
			end
		end
		layoutPasses()
		for key, button in passButtons do
			if key == STARTER then
				paintBuy(button, "Product", key, starterOwned())
			elseif key == EVERYTHING then
				paintBuy(button, "Product", everythingOffer() or EverythingRules.PRODUCTS[1], hasEverything())
			else
				paintBuy(button, "Pass", key, player:GetAttribute(Products.passAttr(key)) == true)
			end
		end
	end

	showDetail = function(key)
		detailKey = key
		local name, text = Products.describe(key)
		detailName.Text = name
		detailText.Text = text
		layoutDetail(key)
		grid.CanvasPosition = Vector2.zero
		refresh()
	end
	back.Activated:Connect(function()
		detailKey = nil
		refresh()
	end)
	detailBuy.Activated:Connect(function()
		local key = detailKey
		if key then
			local have, total = CosmeticRules.productCount(owned(), key)
			buy("Product", key, have >= total)
		end
	end)
	themesTab.Activated:Connect(function()
		tab = "Themes"
		detailKey = nil
		refresh()
	end)
	shelfTab.Activated:Connect(function()
		tab = "Shelf"
		detailKey = nil
		refresh()
	end)
	passesTab.Activated:Connect(function()
		tab = "Passes"
		refresh()
	end)
	emotesTab.Activated:Connect(function()
		tab = "Emotes"
		refresh()
	end)
	suppliesTab.Activated:Connect(function()
		tab = "Supplies"
		refresh()
	end)

	local function fit()
		local height = math.min(MAX_HEIGHT, Ui.fitHeight())
		menu.Size = UDim2.fromOffset(WIDTH, height)
		local body = height - Ui.TAB_HEADER - Ui.PAD
		themes.Size = UDim2.fromOffset(WIDTH, body)
		shelf.Size = UDim2.fromOffset(WIDTH, body)
		passes.Size = UDim2.fromOffset(WIDTH, body)
		emoteList.Size = UDim2.fromOffset(WIDTH, body)
		supplies.Size = UDim2.fromOffset(WIDTH, body)
		detail.Size = UDim2.fromOffset(WIDTH, body)
		grid.Size = UDim2.fromOffset(WIDTH, body - DETAIL_TOP)
	end
	fit()
	Ui.onScale(fit)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	player:GetAttributeChangedSignal(CosmeticRules.ATTR.Owned):Connect(function()
		if detailKey then
			layoutDetail(detailKey)
		end
		refresh()
	end)
	for _, key in PASSES do
		player:GetAttributeChangedSignal(Products.passAttr(key)):Connect(refresh)
	end
	player:GetAttributeChangedSignal(StarterPackRules.ATTR.Bought):Connect(refresh)
	player:GetAttributeChangedSignal(EverythingRules.ATTR):Connect(function()
		layoutThemes()
		refresh()
	end)
	player:GetAttributeChangedSignal(UnlockRules.ATTR.Unlocks):Connect(refresh)
	player:GetAttributeChangedSignal(EmblemRules.OWNED_ATTR):Connect(refresh)
	player:GetAttributeChangedSignal(StockRules.ATTR.Stock):Connect(refresh)
	for _, attribute in { CosmeticRules.ATTR.Equipped, TitleRules.ATTR.Equipped } do
		player:GetAttributeChangedSignal(attribute):Connect(refresh)
	end
	-- Prices land in the background: repaint now and then while open.
	local last = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if menu.Visible and now - last >= REFRESH_GAP then
			last = now
			refresh()
		end
	end)
	refresh()

	return {
		menu = menu,
		close = close,
		opened = function()
			tab = "Themes"
			detailKey = nil
			themes.CanvasPosition = Vector2.zero
			shelf.CanvasPosition = Vector2.zero
			passes.CanvasPosition = Vector2.zero
			emoteList.CanvasPosition = Vector2.zero
			supplies.CanvasPosition = Vector2.zero
			for _, card in emoteCards do
				pickCard(card.picture, false)
			end
			fit()
			refresh()
		end,
		setTab = function(which)
			tab = which
			detailKey = nil
			refresh()
		end,
		showEmote = function(id)
			tab = "Emotes"
			detailKey = nil
			for _, card in emoteCards do
				local picked = card.id == `Emote{id}`
				pickCard(card.picture, picked)
				if picked then
					emoteList.CanvasPosition = Vector2.new(0, math.max(card.top - Ui.GAP, 0))
				end
			end
			refresh()
		end,
	}
end

return ShopMenu
