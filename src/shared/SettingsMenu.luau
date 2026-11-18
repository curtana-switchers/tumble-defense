--!strict
-- Client only, used by both places: the gear button in the top right bar (Ui.topRight) and the SETTINGS menu it
-- opens (phone-first): one row per setting (SettingsRules.LIST; keyboard-only ones hidden on touch screens, test
-- ones for everyone but testers),
-- each option a button, the chosen one green (PlayerSettings). The list scrolls when the screen is short. The
-- build's version sits in the menu's top left. Testers get cheat mode and its tools at the bottom
-- (TestPanel). Under the settings, Report a bug swaps the list for the report view (BugReportView).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BugReportView = require(ReplicatedStorage.Shared.BugReportView)
local Icons = require(ReplicatedStorage.Shared.Icons)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local SettingsRules = require(ReplicatedStorage.Shared.SettingsRules)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local TestPanel = require(ReplicatedStorage.Shared.TestPanel)
local TestRules = require(ReplicatedStorage.Shared.TestRules)
local Ui = require(ReplicatedStorage.Shared.Ui)
local Version = require(ReplicatedStorage.Shared.Version)

local COLOR = Ui.COLOR
-- The shop's size (LoadoutMenu.SIZE) at most.
local WIDTH = LoadoutMenu.SIZE.X
local LABEL_WIDTH = 190
-- The header row (version, close button), then the list under it.
local LIST_Y = Ui.PAD + Ui.TOUCH + Ui.GAP
local ROW = Ui.TOUCH + Ui.GAP
-- Room around the rows inside the list, so the picked buttons' thick rims aren't clipped at its edges.
local EDGE = 4
local ICON_SIZE = 34
local ORDER = 16

local SettingsMenu = {}

local menu: Frame? = nil
local report: BugReportView.View? = nil
local listFrame: ScrollingFrame? = nil

-- Back to the settings list from the report view.
local function showList()
	if report and listFrame then
		report.setOpen(false)
		listFrame.Visible = true
	end
end

-- Shows or hides the menu.
function SettingsMenu.setOpen(open: boolean)
	if menu then
		local shown = menu.Visible and not Ui.closing(menu)
		if shown ~= open then
			Sounds.menu(open)
		end
		if open then
			Ui.show(menu)
		else
			menu.Visible = false
		end
		if not open then
			showList()
		end
	end
end

function SettingsMenu.isOpen(): boolean
	return menu ~= nil and menu.Visible
end

-- Call once per place.
function SettingsMenu.start()
	local gui = Ui.screen("Settings", ORDER)
	local panel = Ui.menu(gui, "Settings", "SETTINGS")
	Icons.menuIcon(panel, "Gear")
	panel.Visible = false
	Ui.scaled(panel)
	menu = panel
	local close = Ui.closeButton(panel)
	close.Activated:Connect(function()
		SettingsMenu.setOpen(false)
	end)
	local version = Ui.label(panel, "Version", `v{Version}`, "Small")
	version.Position = UDim2.fromOffset(Ui.PAD + 6, Ui.PAD)
	version.Size = UDim2.fromOffset(120, Ui.TOUCH)
	version.TextXAlignment = Enum.TextXAlignment.Left
	version.TextColor3 = COLOR.Brass

	local list = Ui.scroller(panel, "List")
	listFrame = list
	list.Position = UDim2.fromOffset(Ui.PAD - EDGE, LIST_Y - EDGE)

	type Row = { frame: Frame, setting: SettingsRules.Setting }
	local rows: { Row } = {}
	local optionsWidth = WIDTH - 3 * Ui.PAD - LABEL_WIDTH - Ui.GAP
	for index, setting in SettingsRules.LIST do
		local frame = Instance.new("Frame")
		frame.Name = setting.id
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.new(1, -Ui.PAD - EDGE, 0, Ui.TOUCH)
		frame.LayoutOrder = index
		frame.Parent = list
		local label = Ui.label(frame, "Label", setting.text, "Body")
		label.Size = UDim2.fromOffset(LABEL_WIDTH, Ui.TOUCH)
		label.TextXAlignment = Enum.TextXAlignment.Left
		local count = #setting.options
		local each = (optionsWidth - (count - 1) * Ui.GAP) / count
		local buttons: { [string]: TextButton } = {}
		for column, option in setting.options do
			local button = Ui.button(frame, option, option, "Body")
			button.Position = UDim2.fromOffset(LABEL_WIDTH + Ui.GAP + (column - 1) * (each + Ui.GAP), 0)
			button.Size = UDim2.fromOffset(each, Ui.TOUCH)
			button.Activated:Connect(function()
				PlayerSettings.set(setting.id, option)
			end)
			buttons[option] = button
		end
		PlayerSettings.on(setting.id, function(chosen)
			for option, button in buttons do
				Ui.select(button, option == chosen)
			end
		end)
		table.insert(rows, { frame = frame, setting = setting })
	end

	-- Report a bug: a full-width button under the settings.
	local reportButton = Ui.button(list, "ReportBug", "Report a bug", "Body")
	reportButton.Size = UDim2.new(1, -Ui.PAD - EDGE, 0, Ui.TOUCH)
	Ui.paint(reportButton, COLOR.Blue)
	local view = BugReportView.build(panel, WIDTH, showList)
	view.frame.Position = UDim2.fromOffset(0, LIST_Y)
	report = view
	reportButton.Activated:Connect(function()
		list.Visible = false
		view.setOpen(true)
	end)

	local height = LoadoutMenu.SIZE.Y
	local layout: () -> ()
	local tests = TestPanel.section(list, function()
		layout()
	end)
	tests.Size = UDim2.new(1, -Ui.PAD - EDGE, 0, 0)
	function layout()
		local touch = Ui.touchOnly()
		local shown = 0
		for _, row in rows do
			row.frame.Visible = not (row.setting.keyboard and touch)
				and not (row.setting.test and Players.LocalPlayer:GetAttribute(TestRules.ATTR) ~= true)
			if row.frame.Visible then
				row.frame.Position = UDim2.fromOffset(EDGE, EDGE + shown * ROW)
				shown += 1
			end
		end
		reportButton.Position = UDim2.fromOffset(EDGE, EDGE + shown * ROW)
		shown += 1
		local full = shown * ROW - Ui.GAP + 2 * EDGE
		if tests.Visible then
			tests.Position = UDim2.fromOffset(EDGE, full - EDGE)
			full += tests.Size.Y.Offset
		end
		list.Size = UDim2.fromOffset(WIDTH - Ui.PAD, math.max(ROW, height - (LIST_Y - EDGE) - Ui.PAD))
		list.CanvasSize = UDim2.fromOffset(0, full)
		view.setHeight(math.max(3 * ROW, height - LIST_Y - Ui.PAD))
	end
	Ui.onLayout(layout)
	-- Over the HUD at the shop's size, over a backdrop.
	Ui.fullScreen(panel, function(size)
		height = size.Y
		layout()
	end, LoadoutMenu.SIZE)

	local gear = Ui.button(Ui.topRight(), "Settings")
	gear.Size = UDim2.fromOffset(Ui.TOUCH, Ui.TOUCH)
	gear.LayoutOrder = 10
	local icon = Icons.make(gear, "Gear", ICON_SIZE)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	gear.Activated:Connect(function()
		SettingsMenu.setOpen(not panel.Visible or Ui.closing(panel))
	end)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return SettingsMenu
