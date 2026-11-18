--!strict
-- Client only, used by both places: the Settings menu's REPORT view (SettingsMenu swaps it in for the settings list):
-- a row of kinds (BugReportRules.KINDS), a text box, a line saying what's sent with it, and Back / Send. Sends
-- RequestBugReport with the device and the client's last errors (kept from start); the server's answer shows as a
-- toast. phone-first: the box takes whatever height is left.
local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local BugReportRules = require(ReplicatedStorage.Shared.BugReportRules)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Ui = require(ReplicatedStorage.Shared.Ui)

local COLOR = Ui.COLOR
local REMOTE = "RequestBugReport"
-- No answer by then (dropped by the rate limit, or the server busy) counts as failed.
local TIMEOUT = 15
local NOTE_WIDTH = 230

export type View = {
	frame: Frame,
	-- Shows the view (empty text kept from last time) or hides it.
	setOpen: (open: boolean) -> (),
	-- Sizes the view to `height` panel pixels.
	setHeight: (height: number) -> (),
}

local BugReportView = {}

local clientErrors: { string } = {}

local function inputKind(): string
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return "Touch"
	elseif string.find(last.Name, "Gamepad") then
		return "Gamepad"
	end
	return if Ui.touchOnly() then "Touch" else "Keyboard"
end

-- Builds the view in `parent` (the Settings panel), `width` wide; `onBack` goes back to the settings list.
function BugReportView.build(parent: Frame, width: number, onBack: () -> ()): View
	LogService.MessageOut:Connect(function(message, kind)
		if kind == Enum.MessageType.MessageError then
			BugReportRules.pushError(clientErrors, message)
		end
	end)
	local remote = Remotes.get(REMOTE)

	local frame = Instance.new("Frame")
	frame.Name = "Report"
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = parent

	local kind = BugReportRules.KINDS[1]
	local kindButtons: { [string]: TextButton } = {}
	local function pick(chosen: string)
		kind = chosen
		for name, button in kindButtons do
			Ui.select(button, name == chosen)
		end
	end
	for column, name in BugReportRules.KINDS do
		local button = Ui.rowButton(frame, name, width, column, #BugReportRules.KINDS, 0, Ui.TOUCH)
		button.Text = name
		button.Activated:Connect(function()
			pick(name)
		end)
		kindButtons[name] = button
	end

	local box = Instance.new("TextBox")
	box.Name = "Text"
	box.Position = UDim2.fromOffset(Ui.PAD, Ui.TOUCH + Ui.GAP)
	box.BorderSizePixel = 0
	box.Font = Ui.FONT
	box.TextSize = Ui.TEXT.Body
	box.TextColor3 = COLOR.Cream
	box.PlaceholderColor3 = COLOR.BrassDark
	box.PlaceholderText = "What happened? What were you doing? (letters, numbers and plain punctuation)"
	box.Text = ""
	box.ClearTextOnFocus = false
	box.MultiLine = true
	box.TextWrapped = true
	box.TextXAlignment = Enum.TextXAlignment.Left
	box.TextYAlignment = Enum.TextYAlignment.Top
	Ui.fill(box, COLOR.WoodDark)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = box
	local padding = Instance.new("UIPadding")
	for _, side in { "PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom" } do
		(padding :: any)[side] = UDim.new(0, 10)
	end
	padding.Parent = box
	box.Parent = frame

	local note = Ui.label(frame, "Note", "", "Small")
	note.TextXAlignment = Enum.TextXAlignment.Left
	note.TextColor3 = COLOR.BrassDark
	local back = Ui.button(frame, "Back", "Back", "Body")
	Ui.paint(back, COLOR.Grey)
	local send = Ui.button(frame, "Send", "Send", "Body")

	local sending = false
	-- What will be sent: the text cut to plain characters (BugReportRules.clean), as the server does.
	local function plain(): string
		return BugReportRules.clean(box.Text, BugReportRules.MAX_TEXT)
	end
	local function length(): number
		return #plain()
	end
	local function refresh()
		local count = length()
		note.Text = `{count}/{BugReportRules.MAX_TEXT} · your version, map and device are sent with it`
		send.Text = if sending then "Sending..." else "Send"
		Ui.paint(send, COLOR.Good, not sending and count >= BugReportRules.MIN_TEXT)
	end
	-- Characters that won't be sent are taken out as they're typed, and the text stops at MAX_TEXT.
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local typed = string.gsub(string.gsub(box.Text, "	", " "), BugReportRules.ALLOWED, "")
		typed = string.sub(typed, 1, BugReportRules.MAX_TEXT)
		if typed ~= box.Text then
			box.Text = typed
			return
		end
		refresh()
	end)

	local waiting = 0
	local function finish(ok: boolean, reason: string?)
		sending = false
		refresh()
		if ok then
			Ui.toast("Thanks! Report sent", COLOR.Good)
			box.Text = ""
			pick(BugReportRules.KINDS[1])
			onBack()
		else
			Ui.toast((BugReportRules.REASONS :: any)[reason or "Failed"] or BugReportRules.REASONS.Failed)
		end
	end
	remote.OnClientEvent:Connect(function(ok: unknown, reason: unknown)
		if reason == "Busy" then
			-- The first report's answer is still coming.
			return
		end
		if sending then
			finish(ok == true, if typeof(reason) == "string" then reason else nil)
		end
	end)
	send.Activated:Connect(function()
		if sending then
			return
		end
		if length() < BugReportRules.MIN_TEXT then
			Ui.toast(BugReportRules.REASONS.Short)
			return
		end
		sending = true
		refresh()
		waiting += 1
		local mine = waiting
		local size = workspace.CurrentCamera.ViewportSize
		remote:FireServer(
			kind,
			plain(),
			inputKind(),
			math.clamp(math.round(size.X), 0, 10000),
			math.clamp(math.round(size.Y), 0, 10000),
			table.clone(clientErrors)
		)
		task.delay(TIMEOUT, function()
			if sending and waiting == mine then
				finish(false, "Failed")
			end
		end)
	end)
	back.Activated:Connect(function()
		box:ReleaseFocus()
		onBack()
	end)

	local function setHeight(height: number)
		frame.Size = UDim2.fromOffset(width, height)
		local bottom = height - Ui.TOUCH
		box.Size = UDim2.fromOffset(width - 2 * Ui.PAD, math.max(Ui.TOUCH, bottom - Ui.GAP - (Ui.TOUCH + Ui.GAP)))
		local buttonWidth = (width - 2 * Ui.PAD - NOTE_WIDTH - 2 * Ui.GAP) / 2
		note.Position = UDim2.fromOffset(Ui.PAD, bottom)
		note.Size = UDim2.fromOffset(NOTE_WIDTH, Ui.TOUCH)
		back.Position = UDim2.fromOffset(Ui.PAD + NOTE_WIDTH + Ui.GAP, bottom)
		back.Size = UDim2.fromOffset(buttonWidth, Ui.TOUCH)
		send.Position = UDim2.fromOffset(Ui.PAD + NOTE_WIDTH + 2 * Ui.GAP + buttonWidth, bottom)
		send.Size = UDim2.fromOffset(buttonWidth, Ui.TOUCH)
	end

	local function setOpen(open: boolean)
		frame.Visible = open
		if not open then
			box:ReleaseFocus()
		end
	end

	pick(kind)
	refresh()
	return { frame = frame, setOpen = setOpen, setHeight = setHeight }
end

return BugReportView
