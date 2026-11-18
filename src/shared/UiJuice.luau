--!strict
-- Client only, both places: menu and HUD "juice", drawn on its own screen over every other (DISPLAY_ORDER).
-- `fly` sends an icon from one button to another, which `pulse`s when it lands (a shop buy into the tray). `pulse`
-- swells a button and flashes it white. `confetti` bursts paper flakes out of a button, `spin` turns a tile once round
-- with a gold glow (a form unlocked). `target`/`setTarget`: a place another module flies things to (BuildController's
-- tray, by the slot a good lands in). `tally` counts a number up with rising ticks (the end screen's score, XP, Cogs).
-- Fewer flakes in low detail (Detail). Everything cleans itself up.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Detail = require(ReplicatedStorage.Shared.Detail)
local Icons = require(ReplicatedStorage.Shared.Icons)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local UiJuice = {}

local DISPLAY_ORDER = 60
local FLY_TIME = 0.45
local FLY_ARC = 0.25 -- of the flight's length, how far the icon bows up
local PULSE_SCALE = 0.18
local PULSE_TIME = 0.3
local FLASH_START = 0.35
local CONFETTI_FLAKES = 28
local CONFETTI_FLAKES_LOW = 12
local CONFETTI_TIME = 1.1
local CONFETTI_SPEED = NumberRange.new(220, 480) -- pixels a second
local CONFETTI_GRAVITY = 900
local CONFETTI_COLORS = {
	Color3.fromRGB(255, 214, 60),
	Color3.fromRGB(255, 92, 92),
	Color3.fromRGB(92, 200, 255),
	Color3.fromRGB(120, 230, 120),
	Color3.fromRGB(230, 130, 255),
	Color3.fromRGB(255, 255, 255),
}
local SPIN_TIME = 0.6
local GLOW_COLOR = Color3.fromRGB(255, 214, 60)
local GLOW_TIME = 1.2
-- A tally: seconds between ticks, and how far up the last tick's pitch goes.
local TICK_GAP = 0.055
local TICK_RISE = 0.5

local root: Frame? = nil
-- The full-screen frame everything's drawn on (made when first needed).
local function layer(): Frame
	local made = root
	if made and made.Parent then
		return made
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "UiJuice"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = DISPLAY_ORDER
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local frame = Instance.new("Frame")
	frame.Name = "Root"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Active = false
	frame.Parent = gui
	root = frame
	return frame
end

-- Whether `object` is drawn: it and every ancestor visible, its screen enabled, with some size.
function UiJuice.shown(object: GuiObject): boolean
	if object.AbsoluteSize.X < 1 or object.AbsoluteSize.Y < 1 then
		return false
	end
	local at: Instance? = object
	while at do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		elseif at:IsA("LayerCollector") then
			return at.Enabled
		end
		at = at.Parent
	end
	return false
end

-- `object`'s middle on the layer.
local function middle(object: GuiObject): Vector2
	return object.AbsolutePosition + object.AbsoluteSize / 2 - layer().AbsolutePosition
end

-- Swells `object` and flashes it white. Leaves one that already has its own UIScale its size (another module drives it).
function UiJuice.pulse(object: GuiObject)
	local scale = object:FindFirstChildOfClass("UIScale")
	if not scale then
		local made = Instance.new("UIScale")
		made.Name = "JuicePulse"
		made.Parent = object
		scale = made
	end
	if scale and scale.Name == "JuicePulse" then
		scale.Scale = 1 + PULSE_SCALE
		TweenService
			:Create(scale, TweenInfo.new(PULSE_TIME, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 })
			:Play()
	end
	local flash = Instance.new("Frame")
	flash.Name = "JuiceFlash"
	flash.BackgroundColor3 = Color3.new(1, 1, 1)
	flash.BackgroundTransparency = FLASH_START
	flash.BorderSizePixel = 0
	flash.Size = UDim2.fromScale(1, 1)
	flash.ZIndex = object.ZIndex + 5
	local corner = object:FindFirstChildOfClass("UICorner")
	if corner then
		corner:Clone().Parent = flash
	end
	flash.Parent = object
	local tween = TweenService:Create(flash, TweenInfo.new(PULSE_TIME), { BackgroundTransparency = 1 })
	tween.Completed:Once(function()
		flash:Destroy()
	end)
	tween:Play()
end

-- Flies icon `kind` from `from` to `to` in an arc, then pulses `to` (and calls `landed`). `to` may still be hidden
-- (it shows by the time it lands).
function UiJuice.fly(from: GuiObject, to: GuiObject, kind: Icons.Kind, landed: (() -> ())?)
	local start, finish = middle(from), middle(to)
	local side = math.min(from.AbsoluteSize.X, from.AbsoluteSize.Y)
	local endSide = math.min(to.AbsoluteSize.X, to.AbsoluteSize.Y)
	local icon = Instance.new("Frame")
	icon.Name = "Flying"
	icon.BackgroundTransparency = 1
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Size = UDim2.fromOffset(side, side)
	icon.Position = UDim2.fromOffset(start.X, start.Y)
	icon.Parent = layer()
	Icons.paint(icon, kind)
	local bow = (finish - start).Magnitude * FLY_ARC
	local began = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local t = math.clamp((os.clock() - began) / FLY_TIME, 0, 1)
		local eased = t * t
		local at = start:Lerp(finish, eased) - Vector2.new(0, bow * 4 * t * (1 - t))
		local size = side + (endSide - side) * eased
		icon.Position = UDim2.fromOffset(at.X, at.Y)
		icon.Size = UDim2.fromOffset(size, size)
		icon.Rotation = 20 * math.sin(t * math.pi)
		if t >= 1 then
			connection:Disconnect()
			icon:Destroy()
			if to.Parent then
				UiJuice.pulse(to)
			end
			if landed then
				landed()
			end
		end
	end)
end

-- Paper flakes bursting out of `object`'s middle and falling as they fade.
function UiJuice.confetti(object: GuiObject)
	local at = middle(object)
	local count = if Detail.low() then CONFETTI_FLAKES_LOW else CONFETTI_FLAKES
	type Flake = { frame: Frame, velocity: Vector2, spin: number, position: Vector2 }
	local flakes: { Flake } = {}
	for i = 1, count do
		local frame = Instance.new("Frame")
		frame.Name = "Flake"
		frame.BorderSizePixel = 0
		frame.BackgroundColor3 = CONFETTI_COLORS[(i - 1) % #CONFETTI_COLORS + 1]
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Size = UDim2.fromOffset(math.random(6, 10), math.random(10, 16))
		frame.Rotation = math.random(0, 360)
		frame.Parent = layer()
		local angle = math.rad(math.random(-160, -20))
		local speed = CONFETTI_SPEED.Min + math.random() * (CONFETTI_SPEED.Max - CONFETTI_SPEED.Min)
		table.insert(flakes, {
			frame = frame,
			velocity = Vector2.new(math.cos(angle), math.sin(angle)) * speed,
			spin = math.random(-540, 540),
			position = at,
		})
	end
	local began = os.clock()
	local last = began
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local dt = now - last
		last = now
		local t = (now - began) / CONFETTI_TIME
		for _, flake in flakes do
			flake.velocity += Vector2.new(0, CONFETTI_GRAVITY * dt)
			flake.velocity *= 1 - math.min(1, 1.5 * dt)
			flake.position += flake.velocity * dt
			flake.frame.Position = UDim2.fromOffset(flake.position.X, flake.position.Y)
			flake.frame.Rotation += flake.spin * dt
			flake.frame.BackgroundTransparency = math.clamp((t - 0.6) / 0.4, 0, 1)
		end
		if t >= 1 then
			connection:Disconnect()
			for _, flake in flakes do
				flake.frame:Destroy()
			end
		end
	end)
end

-- Turns `object` once round, swelling, with a gold glow that fades.
function UiJuice.spin(object: GuiObject)
	object.Rotation = 0
	TweenService
		:Create(object, TweenInfo.new(SPIN_TIME, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = 360 })
		:Play()
	task.delay(SPIN_TIME, function()
		object.Rotation = 0
	end)
	UiJuice.pulse(object)
	-- On a frame of its own over it: the tile may have its own stroke.
	local over = Instance.new("Frame")
	over.Name = "JuiceGlow"
	over.BackgroundTransparency = 1
	over.Size = UDim2.fromScale(1, 1)
	over.ZIndex = object.ZIndex + 5
	local corner = object:FindFirstChildOfClass("UICorner")
	if corner then
		corner:Clone().Parent = over
	end
	local glow = Instance.new("UIStroke")
	glow.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	glow.Color = GLOW_COLOR
	glow.Thickness = 4
	glow.Parent = over
	over.Parent = object
	local tween = TweenService:Create(glow, TweenInfo.new(GLOW_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Transparency = 1,
		Thickness = 8,
	})
	tween.Completed:Once(function()
		over:Destroy()
	end)
	tween:Play()
end

-- Counts from 0 up to `target` over `seconds` (easing out), calling `show` with each new whole number and ticking
-- higher as it goes; then `done`. A target of 0 or less calls `done` straight away. Once `live` (optional) says false
-- it stops, silent, without `done`.
function UiJuice.tally(
	target: number,
	seconds: number,
	show: (value: number) -> (),
	done: (() -> ())?,
	live: (() -> boolean)?
)
	target = math.floor(target)
	if target <= 0 then
		show(math.max(target, 0))
		if done then
			done()
		end
		return
	end
	show(0)
	local began = os.clock()
	local shown = 0
	local ticked = -math.huge
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		if live and not live() then
			connection:Disconnect()
			return
		end
		local now = os.clock()
		local alpha = math.clamp((now - began) / seconds, 0, 1)
		local value = math.floor(target * TweenService:GetValue(alpha, Enum.EasingStyle.Quad, Enum.EasingDirection.Out))
		if alpha >= 1 then
			value = target
		end
		if value ~= shown then
			shown = value
			show(value)
			if now - ticked >= TICK_GAP or value == target then
				ticked = now
				Sounds.play("TallyTick", nil, 1 + TICK_RISE * value / target)
			end
		end
		if alpha >= 1 then
			connection:Disconnect()
			if done then
				done()
			end
		end
	end)
end

local targets: { [string]: (key: unknown) -> GuiObject? } = {}

-- Registers a place things fly to: `find` gives the button for a key (nil: none showing).
function UiJuice.setTarget(name: string, find: (key: unknown) -> GuiObject?)
	targets[name] = find
end

function UiJuice.target(name: string, key: unknown): GuiObject?
	local find = targets[name]
	return if find then find(key) else nil
end

return UiJuice
