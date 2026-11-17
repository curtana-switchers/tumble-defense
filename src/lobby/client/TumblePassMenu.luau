--!strict
-- Lobby: the Tumble Pass menu (phone-first). The header row shows the tier reached and the XP into the next. Under
-- it a line on where pass XP comes from and the pass button (its Robux price, RequestBuyTumblePass; "Pass owned"
-- once the player attribute Products.passAttr shows it). Then a sideways row of tier columns, each a free card over a
-- pass card with the reward's icon, its Cogs and what it gives, reached ones green, the next tier's label tagged,
-- pass cards locked while the pass isn't owned; the last column is every tier past the track. It opens scrolled to
-- the next tier; tap a card for its reward in words. Reads the player attribute TumblePassRules.ATTR
-- (Common.TumblePass). LobbyHud opens and closes it (`new`).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TumblePassRules = require(ReplicatedStorage.Shared.TumblePassRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local WIDTH = 620
-- The pass button.
local PASS_WIDTH = 220
-- The track's row labels on the left, then the tier columns: COLUMN wide, a LABEL line over two CARD-tall cards.
local ROW_LABEL = 52
local COLUMN = 116
local LABEL = 18
local CARD = 60
local CARD_ICON = 22

export type Menu = {
	menu: Frame,
	close: TextButton,
	-- Call when it opens: scrolls to the next tier.
	opened: () -> (),
}

local TumblePassMenu = {}

local function card(parent: Instance, name: string): (TextButton, UIStroke)
	local frame = Instance.new("TextButton")
	frame.Name = name
	frame.Text = ""
	frame.AutoButtonColor = false
	Ui.fill(frame, COLOR.WoodLight)
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	Ui.rim(stroke, COLOR.BrassDark)
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
	frame.Parent = parent
	return frame, stroke
end

local function iconOf(reward: TumblePassRules.Reward): Icons.Kind
	local first = reward.cosmetics[1] and Config.COSMETICS[reward.cosmetics[1]]
	if first and first.kind == "Emote" then
		return "Emote"
	elseif first then
		return "Palette"
	elseif reward.title then
		return "Medal"
	end
	return "Cog"
end

-- What `reward` gives besides Cogs, in words ("" for Cogs only): the first, then "+N" for the rest (2026-11-16: two
-- names don't fit a card on a phone).
local function itemsOf(reward: TumblePassRules.Reward): string
	local words = {}
	for _, id in reward.cosmetics do
		local cosmetic = Config.COSMETICS[id]
		table.insert(words, if cosmetic then cosmetic.name else id)
	end
	if reward.title then
		table.insert(words, `{Config.TITLES[reward.title]} title`)
	end
	if #words > 1 then
		return `{words[1]} +{#words - 1}`
	end
	return words[1] or ""
end

-- Builds the menu (hidden) in `gui`.
function TumblePassMenu.new(gui: ScreenGui): Menu
	local player = Players.LocalPlayer
	local buyPass = Remotes.get("RequestBuyTumblePass")

	local menu = Ui.menu(gui, "Pass", string.upper(Config.TUMBLE_PASS.name))
	Icons.menuIcon(menu, "Pass")
	menu.Visible = false
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)
	local progress = Icons.tagList(menu, "Progress", "Heading", true)
	progress.frame.AnchorPoint = Vector2.new(0, 0.5)
	progress.frame.Position = UDim2.fromOffset(Ui.PAD + 4, Ui.PAD + Ui.TOUCH / 2)
	progress.frame.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - Ui.TOUCH - 2 * Ui.GAP, 0)

	local top = Ui.HEADER
	local passButton = Ui.button(menu, "Pass", "")
	passButton.AnchorPoint = Vector2.new(1, 0)
	passButton.Position = UDim2.new(1, -Ui.PAD, 0, top)
	passButton.Size = UDim2.fromOffset(PASS_WIDTH, Ui.TOUCH)
	local how = Ui.label(menu, "How", "Every run and daily goal fills the tiers", "Small")
	how.Position = UDim2.fromOffset(Ui.PAD, top)
	how.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - PASS_WIDTH - Ui.GAP, Ui.TOUCH)
	how.TextXAlignment = Enum.TextXAlignment.Left
	how.TextColor3 = COLOR.Brass
	local body = top + Ui.TOUCH + Ui.GAP

	-- Tiers: the row labels, then the columns scrolling sideways.
	local trackHeight = LABEL + 2 * CARD + Ui.GAP
	local rowLabels = Instance.new("Frame")
	rowLabels.Name = "Rows"
	rowLabels.BackgroundTransparency = 1
	rowLabels.Position = UDim2.fromOffset(Ui.PAD, body)
	rowLabels.Size = UDim2.fromOffset(ROW_LABEL, trackHeight)
	rowLabels.Parent = menu
	for index, text in { "FREE", "PASS" } do
		local label = Ui.label(rowLabels, text, text, "Small")
		label.Position = UDim2.fromOffset(0, LABEL + (index - 1) * (CARD + Ui.GAP))
		label.Size = UDim2.fromOffset(ROW_LABEL, CARD)
		label.TextColor3 = COLOR.Brass
	end
	local tierList = Ui.scroller(menu, "Tiers")
	tierList.ScrollingDirection = Enum.ScrollingDirection.XY
	tierList.Position = UDim2.fromOffset(Ui.PAD + ROW_LABEL + Ui.GAP, body)

	type Card = { button: TextButton, stroke: UIStroke, lock: Frame?, cogs: Icons.Tag }
	type Column = { label: TextLabel, free: Card, paid: Card }
	local columns: { Column } = {}
	local function buildCard(parent: Instance, name: string, y: number, paid: boolean): Card
		local button, stroke = card(parent, name)
		button.Position = UDim2.fromOffset(0, y)
		button.Size = UDim2.fromOffset(COLUMN, CARD)
		local icon = Icons.make(button, "Cog", CARD_ICON)
		icon.Name = "Icon"
		icon.Position = UDim2.fromOffset(6 + CARD_ICON / 2, 4 + CARD_ICON / 2)
		local cogs = Icons.tag(button, "Cogs", "Small")
		cogs.frame.AnchorPoint = Vector2.new(1, 0)
		cogs.frame.Position = UDim2.new(1, -6, 0, 6)
		cogs.label.TextColor3 = COLOR.Brass
		local item = Ui.label(button, "Item", "", "Small")
		item.Position = UDim2.fromOffset(4, CARD_ICON + 6)
		item.Size = UDim2.new(1, -8, 0, CARD - CARD_ICON - 8)
		item.TextYAlignment = Enum.TextYAlignment.Top
		local lock = nil
		if paid then
			lock = Icons.make(button, "Lock", 18)
			lock.Position = UDim2.new(1, -14, 1, -14)
		end
		return { button = button, stroke = stroke, lock = lock, cogs = cogs }
	end
	local function setCard(entry: Card, reward: TumblePassRules.Reward?, text: string?)
		local icon = entry.button:FindFirstChild("Icon") :: Frame
		local item = entry.button:FindFirstChild("Item") :: TextLabel
		if not reward then
			icon.Visible = false
			entry.cogs.set(nil, "")
			item.Text = text or "—"
			return
		end
		icon.Visible = true
		Icons.paint(icon, iconOf(reward))
		entry.cogs.set(if reward.cogs > 0 then "Cog" else nil, if reward.cogs > 0 then `+{reward.cogs}` else "")
		local items = itemsOf(reward)
		item.Text = text or (if items == "" then "Cogs" else items)
		entry.button.Activated:Connect(function()
			local words = TumblePassRules.describe(reward)
			local where = if reward.track == "paid" then `Pass tier {reward.tier}` else `Free tier {reward.tier}`
			Ui.toast(`{where} · {if words == "" then "Nothing" else words}`)
		end)
	end
	-- Builds the columns.
	do
		local tiers = TumblePassRules.tiers()
		for tier = 1, tiers + 1 do
			local column = Instance.new("Frame")
			column.Name = `Tier{tier}`
			column.BackgroundTransparency = 1
			column.Position = UDim2.fromOffset(2 + (tier - 1) * (COLUMN + Ui.GAP), 2)
			column.Size = UDim2.fromOffset(COLUMN, trackHeight)
			column.Parent = tierList
			local label = Ui.label(column, "Tier", if tier > tiers then `Tier {tiers + 1}+` else `Tier {tier}`, "Small")
			label.Size = UDim2.fromOffset(COLUMN, LABEL)
			local free = buildCard(column, "Free", LABEL, false)
			local paid = buildCard(column, "Paid", LABEL + CARD + Ui.GAP, true)
			if tier > tiers then
				local bonus = TumblePassRules.reward("free", tier)
				setCard(free, bonus, `+{bonus.cogs} Cogs every tier`)
				setCard(paid, nil, "—")
			else
				setCard(free, TumblePassRules.reward("free", tier))
				setCard(paid, TumblePassRules.reward("paid", tier))
			end
			columns[tier] = { label = label, free = free, paid = paid }
		end
		local built = tiers + 1
		tierList.CanvasSize = UDim2.fromOffset(4 + built * (COLUMN + Ui.GAP) - Ui.GAP, trackHeight + 4)
	end

	local reached = 0

	local function fit()
		local full = body + trackHeight + 2 * Ui.PAD + 4
		local height = math.min(Ui.fitHeight(), full)
		menu.Size = UDim2.fromOffset(WIDTH, height)
		local inside = height - body - Ui.PAD
		tierList.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - ROW_LABEL - Ui.GAP, inside)
		rowLabels.Size = UDim2.fromOffset(ROW_LABEL, math.min(trackHeight, inside))
	end

	local function refresh()
		local xp = TumblePassRules.decode(player:GetAttribute(TumblePassRules.ATTR.Xp))
		local owned = player:GetAttribute(Products.passAttr(TumblePassRules.KEY)) == true
		passButton.Text = if owned
			then "Pass owned ✓"
			else `{Config.PASSES[TumblePassRules.KEY].name} · {Products.priceText("Pass", TumblePassRules.KEY)}`
		Ui.paint(passButton, if owned then COLOR.Good else COLOR.Robux, not owned)
		local tier, into, need = TumblePassRules.tier(xp)
		progress.set({
			{ icon = "Pass", text = `Tier {tier}` },
			{ icon = "Xp", text = `{into}/{need}` },
		})
		reached = tier
		local tiers = TumblePassRules.tiers()
		for index, column in columns do
			local past = index > tiers
			local done = not past and index <= tier
			local upcoming = if past then tier >= tiers else index == tier + 1
			column.label.Text = if past
				then `Tier {tiers + 1}+`
				elseif done then `Tier {index} ✓`
				elseif upcoming then `Tier {index} · NEXT`
				else `Tier {index}`
			column.label.TextColor3 = if upcoming then COLOR.Cream elseif done then COLOR.Health else COLOR.Brass
			for _, entry in { column.free, column.paid } do
				local paid = entry == column.paid
				local locked = paid and not owned
				local got = done and not locked
				Ui.fill(entry.button, if got then COLOR.Good elseif locked then COLOR.WoodDark else COLOR.WoodLight)
				Ui.rim(entry.stroke, if upcoming then COLOR.Cream elseif got then COLOR.Brass else COLOR.BrassDark)
				entry.stroke.Thickness = if upcoming then 3 else 2
				if entry.lock then
					entry.lock.Visible = locked and not past
				end
			end
		end
	end

	passButton.Activated:Connect(function()
		local key = TumblePassRules.KEY
		if player:GetAttribute(Products.passAttr(key)) == true then
			return
		end
		local why = Products.unavailable("Pass", key)
		if why then
			Ui.toast(why)
		else
			buyPass:FireServer()
		end
	end)

	refresh()
	fit()
	Ui.onScale(fit)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	player:GetAttributeChangedSignal(TumblePassRules.ATTR.Xp):Connect(refresh)
	player:GetAttributeChangedSignal(Products.passAttr(TumblePassRules.KEY)):Connect(refresh)

	return {
		menu = menu,
		close = close,
		opened = function()
			refresh()
			fit()
			local first = math.clamp(reached - 1, 0, #columns - 1)
			tierList.CanvasPosition = Vector2.new(first * (COLUMN + Ui.GAP), 0)
		end,
	}
end

return TumblePassMenu
