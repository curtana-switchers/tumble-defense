--!strict
-- Idle life for traps that otherwise stand still, local to this client: the War Banner's flag flutters (its cog rides
-- it, DefenseModel.carryCogs), the Healing Flower sways, the Mana Crystal floats and turns, the Wisp Orb bobs with its
-- wisps circling it, the Jinx Sigil's and Lodestone Rune's glyphs pulse round the ring (the eye and the lodestone
-- with them), the Gnome Hut's chimney puffs, Hot Coals glow and flicker, the Tar Pit's bubbles swell and pop, the
-- Bounty Board's coin glints now and then and the Sun Prism's light shimmers. It moves the look's own parts from
-- their rest in the body's top frame, so a hop (TrapJuice) carries them, and leaves Transparency and
-- LocalTransparencyModifier alone (Broken fading, ViewGhost). None of these parts are posed by the fire animations.
-- Only near the camera and on screen (every frame within Config.ENEMY_NEAR_ANIM_DISTANCE, ENEMY_MID_ANIM_INTERVAL out
-- to ENEMY_FAR_ANIM_DISTANCE); back at rest while building, sold, Broken, Dazed or Unmounted. One RenderStepped loop
-- for every trap. In low detail the shared LowMotion stepper moves those in view instead, about 10 times a second
-- or less: their idle life, and their main cog clicking a tooth round now and then (DefenseModel.idleCog; full detail
-- clicks it per shot instead), so every trap attaches here.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseModel = require(ReplicatedStorage.Shared.DefenseModel)
local LowMotion = require(ReplicatedStorage.Shared.LowMotion)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)

local ATTR = BuildRules.ATTR
local TrapIdle = {}

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local ON_SCREEN_NEAR = 15 -- studs: always animate this close, even just off screen
local SMOKE = Color3.fromRGB(225, 222, 215)
local PUFF_GAP = 0.8 -- seconds between chimney puffs
local CLICK_EASE = 0.3 -- share of a low-detail click gap the cog's click takes

-- A part with what it is at rest: its frame in the body's top frame, colour and size.
type Held = { part: BasePart, rest: CFrame, color: Color3, size: Vector3 }
type Rig = { step: (top: CFrame, t: number) -> (), reset: (top: CFrame) -> () }
type Entry = {
	instance: Instance,
	model: Model,
	body: BasePart,
	id: string,
	phase: number,
	rig: Rig?,
	dirty: boolean,
	active: boolean,
	lastAt: number,
	connection: RBXScriptConnection,
	cogs: boolean,
	-- Low detail: where the main cog was last posed (teeth), so a cog at rest between clicks isn't posed again.
	teeth: number?,
}

local function hold(model: Model, top: CFrame, names: { [string]: boolean }): { Held }
	local list = {}
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") and names[part.Name] then
			table.insert(
				list,
				{ part = part, rest = top:ToObjectSpace(part.CFrame), color = part.Color, size = part.Size }
			)
		end
	end
	return list
end

local function place(top: CFrame, list: { Held }, offset: CFrame)
	for _, held in list do
		held.part.CFrame = top * offset * held.rest
	end
end

local function restore(top: CFrame, list: { Held })
	for _, held in list do
		held.part.CFrame = top * held.rest
		held.part.Color = held.color
		held.part.Size = held.size
	end
end

-- Turns `angles` about `pivot` (top frame).
local function about(pivot: Vector3, turn: CFrame): CFrame
	return CFrame.new(pivot) * turn * CFrame.new(-pivot)
end

local function lightOf(list: { Held }): (PointLight?, number)
	for _, held in list do
		local light = held.part:FindFirstChildOfClass("PointLight")
		if light then
			return light, light.Brightness
		end
	end
	return nil, 0
end

-- 0..1, smooth.
local function wave(x: number): number
	return 0.5 + 0.5 * math.sin(x)
end

-- Glyphs that pulse brighter in a wave running round the ring, slower for the rune.
local function ringPulse(glyphs: { Held }, t: number, speed: number, depth: number)
	for index, held in glyphs do
		held.part.Color = held.color:Lerp(BLACK, depth * wave(speed * t - index * 2 * math.pi / #glyphs))
	end
end

local RIGS: { [string]: (model: Model, top: CFrame) -> Rig? } = {
	WarBanner = function(model, top)
		local parts = hold(model, top, { Flag = true, Axle = true, PawlPin = true })
		local flag: Held? = nil
		for _, held in parts do
			if held.part.Name == "Flag" then
				flag = held
			end
		end
		if not flag then
			return nil
		end
		local pivot = (flag.rest * CFrame.new(0, flag.size.Y / 2, 0)).Position
		return {
			step = function(t, now)
				-- Only ever out from the pole (the flag's bottom toward -Z), twisting a little.
				local out = 0.1 * wave(2.3 * now) + 0.035 * wave(5.3 * now + 1)
				local offset = about(pivot, CFrame.Angles(out, 0.07 * math.sin(1.7 * now), 0))
				place(t, parts, offset)
				DefenseModel.carryCogs(model, offset)
			end,
			reset = function(t)
				restore(t, parts)
				DefenseModel.carryCogs(model, nil)
			end,
		}
	end,
	HealingFlower = function(model, top)
		local parts = hold(model, top, { Stem = true, Leaf = true, Petal = true, Heart = true })
		local pots = hold(model, top, { Pot = true })
		if #pots == 0 then
			return nil
		end
		local pot = pots[1]
		local pivot = (pot.rest * CFrame.new(pot.size.X / 2, 0, 0)).Position -- the pot's rim (its X is up)
		return {
			step = function(t, now)
				place(
					t,
					parts,
					about(pivot, CFrame.Angles(0.05 * math.sin(1.3 * now), 0, 0.06 * math.sin(1.7 * now + 1)))
				)
			end,
			reset = function(t)
				restore(t, parts)
			end,
		}
	end,
	ManaCrystal = function(model, top)
		local parts = hold(model, top, { Crystal = true })
		if #parts == 0 then
			return nil
		end
		local pivot = parts[1].rest.Position
		local light, brightness = lightOf(parts)
		return {
			step = function(t, now)
				local float = CFrame.new(0, 0.07 * math.sin(1.2 * now), 0) * CFrame.Angles(0, 0.5 * now, 0)
				place(t, parts, about(pivot, float))
				if light then
					light.Brightness = brightness * (0.8 + 0.4 * wave(2 * now))
				end
			end,
			reset = function(t)
				restore(t, parts)
				if light then
					light.Brightness = brightness
				end
			end,
		}
	end,
	WispOrb = function(model, top)
		local orb = hold(model, top, { Muzzle = true })
		local wisps = hold(model, top, { Wisp = true })
		if #orb == 0 then
			return nil
		end
		local k = orb[1].size.X / 1.1
		return {
			step = function(t, now)
				place(t, orb, CFrame.new(0, 0.08 * k * math.sin(1.4 * now), 0))
				local turn = 0.8 * now
				for index, held in wisps do
					local bob = 0.12 * k * math.sin(2.1 * now + index * 2)
					held.part.CFrame = t * CFrame.new(0, bob, 0) * CFrame.Angles(0, turn, 0) * held.rest
				end
			end,
			reset = function(t)
				restore(t, orb)
				restore(t, wisps)
			end,
		}
	end,
	JinxSigil = function(model, top)
		local glyphs = hold(model, top, { Glyph = true })
		local eye = hold(model, top, { Eye = true })
		local light, brightness = lightOf(eye)
		return {
			step = function(_, now)
				ringPulse(glyphs, now, 2, 0.45)
				local beat = wave(2.4 * now)
				for _, held in eye do
					held.part.Size = held.size * (1 + 0.07 * beat)
				end
				if light then
					light.Brightness = brightness * (0.7 + 0.6 * beat)
				end
			end,
			reset = function(t)
				restore(t, glyphs)
				restore(t, eye)
				if light then
					light.Brightness = brightness
				end
			end,
		}
	end,
	LodestoneRune = function(model, top)
		local glyphs = hold(model, top, { Glyph = true, Spoke = true })
		local stone = hold(model, top, { Lodestone = true })
		local light, brightness = lightOf(stone)
		return {
			step = function(t, now)
				ringPulse(glyphs, now, 1.3, 0.4)
				local beat = wave(1.3 * now)
				place(t, stone, CFrame.new(0, 0.06 * beat, 0))
				if light then
					light.Brightness = brightness * (0.7 + 0.6 * beat)
				end
			end,
			reset = function(t)
				restore(t, glyphs)
				restore(t, stone)
				if light then
					light.Brightness = brightness
				end
			end,
		}
	end,
	GnomeHut = function(model)
		local chimney = model:FindFirstChild("Chimney")
		if not chimney or not chimney:IsA("BasePart") then
			return nil
		end
		local old = chimney:FindFirstChild("IdleSmoke")
		if old then
			old:Destroy()
		end
		local attachment = Instance.new("Attachment")
		attachment.Name = "IdleSmoke"
		attachment.Position = Vector3.new(chimney.Size.X / 2 + 0.1, 0, 0) -- its X is up
		local smoke = Instance.new("ParticleEmitter")
		-- Round puffs like a Broken trap's smoke (Defense), but pale.
		smoke.EmissionDirection = Enum.NormalId.Right
		smoke.Color = ColorSequence.new(SMOKE)
		smoke.LightInfluence = 1
		smoke.Rate = 0 -- puffed by hand: low graphics quality thins out Rate to nothing
		smoke.Lifetime = NumberRange.new(1.6, 2.2)
		smoke.Speed = NumberRange.new(1, 1.4)
		smoke.SpreadAngle = Vector2.new(12, 12)
		smoke.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, chimney.Size.Y * 0.8),
			NumberSequenceKeypoint.new(1, chimney.Size.Y * 2.2),
		})
		smoke.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
		smoke.Parent = attachment
		attachment.Parent = chimney
		local puffs = 0
		return {
			step = function(_, now)
				local due = math.floor(now / PUFF_GAP)
				if due ~= puffs then
					puffs = due
					smoke:Emit(1)
				end
			end,
			reset = function() end,
		}
	end,
	HotCoals = function(model, top)
		local coals = {}
		for _, held in hold(model, top, { Coal = true }) do
			if held.part.Material == Enum.Material.Neon then
				table.insert(coals, held)
			end
		end
		local ash = hold(model, top, { Ash = true })
		local light, brightness = lightOf(ash)
		return {
			step = function(_, now)
				for index, held in coals do
					held.part.Color = held.color:Lerp(BLACK, 0.4 * wave(1.7 * now + index * 2.3))
				end
				if light then
					light.Brightness = brightness * (0.85 + 0.15 * math.sin(7 * now) + 0.1 * math.sin(11.3 * now))
				end
			end,
			reset = function(t)
				restore(t, coals)
				if light then
					light.Brightness = brightness
				end
			end,
		}
	end,
	TarPit = function(model, top)
		local bubbles = hold(model, top, { Bubble = true })
		return {
			step = function(_, now)
				-- Each swells over its cycle, then pops back small.
				for index, held in bubbles do
					local share = (now / 2.6 + index * 0.37) % 1
					held.part.Size = held.size * (0.55 + 0.6 * share)
				end
			end,
			reset = function(t)
				restore(t, bubbles)
			end,
		}
	end,
	BountyBoard = function(model, top)
		local coin = hold(model, top, { Coin = true })
		return {
			step = function(_, now)
				-- A short glint every ~5 s.
				local glint = math.max(0, math.sin(1.25 * now)) ^ 14
				for _, held in coin do
					held.part.Color = held.color:Lerp(WHITE, 0.7 * glint)
				end
			end,
			reset = function(t)
				restore(t, coin)
			end,
		}
	end,
	SunPrism = function(model, top)
		local crystal = hold(model, top, { Muzzle = true })
		local light, brightness = lightOf(crystal)
		if not light then
			return nil
		end
		local shown = light
		return {
			step = function(_, now)
				shown.Brightness = brightness * (0.75 + 0.5 * wave(1.6 * now) * wave(2.9 * now + 1))
			end,
			reset = function()
				shown.Brightness = brightness
			end,
		}
	end,
}

local entries: { [Entry]: boolean } = {}
local loop: RBXScriptConnection? = nil

local function topOf(body: BasePart): CFrame
	return body.CFrame * CFrame.new(0, body.Size.Y / 2, 0)
end

local function still(entry: Entry): boolean
	local instance = entry.instance
	local now = MatchClock.now()
	local buildEnd, dazed = instance:GetAttribute(ATTR.BuildEnd), instance:GetAttribute(ATTR.DazedUntil)
	return (typeof(buildEnd) == "number" and now < buildEnd)
		or instance:GetAttribute(ATTR.SellEnd) ~= nil
		or instance:GetAttribute(ATTR.Broken) == true
		or instance:GetAttribute(ATTR.Unmounted) == true
		or (typeof(dazed) == "number" and now < dazed)
end

local function rest(entry: Entry)
	if entry.active and entry.rig and entry.body.Parent then
		entry.rig.reset(topOf(entry.body))
	end
	entry.active = false
end

local function fresh(entry: Entry)
	if entry.dirty then
		rest(entry)
		entry.rig = nil
		entry.teeth = nil
		entry.dirty = false
	end
end

local function rigOf(entry: Entry, top: CFrame): Rig?
	if not entry.rig then
		local build = RIGS[entry.id]
		entry.rig = if build then build(entry.model, top) else nil
	end
	return entry.rig
end

-- Low detail (LowMotion): idle life, and the main cog clicking a tooth every Config.LOW_MOTION_CLICK seconds.
local function lowStep(entry: Entry, now: number)
	fresh(entry)
	if not entry.body.Parent or still(entry) then
		rest(entry)
		return
	end
	local top = topOf(entry.body)
	local t = now + entry.phase
	local rig = rigOf(entry, top)
	if rig then
		entry.active = true
		rig.step(top, t)
	end
	if entry.cogs then
		local clicks = t / Config.LOW_MOTION_CLICK
		local into = math.clamp((clicks % 1) / CLICK_EASE, 0, 1)
		local teeth = math.floor(clicks) + 1 - (1 - into) ^ 2
		if teeth ~= entry.teeth then
			entry.teeth = teeth
			entry.cogs = DefenseModel.idleCog(entry.model, teeth)
		end
	end
end

-- The mode the last tick ran in: leaving full motion rests every pose it left (low motion poses only what it steps).
local lastMode = "Full"

local function tick()
	local camera = workspace.CurrentCamera
	local mode = LowMotion.mode()
	local was = lastMode
	lastMode = mode
	if mode == "Off" or (mode ~= "Full" and was == "Full") then
		for entry in entries do
			rest(entry)
		end
		return
	end
	if not camera or mode ~= "Full" then
		return
	end
	local eye = camera.CFrame.Position
	local clock = os.clock()
	for entry in entries do
		fresh(entry)
		if not RIGS[entry.id] then
			continue
		end
		local position = entry.body.Position
		local away = (position - eye).Magnitude
		local _, onScreen = camera:WorldToViewportPoint(position)
		if still(entry) or away > Config.ENEMY_FAR_ANIM_DISTANCE or not (onScreen or away < ON_SCREEN_NEAR) then
			rest(entry)
			continue
		end
		if away > Config.ENEMY_NEAR_ANIM_DISTANCE and clock - entry.lastAt < Config.ENEMY_MID_ANIM_INTERVAL then
			continue
		end
		entry.lastAt = clock
		local top = topOf(entry.body)
		local rig = rigOf(entry, top)
		if rig then
			entry.active = true
			rig.step(top, clock + entry.phase)
		end
	end
end

-- Starts idle life on a placed defense of look `id` (its Model and Body). Returns its cleanup.
function TrapIdle.attach(instance: Instance, model: Model, body: BasePart, id: string): () -> ()
	local entry: Entry
	entry = {
		instance = instance,
		model = model,
		body = body,
		id = id,
		-- Out of step with its neighbours.
		phase = (body.Position.X * 0.37 + body.Position.Z * 0.61) % 100,
		rig = nil,
		dirty = false,
		active = false,
		lastAt = 0,
		-- Parts that arrive late (streaming) join on the next capture.
		connection = model.ChildAdded:Connect(function(child)
			if child:IsA("BasePart") then
				entry.dirty = true
			end
		end),
		cogs = true,
	}
	entries[entry] = true
	local stopLow = LowMotion.add(body, function(now)
		lowStep(entry, now)
	end, function()
		rest(entry)
	end)
	if not loop then
		loop = RunService.RenderStepped:Connect(tick)
	end
	return function()
		entry.connection:Disconnect()
		stopLow()
		rest(entry)
		entries[entry] = nil
		local smoke = model:FindFirstChild("IdleSmoke", true)
		if smoke then
			smoke:Destroy()
		end
		if next(entries) == nil and loop then
			loop:Disconnect()
			loop = nil
		end
	end
end

return TrapIdle
