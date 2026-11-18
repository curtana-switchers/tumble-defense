--!strict
-- Client only, used by both places: the loadout menu (phone-first), laid out like the match shop's Loadout tab (user
-- 2026-11-15) at its size (`WIDE`, Ui.fullScreen over a backdrop): the header holds the subtabs as icons
-- (LoadoutSwap.placeKinds) then what a swap costs, the X at its right; under it the loadout bar (LoadoutBar) is a block
-- of slots on the left showing the slots the picked subtab can change (`blockShows`: the traps on Traps, the weapon on
-- Weapons, all on Deals), centred in the room under the header; right of it a slim status line (LoadoutSwap.hint)
-- over the grid of forms (LoadoutSwap), which fills the rest. The lobby opens it from its Loadout tile; in the
-- match only the Studio sandbox (every weapon and trap, every slot) and the Practice Yard (free, saved) do, since
-- match swaps happen in the shop (ShopMenu's Loadout tab). The place opens and closes it (`setOpen`) and says what
-- a change costs (`Options.swapCost`); the server checks everything again. With `Options.presets` (the lobby) the
-- header row holds the Loadout Presets pass's row at its right in place of the cost line: Save, then a preset's number, saves the
-- loadout there; a number alone loads it (rimmed while it's the loadout worn). Without the pass any of them shows
-- the pass's purchase prompt (RequestBuyPass). With `Options.cogs` (the lobby, where locked forms are unlocked in
-- place) the player's Cogs show left of the presets row.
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
local ShopReport = require(script.Parent.ShopReport)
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
-- Its size at most, in panel pixels, which the shop shares (the bar's block sits beside the grid).
local WIDE = Vector2.new(820, Ui.MENU_HEIGHT)
-- The subtabs in the header (3 fingertip squares from the left edge), and the gap after them.
local KINDS_RIGHT = Ui.PAD + 3 * Ui.TOUCH + 2 * Ui.GAP
local KINDS_GAP = 12
-- Extra room between the block and the grid.
local COLUMN_SPACER = 12
-- The presets row's Save button width, in panel pixels.
local SAVE_WIDTH = 72
local PRESET_PASS = "LoadoutPresets"

local LoadoutMenu = {}
-- The narrower menus' biggest size (the Codex, the sandbox's, perks, stats; this menu's old size).
LoadoutMenu.SIZE = Vector2.new(620, Ui.MENU_HEIGHT)
-- This menu's and the shop's biggest size.
LoadoutMenu.WIDE = WIDE

local gui: ScreenGui? = nil
-- Called when the menu opens (`setOpen`).
local onOpened: (() -> ())? = nil
local swapShown: LoadoutSwap.Swap? = nil

-- Builds the menu, closed. Call once.
function LoadoutMenu.start(options: Options)
	local player = Players.LocalPlayer

	-- Over the top right bar (6), which its backdrop hides.
	local screen = Ui.screen("LoadoutMenu", 7)
	screen.Enabled = false

	local panel = Ui.menu(screen, "Loadout", "LOADOUT")
	Icons.menuIcon(panel, "Loadout")
	Ui.scaled(panel)

	local close = Ui.closeButton(panel)
	close.Activated:Connect(options.onClose)
	local costLabel = Ui.label(panel, "Cost")
	costLabel.TextXAlignment = Enum.TextXAlignment.Left

	local cogsTag: Icons.Tag? = nil
	if options.cogs then
		local tag = Icons.tag(panel, "Cogs", "Heading")
		tag.frame.AnchorPoint = Vector2.new(1, 0.5)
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
	-- The subtabs go in the header, as the shop's.
	swap.placeKinds(Ui.PAD, Ui.TAB_Y)
	swap.setVisible(true)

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

	-- What the block shows (`blockShows`): the slots the picked subtab can change.
	local blockShown: LoadoutBar.BlockShow = "All"
	local function blockShows(): LoadoutBar.BlockShow
		local kind = swap.shown()
		return if kind == "Traps" then "Traps" elseif kind == "Weapons" then "Weapon" else "All"
	end

	-- Lays the menu out `size` panel pixels big, as the shop's Loadout tab: the header row (the subtabs, the cost
	-- line or the Cogs and presets row, the X), the slot block on the left under it, and right of the block the
	-- status line over the grid.
	local size = WIDE
	local function layout()
		local width = size.X
		local top = Ui.TAB_HEADER
		-- The presets row ends left of the X; the Cogs end left of it.
		local right = width - Ui.PAD - Ui.TOUCH - 2 * Ui.GAP
		for index = #presetButtons, 1, -1 do
			right -= Ui.TOUCH
			presetButtons[index].Position = UDim2.fromOffset(right, Ui.TAB_Y)
			presetButtons[index].Size = UDim2.fromOffset(Ui.TOUCH, Ui.TOUCH)
			right -= Ui.GAP
		end
		if saveButton then
			right -= SAVE_WIDTH
			saveButton.Position = UDim2.fromOffset(right, Ui.TAB_Y)
			saveButton.Size = UDim2.fromOffset(SAVE_WIDTH, Ui.TOUCH)
			right -= Ui.GAP
		end
		if cogsTag then
			cogsTag.frame.Position = UDim2.fromOffset(right - Ui.GAP, Ui.TAB_Y + Ui.TOUCH / 2)
		end
		costLabel.Position = UDim2.fromOffset(KINDS_RIGHT + KINDS_GAP, Ui.TAB_Y)
		costLabel.Size = UDim2.fromOffset(math.max(0, right - KINDS_RIGHT - KINDS_GAP), Ui.TOUCH)
		-- The block centred in the room under the header.
		blockShown = blockShows()
		local room = size.Y - Ui.PAD - top
		local blockWidth, blockHeight = bar.layoutBlock(Ui.PAD, top, room, blockShown)
		local blockY = top + math.floor((room - blockHeight) / 2)
		if blockY ~= top then
			bar.layoutBlock(Ui.PAD, blockY, room, blockShown)
		end
		-- Right of the block the status line, the grid under it (its scroller keeps PAD inside its edges: it reaches
		-- back over the spacer).
		local left = Ui.PAD + blockWidth + COLUMN_SPACER
		local y0 = top + LoadoutBar.SLIM_STATUS + 4
		bar.placeStatus(left, top, width - Ui.PAD - left, true)
		swap.place(left - Ui.PAD, y0, width - left, size.Y - Ui.PAD - y0)
	end
	Ui.fullScreen(panel, function(fill)
		size = fill
		layout()
	end, WIDE)
	Ui.onLayout(layout)

	onOpened = function()
		saving = false
		layout()
		swap.opened()
	end

	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen
	swapShown = swap

	RunService.Heartbeat:Connect(function()
		if not screen.Enabled then
			swap.reset()
			return
		end
		local cost = options.swapCost()
		local coins = player:GetAttribute(BuildRules.ATTR.Coins) :: number? or 0
		costLabel.Text = if cost == 0 then options.freeHint else `Each swap costs {cost} · you have {coins}`
		costLabel.TextColor3 = if cost == 0 then COLOR.Cream else COLOR.Coin
		if cogsTag then
			local cogs = player:GetAttribute(AccountRules.ATTR.Cogs)
			cogsTag.set("Cog", tostring(if type(cogs) == "number" then cogs else 0))
		end
		local state = swap.update()
		state.status = swap.hint()
		-- A tap on a slot or a subtab changes what the block shows.
		if blockShows() ~= blockShown then
			layout()
		end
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
		ShopReport.set("Loadout", open)
		if opening and onOpened then
			onOpened()
		end
	end
end

-- Shows subtab `kind`; true when it wasn't the one shown.
function LoadoutMenu.showKind(kind: LoadoutSwap.Kind): boolean
	local swap = swapShown
	if not swap or swap.shown() == kind then
		return false
	end
	swap.showKind(kind)
	return true
end

function LoadoutMenu.isOpen(): boolean
	return gui ~= nil and gui.Enabled
end

return LoadoutMenu
