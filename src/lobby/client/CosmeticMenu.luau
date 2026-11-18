--!strict
-- Lobby: the cosmetics menu (phone-first), a grid of every cosmetic (CosmeticRules.IDS) by kind: confetti (its
-- colours as flakes), Core skins (a crystal in its colour), weapon and trap skins (the form's model wearing it,
-- FormTile), title effects (the word "Title" drawn in it, TitleLook; worn on whichever title you wear) and emotes (the Emote icon; owned ones are all on the emote wheel, EmoteWheel), each over its name. The worn one in each slot is rimmed and ticked; ones not owned are dimmed under
-- a lock with what earns them in a corner (a reward track level, mastery stars, Champion kills, an award). Shop
-- items (themes) show only once owned; the Shop (ShopMenu) sells the rest. Tap an owned one to wear it
-- (RequestEquipCosmetic), the worn one to take it off; a locked one toasts how to get it. Reads the player
-- attributes CosmeticRules.ATTR. LobbyHud opens and closes it (`new`). `card` draws a confetti or Core tile (the
-- Shop's too). A tile is made once it scrolls within a screen of the view.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local EmoteWheel = require(ReplicatedStorage.Shared.EmoteWheel)
local FormTile = require(ReplicatedStorage.Shared.FormTile)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Keys = require(ReplicatedStorage.Shared.Keys)
local LoadoutBar = require(ReplicatedStorage.Shared.LoadoutBar)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TitleLook = require(ReplicatedStorage.Shared.TitleLook)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local WIDTH = 620
local MAX_HEIGHT = Ui.MENU_HEIGHT
-- A tile at most and at least (as many columns as fit), the name line under it, room for its badges.
local TILE_MAX = 76
local TILE_MIN = 60
local NAME_HEIGHT = 18
local INSET = 4
local INFO_HEIGHT = 20
local BADGE = 17
local DIM = 0.3
-- Where each confetti flake sits on its tile (scale), its turn, and its size (a share of the tile).
local FLAKES = {
	{ 0.28, 0.3, 20 },
	{ 0.62, 0.24, -35 },
	{ 0.45, 0.55, 50 },
	{ 0.75, 0.6, 10 },
	{ 0.25, 0.72, -15 },
	{ 0.58, 0.82, 70 },
}
local FLAKE = 0.17

export type Menu = {
	menu: Frame,
	close: TextButton,
	-- Call when it opens: scrolls to the top.
	opened: () -> (),
}

-- A confetti or Core tile: the button and its look (dim, lock, rim, mark).
type Card = {
	button: TextButton,
	set: (owned: boolean, worn: boolean, mark: string?) -> (),
}

local CosmeticMenu = {}

local function corner(object: GuiObject, radius: UDim)
	local round = Instance.new("UICorner")
	round.CornerRadius = radius
	round.Parent = object
end

-- A square tile showing confetti `cosmetic`'s flakes, Core skin `cosmetic`'s crystal, an emote's icon or a title
-- effect on the word "Title".
function CosmeticMenu.card(parent: Instance, name: string, cosmetic: Types.Cosmetic): Card
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = ""
	button.AutoButtonColor = true
	Ui.fill(button, COLOR.WoodDark)
	button.BorderSizePixel = 0
	button.ClipsDescendants = true
	corner(button, UDim.new(0.16, 0))
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = COLOR.Ink
	stroke.Thickness = 2
	stroke.Parent = button
	if cosmetic.colors then
		for i, flake in FLAKES do
			local piece = Instance.new("Frame")
			piece.Name = "Flake"
			piece.AnchorPoint = Vector2.new(0.5, 0.5)
			piece.Position = UDim2.fromScale(flake[1], flake[2])
			piece.Size = UDim2.fromScale(FLAKE, FLAKE * 0.6)
			piece.Rotation = flake[3]
			piece.BorderSizePixel = 0
			piece.BackgroundColor3 = cosmetic.colors[(i - 1) % #cosmetic.colors + 1]
			piece.Parent = button
		end
	elseif cosmetic.core then
		local gem = Instance.new("Frame")
		gem.Name = "Crystal"
		gem.AnchorPoint = Vector2.new(0.5, 0.5)
		gem.Position = UDim2.fromScale(0.5, 0.5)
		gem.Size = UDim2.fromScale(0.46, 0.46)
		gem.Rotation = 45
		gem.BorderSizePixel = 0
		gem.BackgroundColor3 = cosmetic.core.color
		gem.Parent = button
		corner(gem, UDim.new(0.12, 0))
		local rim = Instance.new("UIStroke")
		rim.Color = COLOR.Ink
		rim.Thickness = 2
		rim.Parent = gem
	elseif cosmetic.emote then
		local icon = Icons.make(button, "Emote", 32)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = UDim2.fromScale(0.62, 0.62)
	elseif cosmetic.look then
		-- A title effect: "Title" (`Sample`, its text yours to change) drawn in it.
		local sample = Ui.label(button, "Sample", "Title", "Heading")
		sample.AnchorPoint = Vector2.new(0.5, 0.5)
		sample.Position = UDim2.fromScale(0.5, 0.5)
		sample.Size = UDim2.fromScale(0.9, 0.42)
		sample.TextScaled = true
		sample.TextWrapped = false
		TitleLook.applyStyle(sample, cosmetic.look)
	end
	local dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.BackgroundColor3 = COLOR.Ink
	dim.BackgroundTransparency = DIM
	dim.Size = UDim2.fromScale(1, 1)
	dim.ZIndex = 3
	dim.Parent = button
	local lock = Icons.make(dim, "Lock", 32)
	lock.AnchorPoint = Vector2.new(0.5, 0.5)
	lock.Position = UDim2.fromScale(0.5, 0.5)
	lock.Size = UDim2.fromScale(0.5, 0.5)
	local mark = Ui.label(button, "Mark", "", "Small")
	mark.AnchorPoint = Vector2.new(1, 0)
	mark.Position = UDim2.new(1, -2, 0, 2)
	mark.Size = UDim2.fromOffset(BADGE, BADGE)
	mark.AutomaticSize = Enum.AutomaticSize.X
	mark.TextWrapped = false
	Ui.fill(mark, COLOR.WoodDark)
	mark.BackgroundTransparency = 0.1
	mark.ZIndex = 5
	corner(mark, UDim.new(0, 5))
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 4)
	padding.PaddingRight = UDim.new(0, 4)
	padding.Parent = mark
	button.Parent = parent
	return {
		button = button,
		set = function(owned, worn, text)
			dim.Visible = not owned
			stroke.Color = if worn then COLOR.Cream else COLOR.Ink
			stroke.Thickness = if worn then 3 else 2
			mark.Visible = text ~= nil
			mark.Text = text or ""
		end,
	}
end

-- What earns `id`, short, for its corner: "★3", "Lv3", "1k" (Champion kills), "Award", "VIP" (a pass's), "Pass",
-- "Box" (the daily box's pieces; nil for anything else).
local function earnMark(id: string): string?
	local source, n = CosmeticRules.source(id)
	if source == "stars" then
		return `★{n}`
	elseif source == "track" then
		return `Lv{n}`
	elseif source == "kills" and n then
		return if n >= 1000 then `{n / 1000}k` else tostring(n)
	elseif source == "achievement" then
		return "Award"
	elseif source == "pass" then
		return "VIP"
	elseif source == "tumblePass" then
		return "Pass"
	elseif source == "box" then
		return "Box"
	end
	return nil
end

-- Builds the menu (hidden) in `gui`.
function CosmeticMenu.new(gui: ScreenGui): Menu
	local player = Players.LocalPlayer
	local request = Remotes.get("RequestEquipCosmetic")

	local menu = Ui.menu(gui, "Cosmetics", "COSMETICS")
	Icons.menuIcon(menu, "Palette")
	menu.Visible = false
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)
	local info =
		Ui.label(menu, "Info", "Tap one you own to wear it · tap it again to take it off · more in the Shop", "Small")
	info.Position = UDim2.fromOffset(Ui.PAD + 4, Ui.PAD + 4)
	info.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - Ui.TOUCH - 2 * Ui.GAP, INFO_HEIGHT)
	info.TextXAlignment = Enum.TextXAlignment.Left
	local summary = Ui.label(menu, "Summary", "", "Body")
	summary.Position = UDim2.fromOffset(Ui.PAD + 4, Ui.PAD + 28)
	summary.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - Ui.TOUCH - 2 * Ui.GAP, INFO_HEIGHT)
	summary.TextXAlignment = Enum.TextXAlignment.Left
	summary.TextColor3 = COLOR.Brass
	local list = Ui.scroller(menu, "List")
	list.Position = UDim2.fromOffset(0, Ui.HEADER)

	-- Each kind's ids, in IDS order.
	local sections: { { kind: string, label: TextLabel, ids: { string } } } = {}
	local byKind: { [string]: { string } } = {}
	-- No emotes while they're off (Config.EMOTES_ON).
	local shownIds: { string } = {}
	for _, id in CosmeticRules.IDS do
		if Config.EMOTES_ON or Config.COSMETICS[id].kind ~= "Emote" then
			table.insert(shownIds, id)
		end
	end
	for _, id in shownIds do
		local kind = Config.COSMETICS[id].kind
		local ids: { string } = byKind[kind] or {}
		if not byKind[kind] then
			byKind[kind] = ids
			local title = string.upper(Config.COSMETIC_KINDS[kind].name) .. if kind == "Confetti" then "" else "S"
			local label = Ui.line(list, `{kind}Title`, 0, 16, title, "Small")
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.TextColor3 = COLOR.Brass
			table.insert(sections, { kind = kind, label = label, ids = ids })
		end
		table.insert(ids, id)
	end
	table.sort(sections, function(a, b)
		return Config.COSMETIC_KINDS[a.kind].order < Config.COSMETIC_KINDS[b.kind].order
	end)

	type Item = { button: GuiButton, name: TextLabel, set: (owned: boolean, worn: boolean) -> () }
	-- Tiles are made only once they come within a screen of the view (`realize`; about 24,000 UI objects for all
	-- of them, performance pass 0.10.35.0).
	local items: { [string]: Item } = {}
	local function make(id: string): Item
		local cosmetic = Config.COSMETICS[id]
		local item: Item
		local name = LoadoutBar.caption(list, `{id}Name`)
		name.Text = cosmetic.name
		if cosmetic.form then
			local tile = FormTile.new(list, id)
			local form = cosmetic.form
			item = {
				button = tile.button,
				name = name,
				set = function(owned, worn)
					tile.set(form, {
						skin = id,
						level = false,
						locked = not owned,
						rimmed = worn,
						mark = if worn then "✓" elseif owned then "" else earnMark(id),
					})
				end,
			}
		else
			local shown = CosmeticMenu.card(list, id, cosmetic)
			item = {
				button = shown.button,
				name = name,
				set = function(owned, worn)
					shown.set(owned, worn, if worn then "✓" elseif owned then nil else earnMark(id))
				end,
			}
		end
		item.button.Activated:Connect(function()
			local owned = CosmeticRules.decodeOwned(player:GetAttribute(CosmeticRules.ATTR.Owned))
			local slot = CosmeticRules.slotOf(id)
			if cosmetic.emote and table.find(owned, id) then
				Ui.toast(Ui.hint(`{cosmetic.name} · On your emote wheel · [{Keys.labelOf(EmoteWheel.KEY)}] opens it`))
				return
			elseif not slot and not cosmetic.emote then
				return
			end
			if not table.find(owned, id) or not slot then
				Ui.toast(`{cosmetic.name} · {CosmeticRules.howToGet(id)}`)
				return
			end
			local worn = CosmeticRules.equippedIn(player:GetAttribute(CosmeticRules.ATTR.Equipped), slot)
			request:FireServer(slot, if worn == id then "" else id)
		end)
		items[id] = item
		return item
	end

	-- Shown: everything but Shop items not owned.
	local shown: { [string]: boolean } = {}
	local owned: { string } = {}
	local equipped: { [string]: string } = {}
	-- Where each shown tile goes (its middle and top in the list), and the tile size, from `layoutGrid`.
	local spots: { [string]: Vector2 } = {}
	local tileSize, each = 0, 0

	-- Shows `item` (cosmetic `id`) owned and worn as it is now.
	local function paint(id: string, item: Item)
		local has = table.find(owned, id) ~= nil
		local slot = CosmeticRules.slotOf(id)
		local worn = slot ~= nil and equipped[slot] == id
		item.set(has, worn)
		item.name.TextTransparency = if has then 0 else 0.45
		item.name.TextColor3 = if worn then COLOR.Coin else COLOR.Cream
	end

	-- Places the made tiles and makes the ones within a screen of the view.
	local function realize()
		local window = list.Size.Y.Offset
		local from, to = list.CanvasPosition.Y - window, list.CanvasPosition.Y + 2 * window
		for _, id in shownIds do
			local spot: Vector2? = spots[id]
			local item: Item? = items[id]
			if spot and not item and spot.Y < to and spot.Y + tileSize > from then
				local new = make(id)
				paint(id, new)
				item = new
			end
			if item then
				item.button.Visible = spot ~= nil
				item.name.Visible = spot ~= nil
				if spot then
					item.button.AnchorPoint = Vector2.new(0.5, 0)
					item.button.Position = UDim2.fromOffset(spot.X, spot.Y)
					item.button.Size = UDim2.fromOffset(tileSize, tileSize)
					item.name.AnchorPoint = Vector2.new(0.5, 0)
					item.name.Position = UDim2.fromOffset(spot.X, spot.Y + tileSize + 2)
					item.name.Size = UDim2.fromOffset(each, NAME_HEIGHT)
				end
			end
		end
	end

	local function layoutGrid()
		local inner = WIDTH - 2 * Ui.PAD
		local columns = math.max(1, math.floor((inner + Ui.GAP) / (TILE_MIN + 2 * INSET + Ui.GAP)))
		each = (inner - (columns - 1) * Ui.GAP) / columns
		tileSize = math.floor(math.min(TILE_MAX, each - 2 * INSET))
		local row = INSET + tileSize + 2 + NAME_HEIGHT + Ui.GAP
		local y = 0
		table.clear(spots)
		for _, section in sections do
			local visible = {}
			for _, id in section.ids do
				if shown[id] ~= false then
					table.insert(visible, id)
				end
			end
			section.label.Visible = #visible > 0
			if #visible == 0 then
				continue
			end
			section.label.Position = UDim2.fromOffset(Ui.PAD, y)
			y += 18 + INSET
			for i, id in visible do
				local column, at = (i - 1) % columns, (i - 1) // columns
				spots[id] = Vector2.new(Ui.PAD + column * (each + Ui.GAP) + each / 2, y + at * row)
			end
			y += math.ceil(#visible / columns) * row + 8
		end
		list.CanvasSize = UDim2.fromOffset(0, y)
		realize()
	end

	local function refresh()
		owned = CosmeticRules.decodeOwned(player:GetAttribute(CosmeticRules.ATTR.Owned))
		equipped = CosmeticRules.decodeEquipped(player:GetAttribute(CosmeticRules.ATTR.Equipped))
		local count, have = 0, 0
		for _, id in shownIds do
			local source = CosmeticRules.source(id)
			local isOwned = table.find(owned, id) ~= nil
			shown[id] = isOwned or source ~= "shop" and source ~= "tumblePass"
			count += if shown[id] then 1 else 0
			have += if isOwned then 1 else 0
		end
		summary.Text = `{have} of {count} owned`
		layoutGrid()
		for id, item in items do
			paint(id, item)
		end
	end
	list:GetPropertyChangedSignal("CanvasPosition"):Connect(realize)

	local function fit()
		local height = math.min(MAX_HEIGHT, Ui.fitHeight())
		menu.Size = UDim2.fromOffset(WIDTH, height)
		list.Size = UDim2.fromOffset(WIDTH, height - Ui.HEADER - Ui.PAD)
	end
	fit()
	Ui.onScale(fit)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	for _, attribute in { CosmeticRules.ATTR.Owned, CosmeticRules.ATTR.Equipped } do
		player:GetAttributeChangedSignal(attribute):Connect(refresh)
	end
	refresh()

	return {
		menu = menu,
		close = close,
		opened = function()
			list.CanvasPosition = Vector2.zero
			fit()
			refresh()
		end,
	}
end

return CosmeticMenu
