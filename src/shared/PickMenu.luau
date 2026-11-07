--!strict
-- The level pick (PickRules, phone-first; the lobby, and the tutorial match: TutorialGuide), a menu with the two forms of the pick waiting in the player
-- attribute PickRules.ATTR.Pick side by side. Tapping one picks it; the button under them takes it
-- (RequestLevelPick). Hold a form for what it does (IconTips). It has no close button: LobbyHud (TutorialGuide) opens it whenever a
-- pick waits and no other menu is open (`new`).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Icons = require(ReplicatedStorage.Shared.Icons)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local LoadoutBar = require(ReplicatedStorage.Shared.LoadoutBar)
local PickRules = require(ReplicatedStorage.Shared.PickRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local COLOR = Ui.COLOR
local WIDTH = 520
local ITEM_HEIGHT = 76
local INFO_Y = Ui.PAD + 4
local INFO_HEIGHT = 40
local ITEMS_Y = INFO_Y + INFO_HEIGHT + Ui.GAP
local BUTTON_Y = ITEMS_Y + ITEM_HEIGHT + Ui.PAD
local HEIGHT = BUTTON_Y + Ui.TOUCH + Ui.PAD

export type Menu = {
	menu: Frame,
	-- Whether a pick is waiting.
	waiting: () -> boolean,
	-- Call when it opens: clears the choice.
	opened: () -> (),
}

local PickMenu = {}

local function nameOf(id: string): string
	local stats = Config.WEAPONS[id] or Config.DEFENSES[id]
	return stats.displayName
end

-- A weapon's framework in a word, or a trap's family icon (its name when it has none).
local function kindOf(id: string): (string, Icons.Kind?)
	local weapon = Config.WEAPONS[id]
	if weapon then
		return `{WeaponRules.framework(weapon).displayName} weapon`, nil
	end
	local family = Config.DEFENSES[id].family
	local icon: Icons.Kind? = Icons.family(family)
	return if icon then "Trap" else family, icon
end

-- Builds the menu (hidden) in `gui`.
function PickMenu.new(gui: ScreenGui): Menu
	local player = Players.LocalPlayer
	local request = Remotes.get("RequestLevelPick")

	local menu = Ui.menu(gui, "LevelPick", "PICK A FORM")
	menu.Visible = false
	menu.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	Ui.belowTop(menu)
	Ui.scaled(menu)
	local title = menu:FindFirstChild("Title") :: TextLabel
	local info = Ui.label(menu, "Info", "Yours to keep · the other stays in Unlocks for Cogs", "Body")
	info.Position = UDim2.fromOffset(Ui.PAD, INFO_Y)
	info.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, INFO_HEIGHT)
	local take = Ui.button(menu, "Take")
	take.Position = UDim2.fromOffset(Ui.PAD, BUTTON_Y)
	take.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD, Ui.TOUCH)

	local picked: string? = nil
	local choices: { string } = {}
	local items: { LoadoutBar.Item } = {}
	local refresh: () -> ()
	for column = 1, 2 do
		local item = LoadoutBar.item(menu, `Choice{column}`)
		Ui.placeInRow(item.button, WIDTH, column, 2, ITEMS_Y, ITEM_HEIGHT)
		IconTips.hold(item.button, function()
			local id = choices[column]
			return if id then IconTips.formTip(id) else nil
		end)
		item.button.Activated:Connect(function()
			if IconTips.wasHold() then
				return
			end
			local id = choices[column]
			picked = if picked == id then nil else id
			refresh()
		end)
		items[column] = item
	end

	function refresh()
		local level
		level, choices = PickRules.decode(player:GetAttribute(PickRules.ATTR.Pick))
		if picked and not table.find(choices, picked) then
			picked = nil
		end
		title.Text = if level then `LEVEL {level} · PICK A FORM` else "PICK A FORM"
		for column, item in items do
			local id = choices[column]
			item.button.Visible = id ~= nil
			if id then
				local kind: string, kindIcon: Icons.Kind? = kindOf(id)
				item.set(id, kind, nil, true, picked == id, nil, kindIcon)
			end
		end
		take.Text = if picked then `Take {nameOf(picked)}` else "Tap a form to pick it"
		Ui.paint(take, if picked then COLOR.Good else COLOR.Off, picked ~= nil)
	end
	take.Activated:Connect(function()
		if picked then
			-- UnlockMenu toasts the new form.
			request:FireServer(picked)
			picked = nil
			refresh()
		end
	end)
	player:GetAttributeChangedSignal(PickRules.ATTR.Pick):Connect(refresh)
	refresh()

	return {
		menu = menu,
		waiting = function()
			return (PickRules.decode(player:GetAttribute(PickRules.ATTR.Pick))) ~= nil
		end,
		opened = function()
			picked = nil
			refresh()
		end,
	}
end

return PickMenu
