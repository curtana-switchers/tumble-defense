--!strict
-- Client only, used by both places: the Starter Pack's pick screen (StarterPackRules, Common.StarterPack), opened from
-- the lobby Shop's Passes tab and the loadout menu's banner (LoadoutSwap). Like the confirm box (ConfirmBox) the
-- screen dims, and a box shows the gift, what the pack gives, a row of the weapons to pick from and a row of the
-- traps (each scrolls sideways when it's long; a kind with none left shows "All owned"), then Cancel and the Robux
-- Buy, live once a weapon and a trap are picked. Tapping a tile picks it (rimmed); resting on or holding one shows its
-- details (IconTips). Buy sends RequestStarterPack, which prompts the product. It closes once the pack is bought.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local FormTile = require(ReplicatedStorage.Shared.FormTile)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LoadoutBar = require(ReplicatedStorage.Shared.LoadoutBar)
local Products = require(ReplicatedStorage.Shared.Products)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local StarterPackRules = require(ReplicatedStorage.Shared.StarterPackRules)
local Ui = require(ReplicatedStorage.Shared.Ui)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)

local COLOR = Ui.COLOR
local KEY = "StarterPack"
local WIDTH = 600
local ICON_SIZE = 34
local TITLE_HEIGHT = 30
local TEXT_HEIGHT = 34
-- A row: its kind's icon on the left, then the tiles over their names.
local ROW_ICON = 30
local TILE = 54
local NAME_HEIGHT = 16
local ROW_HEIGHT = 2 + TILE + 2 + NAME_HEIGHT + 4
local CELL = 78
local BUTTON_WIDTH = 170
-- Over every menu, under the confirm box and toast.
local ORDER = 17
local DIM = 0.45
-- Seconds between price repaints while open (the lookup lands in the background).
local REFRESH_GAP = 1

local StarterPick = {}

type Row = { kind: StarterPackRules.Kind, list: ScrollingFrame, none: TextLabel }
type Built = {
	gui: ScreenGui,
	rows: { Row },
	buy: TextButton,
}

local built: Built? = nil
-- The picks while open, by kind.
local picks: { [string]: string } = {}
type Entry = { tile: FormTile.Tile, name: TextLabel }
local entries: { [string]: Entry } = {}

local function unlocks(): { string }
	return UnlockRules.decode(Players.LocalPlayer:GetAttribute(UnlockRules.ATTR.Unlocks))
end

local function nameOf(id: string): string
	return (Config.WEAPONS[id] or Config.DEFENSES[id]).displayName
end

local function ready(): boolean
	local owned = unlocks()
	for _, kind in { "Weapons", "Traps" } do
		if #StarterPackRules.choices(owned, kind :: StarterPackRules.Kind) > 0 and not picks[kind] then
			return false
		end
	end
	return true
end

local paint: () -> ()

local function close()
	if built and built.gui.Enabled then
		built.gui.Enabled = false
		IconTips.hide()
		Sounds.menu(false)
	end
end

-- Lays out each row's choices (new tiles as needed) and drops picks no longer there.
local function layout(view: Built)
	local owned = unlocks()
	for _, entry in entries do
		entry.tile.button.Visible = false
		entry.name.Visible = false
	end
	for _, row in view.rows do
		local choices = StarterPackRules.choices(owned, row.kind)
		if picks[row.kind] and not table.find(choices, picks[row.kind]) then
			picks[row.kind] = nil
		end
		row.none.Visible = #choices == 0
		for i, id in choices do
			local entry = entries[id]
			if not entry then
				local tile = FormTile.new(row.list, id)
				local name = LoadoutBar.caption(row.list, `{id}Name`)
				name.Text = nameOf(id)
				IconTips.hold(tile.button, function()
					return IconTips.formTip(id)
				end, true)
				local kind = row.kind
				tile.button.Activated:Connect(function()
					if IconTips.wasHold() then
						return
					end
					if picks[kind] == id then
						picks[kind] = nil
					else
						picks[kind] = id
					end
					Sounds.menu(true)
					paint()
				end)
				entry = { tile = tile, name = name }
				entries[id] = entry
			end
			local middle = (i - 1) * CELL + CELL / 2
			entry.tile.button.Visible = true
			entry.tile.button.AnchorPoint = Vector2.new(0.5, 0)
			entry.tile.button.Position = UDim2.fromOffset(middle, 2)
			entry.tile.button.Size = UDim2.fromOffset(TILE, TILE)
			entry.name.Visible = true
			entry.name.AnchorPoint = Vector2.new(0.5, 0)
			entry.name.Position = UDim2.fromOffset(middle, 2 + TILE + 2)
			entry.name.Size = UDim2.fromOffset(CELL, NAME_HEIGHT)
		end
		row.list.CanvasSize = UDim2.fromOffset(#choices * CELL, 0)
	end
end

paint = function()
	local view = built
	if not view then
		return
	end
	for _, row in view.rows do
		for id, entry in entries do
			if entry.tile.button.Parent == row.list then
				local on = picks[row.kind] == id
				entry.tile.set(id, { level = false, mark = if on then "✓" else "", rimmed = on })
				entry.name.TextColor3 = if on then COLOR.Coin else COLOR.Cream
			end
		end
	end
	view.buy.Text = Products.priceText("Product", KEY)
	Ui.paint(view.buy, COLOR.Robux, ready())
end

local function build(): Built
	local made = built
	if made then
		return made
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "StarterPick"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = ORDER
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.Enabled = false
	local dim = Instance.new("TextButton")
	dim.Name = "Dim"
	dim.Text = ""
	dim.AutoButtonColor = false
	dim.BackgroundColor3 = Color3.new(0, 0, 0)
	dim.BackgroundTransparency = DIM
	dim.BorderSizePixel = 0
	dim.Size = UDim2.fromScale(1, 1)
	dim.Parent = gui
	dim.Activated:Connect(close)

	local safe = Ui.screen("StarterPickSafe", ORDER + 1)
	local box = Ui.panel(safe, "Box")
	box.Active = true
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	local rowsTop = Ui.PAD + TITLE_HEIGHT + TEXT_HEIGHT + Ui.GAP
	local tall = rowsTop + 2 * (ROW_HEIGHT + Ui.GAP) + Ui.TOUCH + Ui.PAD
	box.Size = UDim2.fromOffset(WIDTH, tall)
	Ui.scaled(box)
	Ui.blurs(box)
	local gift = Icons.make(box, "Gift", ICON_SIZE)
	gift.AnchorPoint = Vector2.new(0, 0)
	gift.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD - 2)
	local title = Ui.line(box, "Title", Ui.PAD, TITLE_HEIGHT, "STARTER PACK", "Title")
	title.TextColor3 = COLOR.Coin
	local settings = Config.STARTER_PACK
	local text = Ui.line(
		box,
		"Text",
		Ui.PAD + TITLE_HEIGHT,
		TEXT_HEIGHT,
		`Once only · pick 1 weapon and 1 trap to keep for good · +{settings.cogs} Cogs, the {Config.TITLES[settings.title]} title and Starter Confetti`,
		"Small"
	)
	text.TextWrapped = true

	local rows: { Row } = {}
	for index, kind in { "Weapons", "Traps" } do
		local y = rowsTop + (index - 1) * (ROW_HEIGHT + Ui.GAP)
		local back = Instance.new("Frame")
		back.Name = `{kind}Row`
		back.BackgroundColor3 = COLOR.WoodDark
		back.BorderSizePixel = 0
		back.Position = UDim2.fromOffset(Ui.PAD, y)
		back.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, ROW_HEIGHT)
		back.Parent = box
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0, 8)
		round.Parent = back
		local icon = Icons.make(back, if kind == "Weapons" then "Swing" else "Trap", ROW_ICON)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.new(0, Ui.PAD + ROW_ICON / 2, 0.5, 0)
		local list = Ui.scroller(back, "List")
		list.ScrollingDirection = Enum.ScrollingDirection.X
		list.ScrollBarThickness = 4
		list.Position = UDim2.fromOffset(2 * Ui.PAD + ROW_ICON, 0)
		list.Size = UDim2.new(1, -(3 * Ui.PAD + ROW_ICON), 1, 0)
		local none = Ui.label(back, "None", "All owned", "Body")
		none.Position = list.Position
		none.Size = list.Size
		none.TextColor3 = COLOR.Good
		none.Visible = false
		table.insert(rows, { kind = kind :: StarterPackRules.Kind, list = list, none = none })
	end

	local buttonY = tall - Ui.PAD - Ui.TOUCH
	local cancel = Ui.button(box, "Cancel", "Cancel", "Heading")
	Ui.paint(cancel, COLOR.Grey)
	cancel.AnchorPoint = Vector2.new(1, 0)
	cancel.Position = UDim2.new(0.5, -Ui.GAP / 2, 0, buttonY)
	cancel.Size = UDim2.fromOffset(BUTTON_WIDTH, Ui.TOUCH)
	cancel.Activated:Connect(close)
	local buy = Ui.button(box, "Buy", "", "Heading")
	buy.Position = UDim2.new(0.5, Ui.GAP / 2, 0, buttonY)
	buy.Size = UDim2.fromOffset(BUTTON_WIDTH, Ui.TOUCH)
	buy.Activated:Connect(function()
		if not ready() then
			Ui.toast("Pick a weapon and a trap first")
			return
		end
		local problem = Products.unavailable("Product", KEY)
		if problem then
			Ui.toast(problem)
			return
		end
		Remotes.get("RequestStarterPack"):FireServer(picks.Weapons or "", picks.Traps or "")
		close()
	end)

	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		safe.Enabled = gui.Enabled
	end)
	safe.Enabled = false
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	gui.Parent = playerGui
	safe.Parent = playerGui
	local view: Built = { gui = gui, rows = rows, buy = buy }
	built = view
	player:GetAttributeChangedSignal(StarterPackRules.ATTR.Bought):Connect(function()
		if player:GetAttribute(StarterPackRules.ATTR.Bought) == true then
			close()
		end
	end)
	player:GetAttributeChangedSignal(UnlockRules.ATTR.Unlocks):Connect(function()
		if gui.Enabled then
			layout(view)
			paint()
		end
	end)
	local last = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if gui.Enabled and now - last >= REFRESH_GAP then
			last = now
			buy.Text = Products.priceText("Product", KEY)
		end
	end)
	return view
end

-- Whether the local player may still buy the pack (not bought, something left to pick).
function StarterPick.offered(): boolean
	return Players.LocalPlayer:GetAttribute(StarterPackRules.ATTR.Bought) ~= true
		and StarterPackRules.hasChoices(unlocks())
end

-- Opens the pick screen (a toast instead when the pack isn't offered).
function StarterPick.open()
	if not StarterPick.offered() then
		Ui.toast(
			if Players.LocalPlayer:GetAttribute(StarterPackRules.ATTR.Bought) == true
				then "You have the Starter Pack"
				else "Nothing left to pick"
		)
		return
	end
	local view = build()
	picks = {}
	layout(view)
	for _, row in view.rows do
		row.list.CanvasPosition = Vector2.zero
	end
	paint()
	view.gui.Enabled = true
	Sounds.menu(true)
end

function StarterPick.isOpen(): boolean
	return built ~= nil and built.gui.Enabled
end

return StarterPick
