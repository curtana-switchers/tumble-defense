--!strict
-- Client only, used by both places: draws a title's text in its title effect (Config.TITLE_LOOKS, Types.TitleStyle;
-- the cosmetic worn in CosmeticRules.TITLE): one colour, a gradient (a UIGradient), a glow (the outline in the glow's
-- colour, pulsing) or a motion (Shimmer: a white glint sweeps across the gold; Rainbow: the hues run). With no
-- effect the text is brass outlined in ink, as titles always were. Used by the title over each head (TitleTags) and
-- the Shop's and Cosmetics menu's previews. Moving looks animate every frame while their label is in the game.
local RunService = game:GetService("RunService")

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)
local Ui = require(script.Parent.Ui)

local TitleLook = {}

local GRADIENT = "Look"
-- Shimmer: seconds for the glint to cross, then the pause before the next; the glint's half width (0-1 of the text).
local SWEEP, REST, GLINT = 1.4, 1.2, 0.12
-- Rainbow: hue turns a second, hue spread across the text, and its saturation.
local HUE_SPEED, HUE_SPAN, HUE_SAT = 0.25, 0.8, 0.6
local RAINBOW_KEYS = 7
-- Glow: the outline's transparency swings between these, this many times a second.
local GLOW_LOW, GLOW_HIGH, GLOW_RATE = 0.05, 0.45, 0.6

type Moving = { label: TextLabel, gradient: UIGradient?, style: Types.TitleStyle }
local moving: { [TextLabel]: Moving } = {}
local running = false

local function rainbow(time: number): ColorSequence
	local keys = {}
	for i = 0, RAINBOW_KEYS - 1 do
		local at = i / (RAINBOW_KEYS - 1)
		local hue = (time * HUE_SPEED + at * HUE_SPAN) % 1
		table.insert(keys, ColorSequenceKeypoint.new(at, Color3.fromHSV(hue, HUE_SAT, 1)))
	end
	return ColorSequence.new(keys)
end

local function step()
	local now = os.clock()
	for label, entry in moving do
		if not label.Parent then
			moving[label] = nil
			continue
		end
		local style, gradient = entry.style, entry.gradient
		if style.motion == "Rainbow" and gradient then
			gradient.Color = rainbow(now)
		elseif style.motion == "Shimmer" and gradient then
			local cycle = (now % (SWEEP + REST)) / SWEEP
			-- The glint (at the gradient's middle) runs from past the left edge to past the right one.
			local at = if cycle <= 1 then -0.5 - GLINT + cycle * (1 + 2 * GLINT) else 0.5 + GLINT
			gradient.Offset = Vector2.new(at, 0)
		end
		if style.glow then
			local wave = 0.5 + 0.5 * math.sin(now * GLOW_RATE * 2 * math.pi)
			label.TextStrokeTransparency = GLOW_LOW + (GLOW_HIGH - GLOW_LOW) * wave
		end
	end
end

local function track(entry: Moving)
	moving[entry.label] = entry
	if not running then
		running = true
		RunService.RenderStepped:Connect(step)
	end
end

-- The look of title effect `id` (a TitleLook CosmeticId), or nil for none or an unknown id.
function TitleLook.style(id: unknown): Types.TitleStyle?
	local cosmetic = if type(id) == "string" then Config.COSMETICS[id] else nil
	return if cosmetic and cosmetic.kind == "TitleLook" then cosmetic.look else nil
end

-- Draws `label`'s text in title effect `id` (nil or "" for the plain brass look). Call again to change it.
function TitleLook.apply(label: TextLabel, id: string?)
	TitleLook.applyStyle(label, TitleLook.style(id))
end

-- Draws `label`'s text in look `style` (nil for the plain brass look).
function TitleLook.applyStyle(label: TextLabel, style: Types.TitleStyle?)
	local old = label:FindFirstChild(GRADIENT)
	if old then
		old:Destroy()
	end
	moving[label] = nil
	label.TextColor3 = Ui.COLOR.Brass
	label.TextStrokeColor3 = Ui.COLOR.Ink
	label.TextStrokeTransparency = 0
	if not style then
		return
	end
	local gradient: UIGradient? = nil
	if style.gradient or style.motion then
		local made = Instance.new("UIGradient")
		made.Name = GRADIENT
		if style.motion == "Shimmer" then
			local base = style.color or Ui.COLOR.Coin
			made.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, base),
				ColorSequenceKeypoint.new(0.5 - GLINT, base),
				ColorSequenceKeypoint.new(0.5, Color3.new(1, 1, 1)),
				ColorSequenceKeypoint.new(0.5 + GLINT, base),
				ColorSequenceKeypoint.new(1, base),
			})
			made.Offset = Vector2.new(0.5 + GLINT, 0)
		elseif style.motion == "Rainbow" then
			made.Color = rainbow(os.clock())
		elseif style.gradient then
			local colors = style.gradient
			local keys = {}
			for i, color in colors do
				table.insert(keys, ColorSequenceKeypoint.new((i - 1) / math.max(1, #colors - 1), color))
			end
			if #keys == 1 then
				table.insert(keys, ColorSequenceKeypoint.new(1, colors[1]))
			end
			made.Color = ColorSequence.new(keys)
		end
		made.Parent = label
		gradient = made
		-- The gradient tints the text: white lets its colours show as they are.
		label.TextColor3 = Color3.new(1, 1, 1)
	elseif style.color then
		label.TextColor3 = style.color
	end
	if style.glow then
		label.TextStrokeColor3 = style.glow
	end
	if style.motion or style.glow then
		track({ label = label, gradient = gradient, style = style })
	end
end

return TitleLook
