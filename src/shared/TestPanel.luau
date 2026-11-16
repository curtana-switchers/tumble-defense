--!strict
-- Test builds only (Config.TEST_BUILD), for testers (TestRules.ATTR, set by TestTools): the TEST BUILD section at
-- the bottom of the Settings menu (SettingsMenu), under a divider: a button per tool (TestTools runs them), then
-- Wipe data, which opens a warning with a red button to hold for TestRules.HOLD seconds; letting go early cancels.
-- Hidden for everyone else, and gone from a release build.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TestRules = require(ReplicatedStorage.Shared.TestRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
-- The space above the divider, setting it apart from the settings.
local SPACER = 24
local DIVIDER = 2
local HEADER = 30
-- The wipe warning: its width, and its text's height.
local WARNING_WIDTH = 320
local WARNING = 116
-- Over the Settings menu (SettingsMenu's display order 16).
local WARNING_ORDER = 17

local TestPanel = {}

-- The wipe warning, built on first use; opening it shows it.
local function warning(remote: RemoteEvent): () -> ()
	local gui = Ui.screen("TestWipe", WARNING_ORDER)
	local menu = Ui.menu(gui, "Warning", "WIPE DATA")
	Ui.belowTop(menu)
	menu.Visible = false
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)
	local top = Ui.PAD + Ui.TOUCH + Ui.GAP
	local text = Ui.label(
		menu,
		"Text",
		"Wipe ALL your saved progress? Levels, XP, Cogs, unlocks, titles, achievements, daily goals and stats "
			.. "start over. Purchases are kept. You'll be kicked; rejoin to start fresh.",
		"Body"
	)
	text.Position = UDim2.fromOffset(Ui.PAD, top)
	text.Size = UDim2.new(1, -2 * Ui.PAD, 0, WARNING)
	Ui.text(text, "Small")
	local hold = Ui.button(menu, "Hold", `HOLD {TestRules.HOLD} s TO WIPE`)
	Ui.paint(hold, COLOR.Bad)
	hold.ClipsDescendants = true
	hold.Position = UDim2.fromOffset(Ui.PAD, top + WARNING + Ui.GAP)
	hold.Size = UDim2.new(1, -2 * Ui.PAD, 0, Ui.TOUCH)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = COLOR.Low
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.ZIndex = 0
	fill.Parent = hold
	local cancel = Ui.button(menu, "Cancel", "Cancel")
	cancel.Position = UDim2.fromOffset(Ui.PAD, top + WARNING + 2 * Ui.GAP + Ui.TOUCH)
	cancel.Size = UDim2.new(1, -2 * Ui.PAD, 0, Ui.TOUCH)
	menu.Size = UDim2.fromOffset(WARNING_WIDTH, top + WARNING + 2 * Ui.GAP + 2 * Ui.TOUCH + Ui.PAD)

	local held: number? = nil
	local sent = false
	local function release()
		held = nil
		fill.Size = UDim2.fromScale(0, 1)
	end
	local function hide()
		menu.Visible = false
		release()
	end
	close.Activated:Connect(hide)
	cancel.Activated:Connect(hide)
	hold.InputBegan:Connect(function(input)
		local kind = input.UserInputType
		if not sent and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then
			held = os.clock()
		end
	end)
	hold.MouseLeave:Connect(release)
	UserInputService.InputEnded:Connect(function(input)
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch then
			release()
		end
	end)
	RunService.Heartbeat:Connect(function()
		local start = held
		if not start then
			return
		end
		local done = (os.clock() - start) / TestRules.HOLD
		fill.Size = UDim2.fromScale(math.min(done, 1), 1)
		if done >= 1 then
			held = nil
			sent = true
			hold.Text = "Wiping..."
			remote:FireServer(TestRules.WIPE)
		end
	end)

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return function()
		menu.Visible = true
	end
end

-- Adds the TEST BUILD section to `parent` (the Settings list), hidden until the server marks the local player a
-- tester. Returns it (its height set; its parent places it) and calls `changed` when it shows.
function TestPanel.section(parent: Instance, changed: () -> ()): Frame
	local section = Instance.new("Frame")
	section.Name = "TestBuild"
	section.BackgroundTransparency = 1
	section.Visible = false
	section.Parent = parent
	if not Config.TEST_BUILD then
		return section
	end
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
		local header = Ui.label(section, "Header", "TEST BUILD · testers only, gone at release", "Small")
		header.Position = UDim2.fromOffset(0, SPACER)
		header.Size = UDim2.new(1, 0, 0, HEADER)
		header.TextXAlignment = Enum.TextXAlignment.Left
		header.TextColor3 = COLOR.Brass
		local y = SPACER + HEADER + Ui.GAP
		local function add(name: string, text: string): TextButton
			local button = Ui.button(section, name, text, "Body")
			button.Position = UDim2.fromOffset(0, y)
			button.Size = UDim2.new(1, 0, 0, Ui.TOUCH)
			y += Ui.TOUCH + Ui.GAP
			return button
		end
		-- The match place only (TestTools): the server flips it, and the box follows the attribute.
		if player:GetAttribute(TestRules.CHEATS) ~= nil then
			local cheat =
				Ui.check(section, "Cheat", "Cheat mode: the TESTING menu (cheats, spawns, threads, cosmetics)", "Body")
			cheat.button.Position = UDim2.fromOffset(0, y)
			cheat.button.Size = UDim2.new(1, 0, 0, Ui.TOUCH)
			y += Ui.TOUCH + Ui.GAP
			local function refresh()
				cheat.set(TestRules.cheating(player))
			end
			player:GetAttributeChangedSignal(TestRules.CHEATS):Connect(refresh)
			refresh()
			cheat.button.Activated:Connect(function()
				remote:FireServer(TestRules.CHEAT)
			end)
			-- Not in the Testing Range, which has no result.
			local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
			local inRange = state ~= nil and state:GetAttribute(MatchRules.ATTR.Range) == true
			local tools: { TestRules.Tool } = if inRange then {} else TestRules.MATCH_TOOLS
			for _, tool in tools do
				add(tool.id, tool.text).Activated:Connect(function()
					remote:FireServer(tool.id)
					Ui.toast(tool.text, COLOR.Good)
				end)
			end
		end
		for _, tool in TestRules.TOOLS do
			add(tool.id, tool.text).Activated:Connect(function()
				remote:FireServer(tool.id)
				Ui.toast(tool.text, COLOR.Good)
			end)
		end
		local openWarning: (() -> ())? = nil
		local wipe = add("Wipe", "Wipe data...")
		Ui.paint(wipe, COLOR.Bad)
		wipe.Activated:Connect(function()
			local open = openWarning or warning(remote)
			openWarning = open
			open()
		end)
		section.Size = UDim2.new(section.Size.X, UDim.new(0, y - Ui.GAP))
		section.Visible = true
		changed()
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
