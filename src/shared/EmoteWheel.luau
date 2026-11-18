--!strict
-- Client only, both places: the emote wheel (phone-first). The Emotes key (Keys.luau) or the round Emote touch button (TouchControls
-- slot UpperMain) opens a ring of every emote (Config.EMOTES, the Emote icon over each name) around a Close button
-- in the middle of the screen; tapping beside the wheel closes it too. An owned one plays it (RequestEmote) and
-- closes the wheel; one not owned is dimmed under a lock and goes to `onLocked` (the lobby opens the Shop on its
-- Emotes tab) or toasts that it's in the lobby's Shop. The wheel and the button stay away while `blocked` (a menu,
-- placing, the end screen) or the player is down. While open it counts as a menu for the camera
-- (CameraController.setMenuOpen "Emotes": the cursor is free). The emote stops when the player attacks or jumps
-- out of a looping one (WeaponAnimator); the player's own client then tells the server (""). Roblox's own emotes menu is turned
-- off (its catalog emotes would fight these poses). With a keyboard, "[.] Emotes" shows while the wheel can open
-- (`keyHint`). With Config.EMOTES_ON off, `start` only turns Roblox's emotes menu off.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local CameraController = require(ReplicatedStorage.Shared.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local EmoteMoves = require(ReplicatedStorage.Shared.EmoteMoves)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Keys = require(ReplicatedStorage.Shared.Keys)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local TouchControls = require(ReplicatedStorage.Shared.TouchControls)
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponAnimator = require(ReplicatedStorage.Shared.WeaponAnimator)

local COLOR = Ui.COLOR
-- Phone-first sizes: each emote's round button, the ring's radius (to the buttons' middles) and the Close button.
local BUTTON = 84
local RADIUS = 112
-- The dim round the wheel: circles this many times the wheel's width, each this transparent.
local DIM_RINGS = { 1.45, 1.3, 1.15 }
local DIM_TRANSPARENCY = 0.88
local CLOSE = 72
local ICON = 0.46
-- The keyboard hint's line (as MatchHud's key list).
local HINT_WIDTH = 200
local HINT_LINE = 22

export type Options = {
	-- True while the wheel must stay shut (a menu open, placing, an end screen).
	blocked: () -> boolean,
	-- Called with a CosmeticId not owned that was tapped (the lobby opens the Shop); nil toasts instead.
	onLocked: ((id: string) -> ())?,
	-- True draws the keyboard hint ("[.] Emotes", `keyHint`) in the bottom right corner (the lobby); the match lists
	-- it with its other keys instead (MatchHud).
	drawKeyHint: boolean?,
}

local EmoteWheel = {}

EmoteWheel.KEY = Keys.code("Emotes")

local open = false
local started = false
local usable = false

function EmoteWheel.isOpen(): boolean
	return open
end

-- "[.] Emotes" while the wheel can open with a keyboard (key hints on), else nil.
function EmoteWheel.keyHint(): string?
	local key = Ui.key(Keys.labelOf(EmoteWheel.KEY))
	return if usable and key ~= "" then `{key}Emotes` else nil
end

local function owned(): { string }
	return CosmeticRules.decodeOwned(Players.LocalPlayer:GetAttribute(CosmeticRules.ATTR.Owned))
end

local function alive(): boolean
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

function EmoteWheel.start(options: Options)
	assert(not started, "EmoteWheel.start runs once")
	started = true
	if not Config.EMOTES_ON then
		pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.EmotesMenu, false)
		return
	end
	local player = Players.LocalPlayer
	local request = Remotes.get("RequestEmote")

	local gui = Ui.screen("EmoteWheel", 6)
	gui.Enabled = false
	-- A clear backdrop over the whole screen: a tap beside the wheel closes it. Only a soft dim round the wheel
	-- shows (DIM_RINGS; user 2026-11-07: the dark box over the safe area looked odd).
	local backdrop = Instance.new("TextButton")
	backdrop.Name = "Backdrop"
	backdrop.Text = ""
	backdrop.AutoButtonColor = false
	backdrop.BackgroundTransparency = 1
	backdrop.BorderSizePixel = 0
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Parent = gui
	local across = 2 * RADIUS + BUTTON
	local wheel = Instance.new("Frame")
	wheel.Name = "Wheel"
	wheel.AnchorPoint = Vector2.new(0.5, 0.5)
	wheel.Position = UDim2.fromScale(0.5, 0.5)
	wheel.Size = UDim2.fromOffset(across, across)
	wheel.BackgroundTransparency = 1
	wheel.Parent = gui
	Ui.scaled(wheel)
	-- Circles growing out from the ring, each a faint dim: they stack darkest near the wheel and fade out.
	for index, grow in DIM_RINGS do
		local glow = Instance.new("Frame")
		glow.Name = `Dim{index}`
		glow.AnchorPoint = Vector2.new(0.5, 0.5)
		glow.Position = UDim2.fromScale(0.5, 0.5)
		glow.Size = UDim2.fromOffset(across * grow, across * grow)
		glow.BackgroundColor3 = COLOR.Ink
		glow.BackgroundTransparency = DIM_TRANSPARENCY
		glow.BorderSizePixel = 0
		glow.ZIndex = 0
		glow.Parent = wheel
		local glowCorner = Instance.new("UICorner")
		glowCorner.CornerRadius = UDim.new(0.5, 0)
		glowCorner.Parent = glow
	end
	local ring = Instance.new("Frame")
	ring.Name = "Ring"
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromOffset(2 * RADIUS, 2 * RADIUS)
	Ui.fill(ring, COLOR.WoodDark)
	ring.BackgroundTransparency = 0.25
	ring.Parent = wheel
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0.5, 0)
	ringCorner.Parent = ring
	local ringStroke = Instance.new("UIStroke")
	Ui.rim(ringStroke, COLOR.BrassDark)
	ringStroke.Thickness = 3
	ringStroke.Parent = ring

	local close = Ui.button(wheel, "Close", "Close", "Body")
	close.AnchorPoint = Vector2.new(0.5, 0.5)
	close.Position = UDim2.fromScale(0.5, 0.5)
	close.Size = UDim2.fromOffset(CLOSE, CLOSE)
	local closeCorner = close:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0.5, 0)
	closeCorner.Parent = close

	local touchButton = TouchControls.add("Emote", "UpperMain")
	-- The Emote icon on the round button (it was blank: playtest 2026-11-05).
	local touchIcon = Icons.make(touchButton, "Emote", 48)
	touchIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	touchIcon.Position = UDim2.fromScale(0.5, 0.5)
	touchIcon.Size = UDim2.fromScale(0.62, 0.62)

	local setOpen: (boolean) -> ()

	type Entry = { id: string, button: TextButton, dim: Frame }
	local entries: { Entry } = {}
	for i, emote in Config.EMOTES do
		local id = CosmeticRules.EMOTES[i]
		local turn = math.rad((i - 1) * 360 / #Config.EMOTES)
		local button = Ui.button(wheel, emote.id, "", "Small")
		button.AnchorPoint = Vector2.new(0.5, 0.5)
		button.Position = UDim2.new(0.5, RADIUS * math.sin(turn), 0.5, -RADIUS * math.cos(turn))
		button.Size = UDim2.fromOffset(BUTTON, BUTTON)
		local corner = button:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = button
		local icon = Icons.make(button, "Emote", math.floor(BUTTON * ICON))
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.fromScale(0.5, 0.1)
		icon.Size = UDim2.fromScale(ICON, ICON)
		local name = Ui.label(button, "Name", emote.name, "Small")
		name.AnchorPoint = Vector2.new(0.5, 0)
		name.Position = UDim2.fromScale(0.5, 0.56)
		name.Size = UDim2.new(1, 0, 0, 18)
		name.TextWrapped = false
		local dim = Instance.new("Frame")
		dim.Name = "Dim"
		dim.BackgroundColor3 = COLOR.Ink
		dim.BackgroundTransparency = 0.45
		dim.Size = UDim2.fromScale(1, 1)
		dim.ZIndex = 3
		dim.Parent = button
		local dimCorner = Instance.new("UICorner")
		dimCorner.CornerRadius = UDim.new(0.5, 0)
		dimCorner.Parent = dim
		local lock = Icons.make(dim, "Lock", 24)
		lock.AnchorPoint = Vector2.new(1, 0)
		lock.Position = UDim2.fromScale(0.86, 0.06)
		lock.Size = UDim2.fromScale(0.3, 0.3)
		button.Activated:Connect(function()
			if not table.find(owned(), id) then
				setOpen(false)
				if options.onLocked then
					options.onLocked(id)
				else
					Ui.toast(`{emote.name} · {CosmeticRules.howToGet(id)} (lobby)`)
				end
				return
			end
			request:FireServer(emote.id)
			setOpen(false)
		end)
		table.insert(entries, { id = id, button = button, dim = dim })
	end

	local function refresh()
		local has = owned()
		for _, entry in entries do
			entry.dim.Visible = table.find(has, entry.id) == nil
		end
	end

	setOpen = function(want: boolean)
		local next = want and not options.blocked() and alive()
		if next == open then
			return
		end
		open = next
		gui.Enabled = open
		CameraController.setMenuOpen("Emotes", open)
		if open then
			refresh()
		end
	end

	backdrop.Activated:Connect(function()
		setOpen(false)
	end)
	close.Activated:Connect(function()
		setOpen(false)
	end)
	touchButton.Activated:Connect(function()
		setOpen(true)
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or input.KeyCode ~= EmoteWheel.KEY then
			return
		end
		setOpen(not open)
	end)
	player:GetAttributeChangedSignal(CosmeticRules.ATTR.Owned):Connect(refresh)
	WeaponAnimator.onEmoteEnded(function()
		if player:GetAttribute(EmoteMoves.ATTR.Emote) then
			request:FireServer("")
		end
	end)
	-- The keyboard hint, right-aligned in the bottom right corner like the match's key list.
	local hint: TextLabel? = nil
	if options.drawKeyHint then
		-- Its own screen: the wheel's is off while shut.
		local hintGui = Ui.screen("EmoteKeyHint")
		local frame = Instance.new("Frame")
		frame.Name = "KeyHint"
		frame.BackgroundTransparency = 1
		frame.AnchorPoint = Vector2.one
		frame.Position = UDim2.new(1, -Ui.MARGIN, 1, -Ui.MARGIN)
		frame.Size = UDim2.fromOffset(HINT_WIDTH, HINT_LINE)
		frame.Parent = hintGui
		Ui.scaled(frame)
		local label = Ui.label(frame, "Emotes")
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Right
		hint = label
		hintGui.Parent = player:WaitForChild("PlayerGui")
	end
	RunService.Heartbeat:Connect(function()
		local blocked = options.blocked() or not alive()
		if open and blocked then
			setOpen(false)
		end
		usable = not open and not blocked
		touchButton.Visible = usable
		if hint then
			local text = EmoteWheel.keyHint()
			hint.Visible = text ~= nil
			hint.Text = text or ""
		end
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.EmotesMenu, false)
end

return EmoteWheel
