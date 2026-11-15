--!strict
-- Client only, used by both places: the loadout menu (phone-first), centred on screen and under the match's top
-- bar: what a swap costs in the header, the grid of forms for the picked slot (LoadoutSwap) scrolling over the
-- loadout bar (LoadoutBar), as tall as the screen allows (Ui.fitHeight). The lobby opens it from its Loadout tile; in the
-- match only the Studio sandbox (every weapon and trap, every slot) and the Practice Yard (free, saved) do, since
-- match swaps happen in the shop (ShopMenu's Loadout tab). The place opens and closes it (`setOpen`) and says what
-- a change costs (`Options.swapCost`); the server checks everything again. With `Options.presets` (the lobby) the
-- header row holds the Loadout Presets pass's row in place of the cost line: Save, then a preset's number, saves the
-- loadout there; a number alone loads it (rimmed while it's the loadout worn). Without the pass any of them shows
-- the pass's purchase prompt (RequestBuyPass). With `Options.cogs` (the lobby, where locked forms are unlocked in
-- place) the player's Cogs show at the row's left.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local AccountRules = require(script.Parent.AccountRules)
local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local Icons = require(script.Parent.Icons)
local LoadoutBar = require(script.Parent.LoadoutBar)
local LoadoutSwap = require(script.Parent.LoadoutSwap)
local PresetRules = require(script.Parent.PresetRules)
local Products = require(script.Parent.Products)
local Remotes = require(script.Parent.Remotes)
local Sounds = require(script.Parent.Sounds)
local Ui = require(script.Parent.Ui)

export type Options = {
	-- Coins each change costs right now (0 = free).
	swapCost: () -> number,
	-- The header line while changes are free.
	freeHint: string,
	-- The Studio sandbox (MatchRules.ATTR.Sandbox): every weapon and trap, every slot.
	sandbox: boolean?,
	-- The Loadout Presets row in the header (the lobby).
	presets: boolean?,
	-- The player's Cogs at the header row's left (the lobby).
	cogs: boolean?,
	-- The Close button was clicked.
	onClose: () -> (),
	-- A locked form was tapped (the lobby asks to unlock it; nil: its details say to unlock it in the lobby).
	onLocked: ((id: string) -> ())?,
	-- A tap was refused (a toast says why), for a sound.
	onDenied: (() -> ())?,
	-- A change was refused for coins.
	onTooPoor: (() -> ())?,
}

local COLOR = Ui.COLOR
-- The panel's size at most, in panel pixels (narrow enough that its X clears the top right bar's gear).
local WIDTH = 620
local MAX_HEIGHT = Ui.MENU_HEIGHT
-- The presets row's Save button width, in panel pixels.
local SAVE_WIDTH = 96
local PRESET_PASS = "LoadoutPresets"

local LoadoutMenu = {}
-- Its biggest size, which the shop shares.
LoadoutMenu.SIZE = Vector2.new(WIDTH, MAX_HEIGHT)

local gui: ScreenGui? = nil
-- Called when the menu opens (`setOpen`).
local onOpened: (() -> ())? = nil

-- Builds the menu, closed. Call once.
function LoadoutMenu.start(options: Options)
	local player = Players.LocalPlayer

	-- Over the top right bar (6), which its backdrop hides.
	local screen = Ui.screen("LoadoutMenu", 7)
	screen.Enabled = false

	local panel = Ui.menu(screen, "Loadout", "LOADOUT")
	Icons.menuIcon(panel, "Loadout")
	-- Centred, under the match's top bar.
	Ui.belowTop(panel)
	Ui.scaled(panel)
	Ui.backdrop(panel)

	local close = Ui.closeButton(panel)
	close.Activated:Connect(options.onClose)
	local costLabel = Ui.label(panel, "Cost")
	costLabel.Position = UDim2.fromOffset(Ui.PAD + 4, Ui.TAB_Y)
	costLabel.TextXAlignment = Enum.TextXAlignment.Left

	local cogsTag: Icons.Tag? = nil
	if options.cogs then
		local tag = Icons.tag(panel, "Cogs", "Heading")
		tag.frame.AnchorPoint = Vector2.new(0, 0.5)
		tag.frame.Position = UDim2.fromOffset(Ui.PAD + 4, Ui.TAB_Y + Ui.TOUCH / 2)
		tag.label.TextColor3 = COLOR.Brass
		cogsTag = tag
	end

	local swap: LoadoutSwap.Swap
	local bar = LoadoutBar.new(panel, function(slot)
		swap.onSlot(slot)
	end)
	swap = LoadoutSwap.new(panel, bar, {
		swapCost = options.swapCost,
		sandbox = options.sandbox,
		onLocked = options.onLocked,
		onDenied = options.onDenied,
		onTooPoor = options.onTooPoor,
	})

	-- The presets row: Save, then one button per preset.
	local saveButton: TextButton? = nil
	local presetButtons: { TextButton } = {}
	local saving = false
	local presetsValue: unknown = nil
	local presets: { [number]: PresetRules.Preset } = {}
	local function ownsPresets(): boolean
		return player:GetAttribute(Products.passAttr(PRESET_PASS)) == true
	end
	if options.presets then
		costLabel.Visible = false
		local request = Remotes.get("RequestPreset")
		local buyPass = Remotes.get("RequestBuyPass")
		local function offer()
			local unavailable = Products.unavailable("Pass", PRESET_PASS)
			if unavailable then
				Ui.toast(`{Config.PASSES[PRESET_PASS].name} · {unavailable}`)
			else
				buyPass:FireServer(PRESET_PASS)
			end
		end
		local save = Ui.button(panel, "PresetSave", "Save", "Heading")
		save.Activated:Connect(function()
			if not ownsPresets() then
				offer()
				return
			end
			saving = not saving
			if saving then
				Ui.toast("Tap a number to save this loadout there")
			end
		end)
		saveButton = save
		for index = 1, Config.LOADOUT_PRESETS do
			local button = Ui.button(panel, `Preset{index}`, tostring(index), "Heading")
			button.Activated:Connect(function()
				if not ownsPresets() then
					offer()
				elseif saving then
					saving = false
					request:FireServer("Save", index)
					Ui.toast(`Saved as preset {index}`, COLOR.Good)
				elseif presets[index] then
					request:FireServer("Load", index)
				else
					Ui.toast(`Preset {index} is empty: tap Save, then {index}`)
				end
			end)
			presetButtons[index] = button
		end
	end

	-- Paints the presets row for the loadout worn (`state`).
	local function updatePresets(state: LoadoutBar.State)
		local save = saveButton
		if not save then
			return
		end
		local value = player:GetAttribute(PresetRules.ATTR)
		if value ~= presetsValue then
			presetsValue = value
			presets = PresetRules.decode(value)
		end
		local owned = ownsPresets()
		saving = saving and owned
		Ui.paint(save, if not owned then COLOR.Robux elseif saving then COLOR.Good else nil)
		Ui.highlight(save, saving)
		local worn = {}
		for slot = 1, Config.LOADOUT_SLOTS do
			local id = state.slots[slot]
			if id then
				table.insert(worn, id)
			end
		end
		for index, button in presetButtons do
			local preset = presets[index]
			Ui.paint(button, nil, owned and (saving or preset ~= nil))
			Ui.highlight(button, preset ~= nil and PresetRules.matches(preset, state.weapon, worn))
		end
	end

	local shownHeight = -1
	local function fit()
		local height = math.min(MAX_HEIGHT, Ui.fitHeight())
		if height == shownHeight then
			return
		end
		shownHeight = height
		-- The header row (the X on its right), the lists, then the bar.
		local top = Ui.TAB_HEADER
		costLabel.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - Ui.TOUCH - 2 * Ui.GAP, Ui.TOUCH)
		-- The presets row ends left of the X.
		local right = WIDTH - Ui.PAD - Ui.TOUCH - 2 * Ui.GAP
		for index = #presetButtons, 1, -1 do
			right -= Ui.TOUCH
			presetButtons[index].Position = UDim2.fromOffset(right, Ui.TAB_Y)
			presetButtons[index].Size = UDim2.fromOffset(Ui.TOUCH, Ui.TOUCH)
			right -= Ui.GAP
		end
		if saveButton then
			saveButton.Position = UDim2.fromOffset(right - SAVE_WIDTH, Ui.TAB_Y)
			saveButton.Size = UDim2.fromOffset(SAVE_WIDTH, Ui.TOUCH)
		end
		-- No status pill: the grid's title says what a tap does (phones need the room for a row of forms).
		local barHeight = bar.layout(WIDTH, 0, true)
		local barY = height - Ui.PAD - barHeight
		bar.layout(WIDTH, barY, true)
		swap.place(0, top, WIDTH, barY - Ui.GAP - top)
		panel.Size = UDim2.fromOffset(WIDTH, height)
	end
	Ui.onScale(fit)
	Ui.onLayout(function()
		shownHeight = -1
		fit()
	end)

	onOpened = function()
		saving = false
		fit()
		swap.opened()
	end

	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen

	RunService.Heartbeat:Connect(function()
		if not screen.Enabled then
			swap.reset()
			return
		end
		fit()
		local cost = options.swapCost()
		local coins = player:GetAttribute(BuildRules.ATTR.Coins) :: number? or 0
		costLabel.Text = if cost == 0 then options.freeHint else `Each swap costs {cost} · you have {coins}`
		costLabel.TextColor3 = if cost == 0 then COLOR.Cream else COLOR.Coin
		if cogsTag then
			local cogs = player:GetAttribute(AccountRules.ATTR.Cogs)
			cogsTag.set("Cog", tostring(if type(cogs) == "number" then cogs else 0))
		end
		local state = swap.update()
		bar.update(state)
		updatePresets(state)
	end)
end

function LoadoutMenu.setOpen(open: boolean)
	if gui then
		local opening = open and not gui.Enabled
		if gui.Enabled ~= open then
			Sounds.menu(open)
		end
		gui.Enabled = open
		if opening and onOpened then
			onOpened()
		end
	end
end

function LoadoutMenu.isOpen(): boolean
	return gui ~= nil and gui.Enabled
end

return LoadoutMenu
