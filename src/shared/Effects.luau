--!strict
-- Local "juice": floating damage numbers and combo names and particle bursts. Everything here is cosmetic and cleans itself up.
-- Damage numbers past Config.DETAIL_NUMBERS on screen (LOW_DETAIL_NUMBERS in low detail, Detail) are skipped, and
-- low detail bursts fewer particles. `confetti` bursts a defeating player's equipped confetti (CosmeticRules).
-- `blastArea` shows a thread's blast (the ThreadBlast remote, started by `listenBlasts`) as a disc on the floor
-- the size of its reach (a boss's defeat as a shockwave too). `echoRipple` marks an Echo thread's second landing on an
-- enemy, `ring` a crit or an elite's defeat, `callout` a multi-kill.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local Detail = require(script.Parent.Detail)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local Skins = require(ReplicatedStorage.Shared.Skins)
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
-- The most hit bursts started per second (phones' low detail: fewer).
local BURSTS_PER_SECOND = 40
local BURSTS_PER_SECOND_LOW = 15
local burstSecond, burstsThisSecond = 0, 0
-- Confetti: flakes per burst (over all its colours), their life, fall and flutter.
local CONFETTI_COUNT = 24
local CONFETTI_LIFETIME = 1.3
local CONFETTI_FALL = 18
local CONFETTI_SPIN = 360
-- Particles a theme's confetti bursts on top (Config.SKIN_PARTICLES).
local CONFETTI_EXTRA = 10
-- Crit numbers: bigger than a Combo Multiplier pop at first, punch in, shake, then settle and rise.
local CRIT_SIZE = 80
local CRIT_TIME = 1.2
local CRIT_RISE = 4.5
local CRIT_PUNCH = 1.2 -- extra scale at the start
local CRIT_SHAKE = 14 -- degrees of wobble while it punches in
local CRIT_COLOR = Color3.fromRGB(255, 214, 60)
local CRIT_STROKE = Color3.fromRGB(150, 20, 10)
-- Thread blasts: the floor disc grows to the blast's reach in BLAST_GROW seconds, then fades out by BLAST_TIME; a
-- dome over it fades faster. Each disc sits a random BLAST_LIFT over the floor so two never share a plane. The floor
-- is looked for up to BLAST_DROP studs under the blast. At most this many a second (phones' low detail: fewer).
local BLAST_GROW = 0.12
local BLAST_TIME = 0.5
local BLAST_DOME_TIME = 0.25
local BLAST_LIFT = NumberRange.new(0.08, 0.2)
local BLAST_DISC = 0.05
local BLAST_START = 0.45
local BLAST_DOME_START = 0.75
local BLAST_DROP = 20
local BLASTS_PER_SECOND = 12
local BLASTS_PER_SECOND_LOW = 5
local blastSecond, blastsThisSecond = 0, 0
-- Echo ripples: ECHO_SHELLS shimmering shells, ECHO_GAP seconds apart, each growing from ECHO_FROM to ECHO_TO times
-- the enemy's radius over ECHO_TIME as it fades (one shell in low detail).
-- Full Swing's wave: seconds it takes to sweep, and how thick and tall the crescent is.
local WAVE_TIME = 0.22
local WAVE_THICK = 0.6
local WAVE_HEIGHT = 2.2
local WAVE_START = 0.3
local ECHO_SHELLS = 2
local ECHO_GAP = 0.08
local ECHO_TIME = 0.3
local ECHO_FROM = 1.1
local ECHO_TO = 2.2
local ECHO_START = 0.2
-- Rings (a crit, an elite's defeat): a bright shell growing from RING_FROM to RING_TO times the enemy's radius as it
-- fades over RING_TIME.
local RING_TIME = 0.2
local RING_FROM = 1
local RING_TO = 2.6
local RING_START = 0
-- Callouts (a multi-kill): between a big number and a Combo Multiplier pop, punching in with a little wobble.
local CALLOUT_SIZE = 70
local CALLOUT_TIME = 1
local CALLOUT_RISE = 3.5
local CALLOUT_PUNCH = 0.8
local CALLOUT_SHAKE = 8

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
	punch: number,
	shake: number,
	-- Done punching in (its size and turn stay put).
	settled: boolean,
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

local function pop(
	position: Vector3,
	text: string,
	color: Color3,
	height: number,
	lifetime: number,
	rise: number,
	punch: number?,
	shake: number?
): TextLabel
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
	table.insert(numbers, {
		gui = gui,
		label = label,
		started = os.clock(),
		drift = drift,
		lifetime = lifetime,
		rise = rise,
		punch = punch or 0.4,
		shake = shake or 0,
		settled = false,
	})
	Debris:AddItem(part, lifetime + 0.1)
	return label
end

-- Text that pops up at `position`, drifts up and fades. `big` for heavy hits and combos.
function Effects.popText(position: Vector3, text: string, color: Color3, big: boolean)
	pop(position, text, color, if big then BIG_NUMBER_SIZE else NUMBER_SIZE, NUMBER_TIME, NUMBER_RISE)
end

-- The biggest pop-up, for a Combo Multiplier kill.
function Effects.hugeText(position: Vector3, text: string, color: Color3)
	pop(position, text, color, HUGE_SIZE, HUGE_TIME, HUGE_RISE)
end

-- A damage number; none with the Damage numbers setting off (PlayerSettings), as for crits.
function Effects.damageNumber(position: Vector3, amount: number, color: Color3, big: boolean)
	if PlayerSettings.get("DamageNumbers") ~= "On" then
		return
	end
	if #numbers >= (if Detail.low() then Config.LOW_DETAIL_NUMBERS else Config.DETAIL_NUMBERS) then
		return
	end
	Effects.popText(position, tostring(math.round(amount)), color, big)
end

-- A short shout (a multi-kill's "Double!"), punching in over the rest; it shows with the Damage numbers setting off
-- too.
function Effects.callout(position: Vector3, text: string, color: Color3)
	pop(position, text, color, CALLOUT_SIZE, CALLOUT_TIME, CALLOUT_RISE, CALLOUT_PUNCH, CALLOUT_SHAKE)
end

-- A critical hit's number: huge, gold with a red outline, punching in with a shake, "CRIT!" over it.
function Effects.critNumber(position: Vector3, amount: number)
	if PlayerSettings.get("DamageNumbers") ~= "On" then
		return
	end
	local label =
		pop(position, `{math.round(amount)}!`, CRIT_COLOR, CRIT_SIZE, CRIT_TIME, CRIT_RISE, CRIT_PUNCH, CRIT_SHAKE)
	label.TextStrokeColor3 = CRIT_STROKE
	local tag =
		pop(position + Vector3.new(0, 1.6, 0), "CRIT!", CRIT_COLOR, BIG_NUMBER_SIZE, CRIT_TIME, CRIT_RISE, CRIT_PUNCH)
	tag.TextStrokeColor3 = CRIT_STROKE
end

-- A burst's particles: flying out of `parent` at up to `speed` studs per second, emitted by the caller.
local function sparkEmitter(parent: Instance, color: Color3, speed: number, size: number): ParticleEmitter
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
	emitter.Parent = parent
	return emitter
end

-- A lasting source of burst particles (a held beam's end): `rate` a second (LOW_DETAIL_BURST of it in low detail)
-- from the returned part, which the caller moves. One emitter, so it stays outside the burst budget. End it with
-- `stopSparks`.
function Effects.sparks(position: Vector3, color: Color3, rate: number, speed: number, size: number): Part
	local part = anchor(position)
	local emitter = sparkEmitter(part, color, speed, size)
	emitter.Rate = if Detail.low() then rate * Config.LOW_DETAIL_BURST else rate
	return part
end

-- Stops a `sparks` part's particles and removes it once the last ones are gone.
function Effects.stopSparks(part: Part)
	local emitter = part:FindFirstChildOfClass("ParticleEmitter")
	if emitter then
		emitter.Enabled = false
	end
	Debris:AddItem(part, BURST_LIFETIME + 0.2)
end

-- `count` particles flying out of `position` at up to `speed` studs per second.
function Effects.burst(position: Vector3, color: Color3, count: number, speed: number, size: number)
	-- Each burst is three new instances: past the budget a busy wave's are skipped.
	local second = math.floor(os.clock())
	if second ~= burstSecond then
		burstSecond, burstsThisSecond = second, 0
	end
	if burstsThisSecond >= (if Detail.low() then BURSTS_PER_SECOND_LOW else BURSTS_PER_SECOND) then
		return
	end
	burstsThisSecond += 1
	local part = anchor(position)
	local attachment = Instance.new("Attachment")
	attachment.Parent = part
	local emitter = sparkEmitter(attachment, color, speed, size)
	emitter:Emit(if Detail.low() then math.max(1, math.round(count * Config.LOW_DETAIL_BURST)) else count)
	Debris:AddItem(part, BURST_LIFETIME + 0.2)
end

-- A themed weapon's hit (Config.THEME_WEAPON): its theme's particles (Config.SKIN_PARTICLES `particle`: texture,
-- colours, glow) flying out of `position` like a burst, under the same budget. Nothing for an unknown key.
function Effects.themeBurst(position: Vector3, particle: string)
	local look = Config.SKIN_PARTICLES[particle]
	if not look then
		return
	end
	local second = math.floor(os.clock())
	if second ~= burstSecond then
		burstSecond, burstsThisSecond = second, 0
	end
	if burstsThisSecond >= (if Detail.low() then BURSTS_PER_SECOND_LOW else BURSTS_PER_SECOND) then
		return
	end
	burstsThisSecond += 1
	local tuning = Config.THEME_WEAPON
	local part = anchor(position)
	local attachment = Instance.new("Attachment")
	attachment.Parent = part
	local emitter = sparkEmitter(attachment, look.colors[1], tuning.hitSpeed, look.size * tuning.hitSize)
	emitter.Texture = look.texture
	emitter.Color = ColorSequence.new(look.colors[1], look.colors[#look.colors])
	emitter.LightEmission = look.light
	emitter.RotSpeed = NumberRange.new(-180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	-- The theme's drift (snow falls, embers rise) instead of a spark's drop.
	emitter.Acceleration = Vector3.new(0, look.rise * 4, 0)
	local count = tuning.hitCount
	emitter:Emit(if Detail.low() then math.max(1, math.round(count * Config.LOW_DETAIL_BURST)) else count)
	Debris:AddItem(part, BURST_LIFETIME + 0.2)
end

local function effectPart(
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	shape: Enum.PartType,
	transparency: number,
	material: Enum.Material?
)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material or Enum.Material.Neon
	part.Shape = shape
	part.Color = color
	part.Transparency = transparency
	part.Size = size
	part.CFrame = cframe
	part.Parent = folder
	return part
end

-- The floor under `point` (its point and normal), skipping characters, enemy visuals and effects.
local function floorUnder(point: Vector3): (Vector3, Vector3)
	local skip: { Instance } = { folder }
	for _, name in { "EnemyVisuals", "Scatter" } do
		local found = workspace:FindFirstChild(name)
		if found then
			table.insert(skip, found)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = skip
	local result = workspace:Raycast(point + Vector3.new(0, 1, 0), Vector3.new(0, -BLAST_DROP, 0), params)
	if result then
		return result.Position, result.Normal
	end
	return point, Vector3.yAxis
end

-- A thread's blast at `point`, `radius` studs round: a disc on the floor under it grows to that size and fades,
-- under a quick fading dome, with a burst of sparks.
function Effects.blastArea(point: Vector3, radius: number, color: Color3)
	local second = math.floor(os.clock())
	if second ~= blastSecond then
		blastSecond, blastsThisSecond = second, 0
	end
	if blastsThisSecond >= (if Detail.low() then BLASTS_PER_SECOND_LOW else BLASTS_PER_SECOND) then
		return
	end
	blastsThisSecond += 1
	local floor, normal = floorUnder(point)
	local lift = BLAST_LIFT.Min + math.random() * (BLAST_LIFT.Max - BLAST_LIFT.Min)
	-- A Cylinder's round faces are along its X axis: X along the floor's normal.
	local side = if math.abs(normal.Y) > 0.9 then Vector3.zAxis else Vector3.yAxis
	local across = normal:Cross(side).Unit
	local frame = CFrame.fromMatrix(floor + normal * lift, normal, across)
	local disc = effectPart(Vector3.new(BLAST_DISC, 1, 1), frame, color, Enum.PartType.Cylinder, BLAST_START)
	local full = Vector3.new(BLAST_DISC, radius * 2, radius * 2)
	local grow = TweenService:Create(disc, TweenInfo.new(BLAST_GROW, Enum.EasingStyle.Quad), { Size = full })
	grow.Completed:Once(function()
		local fade = TweenService:Create(disc, TweenInfo.new(BLAST_TIME - BLAST_GROW), { Transparency = 1 })
		fade.Completed:Once(function()
			disc:Destroy()
		end)
		fade:Play()
	end)
	grow:Play()
	if not Detail.low() then
		local dome = effectPart(Vector3.one, CFrame.new(point), color, Enum.PartType.Ball, BLAST_DOME_START)
		local tween = TweenService:Create(
			dome,
			TweenInfo.new(BLAST_DOME_TIME, Enum.EasingStyle.Quad),
			{ Size = Vector3.one * radius * 2, Transparency = 1 }
		)
		tween.Completed:Once(function()
			dome:Destroy()
		end)
		tween:Play()
	end
	Effects.burst(point, color, 10, radius * 3, 0.5)
end

-- An Echo thread's second landing on an enemy at `center`, `radius` studs round: shimmering shells ripple out of it.
function Effects.echoRipple(center: Vector3, radius: number, color: Color3)
	local shells = if Detail.low() then 1 else ECHO_SHELLS
	for i = 1, shells do
		task.delay((i - 1) * ECHO_GAP, function()
			local shell = effectPart(
				Vector3.one * radius * 2 * ECHO_FROM,
				CFrame.new(center),
				color,
				Enum.PartType.Ball,
				ECHO_START,
				Enum.Material.ForceField
			)
			local tween = TweenService:Create(
				shell,
				TweenInfo.new(ECHO_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = Vector3.one * radius * 2 * ECHO_TO, Transparency = 1 }
			)
			tween.Completed:Once(function()
				shell:Destroy()
			end)
			tween:Play()
		end)
	end
end

-- A bright shell bursting out of an enemy at `center`, `radius` studs round (a crit, an elite's defeat).
function Effects.ring(center: Vector3, radius: number, color: Color3)
	local shell = effectPart(
		Vector3.one * radius * 2 * RING_FROM,
		CFrame.new(center),
		color,
		Enum.PartType.Ball,
		RING_START,
		Enum.Material.ForceField
	)
	local tween = TweenService:Create(
		shell,
		TweenInfo.new(RING_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.one * radius * 2 * RING_TO, Transparency = 1 }
	)
	tween.Completed:Once(function()
		shell:Destroy()
	end)
	tween:Play()
end

-- A weapon thread's wave (Full Swing): a glowing slab `width` studs across sweeping low from `from` to `to`,
-- fading as it goes.
function Effects.wave(from: Vector3, to: Vector3, width: number, color: Color3)
	local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if flat.Magnitude < 1e-3 then
		return
	end
	local function frameAt(point: Vector3): CFrame
		return CFrame.lookAt(point, point + flat.Unit)
	end
	local slab =
		effectPart(Vector3.new(width, WAVE_HEIGHT, WAVE_THICK), frameAt(from), color, Enum.PartType.Block, WAVE_START)
	local tween = TweenService:Create(
		slab,
		TweenInfo.new(WAVE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = frameAt(to), Transparency = 1 }
	)
	tween.Completed:Once(function()
		slab:Destroy()
	end)
	tween:Play()
	Effects.burst(to, color, 8, 12, 0.4)
end

-- Shows every thread blast the server sends (ThreadBlast) and wave (ThreadWave).
function Effects.listenBlasts()
	Remotes.get("ThreadWave").OnClientEvent
		:Connect(function(from: unknown, to: unknown, width: unknown, element: unknown)
			if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" or typeof(width) ~= "number" then
				return
			end
			local color = Config.ELEMENT_COLORS[element :: any] or Config.ELEMENT_COLORS["Physical" :: any]
			Effects.wave(from, to, width, color)
		end)
	Remotes.get("ThreadBlast").OnClientEvent:Connect(function(point: unknown, radius: unknown, element: unknown)
		if typeof(point) ~= "Vector3" or typeof(radius) ~= "number" or radius <= 0 then
			return
		end
		local color = Config.ELEMENT_COLORS[element :: any] or Config.ELEMENT_COLORS["Physical" :: any]
		Effects.blastArea(point, radius, color)
	end)
end

-- Bursts the equipped confetti of the player with `userId` (nothing for none, or when they've left) out of
-- `position`, flakes about `size` studs across.
function Effects.confetti(position: Vector3, userId: unknown, size: number)
	if typeof(userId) ~= "number" then
		return
	end
	local player = Players:GetPlayerByUserId(userId)
	local id = player and CosmeticRules.equippedIn(player:GetAttribute(CosmeticRules.ATTR.Equipped), "Confetti")
	local cosmetic = CosmeticRules.get(id)
	local colors = cosmetic and cosmetic.colors
	if not colors or #colors == 0 then
		return
	end
	local part = anchor(position)
	local attachment = Instance.new("Attachment")
	attachment.Parent = part
	local total = if Detail.low()
		then math.max(#colors, math.round(CONFETTI_COUNT * Config.LOW_DETAIL_BURST))
		else CONFETTI_COUNT
	for _, color in colors do
		local emitter = Instance.new("ParticleEmitter")
		emitter.Rate = 0
		emitter.Color = ColorSequence.new(color)
		emitter.LightEmission = if cosmetic and cosmetic.glow then 1 else 0
		emitter.Lifetime = NumberRange.new(CONFETTI_LIFETIME * 0.6, CONFETTI_LIFETIME)
		emitter.Speed = NumberRange.new(10, 26)
		emitter.SpreadAngle = Vector2.new(70, 70)
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.Drag = 3
		emitter.Acceleration = Vector3.new(0, -CONFETTI_FALL, 0)
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-CONFETTI_SPIN, CONFETTI_SPIN)
		emitter.Squash = NumberSequence.new({
			NumberSequenceKeypoint.new(0, -0.6),
			NumberSequenceKeypoint.new(0.5, 0.6),
			NumberSequenceKeypoint.new(1, -0.6),
		})
		emitter.Size = NumberSequence.new(size)
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.8, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Parent = attachment
		emitter:Emit(math.max(1, math.round(total / #colors)))
	end
	-- A theme's or Champion's confetti also bursts its particles.
	local extra = if cosmetic and cosmetic.particle then Skins.emitter(part, cosmetic.particle, 2) else nil
	if extra then
		extra.Rate = 0
		extra.Speed = NumberRange.new(4, 10)
		extra:Emit(if Detail.low() then CONFETTI_EXTRA // 2 else CONFETTI_EXTRA)
	end
	Debris:AddItem(part, CONFETTI_LIFETIME + 0.2)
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
			if not entry.settled then
				local punchIn = math.max(0, 1 - alpha * 6)
				local scale = 1 + entry.punch * punchIn
				entry.label.Size = UDim2.fromScale(scale, scale)
				entry.label.Position = UDim2.fromScale((1 - scale) / 2, (1 - scale) / 2)
				entry.label.Rotation = entry.shake * punchIn * math.sin(alpha * 90)
				entry.settled = punchIn == 0
			end
			if alpha > 0.5 then
				local fade = (alpha - 0.5) * 2
				entry.label.TextTransparency = fade
				entry.label.TextStrokeTransparency = 0.2 + 0.8 * fade
			end
		end
	end
end)

return Effects
