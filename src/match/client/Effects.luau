--!strict
-- Local "juice": floating damage numbers and combo names and particle bursts. Everything here is cosmetic and cleans itself up.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Ui = require(ReplicatedStorage.Shared.Ui)

local NUMBER_TIME = 0.8
local NUMBER_RISE = 3 -- studs over NUMBER_TIME
local NUMBER_SIZE = 36 -- pixels tall
local BIG_NUMBER_SIZE = 52
-- Combo Multiplier pop-ups: taller, rise higher and stay longer than the rest.
local HUGE_SIZE = 90
local HUGE_TIME = 1.6
local HUGE_RISE = 5
local BURST_LIFETIME = 0.5

local Effects = {}

local folder = Instance.new("Folder")
folder.Name = "Effects"
folder.Parent = workspace

type Number = {
	gui: BillboardGui,
	label: TextLabel,
	started: number,
	drift: Vector3,
	lifetime: number,
	rise: number,
}
local numbers: { Number } = {}

local function anchor(position: Vector3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one * 0.2
	part.Position = position
	part.Parent = folder
	return part
end

local function pop(position: Vector3, text: string, color: Color3, height: number, lifetime: number, rise: number)
	local part = anchor(position)
	local gui = Instance.new("BillboardGui")
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Size = UDim2.fromOffset(height * 3, height)
	gui.Adornee = part
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Ui.FONT
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeColor3 = Ui.COLOR.Ink
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = gui
	gui.Parent = part
	local drift = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5)
	table.insert(
		numbers,
		{ gui = gui, label = label, started = os.clock(), drift = drift, lifetime = lifetime, rise = rise }
	)
	Debris:AddItem(part, lifetime + 0.1)
end

-- Text that pops up at `position`, drifts up and fades. `big` for heavy hits and combos.
function Effects.popText(position: Vector3, text: string, color: Color3, big: boolean)
	pop(position, text, color, if big then BIG_NUMBER_SIZE else NUMBER_SIZE, NUMBER_TIME, NUMBER_RISE)
end

-- The biggest pop-up, for a Combo Multiplier kill.
function Effects.hugeText(position: Vector3, text: string, color: Color3)
	pop(position, text, color, HUGE_SIZE, HUGE_TIME, HUGE_RISE)
end

function Effects.damageNumber(position: Vector3, amount: number, color: Color3, big: boolean)
	Effects.popText(position, tostring(math.round(amount)), color, big)
end

-- `count` particles flying out of `position` at up to `speed` studs per second.
function Effects.burst(position: Vector3, color: Color3, count: number, speed: number, size: number)
	local part = anchor(position)
	local attachment = Instance.new("Attachment")
	attachment.Parent = part
	local emitter = Instance.new("ParticleEmitter")
	emitter.Rate = 0
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.4
	emitter.Lifetime = NumberRange.new(BURST_LIFETIME * 0.6, BURST_LIFETIME)
	emitter.Speed = NumberRange.new(speed * 0.4, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 4
	emitter.Acceleration = Vector3.new(0, -30, 0)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new(0.1)
	emitter.Parent = attachment
	emitter:Emit(count)
	Debris:AddItem(part, BURST_LIFETIME + 0.2)
end

RunService.RenderStepped:Connect(function()
	local time = os.clock()
	for i = #numbers, 1, -1 do
		local entry = numbers[i]
		local alpha = (time - entry.started) / entry.lifetime
		if alpha >= 1 or not entry.gui.Parent then
			table.remove(numbers, i)
		else
			-- Pops in a little bigger, rises fast then slows, fades over the second half.
			local rise = 1 - (1 - alpha) ^ 2
			entry.gui.StudsOffsetWorldSpace = Vector3.new(0, rise * entry.rise, 0) + entry.drift * rise
			local scale = 1 + 0.4 * math.max(0, 1 - alpha * 6)
			entry.label.Size = UDim2.fromScale(scale, scale)
			entry.label.Position = UDim2.fromScale((1 - scale) / 2, (1 - scale) / 2)
			local fade = math.clamp((alpha - 0.5) * 2, 0, 1)
			entry.label.TextTransparency = fade
			entry.label.TextStrokeTransparency = 0.2 + 0.8 * fade
		end
	end
end)

return Effects
