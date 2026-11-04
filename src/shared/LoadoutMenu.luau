--!strict
-- Client only, used by both places: the loadout menu (phone-first), centred on screen and under the match's top
-- bar: what a swap costs in the header, the grid of forms for the picked slot (LoadoutSwap) scrolling over the
-- loadout bar (LoadoutBar), as tall as the screen allows (Ui.fitHeight). The lobby opens it from its Loadout tile; in the
-- match only the Studio sandbox does (every weapon and trap, every slot) until the Sandbox mode takes it, since
-- match swaps happen in the shop (ShopMenu's Loadout tab). The place opens and closes it (`setOpen`) and says what
-- a change costs (`Options.swapCost`); the server checks everything again.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local BuildRules = require(script.Parent.BuildRules)
local LoadoutBar = require(script.Parent.LoadoutBar)
local LoadoutSwap = require(script.Parent.LoadoutSwap)
local Ui = require(script.Parent.Ui)

export type Options = {
	-- Coins each change costs right now (0 = free).
	swapCost: () -> number,
	-- The header line while changes are free.
	freeHint: string,
	-- The Studio sandbox (MatchRules.ATTR.Sandbox): every weapon and trap, every slot.
	sandbox: boolean?,
	-- The Close button was clicked.
	onClose: () -> (),
	-- A locked form was tapped (the lobby opens Unlocks on it; nil: a toast says to unlock it in the lobby).
	onLocked: ((id: string) -> ())?,
	-- A tap was refused (a toast says why), for a sound.
	onDenied: (() -> ())?,
	-- A change was refused for coins.
	onTooPoor: (() -> ())?,
}

local COLOR = Ui.COLOR
-- The panel's size at most, in panel pixels (narrow enough that its X clears the top right bar's gear).
local WIDTH = 620
local MAX_HEIGHT = 560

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
	-- Centred, under the match's top bar.
	Ui.belowTop(panel)
	Ui.scaled(panel)
	Ui.backdrop(panel)

	local close = Ui.closeButton(panel)
	close.Activated:Connect(options.onClose)
	local costLabel = Ui.label(panel, "Cost")
	costLabel.Position = UDim2.fromOffset(Ui.PAD + 4, Ui.PAD)
	costLabel.TextXAlignment = Enum.TextXAlignment.Left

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

	local shownHeight = -1
	local function fit()
		local height = math.min(MAX_HEIGHT, Ui.fitHeight())
		if height == shownHeight then
			return
		end
		shownHeight = height
		-- The header row (the X on its right), the lists, then the bar.
		local top = Ui.PAD + Ui.TOUCH + Ui.GAP
		costLabel.Size = UDim2.fromOffset(WIDTH - 2 * Ui.PAD - Ui.TOUCH - 2 * Ui.GAP, Ui.TOUCH)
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
		bar.update(swap.update())
	end)
end

function LoadoutMenu.setOpen(open: boolean)
	if gui then
		local opening = open and not gui.Enabled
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
