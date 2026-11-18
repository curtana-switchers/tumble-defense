--!strict
-- Client only: thread cards in a trading-card binder (user 2026-11-18), shared by the Codex's Threads tab (CodexMenu)
-- and the Practice Yard's THREADS tab (PracticeMenu). A leather page with ring holes down its spine and a grid of
-- clear plastic sleeves, as many as fit (cards at least MIN_CARD wide, PerkCard's 5:3), ‹ and › at its sides to turn
-- the page and "2/5" under ›. A found thread's sleeve holds its card face (PerkCard; a held one ticked, its step
-- shown, with a green rim), holding it reads all of it (PerkRows.tip); a thread not found yet holds a card back:
-- a lock, "???" and how to find it. Only one page of faces is ever built; turning a page repaints them.
local Config = require(script.Parent.Config)
local IconTips = require(script.Parent.IconTips)
local Icons = require(script.Parent.Icons)
local PerkCard = require(script.Parent.PerkCard)
local PerkRows = require(script.Parent.PerkRows)
local Types = require(script.Parent.Types)
local Ui = require(script.Parent.Ui)

local COLOR = Ui.COLOR
-- A card's least width, the side arrows' width, the spine (ring holes) and a sleeve's lip around its card.
local MIN_CARD = 180
local ARROW = 44
local SPINE = 16
local RING = 8
local LIP = 3
local PAGE_HEIGHT = 18
-- Sleeves shorter than this hold compact cards.
local COMPACT = 140
local LEATHER = Color3.fromRGB(58, 36, 24)

export type Item = {
	card: Types.PerkCard,
	found: boolean,
	-- The step held (0 or nil: not held): a held card is ticked and shows that step.
	held: number?,
	-- In place of the card's own target and slot texts (the Codex: what it goes on), and the weapon its picture shows
	-- in place of the holder's.
	target: string?,
	weapon: Types.WeaponId?,
	slot: string?,
	onTap: (() -> ())?,
}

export type Binder = {
	frame: Frame,
	-- Fills the binder (keeps the page when it still exists).
	set: (items: { Item }, holding: PerkCard.Holding) -> (),
	-- Lays it out `size` big (panel pixels).
	layout: (size: Vector2) -> (),
	-- Back to page 1.
	first: () -> (),
}

local ThreadBinder = {}

local function corner(object: GuiObject, radius: number)
	local made = Instance.new("UICorner")
	made.CornerRadius = UDim.new(0, radius)
	made.Parent = object
end

-- A sleeve: its plastic, its card face and its card back (for a thread not found yet, `hint` how to find it).
type Sleeve = { frame: Frame, face: PerkCard.View, back: Frame }

local function makeSleeve(parent: Instance, index: number, hint: string): Sleeve
	local frame = Instance.new("Frame")
	frame.Name = `Sleeve{index}`
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	frame.BackgroundTransparency = 0.9
	frame.BorderSizePixel = 0
	corner(frame, 6)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = 0.6
	stroke.Thickness = 1
	stroke.Parent = frame
	frame.Parent = parent
	local face = PerkCard.make(frame, "Card")
	face.button.Position = UDim2.fromOffset(LIP, LIP)
	face.button.Size = UDim2.new(1, -2 * LIP, 1, -2 * LIP)
	-- The card back: dark wood, a brass rim, a lock, "???" and the hint.
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Position = face.button.Position
	back.Size = face.button.Size
	Ui.fill(back, COLOR.WoodDark)
	back.BorderSizePixel = 0
	corner(back, 8)
	local rim = Instance.new("UIStroke")
	rim.Color = COLOR.Brass
	rim.Thickness = 2
	rim.Parent = back
	local lock = Icons.make(back, "Lock", 32)
	lock.Position = UDim2.fromScale(0.5, 0.32)
	local unknown = Ui.label(back, "Name", "???", "Heading")
	unknown.AnchorPoint = Vector2.new(0.5, 0)
	unknown.Position = UDim2.fromScale(0.5, 0.5)
	unknown.Size = UDim2.new(1, -2 * Ui.PAD, 0, 22)
	unknown.TextColor3 = COLOR.Brass
	local line = Ui.label(back, "Hint", hint, "Small")
	line.AnchorPoint = Vector2.new(0.5, 0)
	line.Position = UDim2.new(0.5, 0, 0.5, 22)
	line.Size = UDim2.new(1, -2 * Ui.PAD, 0.5, -24)
	line.TextYAlignment = Enum.TextYAlignment.Top
	back.Parent = frame
	-- A sheen across the plastic, over the card.
	local sheen = Instance.new("Frame")
	sheen.Name = "Sheen"
	sheen.BackgroundColor3 = Color3.new(1, 1, 1)
	sheen.BackgroundTransparency = 0.94
	sheen.BorderSizePixel = 0
	sheen.Size = UDim2.fromScale(1, 0.4)
	sheen.Active = false
	sheen.ZIndex = 3
	corner(sheen, 6)
	sheen.Parent = frame
	return { frame = frame, face = face, back = back }
end

-- A binder in `parent` named `name`; `hint` is how a thread not found yet is found. Place and size its frame with
-- `layout`.
function ThreadBinder.new(parent: Instance, name: string, hint: string): Binder
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundColor3 = LEATHER
	frame.BorderSizePixel = 0
	corner(frame, 10)
	local stitch = Instance.new("UIStroke")
	stitch.Color = COLOR.Brass
	stitch.Transparency = 0.5
	stitch.Thickness = 2
	stitch.Parent = frame
	frame.Parent = parent
	local spine = Instance.new("Frame")
	spine.Name = "Spine"
	spine.BackgroundTransparency = 1
	spine.Parent = frame
	local rings: { Frame } = {}
	for at = 1, 3 do
		local ring = Instance.new("Frame")
		ring.Name = `Ring{at}`
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Size = UDim2.fromOffset(RING, RING)
		ring.BackgroundColor3 = Color3.fromRGB(24, 16, 12)
		ring.BorderSizePixel = 0
		corner(ring, RING)
		local brass = Instance.new("UIStroke")
		brass.Color = COLOR.Brass
		brass.Thickness = 2
		brass.Parent = ring
		ring.Parent = spine
		rings[at] = ring
	end
	local previous = Ui.button(frame, "Previous", "‹", "Title")
	local nextPage = Ui.button(frame, "Next", "›", "Title")
	local pageLabel = Ui.label(frame, "Page", "", "Small")
	pageLabel.TextColor3 = COLOR.Brass
	local grid = Instance.new("Frame")
	grid.Name = "Sleeves"
	grid.BackgroundTransparency = 1
	grid.Parent = frame

	local sleeves: { Sleeve } = {}
	local items: { Item } = {}
	local holding: PerkCard.Holding = { set = { threads = {}, specs = {}, boons = {} }, dares = {} }
	local page = 1
	local columns, rows = 1, 1
	-- The rows of each sleeve's card for its hold tip.
	local tips: { [GuiObject]: () -> IconTips.Tip? } = {}

	local function perPage(): number
		return columns * rows
	end
	local function pages(): number
		return math.max(1, math.ceil(#items / perPage()))
	end

	local function paint()
		page = math.clamp(page, 1, pages())
		pageLabel.Text = `{page}/{pages()}`
		Ui.paint(previous, nil, page > 1)
		Ui.paint(nextPage, nil, page < pages())
		local first = (page - 1) * perPage()
		for at, sleeve in sleeves do
			local item = items[first + at]
			sleeve.frame.Visible = at <= perPage()
			sleeve.face.button.Visible = item ~= nil and item.found
			sleeve.back.Visible = item ~= nil and not item.found
			if not item or not item.found then
				continue
			end
			local held = item.held or 0
			local card = { perk = item.card.perk, form = item.card.form, step = math.max(held, 1) }
			local face = sleeve.face
			local own = if item.weapon
				then { set = holding.set, weapon = item.weapon, dares = holding.dares }
				else holding
			local all = PerkCard.paint(face, card, own, if held > 0 then "✓ " else "", false)
			if item.target then
				face.target.Text = item.target
			end
			if item.slot then
				face.slot.Text = item.slot
			end
			-- A short sleeve (the lane menu fits a phone sideways): no picture or target (the chip above says what
			-- it's for): the name across the card, the big number under it, then the sentence.
			local compact = sleeve.frame.Size.Y.Offset < COMPACT
			face.art.Visible = not compact
			face.target.Visible = not compact
			local top = PerkCard.RIBBON + 2
			if compact then
				face.name.Position = UDim2.fromOffset(Ui.PAD, top)
				face.name.Size = UDim2.new(1, -2 * Ui.PAD, 0, 22)
				face.big.AnchorPoint = Vector2.new(1, 0)
				face.big.Position = UDim2.new(1, -Ui.PAD, 0, top + 20)
				face.big.Size = UDim2.new(1, -2 * Ui.PAD, 0, 26)
				face.big.TextXAlignment = Enum.TextXAlignment.Left
				face.line.Position = UDim2.fromOffset(Ui.PAD, top + 46)
				face.rows.frame.Position = UDim2.fromOffset(Ui.PAD, top + 82)
			elseif face.big.AnchorPoint.X > 0 then
				-- Back to PerkCard.make's layout (the binder grew).
				local besideX = Ui.PAD + PerkCard.ART + Ui.GAP
				local artTop = PerkCard.RIBBON + 4
				face.name.Position = UDim2.fromOffset(besideX, artTop - 2)
				face.name.Size = UDim2.new(1, -besideX - Ui.PAD, 0, 22)
				face.big.AnchorPoint = Vector2.zero
				face.big.Position = UDim2.fromOffset(Ui.PAD, artTop + PerkCard.ART + 2)
				face.big.Size = UDim2.new(1, -2 * Ui.PAD, 0, 28)
				face.big.TextXAlignment = Enum.TextXAlignment.Left
				face.line.Position = UDim2.fromOffset(Ui.PAD, artTop + PerkCard.ART + 30)
			end
			local stroke = face.button:FindFirstChildOfClass("UIStroke")
			if stroke then
				Ui.rim(stroke, if held > 0 then COLOR.Good else nil)
			end
			local stats = Config.PERKS[card.perk]
			tips[face.button] = function()
				return PerkRows.tip(
					if stats.applies == "You" then "Boon" else stats.kind,
					PerkCard.name(card),
					all,
					stats.line
				)
			end
		end
		task.defer(function()
			for at, sleeve in sleeves do
				if at <= perPage() and sleeve.face.button.Visible then
					PerkCard.fit(sleeve.face)
				end
			end
		end)
	end

	local function sleeveAt(button: GuiObject): number?
		for at, sleeve in sleeves do
			if sleeve.face.button == button then
				return at
			end
		end
		return nil
	end
	local function ensure(count: number)
		for at = #sleeves + 1, count do
			local sleeve = makeSleeve(grid, at, hint)
			local button = sleeve.face.button
			IconTips.hold(button, function()
				local tip = tips[button]
				return if tip then tip() else nil
			end)
			button.Activated:Connect(function()
				if IconTips.wasHold() then
					return
				end
				local index = sleeveAt(button)
				local item = index and items[(page - 1) * perPage() + index]
				if item and item.found and item.onTap then
					item.onTap()
				end
			end)
			sleeves[at] = sleeve
		end
	end

	local laidOut = Vector2.new(0, 0)
	local function layout(size: Vector2)
		laidOut = size
		frame.Size = UDim2.fromOffset(size.X, size.Y)
		spine.Position = UDim2.fromOffset(0, 0)
		spine.Size = UDim2.fromOffset(SPINE, size.Y)
		for at, ring in rings do
			ring.Position = UDim2.fromScale(0.5, at / (#rings + 1))
		end
		local inner = size.Y - 2 * Ui.PAD
		local arrowHeight = math.min(Ui.TOUCH, inner - PAGE_HEIGHT)
		previous.Size = UDim2.fromOffset(ARROW, arrowHeight)
		previous.Position = UDim2.fromOffset(SPINE, (size.Y - arrowHeight) / 2)
		nextPage.Size = UDim2.fromOffset(ARROW, arrowHeight)
		nextPage.Position = UDim2.fromOffset(size.X - Ui.PAD - ARROW, (size.Y - arrowHeight) / 2)
		pageLabel.Size = UDim2.fromOffset(ARROW, PAGE_HEIGHT)
		pageLabel.Position = UDim2.fromOffset(size.X - Ui.PAD - ARROW, (size.Y + arrowHeight) / 2)
		-- The sleeves between the arrows: as many columns as keep a card MIN_CARD wide, then as many rows as fit
		-- cards that wide (cards shrink to fit one row when even that won't).
		local left = SPINE + ARROW + Ui.GAP
		local width = size.X - left - Ui.GAP - ARROW - Ui.PAD
		columns = math.max(1, math.floor((width + Ui.GAP) / (MIN_CARD + Ui.GAP)))
		local cardWidth = (width - (columns - 1) * Ui.GAP) / columns
		local cardHeight = cardWidth * PerkCard.ASPECT
		rows = math.max(1, math.floor((inner + Ui.GAP) / (cardHeight + Ui.GAP)))
		if cardHeight > inner then
			cardHeight = inner
			cardWidth = cardHeight / PerkCard.ASPECT
		end
		local gridWidth = columns * cardWidth + (columns - 1) * Ui.GAP
		local gridHeight = rows * cardHeight + (rows - 1) * Ui.GAP
		grid.Position = UDim2.fromOffset(left + (width - gridWidth) / 2, (size.Y - gridHeight) / 2)
		grid.Size = UDim2.fromOffset(gridWidth, gridHeight)
		ensure(columns * rows)
		for at, sleeve in sleeves do
			local column, row = (at - 1) % columns, (at - 1) // columns
			sleeve.frame.Position =
				UDim2.fromOffset(math.floor(column * (cardWidth + Ui.GAP)), math.floor(row * (cardHeight + Ui.GAP)))
			sleeve.frame.Size = UDim2.fromOffset(math.floor(cardWidth), math.floor(cardHeight))
		end
		paint()
	end

	previous.Activated:Connect(function()
		if page > 1 then
			page -= 1
			paint()
		end
	end)
	nextPage.Activated:Connect(function()
		if page < pages() then
			page += 1
			paint()
		end
	end)

	return {
		frame = frame,
		set = function(list: { Item }, now: PerkCard.Holding)
			items, holding = list, now
			if laidOut.X > 0 then
				paint()
			end
		end,
		layout = layout,
		first = function()
			page = 1
			paint()
		end,
	}
end

return ThreadBinder
