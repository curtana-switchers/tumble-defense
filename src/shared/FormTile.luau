--!strict
-- Client only, used by both places: a form's square picture tile (DESIGN: Loadout and shop, Square icons). The
-- tile is the button: a trap's or weapon's model (Thumbnail; initials for one without; a shop good's icon,
-- Config.GOODS) filling a square tinted the form's colour, no button frame around it, a trap's thick dark edge showing its surface (bottom floor, left
-- wall, top ceiling). Badges sit in fixed corners: top left a key or slot number (brass), top right the local
-- player's mastery stars (LevelRules.ATTR.Stars) or a mark (an eye on a form the player is trying out: a shop rental, a ✓), bottom left their form
-- level once past 0 (LevelRules.ATTR.Levels), bottom right a price after its coin or Cog. A faded tile is dimmed, a
-- locked one dimmed under a lock, a rimmed one (picked, held) rimmed in cream. Every tile, its picture and its dim
-- carry the form as their Form attribute, so holding one reads it in words (IconTips). Callers size the button
-- (square) and call `set` whenever something changes; it only repaints what did. The model wears the local player's
-- equipped skin for the form (CosmeticRules.ATTR.Equipped) unless the look names another (or false for none).
local Players = game:GetService("Players")

local Config = require(script.Parent.Config)
local CosmeticRules = require(script.Parent.CosmeticRules)
local Icons = require(script.Parent.Icons)
local LevelRules = require(script.Parent.LevelRules)
local Thumbnail = require(script.Parent.Thumbnail)
local Ui = require(script.Parent.Ui)

local COLOR = Ui.COLOR
-- How much of the way from the form's colour to the dark well colour a tile with a model is.
local TILE_DARK = 0.6
-- The surface edge's thickness and the corner rounding, as shares of the tile.
local EDGE = 0.09
local CORNER = 0.16
-- A badge's height in panel pixels (one Small line), how far it hangs over the tile's edge, and the lock's size
-- (a share of the tile).
local BADGE = 17
local OVERHANG = 3
local LOCK = 0.5
-- A shop good's icon, as a share of the tile.
local GOOD_ICON = 0.72
-- Its glow's rings (shares of the tile) and their see-through-ness.
local GLOW = { 0.95, 0.75 }
local GLOW_GLASS = { 0.85, 0.7 }
local DIM = 0.45
local LOCK_DIM = 0.3

export type Price = { icon: Icons.Kind, text: string, color: Color3? }

export type Look = {
	-- Top left: a key or slot number.
	key: string?,
	-- Bottom right: a price.
	price: Price?,
	-- Top right in place of the stars: a mark ("✓"; "" for nothing), or the Preview eye.
	mark: string?,
	preview: boolean?,
	-- Bottom left: the form level (default shown).
	level: boolean?,
	faded: boolean?,
	rimmed: boolean?,
	-- Dimmed under a lock (a closed slot, a locked form).
	locked: boolean?,
	-- An empty tile's text (default "+").
	empty: string?,
	-- The skin the model wears (default the local player's for the form; false for the plain look).
	skin: (string | false)?,
}

export type Tile = {
	button: TextButton,
	-- Shows form `id` (nil: an empty tile) the way `look` says.
	set: (id: string?, look: Look?) -> (),
}

local FormTile = {}

local function statsOf(id: string?): { displayName: string, color: Color3 }?
	if not id then
		return nil
	end
	return Config.DEFENSES[id] or Config.WEAPONS[id] or Config.GOODS[id]
end

-- "SP" for Spring Pad, "Sn" for Snare.
local function initials(name: string): string
	local words = string.split(name, " ")
	if #words > 1 then
		return string.upper(string.sub(words[1], 1, 1) .. string.sub(words[2], 1, 1))
	end
	return string.sub(name, 1, 1) .. string.lower(string.sub(name, 2, 2))
end

-- The local player's form levels and stars, decoded once per attribute value.
local levelsRaw: unknown, levels: { [string]: number } = nil, {}
local starsRaw: unknown, stars: { [string]: number } = nil, {}
local function levelOf(id: string): number
	local raw = Players.LocalPlayer:GetAttribute(LevelRules.ATTR.Levels)
	if raw ~= levelsRaw then
		levelsRaw, levels = raw, LevelRules.decode(raw)
	end
	return levels[id] or 0
end
local function starsOf(id: string): number
	local raw = Players.LocalPlayer:GetAttribute(LevelRules.ATTR.Stars)
	if raw ~= starsRaw then
		starsRaw, stars = raw, LevelRules.decodeStars(raw)
	end
	return stars[id] or 0
end

-- The local player's equipped skin for `id`, decoded once per attribute value.
local equippedRaw: unknown, equipped: { [string]: string } = nil, {}
local function equippedSkin(id: string): string?
	local raw = Players.LocalPlayer:GetAttribute(CosmeticRules.ATTR.Equipped)
	if raw ~= equippedRaw then
		equippedRaw, equipped = raw, CosmeticRules.decodeEquipped(raw)
	end
	return equipped[id]
end

local function pill(parent: Instance, name: string, background: Color3, text: Color3): TextLabel
	local label = Ui.label(parent, name, nil, "Small")
	label.BackgroundTransparency = 0.1
	label.BackgroundColor3 = background
	label.TextColor3 = text
	label.TextWrapped = false
	label.TextTruncate = Enum.TextTruncate.None
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(BADGE, BADGE)
	label.ZIndex = 5
	label.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 5)
	padding.PaddingRight = UDim.new(0, 5)
	padding.Parent = label
	return label
end

-- A tile button in `parent`; place and size it yourself (square).
function FormTile.new(parent: Instance, name: string): Tile
	local button = Instance.new("TextButton")
	button.Name = name
	button.AutoButtonColor = false
	button.BorderSizePixel = 0
	button.Text = ""
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(CORNER, 0)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button

	local edge = Instance.new("Frame")
	edge.Name = "Edge"
	edge.BorderSizePixel = 0
	edge.BackgroundColor3 = COLOR.Ink
	edge.BackgroundTransparency = 0.25
	edge.ZIndex = 2
	local edgeCorner = Instance.new("UICorner")
	edgeCorner.CornerRadius = UDim.new(0, 3)
	edgeCorner.Parent = edge
	edge.Parent = button
	local view = Thumbnail.new(button)
	view.Size = UDim2.fromScale(1, 1)
	view.ZIndex = 1
	local text = Ui.label(button, "Initials", nil, "Heading")
	text.Size = UDim2.fromScale(1, 1)
	text.TextStrokeTransparency = 1
	text.ZIndex = 2
	-- A shop good's icon in place of a model.
	local goodIcon = Icons.make(button, "Core", 24)
	goodIcon.Position = UDim2.fromScale(0.5, 0.5)
	goodIcon.Size = UDim2.fromScale(GOOD_ICON, GOOD_ICON)
	goodIcon.SizeConstraint = Enum.SizeConstraint.RelativeYY
	goodIcon.ZIndex = 2
	goodIcon.Visible = false
	-- A soft glow of the good's colour behind its icon.
	local glow: { Frame } = {}
	for i, across in GLOW do
		local ring = Instance.new("Frame")
		ring.Name = "Glow"
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(across, across)
		ring.SizeConstraint = Enum.SizeConstraint.RelativeYY
		ring.BackgroundTransparency = GLOW_GLASS[i]
		ring.BorderSizePixel = 0
		ring.ZIndex = 1
		ring.Visible = false
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.5, 0)
		round.Parent = ring
		ring.Parent = button
		table.insert(glow, ring)
	end
	local dim = Instance.new("Frame")
	dim.Name = "Dim"
	dim.BorderSizePixel = 0
	dim.BackgroundColor3 = COLOR.Ink
	dim.Size = UDim2.fromScale(1, 1)
	dim.ZIndex = 3
	dim.Visible = false
	local dimCorner = Instance.new("UICorner")
	dimCorner.CornerRadius = UDim.new(CORNER, 0)
	dimCorner.Parent = dim
	dim.Parent = button
	local lock = Icons.make(button, "Lock", 24)
	lock.Position = UDim2.fromScale(0.5, 0.5)
	lock.Size = UDim2.fromScale(LOCK, LOCK)
	lock.SizeConstraint = Enum.SizeConstraint.RelativeYY
	lock.ZIndex = 4
	lock.Visible = false

	local key = pill(button, "Key", COLOR.Brass, COLOR.Ink)
	Ui.fill(key, COLOR.Brass)
	key.TextStrokeTransparency = 1
	key.Position = UDim2.fromOffset(-OVERHANG, -OVERHANG)
	local mark = pill(button, "Mark", COLOR.Ink, COLOR.Coin)
	mark.AnchorPoint = Vector2.new(1, 0)
	mark.Position = UDim2.new(1, OVERHANG, 0, -OVERHANG)
	local eye = Instance.new("Frame")
	eye.Name = "Eye"
	eye.AnchorPoint = Vector2.new(1, 0)
	eye.Position = UDim2.new(1, OVERHANG, 0, -OVERHANG)
	eye.Size = UDim2.fromOffset(BADGE + 4, BADGE + 4)
	eye.BackgroundColor3 = COLOR.Ink
	eye.BackgroundTransparency = 0.1
	eye.ZIndex = 5
	eye.Visible = false
	local eyeCorner = Instance.new("UICorner")
	eyeCorner.CornerRadius = UDim.new(0.5, 0)
	eyeCorner.Parent = eye
	local eyeIcon = Icons.make(eye, "Preview", BADGE)
	eyeIcon.Position = UDim2.fromScale(0.5, 0.5)
	eyeIcon.ZIndex = 6
	eye.Parent = button
	local level = pill(button, "Level", COLOR.Ink, COLOR.Cream)
	level.AnchorPoint = Vector2.new(0, 1)
	level.Position = UDim2.new(0, -OVERHANG, 1, OVERHANG)
	local priceBack = Instance.new("Frame")
	priceBack.Name = "PriceBack"
	priceBack.AnchorPoint = Vector2.new(1, 1)
	priceBack.Position = UDim2.new(1, OVERHANG, 1, OVERHANG)
	priceBack.Size = UDim2.fromOffset(0, BADGE)
	priceBack.AutomaticSize = Enum.AutomaticSize.X
	priceBack.BackgroundColor3 = COLOR.Ink
	priceBack.BackgroundTransparency = 0.1
	priceBack.ZIndex = 5
	priceBack.Visible = false
	local priceCorner = Instance.new("UICorner")
	priceCorner.CornerRadius = UDim.new(0.5, 0)
	priceCorner.Parent = priceBack
	local pricePad = Instance.new("UIPadding")
	pricePad.PaddingLeft = UDim.new(0, 3)
	pricePad.PaddingRight = UDim.new(0, 6)
	pricePad.Parent = priceBack
	priceBack.Parent = button
	local price = Icons.tag(priceBack, "Price", "Small")
	price.frame.Size = UDim2.fromOffset(0, BADGE)
	price.label.Size = UDim2.fromOffset(0, BADGE)
	for _, object in price.frame:GetDescendants() do
		if object:IsA("GuiObject") then
			object.ZIndex = 6
		end
	end
	price.frame.ZIndex = 6

	local shown: string | false | nil = nil
	local shownSkin: string? = nil
	local function paint(id: string?, skin: string?, eager: boolean)
		shown = id or false
		shownSkin = skin
		for _, object in { button, view, dim } :: { Instance } do
			object:SetAttribute("Form", id)
		end
		local stats = statsOf(id)
		local defense = id and Config.DEFENSES[id]
		local good = id and Config.GOODS[id]
		local modelled = Thumbnail.has(id)
		Ui.fill(
			button,
			if not stats
				then COLOR.WoodDark
				elseif modelled or good then stats.color:Lerp(COLOR.WoodDark, TILE_DARK)
				else stats.color
		)
		Thumbnail.show(view, if modelled then id else nil, skin, eager)
		text.Visible = not modelled and not good
		goodIcon.Visible = good ~= nil
		for _, ring in glow do
			ring.Visible = good ~= nil
			if good then
				ring.BackgroundColor3 = good.color
			end
		end
		if good then
			-- Its parts sit over the tile (Icons.paint stacks them on the icon's ZIndex).
			Icons.paint(goodIcon, good.icon :: Icons.Kind)
		end
		text.TextColor3 = if stats then COLOR.Ink else COLOR.BrassDark
		edge.Visible = defense ~= nil
		if defense then
			-- Its first surface: floor = bottom edge, wall = left edge, ceiling = top edge.
			local surface = defense.surfaces[1]
			local floor = surface == "Floor"
			edge.AnchorPoint = if floor then Vector2.new(0, 1) else Vector2.zero
			edge.Position = UDim2.fromScale(0, if floor then 1 else 0)
			edge.Size = if surface == "Wall" then UDim2.fromScale(EDGE, 1) else UDim2.fromScale(1, EDGE)
		end
	end

	local function set(id: string?, look: Look?)
		local options: Look = look or {}
		local skin: string? = nil
		if options.skin then
			skin = options.skin
		elseif options.skin == nil and id then
			skin = equippedSkin(id)
		end
		if shown ~= (id or false) or shownSkin ~= skin then
			-- A tile showing its own look (no skin asked for: the loadout, the shop) gets its picture early.
			paint(id, skin, options.skin == nil)
		end
		local stats = statsOf(id)
		text.Text = if stats then initials(stats.displayName) else (options.empty or "+")
		if not stats then
			text.Visible = true
		end
		local rimmed = options.rimmed == true
		Ui.rim(stroke, if rimmed then COLOR.Cream else nil)
		stroke.Thickness = if rimmed then 2.5 else 1.5
		local locked = options.locked == true
		dim.Visible = locked or options.faded == true
		dim.BackgroundTransparency = if locked then LOCK_DIM else DIM
		lock.Visible = locked

		key.Visible = options.key ~= nil
		key.Text = options.key or ""
		local starCount = if id then starsOf(id) else 0
		local markText = options.mark or (if starCount > 0 then `★{starCount}` else nil)
		eye.Visible = options.preview == true
		mark.Visible = markText ~= nil and markText ~= "" and not eye.Visible
		mark.Text = markText or ""
		local formLevel = if id and options.level ~= false then levelOf(id) else 0
		level.Visible = formLevel > 0
		level.Text = `Lv{formLevel}`
		local cost = options.price
		priceBack.Visible = cost ~= nil
		if cost then
			price.set(cost.icon, cost.text)
			price.label.TextColor3 = cost.color or (if cost.icon == "Cog" then COLOR.Brass else COLOR.Coin)
		end
	end

	button.Parent = parent
	set(nil)
	return { button = button, set = set }
end

return FormTile
