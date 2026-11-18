--!strict
-- The perks view: every perk the player holds for the run, in the build and combat phases: shown while Z is held,
-- or toggled by the match menu's Perks button (MatchHud) and closed the same way or on its Close button.
-- A scrolling list in sections: the weapon's threads (ones the current weapon can't use marked idle), trap threads,
-- the player's own Commons, and the team's Dares (MatchState). Each row
-- has its kind's badge (PerkMenu.KIND_COLOR, Icons), name, what it goes on and its rows (PerkRules.rows
-- as percentages, in words with icons by PerkRows as on the perk cards; held, all of them: IconTips). It frees the
-- cursor while opened by its button (CameraController.setMenuOpen; held, it doesn't) and closes when the HUD hides.
-- Phone-first: the shop's size (Ui.fullScreen, LoadoutMenu.SIZE) over a backdrop that hides the HUD, the X inside
-- its corner.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CameraController = require(ReplicatedStorage.Shared.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Keys = require(ReplicatedStorage.Shared.Keys)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PerkMenu = require(script.Parent.PerkMenu)
local PerkCard = require(ReplicatedStorage.Shared.PerkCard)
local PerkRows = require(ReplicatedStorage.Shared.PerkRows)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local Types = require(ReplicatedStorage.Shared.Types)
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local ATTR = MatchRules.ATTR
local PERK = PerkRules.ATTR
local COLOR = Ui.COLOR
-- Held; while perk cards wait it's PerkMenu's (shows and hides them) instead.
local KEY = Keys.code("Perks")
local MENU = "Perks"
-- Where the list starts, under the header row with the X.
local LIST_Y = Ui.PAD + Ui.TOUCH + Ui.GAP
local HEADER_HEIGHT = 26
-- A row is at least as tall as its badge; its lines start under the name and target.
local MIN_ROW_HEIGHT = 56
local LINES_Y = 44
local BADGE = 40

local PerksView = {}

-- Shown while the key is held, or toggled by the menu's button.
local held = false
local toggled = false
local update: () -> () = function() end

-- What the player holds, in view order.
-- `stage`: a stage's own Dare, which pays no coins.
-- `step`: a stepped thread's step held.
type Entry = { perk: Types.PerkId, target: string, idle: boolean, stage: boolean?, step: number? }
type Section = { title: string, entries: { Entry } }

local function sectionsFor(
	set: Types.PerkSet,
	dares: { Types.PerkId },
	weapon: Types.WeaponId?,
	stageDares: { Types.PerkId }
): { Section }
	local weaponName = if weapon then Config.WEAPONS[weapon].displayName else "Weapon"
	local threads, specs, boons, team, stage = {}, {}, {}, {}, {}
	for _, card in PerkRules.cardsOf(set) do
		local stats = Config.PERKS[card.perk]
		if card.form then
			table.insert(
				specs,
				{ perk = card.perk, target = Config.DEFENSES[card.form].displayName, idle = false, step = card.step }
			)
		elseif stats.applies == "You" then
			table.insert(boons, { perk = card.perk, target = "You", idle = false, step = card.step })
		else
			local idle = weapon ~= nil and not PerkRules.fitsWeapon(card.perk, weapon)
			table.insert(threads, {
				perk = card.perk,
				target = if idle then "Idle on this weapon" else weaponName,
				idle = idle,
				step = card.step,
			})
		end
	end
	-- A stacked Dare is one row with its count.
	local listed: { Types.PerkId } = {}
	for _, perk in dares do
		if not table.find(listed, perk) then
			table.insert(listed, perk)
			local count = PerkRules.stacks(dares, perk)
			local target = if count > 1 then `Everyone faces it ×{count}` else "Everyone faces it"
			table.insert(team, { perk = perk, target = target, idle = false })
		end
	end
	for _, perk in stageDares do
		table.insert(stage, { perk = perk, target = "Always on this run", idle = false, stage = true })
	end
	local sections = {}
	for _, section in
		{
			{ title = `Weapon · {weaponName}`, entries = threads },
			{ title = "Traps", entries = specs },
			{ title = "You", entries = boons },
			{ title = "Team Dares", entries = team },
			{ title = "Stage Dares", entries = stage },
		}
	do
		if #section.entries > 0 then
			table.insert(sections, section)
		end
	end
	return sections
end

local function heldNow(): (Types.PerkSet, { Types.PerkId }, Types.WeaponId?, { Types.PerkId })
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
	local set = PerkRules.decodeSet(player:GetAttribute(PERK.Perks))
	local dares = PerkRules.decodeIds(state and state:GetAttribute(PERK.Dares))
	local stageDares = PerkRules.decodeIds(state and state:GetAttribute(PERK.StageDares))
	return set, dares, WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon)), stageDares
end

-- The last count and the attributes it was decoded from (the HUD asks every frame).
local counted: { perks: unknown, dares: unknown, stageDares: unknown, count: number }? = nil

-- How many perks the player holds, the team's and the stage's Dares included, for the HUD button.
function PerksView.count(): number
	local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
	local perks = Players.LocalPlayer:GetAttribute(PERK.Perks)
	local dares = state and state:GetAttribute(PERK.Dares)
	local stageDares = state and state:GetAttribute(PERK.StageDares)
	local last = counted
	if last and last.perks == perks and last.dares == dares and last.stageDares == stageDares then
		return last.count
	end
	local set, teamDares, _, onStage = heldNow()
	local count = #PerkRules.cardsOf(set) + #teamDares + #onStage
	counted = { perks = perks, dares = dares, stageDares = stageDares, count = count }
	return count
end

function PerksView.isOpen(): boolean
	return held or toggled
end

-- Opens or closes it as the menu's button does.
function PerksView.toggle()
	toggled = not toggled
	update()
end

-- `key` for the HUD button's hint.
PerksView.KEY = KEY

local function makeRow(list: Instance, order: number, entry: Entry)
	local stats = Config.PERKS[entry.perk]
	local color = PerkMenu.KIND_COLOR[stats.kind]
	local row = Instance.new("Frame")
	row.Name = entry.perk
	row.LayoutOrder = order
	row.Size = UDim2.new(1, -10, 0, MIN_ROW_HEIGHT)
	row.AutomaticSize = Enum.AutomaticSize.Y
	Ui.fill(row, if entry.idle then COLOR.Off else nil)
	row.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = row
	local badge = Instance.new("Frame")
	badge.Name = "Badge"
	badge.Position = UDim2.fromOffset(Ui.PAD, Ui.PAD)
	badge.Size = UDim2.fromOffset(BADGE, BADGE)
	badge.BackgroundColor3 = color
	badge.Parent = row
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = badge
	Icons.make(badge, stats.kind, 28).Position = UDim2.fromScale(0.5, 0.5)
	local textX = BADGE + 2 * Ui.PAD
	local function text(name: string, y: number, height: number, value: string, role: Ui.TextRole): TextLabel
		local label = Ui.label(row, name, value, role)
		label.Position = UDim2.fromOffset(textX, y)
		label.Size = UDim2.new(1, -textX - Ui.PAD, 0, height)
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Top
		return label
	end
	local name = PerkCard.name({ perk = entry.perk, step = entry.step })
	text("Name", 4, 22, name, "Heading")
	local target = text("Target", 26, 16, `{stats.kind} · {entry.target}`, "Small")
	target.TextColor3 = if entry.idle then COLOR.Warn else COLOR.Brass
	-- Under them its rows; the row grows to fit them.
	local stack = Instance.new("Frame")
	stack.Name = "Lines"
	stack.BackgroundTransparency = 1
	stack.Position = UDim2.fromOffset(textX, LINES_Y)
	stack.Size = UDim2.new(1, -textX - Ui.PAD, 0, 0)
	stack.AutomaticSize = Enum.AutomaticSize.Y
	local padding = Instance.new("UIPadding")
	padding.PaddingBottom = UDim.new(0, Ui.PAD)
	padding.Parent = stack
	local lines = Instance.new("UIListLayout")
	lines.SortOrder = Enum.SortOrder.LayoutOrder
	lines.Padding = UDim.new(0, 2)
	lines.Parent = stack
	stack.Parent = row
	local rows = PerkRows.new(stack, "Rows")
	rows.frame.Size = UDim2.fromScale(1, 0)
	rows.frame.LayoutOrder = 2
	local sentence = Ui.label(stack, "Line", stats.line, "Small")
	sentence.Size = UDim2.fromScale(1, 0)
	sentence.AutomaticSize = Enum.AutomaticSize.Y
	sentence.TextXAlignment = Enum.TextXAlignment.Left
	sentence.LayoutOrder = 1
	local perkRows = PerkRules.rows(
		{ perk = entry.perk, step = entry.step },
		nil,
		nil,
		nil,
		if entry.stage then 0 else PerkRows.killPay()
	)
	rows.set(perkRows)
	IconTips.hold(row, function()
		return PerkRows.tip(stats.kind, name, perkRows, stats.line)
	end)
	row.Parent = list
end

local function makeHeader(list: Instance, order: number, title: string)
	local header = Ui.label(list, "Header", title, "Heading")
	header.LayoutOrder = order
	header.Size = UDim2.new(1, -10, 0, HEADER_HEIGHT)
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextColor3 = COLOR.Coin
end

function PerksView.start()
	local player = Players.LocalPlayer
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)

	local gui = Ui.screen("PerksView", 9)
	gui.Enabled = false
	local panel = Ui.menu(gui, "Perks", "Your perks")
	Icons.menuIcon(panel, "Boon")
	Ui.scaled(panel)
	-- The list fills it at any size.
	Ui.fullScreen(panel, function() end, LoadoutMenu.SIZE)
	local close = Ui.closeButton(panel)
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.Position = UDim2.fromOffset(Ui.PAD, LIST_Y)
	list.Size = UDim2.new(1, -2 * Ui.PAD, 1, -LIST_Y - Ui.PAD)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.ScrollBarThickness = Ui.PAD
	list.ScrollBarImageColor3 = COLOR.Brass
	list.Parent = panel
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, Ui.GAP)
	layout.Parent = list
	local empty = Ui.line(panel, "Empty", LIST_Y + 40, 50, "No perks yet. Clear a round to pick one.", "Body")
	gui.Parent = player:WaitForChild("PlayerGui")

	-- While the HUD shows (MatchHud).
	local function inPlay(): boolean
		local phase = state:GetAttribute(ATTR.Phase)
		return player:GetAttribute(ATTR.InMatch) == true and (phase == "Build" or phase == "Combat")
	end

	local function refresh()
		if not PerksView.isOpen() then
			return
		end
		for _, child in list:GetChildren() do
			if child:IsA("GuiObject") then
				child:Destroy()
			end
		end
		local order = 0
		local set, dares, weapon, stageDares = heldNow()
		local sections = sectionsFor(set, dares, weapon, stageDares)
		for _, section in sections do
			order += 1
			makeHeader(list, order, section.title)
			for _, entry in section.entries do
				order += 1
				makeRow(list, order, entry)
			end
		end
		empty.Visible = #sections == 0
	end

	update = function()
		if not inPlay() then
			held, toggled = false, false
		end
		local open = PerksView.isOpen()
		if gui.Enabled ~= open then
			gui.Enabled = open
			if open then
				list.CanvasPosition = Vector2.zero
				refresh()
			end
		end
		CameraController.setMenuOpen(MENU, toggled)
	end

	close.Activated:Connect(function()
		held, toggled = false, false
		update()
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		-- No perks in the Sandbox.
		if
			not processed
			and input.KeyCode == KEY
			and inPlay()
			and state:GetAttribute(ATTR.Range) ~= true
			and state:GetAttribute(ATTR.Phase) ~= "Perk"
		then
			held = true
			update()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == KEY and held then
			held = false
			update()
		end
	end)
	player:GetAttributeChangedSignal(PERK.Perks):Connect(refresh)
	player:GetAttributeChangedSignal(WeaponRules.ATTR.Weapon):Connect(refresh)
	state:GetAttributeChangedSignal(PERK.Dares):Connect(refresh)
	state:GetAttributeChangedSignal(PERK.StageDares):Connect(refresh)
	RunService.Heartbeat:Connect(function()
		if PerksView.isOpen() and not inPlay() then
			update()
		end
	end)
end

return PerksView
