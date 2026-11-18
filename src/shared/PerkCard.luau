--!strict
-- One perk card's face, shared by the perk pick (PerkMenu), the Testing menu's Threads tab (SandboxMenu) and the thread
-- binders (ThreadBinder: the Codex, the Practice Yard's lane menu): a
-- trading card with its rarity ribbon (Common, Rare or Dare: the ribbon, rim and colour) and slot text, a picture
-- (the trap or weapon it goes on, else its icon) with its name and what it goes on beside it, then the big number,
-- the plain sentence and the rows it changes on that item, before and after (PerkRows), cut at the card's bottom.
-- `make` builds it, laid out once (its insides stretch with the card); `paint` fills it for a card.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Icons = require(ReplicatedStorage.Shared.Icons)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local Thumbnail = require(ReplicatedStorage.Shared.Thumbnail)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)

local PerkRows = require(script.Parent.PerkRows)

local COLOR = Ui.COLOR

local PerkCard = {}

-- The ribbon's height and the picture's size; a card's height over its width (5:3, playtest 2026-11-09).
PerkCard.RIBBON = 24
PerkCard.ART = 40
PerkCard.ASPECT = 3 / 5
-- Room kept at a card's bottom for its "…".
local MORE_HEIGHT = 18

-- Each rarity's ribbon and badge colour (PerksView too); a card's own colour and the words on its ribbon.
PerkCard.KIND_COLOR = {
	Common = COLOR.Blue,
	Rare = COLOR.Coin,
	Dare = COLOR.Bad,
} :: { [Types.PerkKind]: Color3 }
PerkCard.CARD_COLOR = {
	Common = COLOR.Wood,
	Rare = Color3.fromRGB(104, 76, 24),
	Dare = Color3.fromRGB(86, 34, 28),
} :: { [Types.PerkKind]: Color3 }
local KIND_WORD: { [Types.PerkKind]: string } = { Common = "COMMON", Rare = "★ RARE", Dare = "DARE" }

export type View = {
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
	rows: PerkRows.View,
}

-- What the player holds while a card is painted: their perks, weapon and the team's Dares.
export type Holding = {
	set: Types.PerkSet,
	weapon: Types.WeaponId?,
	dares: { Types.PerkId },
}

-- A blank card named `name` in `parent`; size and place its button yourself.
function PerkCard.make(parent: Instance, name: string): View
	local button = Ui.button(parent, name)
	button.Text = ""
	Ui.fill(button, COLOR.Wood)
	button.ClipsDescendants = true
	local padding = button:FindFirstChildOfClass("UIPadding")
	if padding then
		padding:Destroy()
	end
	local ribbon = Ui.label(button, "Ribbon", nil, "Small")
	ribbon.Size = UDim2.new(1, 0, 0, PerkCard.RIBBON)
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
	local title = Ui.label(button, "Name", nil, "Heading")
	title.TextWrapped = false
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

	local pad = Ui.PAD
	local top = PerkCard.RIBBON + 4
	local side = PerkCard.ART
	art.Position = UDim2.fromOffset(pad, top)
	art.Size = UDim2.fromOffset(side, side)
	local besideX = pad + side + Ui.GAP
	title.Position = UDim2.fromOffset(besideX, top - 2)
	title.Size = UDim2.new(1, -besideX - pad, 0, 22)
	title.TextXAlignment = Enum.TextXAlignment.Left
	target.Position = UDim2.fromOffset(besideX, top + 20)
	target.Size = UDim2.new(1, -besideX - pad, 0, 18)
	target.TextXAlignment = Enum.TextXAlignment.Left
	big.Position = UDim2.fromOffset(pad, top + side + 2)
	big.Size = UDim2.new(1, -2 * pad, 0, 28)
	big.TextXAlignment = Enum.TextXAlignment.Left
	line.Position = UDim2.fromOffset(pad, top + side + 30)
	line.Size = UDim2.new(1, -2 * pad, 0, 34)
	line.TextXAlignment = Enum.TextXAlignment.Left
	rows.frame.Position = UDim2.fromOffset(pad, top + side + 66)
	rows.frame.Size = UDim2.new(1, -2 * pad, 0, 0)
	more.Position = UDim2.new(1, -pad, 1, 0)
	return {
		button = button,
		more = more,
		ribbon = ribbon,
		slot = slot,
		art = art,
		picture = picture,
		icon = icon,
		name = title,
		target = target,
		big = big,
		line = line,
		rows = rows,
	}
end

-- A card's name, with its step (I, II, III) for a thread that has steps.
function PerkCard.name(card: Types.PerkCard): string
	local name = Config.PERKS[card.perk].displayName
	return if PerkRules.maxStep(card.perk) > 1 then `{name} {PerkRules.numeral(card.step or 1)}` else name
end

-- What a card goes on and its slot text, for a player holding `holding`.
function PerkCard.describe(card: Types.PerkCard, holding: Holding): (string, string)
	local stats = Config.PERKS[card.perk]
	if stats.kind == "Dare" then
		local held = PerkRules.stacks(holding.dares, card.perk)
		return if held > 0 then `Team has it ×{held}, stacks` else "Everyone faces it", "Team"
	elseif stats.applies == "You" then
		return "For you", "Whole run"
	end
	local slots = Config.THREAD_SLOTS
	if card.form then
		return Config.DEFENSES[card.form].displayName,
			`{PerkRules.slotsUsed(holding.set.specs[card.form])}/{slots} slots`
	end
	local weapon = holding.weapon
	local used = 0
	for _, entry in PerkRules.collapse(holding.set.threads) do
		if weapon and PerkRules.fitsWeapon(entry.perk, weapon) then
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
function PerkCard.rows(card: Types.PerkCard, holding: Holding): ({ PerkRules.Row }, { PerkRules.Row })
	local specs = card.form and holding.set.specs[card.form]
	local tier = if card.form then placedTier(card.form) else nil
	local all = PerkRules.rows(card, holding.weapon, specs, tier, PerkRows.killPay())
	local shown = if Config.PERKS[card.perk].kind == "Dare"
		then all
		else PerkRules.changeRows(card, holding.weapon, specs, tier)
	return all, shown
end

-- Fills `view` with `card` for a player holding `holding`, its ribbon led by `lead` (a key glyph, or ""); `onBack`
-- when it's a Dare on a card's back (its costs and pay in place of the big number and sentence). A thread with steps
-- shows `card.step` (else the step taking it would bring: PerkRules.nextStep) by its name and what that step adds as
-- its big number. Returns all its rows, for its hold tip. Its rim and fade are the caller's.
function PerkCard.paint(
	view: View,
	card: Types.PerkCard,
	holding: Holding,
	lead: string,
	onBack: boolean
): { PerkRules.Row }
	local stats = Config.PERKS[card.perk]
	local stepped = PerkRules.maxStep(card.perk) > 1
	if stepped and not onBack then
		card = { perk = card.perk, form = card.form, step = card.step or PerkRules.nextStep(holding.set, card) }
	end
	local step = card.step or 1
	local target, slot = PerkCard.describe(card, holding)
	view.ribbon.Text = `{lead}{KIND_WORD[stats.kind]}`
	view.ribbon.BackgroundColor3 = PerkCard.KIND_COLOR[stats.kind]
	view.ribbon.TextColor3 = if stats.kind == "Rare" then COLOR.Ink else COLOR.Cream
	view.slot.Text = slot
	view.slot.TextColor3 = view.ribbon.TextColor3
	-- A trap or weapon shows its picture; a Dare or a card for the player its icon.
	local itemId = card.form or (if stats.applies ~= "You" and not onBack then holding.weapon else nil)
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
	view.name.Text = PerkCard.name(card)
	view.target.Text = target
	view.big.Text = if stepped then PerkRules.bigFor(card.perk, step) else stats.big or "DARE"
	view.big.TextColor3 = if onBack then COLOR.Warn else COLOR.Coin
	view.line.Text = stats.line
	view.big.Visible = not onBack
	view.line.Visible = not onBack
	view.rows.frame.Position = UDim2.fromOffset(Ui.PAD, PerkCard.RIBBON + 4 + PerkCard.ART + (if onBack then 2 else 66))
	local all, shown = PerkCard.rows(card, holding)
	view.rows.set(shown)
	Ui.fill(view.button, PerkCard.CARD_COLOR[stats.kind])
	return all
end

-- Cuts `view`'s rows at its bottom on screen, showing "…" when some don't fit.
function PerkCard.fit(view: View)
	local bottom = view.button.AbsolutePosition.Y + view.button.AbsoluteSize.Y
	view.more.Visible = view.rows.fit(bottom - view.more.AbsoluteSize.Y)
end

return PerkCard
