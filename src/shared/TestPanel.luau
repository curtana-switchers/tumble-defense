--!strict
-- For testers (TestRules.ATTR, set by TestTools), both places: the TESTER section at the bottom of the Settings menu
-- (SettingsMenu), under a divider: cheat mode's three buttons (Off, and its modes: TestRules.MODES), a line on what
-- the current one means, and, while cheat mode is on, a button per tool (TestRules.MATCH_TOOLS in a match outside the
-- Testing Range, then TestRules.TOOLS; TestTools runs them). Hidden for everyone else.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TestRules = require(ReplicatedStorage.Shared.TestRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
-- The space above the divider, setting it apart from the settings.
local SPACER = 24
local DIVIDER = 2
local HEADER = 30
-- The line under the mode buttons: two lines of small text.
local NOTE = 40

local OFF_NOTE = "Cheats off: you play and progress like anyone else."
local ON_NOTE = "Cheats on: nothing is saved, and any match you play counts for no one. Off takes you to the lobby."

local TestPanel = {}

-- Adds the TESTER section to `parent` (the Settings list), hidden until the server marks the local player a tester.
-- Returns it (its height set; its parent places it) and calls `changed` whenever it shows or changes height.
function TestPanel.section(parent: Instance, changed: () -> ()): Frame
	local section = Instance.new("Frame")
	section.Name = "Tester"
	section.BackgroundTransparency = 1
	section.Visible = false
	section.Parent = parent
	local player = Players.LocalPlayer
	local built = false
	local function build()
		built = true
		local remote = Remotes.get("RequestTestTool")
		local divider = Instance.new("Frame")
		divider.Name = "Divider"
		divider.BackgroundColor3 = COLOR.Brass
		divider.BorderSizePixel = 0
		divider.Position = UDim2.fromOffset(0, SPACER / 2)
		divider.Size = UDim2.new(1, 0, 0, DIVIDER)
		divider.Parent = section
		local header = Ui.label(section, "Header", "TESTER · cheat mode", "Small")
		header.Position = UDim2.fromOffset(0, SPACER)
		header.Size = UDim2.new(1, 0, 0, HEADER)
		header.TextXAlignment = Enum.TextXAlignment.Left
		header.TextColor3 = COLOR.Brass
		local y = SPACER + HEADER + Ui.GAP

		-- Off, then each mode, side by side.
		local choices: { { id: string, mode: string?, button: TextButton } } = {}
		local row = Instance.new("Frame")
		row.Name = "Modes"
		row.BackgroundTransparency = 1
		row.Position = UDim2.fromOffset(0, y)
		row.Size = UDim2.new(1, 0, 0, Ui.TOUCH)
		row.Parent = section
		local entries: { { id: string, mode: string?, text: string } } = { { id = TestRules.OFF, text = "Off" } }
		for _, mode in TestRules.MODES do
			table.insert(entries, { id = TestRules.modeId(mode), mode = mode, text = TestRules.MODE_TEXT[mode] })
		end
		local count = #entries
		for column, entry in entries do
			local button = Ui.button(row, entry.id, entry.text, "Body")
			button.Position = UDim2.new((column - 1) / count, if column > 1 then Ui.GAP / 2 else 0, 0, 0)
			button.Size = UDim2.new(1 / count, -Ui.GAP * (count - 1) / count, 1, 0)
			button.Activated:Connect(function()
				remote:FireServer(entry.id)
			end)
			table.insert(choices, { id = entry.id, mode = entry.mode, button = button })
		end
		y += Ui.TOUCH + Ui.GAP
		local note = Ui.label(section, "Note", OFF_NOTE, "Small")
		note.Position = UDim2.fromOffset(0, y)
		note.Size = UDim2.new(1, 0, 0, NOTE)
		note.TextXAlignment = Enum.TextXAlignment.Left
		note.TextWrapped = true
		local plain = note.TextColor3
		y += NOTE + Ui.GAP
		local toolsTop = y

		-- The tools, shown while cheat mode is on.
		local tools: { TextButton } = {}
		local function add(tool: TestRules.Tool)
			local button = Ui.button(section, tool.id, tool.text, "Body")
			button.Size = UDim2.new(1, 0, 0, Ui.TOUCH)
			button.Activated:Connect(function()
				remote:FireServer(tool.id)
				Ui.toast(tool.text, COLOR.Good)
			end)
			table.insert(tools, button)
		end
		-- Not in the Testing Range, which has no result; nor in the lobby.
		local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
		local inRange = state ~= nil and state:GetAttribute(MatchRules.ATTR.Range) == true
		if state and not inRange then
			for _, tool in TestRules.MATCH_TOOLS do
				add(tool)
			end
		end
		for _, tool in TestRules.TOOLS do
			add(tool)
		end

		local function refresh()
			local on = TestRules.cheating(player)
			local mode = player:GetAttribute(TestRules.MODE)
			for _, choice in choices do
				Ui.select(choice.button, if choice.mode then on and mode == choice.mode else not on)
			end
			note.Text = if on then ON_NOTE else OFF_NOTE
			note.TextColor3 = if on then COLOR.Bad else plain
			local at = toolsTop
			for _, button in tools do
				button.Visible = on
				if on then
					button.Position = UDim2.fromOffset(0, at)
					at += Ui.TOUCH + Ui.GAP
				end
			end
			section.Size = UDim2.new(section.Size.X, UDim.new(0, at - Ui.GAP))
			section.Visible = true
			changed()
		end
		player:GetAttributeChangedSignal(TestRules.CHEATS):Connect(refresh)
		player:GetAttributeChangedSignal(TestRules.MODE):Connect(refresh)
		refresh()
	end
	local function check()
		if not built and player:GetAttribute(TestRules.ATTR) == true then
			build()
		end
	end
	player:GetAttributeChangedSignal(TestRules.ATTR):Connect(check)
	task.defer(check)
	return section
end

return TestPanel
