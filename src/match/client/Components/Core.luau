--!strict
-- Shows the Core as a glowing crystal: stood on a corner, it floats above its pedestal, slowly spins and bobs,
-- and lights the area around it. It also shows the Core's HP: it darkens toward DAMAGED_COLOR as HP drops and
-- flashes white, swells and flares its light on each hit. Reads CoreHp/CoreMaxHp from MatchState
-- (MatchRules.ATTR). Wears the Core skin in CoreSkin (CosmeticRules), its colour, material and particles, else the map's.
-- Clockwork (M10, the defenders' look): it floats over a riveted iron plinth on the floor below it, where a big
-- brass-hubbed cog turns the other way to the crystal under a brass spindle reaching up to it, a pinion meshed beside it,
-- and both lurch a tooth ahead on each hit (in low detail through LowMotion, about 10 times a second or less when in view; no plinth where the Core sits too low for one).
-- When a wave is cleared (WaveClear) the crystal hops and the cogs whirr a whole victory turn.
-- With Moving parts Off (LowMotion) it holds still: no spin, bob or cogs; hits still flash and swell it.
-- Local to this client; the server's part stays where the map puts it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local LowMotion = require(ReplicatedStorage.Shared.LowMotion)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Skins = require(ReplicatedStorage.Shared.Skins)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)
local WaveClear = require(script.Parent.Parent.WaveClear)

local ATTR = MatchRules.ATTR
local DAMAGED_COLOR = Color3.fromRGB(70, 20, 20)
local HIT_TIME = 0.3
-- How much bigger the Core gets at the start of a hit.
local HIT_SWELL = 0.15
local SPIN_SPEED = math.rad(25) -- per second, around the vertical
local BOB_HEIGHT = 0.6
local BOB_PERIOD = 3.5
-- Gap between the crystal's lowest corner and the part's resting bottom at the low point of the bob.
local FLOAT_GAP = 0.6
-- Turns the cube so one body diagonal points straight up.
local TILT = CFrame.Angles(0, 0, math.atan(1 / math.sqrt(2))) * CFrame.Angles(-math.pi / 4, 0, 0)
local LIGHT_RANGE = 18
local LIGHT_BRIGHTNESS = 1.5
local HIT_BRIGHTNESS = 5
-- A Core skin's particles are this much bigger and denser than a trap's (Skins.emitter).
local CORE_PARTICLES = 2.5

-- Clockwork: colours (DefenseModel's), the floor searched for under the Core, the least room between it and the
-- crystal's lowest corner for a plinth, the big cog's teeth, pitch radius, tooth depth and thickness, the pinion's
-- teeth (same pitch), the cogs' turn speed and the lurch time on a hit.
local BRASS = Color3.fromRGB(230, 190, 70)
local GEAR = Color3.fromRGB(170, 125, 45)
local IRON = Color3.fromRGB(70, 70, 80)
local FLOOR_SEARCH = 20
local CLOCKWORK_ROOM = 3
local COG_TEETH = 16
local COG_RADIUS = 2.6
local COG_DEPTH = 0.44
local COG_THICK = 0.4
local PINION_TEETH = 6
local COG_SPEED = math.rad(14)
local LURCH_TIME = 0.25
-- Wave clear: the crystal's hop (studs).
local CHEER_HOP = 1.2
local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- a Cylinder's X axis along +Y

-- A clockwork piece: a part and where it sits on its cog's axle frame.
type Piece = { part: BasePart, rest: CFrame }
type Clockwork = { model: Model, big: CFrame, pinion: CFrame, bigParts: { Piece }, pinionParts: { Piece } }

local function piece(
	model: Model,
	name: string,
	size: Vector3,
	color: Color3,
	at: CFrame,
	shape: Enum.PartType?
): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Metal
	part.Shape = shape or Enum.PartType.Block
	part.CFrame = at
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Parent = model
	return part
end

-- A cog at `axle` (its +Y the axle), `thick` thick, its parts added to `into` relative to the axle.
local function cog(
	model: Model,
	axle: CFrame,
	teeth: number,
	radius: number,
	thick: number,
	cap: number,
	into: { Piece }
)
	local inner = radius - COG_DEPTH / 2
	local parts = {
		piece(model, "Cog", Vector3.new(thick, 2 * inner, 2 * inner), GEAR, axle * VERTICAL, Enum.PartType.Cylinder),
		piece(model, "CogCap", Vector3.new(thick + 0.2, cap, cap), BRASS, axle * VERTICAL, Enum.PartType.Cylinder),
	}
	local width = 2 * math.pi * radius / teeth * 0.5
	for k = 0, teeth - 1 do
		table.insert(
			parts,
			piece(
				model,
				"CogTooth",
				Vector3.new(width, thick - 0.04, COG_DEPTH + 0.1),
				GEAR,
				axle * CFrame.Angles(0, k * 2 * math.pi / teeth, 0) * CFrame.new(0, 0, -(radius - 0.05))
			)
		)
	end
	for _, part in parts do
		table.insert(into, { part = part, rest = axle:ToObjectSpace(part.CFrame) })
	end
end

-- The clockwork under a Core resting at `rest` (its bottom's centre), on the floor below it; nil when there's no
-- floor or not enough room (the Sandbox's low pedestal).
local function buildClockwork(core: BasePart, rest: Vector3): Clockwork?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { core }
	local hit = workspace:Raycast(rest + Vector3.new(0, 0.5, 0), Vector3.new(0, -FLOOR_SEARCH, 0), params)
	if not hit then
		return nil
	end
	local floor = hit.Position
	local room = rest.Y + FLOAT_GAP - floor.Y
	if room < CLOCKWORK_ROOM then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "CoreClockwork"
	local base = CFrame.new(floor)
	-- The plinth: sunk a little into the floor, rivets round its top's rim.
	local plinth = COG_RADIUS + 0.8
	piece(
		model,
		"Plinth",
		Vector3.new(0.6, 2 * plinth, 2 * plinth),
		IRON,
		base * CFrame.new(0, 0.25, 0) * VERTICAL,
		Enum.PartType.Cylinder
	)
	for k = 0, 7 do
		local at = base * CFrame.Angles(0, (k + 0.5) * math.pi / 4, 0) * CFrame.new(0, 0.55, -(plinth - 0.25))
		piece(model, "Rivet", Vector3.one * 0.28, BRASS, at, Enum.PartType.Ball)
	end
	-- The big cog, a brass spindle up from its hub to just under the crystal's lowest corner (round, so it needn't turn).
	local big = base * CFrame.new(0, 0.55 + COG_THICK / 2 + 0.02, 0)
	local bigParts = {}
	cog(model, big, COG_TEETH, COG_RADIUS, COG_THICK, 1.4, bigParts)
	local tip = room - 0.7
	piece(
		model,
		"Spindle",
		Vector3.new(tip - 0.5, 0.5, 0.5),
		BRASS,
		base * CFrame.new(0, (tip + 0.5) / 2, 0) * VERTICAL,
		Enum.PartType.Cylinder
	)
	piece(model, "SpindleTip", Vector3.one * 0.7, BRASS, base * CFrame.new(0, tip, 0), Enum.PartType.Ball)
	-- The pinion on its post, meshed with the big cog's tooth that points +X (a gap of its own faces it).
	local pinionRadius = COG_RADIUS * PINION_TEETH / COG_TEETH
	local pinion = big * CFrame.new(COG_RADIUS + pinionRadius, 0, 0)
	piece(
		model,
		"PinionPost",
		Vector3.new(big.Y - floor.Y + 0.05, 0.5, 0.5),
		IRON,
		CFrame.new(pinion.X, (big.Y + floor.Y - 0.05) / 2, pinion.Z) * VERTICAL,
		Enum.PartType.Cylinder
	)
	local pinionParts = {}
	cog(model, pinion, PINION_TEETH, pinionRadius, COG_THICK - 0.08, 0.9, pinionParts)
	model.Parent = core.Parent
	return { model = model, big = big, pinion = pinion, bigParts = bigParts, pinionParts = pinionParts }
end

-- Turns the clockwork's big cog to `angle` radians (the pinion follows, meshed).
local function turnClockwork(clockwork: Clockwork, angle: number)
	for _, entry in clockwork.bigParts do
		entry.part.CFrame = clockwork.big * CFrame.Angles(0, angle, 0) * entry.rest
	end
	local pinion = -angle * COG_TEETH / PINION_TEETH
	for _, entry in clockwork.pinionParts do
		entry.part.CFrame = clockwork.pinion * CFrame.Angles(0, pinion, 0) * entry.rest
	end
end

return function(instance: Instance): Types.Cleanup
	if not instance:IsA("BasePart") then
		return function() end
	end
	local core = instance
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local mapColor, mapMaterial = core.Color, core.Material
	local fullColor = mapColor
	local fullSize = core.Size
	local fullCFrame = core.CFrame
	local restY = fullCFrame.Position.Y - fullSize.Y / 2
	local lastHp = state:GetAttribute(ATTR.CoreHp)
	local hitAt = -math.huge
	local hits = 0
	local cheerAt, cheers = -math.huge, 0
	local stopCheer = WaveClear.listen(function()
		local at = WaveClear.start(core.Position)
		if at then
			cheerAt = at
			cheers += 1
		end
	end)
	local clockwork = if core.Transparency < 1
		then buildClockwork(core, Vector3.new(fullCFrame.Position.X, restY, fullCFrame.Position.Z))
		else nil

	local light = Instance.new("PointLight")
	light.Range = LIGHT_RANGE
	light.Shadows = false
	light.Parent = core

	local function healthColor(): Color3
		local hp, maxHp = state:GetAttribute(ATTR.CoreHp), state:GetAttribute(ATTR.CoreMaxHp)
		if typeof(hp) ~= "number" or typeof(maxHp) ~= "number" or maxHp <= 0 then
			return fullColor
		end
		return DAMAGED_COLOR:Lerp(fullColor, math.clamp(hp / maxHp, 0, 1))
	end

	-- The skin's particles (Config.SKIN_PARTICLES), if it has any.
	local particles: ParticleEmitter? = nil
	local function dress()
		local cosmetic = CosmeticRules.get(state:GetAttribute(ATTR.CoreSkin))
		local look = cosmetic and cosmetic.core
		fullColor = if look then look.color else mapColor
		core.Material = if look then look.material else mapMaterial
		if particles then
			particles:Destroy()
		end
		particles = Skins.emitter(core, cosmetic and cosmetic.particle, CORE_PARTICLES)
	end
	dress()
	local skinChanged = state:GetAttributeChangedSignal(ATTR.CoreSkin):Connect(dress)

	local hpChanged = state:GetAttributeChangedSignal(ATTR.CoreHp):Connect(function()
		local hp = state:GetAttribute(ATTR.CoreHp)
		if typeof(hp) == "number" and typeof(lastHp) == "number" and hp < lastHp then
			hitAt = os.clock()
			hits += 1
			Sounds.play("CoreHit", core.Position)
		end
		lastHp = hp
	end)
	-- The cogs turn against the crystal and lurch a tooth ahead on each hit; each victory turn eases in and out over
	-- the reaction, and stays turned.
	local function turnCogs(now: number)
		if not clockwork then
			return
		end
		local cheer = math.clamp((now - cheerAt) / WaveClear.TIME, 0, 1)
		local lurch = 1 - math.clamp((now - hitAt) / LURCH_TIME, 0, 1)
		local teeth = hits - lurch * lurch
		local turns = cheers - 1 + cheer * cheer * (3 - 2 * cheer)
		turnClockwork(clockwork, -now * COG_SPEED - teeth * 2 * math.pi / COG_TEETH - math.max(turns, 0) * 2 * math.pi)
	end
	local stopLow = if clockwork then LowMotion.add(core, turnCogs) else nil
	local render = RunService.RenderStepped:Connect(function()
		local now = os.clock()
		local hit = 1 - math.clamp((now - hitAt) / HIT_TIME, 0, 1)
		local color = healthColor():Lerp(Color3.new(1, 1, 1), hit)
		local size = fullSize * (1 + HIT_SWELL * hit)
		-- Half the body diagonal: how far the lowest corner hangs below the centre.
		local hang = size.Magnitude / 2
		local still = LowMotion.mode() == "Off"
		local bob = if still then 0 else BOB_HEIGHT * (1 + math.sin(now * 2 * math.pi / BOB_PERIOD)) / 2
		-- Wave clear: 0..1 through the reaction (1 when none is running).
		local cheer = math.clamp((now - cheerAt) / WaveClear.TIME, 0, 1)
		if cheer < 1 then
			bob += CHEER_HOP * math.sin(math.clamp(cheer / 0.6, 0, 1) * math.pi)
		end
		core.Color = color
		core.Size = size
		core.CFrame = CFrame.new(fullCFrame.Position.X, restY + FLOAT_GAP + hang + bob, fullCFrame.Position.Z)
			* CFrame.Angles(0, if still then 0 else now * SPIN_SPEED, 0)
			* TILT
		light.Color = color
		light.Brightness = LIGHT_BRIGHTNESS + (HIT_BRIGHTNESS - LIGHT_BRIGHTNESS) * hit
		if LowMotion.mode() == "Full" then
			turnCogs(now)
		end
	end)

	return function()
		stopCheer()
		hpChanged:Disconnect()
		skinChanged:Disconnect()
		render:Disconnect()
		if stopLow then
			stopLow()
		end
		light:Destroy()
		if clockwork then
			clockwork.model:Destroy()
		end
		if particles then
			particles:Destroy()
		end
		core.Color = mapColor
		core.Material = mapMaterial
		core.Size = fullSize
		core.CFrame = fullCFrame
	end
end
