--!strict
-- Test builds only (Config.TEST_BUILD), for testers (TestRules.ATTR, set only in a Sandbox match: TestTools): a
-- red TEST button in the top right bar (Ui.topRight, left of Settings), opening a menu of the Test panel's tools (TestTools runs them) under the build's version. Wipe opens a
-- warning with a red button to hold for TestRules.HOLD seconds; letting go early cancels.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TestRules = require(ReplicatedStorage.Shared.TestRules)
local Ui = require(ReplicatedStorage.Shared.Ui)
local Version = require(ReplicatedStorage.Shared.Version)

local COLOR = Ui.COLOR
local WIDTH = 320
-- The tools start under the header row with the X.
local TOP = Ui.PAD + Ui.TOUCH + Ui.GAP
local WARNING = 116
local OPEN_WIDTH = 76

local TestPanel = {}

local function build(player: Player)
	local remote = Remotes.get("RequestTestTool")
	local gui = Ui.screen("TestPanel", 15)

	local open = Ui.button(Ui.topRight(), "Test", "TEST", "Body")
	Ui.paint(open, COLOR.Bad)
	open.Size = UDim2.fromOffset(OPEN_WIDTH, Ui.TOUCH)
	open.LayoutOrder = 1

	local menu = Ui.menu(gui, "Menu", `TEST v{Version}`)
	-- Centred, under the match's top bar.
	Ui.belowTop(menu)
	menu.Visible = false
	Ui.scaled(menu)
	local close = Ui.closeButton(menu)

	-- The tools page (scrolling on a short screen) and the wipe warning page.
	local tools = Ui.scroller(menu, "Tools")
	tools.Position = UDim2.fromOffset(0, TOP)
	local warning = Instance.new("Frame")
	warning.Name = "Warning"
	warning.BackgroundTransparency = 1
	warning.Size = UDim2.fromScale(1, 1)
	warning.Visible = false
	warning.Parent = menu

	local buttons: { TextButton } = {}
	for _, tool in TestRules.TOOLS do
		local button = Ui.button(tools, tool.id, tool.text)
		button.Activated:Connect(function()
			remote:FireServer(tool.id)
			Ui.toast(tool.text, COLOR.Good)
		end)
		table.insert(buttons, button)
	end
	local wipe = Ui.button(tools, "Wipe", "Wipe my progress...")
	Ui.paint(wipe, COLOR.Bad)
	table.insert(buttons, wipe)

	local text = Ui.label(
		warning,
		"Text",
		"Wipe ALL your saved progress? Levels, XP, Cogs, unlocks, titles, achievements, daily goals and stats "
			.. "start over. Purchases are kept. You'll be kicked; rejoin to start fresh.",
		"Body"
	)
	text.Position = UDim2.fromOffset(Ui.PAD, TOP)
	text.Size = UDim2.new(1, -2 * Ui.PAD, 0, WARNING)
	Ui.text(text, "Small")
	local hold = Ui.button(warning, "Hold", `HOLD {TestRules.HOLD} s TO WIPE`)
	Ui.paint(hold, COLOR.Bad)
	hold.ClipsDescendants = true
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BackgroundColor3 = COLOR.Low
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(0, 1)
	fill.ZIndex = 0
	fill.Parent = hold
	local cancel = Ui.button(warning, "Cancel", "Cancel")

	local held: number? = nil
	local sent = false
	local function release()
		held = nil
		fill.Size = UDim2.fromScale(0, 1)
	end
	local function show(page: GuiObject?)
		menu.Visible = page ~= nil
		tools.Visible = page == tools
		warning.Visible = page == warning
		release()
	end
	open.Activated:Connect(function()
		show(if menu.Visible then nil else tools)
	end)
	close.Activated:Connect(function()
		show(nil)
	end)
	wipe.Activated:Connect(function()
		show(warning)
	end)
	cancel.Activated:Connect(function()
		show(tools)
	end)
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

	local height = Ui.TOUCH
	for index, button in buttons do
		button.Position = UDim2.fromOffset(Ui.PAD, (index - 1) * (height + Ui.GAP))
		button.Size = UDim2.new(1, -2 * Ui.PAD - Ui.PAD, 0, height)
	end
	local content = #buttons * (height + Ui.GAP) - Ui.GAP
	tools.CanvasSize = UDim2.fromOffset(0, content)
	hold.Position = UDim2.fromOffset(Ui.PAD, TOP + WARNING + Ui.GAP)
	hold.Size = UDim2.new(1, -2 * Ui.PAD, 0, height)
	cancel.Position = UDim2.fromOffset(Ui.PAD, TOP + WARNING + 2 * Ui.GAP + height)
	cancel.Size = UDim2.new(1, -2 * Ui.PAD, 0, height)
	local warningHeight = TOP + WARNING + 2 * Ui.GAP + 2 * height + Ui.PAD
	-- As tall as the tools (or the warning), or the screen allows.
	local function fit()
		local tall = math.min(math.max(TOP + content + Ui.PAD, warningHeight), Ui.fitHeight())
		tools.Size = UDim2.new(1, 0, 0, tall - TOP - Ui.PAD)
		menu.Size = UDim2.fromOffset(WIDTH, tall)
	end
	fit()
	Ui.onScale(fit)

	gui.Parent = player:WaitForChild("PlayerGui")
end

-- Call once per place. Shows the button once the server marks the local player a tester.
function TestPanel.start()
	if not Config.TEST_BUILD then
		return
	end
	local player = Players.LocalPlayer
	local built = false
	local function check()
		if not built and player:GetAttribute(TestRules.ATTR) == true then
			built = true
			build(player)
		end
	end
	player:GetAttributeChangedSignal(TestRules.ATTR):Connect(check)
	check()
end

return TestPanel
