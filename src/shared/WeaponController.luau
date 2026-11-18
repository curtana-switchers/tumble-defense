--!strict
-- Attack input and local feedback for the equipped weapon (both places: the match, the lobby's training yard; what
-- differs comes in `Options`), plus, given a `healthSpot` (MatchHud.healthSpot), the HP bar with the player's name
-- over it, respawn countdown and the cursor key hint (CameraController.cursorHint).
-- Left mouse attacks (not while `blocked`: placing a defense or in the shop) where the character faces, pitched toward the crosshair and
-- turned by aim assist toward the enemy under it, else the one nearest it (WeaponRules.assist, more on touch screens):
-- a tap is one attack (buffered if the last one isn't done), holding repeats at the form's interval, releasing
-- starts no new one (WeaponRules.wantsAttack). On touch screens the Attack pad does the same; dragging on it
-- turns the camera. The client only sends the aim direction and where it attacked from (RequestAttack);
-- WeaponService runs the strikes and finds the hits. Tracers (from the muzzle), swing flashes, sounds and camera recoil per strike are this
-- client's own guess at the result. Thrown weapons, magic missiles and arrows fly for every player (from their Aim
-- attribute), a thrown one's held copy hidden meanwhile (no new throw until it's back), with a hit sound at each
-- enemy it hits. In Studio, the LocalPlayer's DebugHits attribute
-- prints what each attack aimed at.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local CameraController = require(script.Parent.CameraController)
local Config = require(ReplicatedStorage.Shared.Config)
local TweenService = game:GetService("TweenService")
local Effects = require(script.Parent.Effects)
local Skins = require(ReplicatedStorage.Shared.Skins)
local Sounds = require(script.Parent.Sounds)
local WeaponSounds = require(script.Parent.WeaponSounds)
local TouchControls = require(script.Parent.TouchControls)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local Ui = require(ReplicatedStorage.Shared.Ui)
local WeaponAnimator = require(script.Parent.WeaponAnimator)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)
local ViewGhost = require(ReplicatedStorage.Shared.ViewGhost)

local COLOR = Ui.COLOR
local FLASH_TIME = 0.12
-- Turns per second of a flying thrown weapon.
local THROWN_SPIN = 4
-- Seconds an arrow stays stuck in a wall or the floor.
local ARROW_STUCK = 1.5
-- Seconds after attacking was blocked (placing a defense, a menu) that a new click still doesn't attack.
local BLOCK_GRACE = 0.2

local WeaponController = {}

export type Options = {
	-- True while attacking is on at all (the match: the build and combat phases; the lobby: in the yard).
	fighting: () -> boolean,
	-- True while left mouse and the Attack pad don't attack (placing a defense, the shop).
	blocked: () -> boolean,
	-- True while the crosshair screen may show.
	showCrosshair: () -> boolean,
	-- Called as each attack goes (BuildController.noteAttack).
	onAttack: (() -> ())?,
	-- The HUD column for the name, HP bar and cursor hint; nil draws none.
	healthSpot: Frame?,
}

local effects = Instance.new("Folder")
effects.Name = "WeaponEffects"

local function makeEffect(size: Vector3, cframe: CFrame, color: Color3, shape: Enum.PartType): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Material = Enum.Material.Neon
	part.Shape = shape
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Transparency = 0.3
	part.Parent = effects
	return part
end

-- A neon part that fades out over FLASH_TIME seconds, then goes away.
local function flash(size: Vector3, cframe: CFrame, color: Color3, shape: Enum.PartType)
	local part = makeEffect(size, cframe, color, shape)
	local started = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local alpha = (os.clock() - started) / FLASH_TIME
		if alpha >= 1 then
			connection:Disconnect()
			part:Destroy()
		else
			part.Transparency = 0.3 + 0.7 * alpha
		end
	end)
end

type ThemeLook = { color: Color3, particle: string }

-- A themed weapon skin's look (Skins.weaponLook) for `stats`: a copy in the theme's colour, or `stats` itself.
local function themedStats(stats: Types.WeaponStats, look: ThemeLook?): Types.WeaponStats
	if not look then
		return stats
	end
	local copy = table.clone(stats)
	copy.color = look.color
	return copy
end

-- A glowing Trail in `color` between attachments `a` and `b` (in place), fading over `lifetime` seconds.
local function glowTrail(a: Attachment, b: Attachment, color: Color3, lifetime: number): Trail
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Color = ColorSequence.new(color)
	trail.Transparency = NumberSequence.new(0.15, 1)
	trail.Lifetime = lifetime
	-- Low glow, so pale floors don't wash the theme's colour out to white.
	trail.LightEmission = 0.3
	trail.FaceCamera = true
	trail.Parent = a.Parent
	return trail
end

-- A themed trail behind a flying copy's `part`, across its longest side.
local function flightTrail(part: BasePart, look: ThemeLook?)
	if not look then
		return
	end
	local size = part.Size
	local half = math.max(size.X, size.Y, size.Z) / 2
	local axis = if size.X >= size.Y and size.X >= size.Z
		then Vector3.xAxis
		elseif size.Y >= size.Z then Vector3.yAxis
		else Vector3.zAxis
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = axis * half, -axis * half
	a.Parent, b.Parent = part, part
	glowTrail(a, b, look.color, Config.THEME_WEAPON.arcLifetime)
end

-- A themed melee swing arc (Config.THEME_WEAPON): a trail from the grip to the blade's (or head's) far end, on for
-- `seconds`; made once per tool, on this client only.
local arcs: { [Tool]: { trail: Trail, token: number } } = {}
local function swingArc(character: Model, look: ThemeLook, seconds: number)
	local tool = character:FindFirstChildOfClass("Tool")
	if not tool then
		return
	end
	local arc = arcs[tool]
	if not arc then
		local handle = tool:FindFirstChild("Handle")
		local tip = tool:FindFirstChild("Blade", true) or tool:FindFirstChild("Head", true)
		-- Else the visible part farthest from the grip (a flail's ball), not the off-hand dagger.
		local offHand = tool:FindFirstChild("OffHand", true)
		if not tip and handle and handle:IsA("BasePart") then
			local best = 0
			for _, part in tool:GetDescendants() do
				local distance = if part:IsA("BasePart") then (part.Position - handle.Position).Magnitude else 0
				local skip = offHand ~= nil and (part == offHand or part:IsDescendantOf(offHand))
				if part:IsA("BasePart") and part.Transparency < 1 and not skip and distance > best then
					tip, best = part, distance
				end
			end
		end
		if not handle or not handle:IsA("BasePart") or not tip or not tip:IsA("BasePart") or tip == handle then
			return
		end
		-- The tip's far end: along its longest side, away from the grip.
		local size = tip.Size
		local axis = if size.X >= size.Y and size.X >= size.Z
			then Vector3.xAxis
			elseif size.Y >= size.Z then Vector3.yAxis
			else Vector3.zAxis
		local away = tip.CFrame:PointToObjectSpace(handle.Position)
		local far = axis * (math.max(size.X, size.Y, size.Z) / 2) * (if away:Dot(axis) > 0 then -1 else 1)
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Name, b.Name = "ThemeArcGrip", "ThemeArcTip"
		b.Position = far
		a.Parent, b.Parent = handle, tip
		local trail = glowTrail(a, b, look.color, Config.THEME_WEAPON.arcLifetime)
		trail.Name = "ThemeArc"
		trail.FaceCamera = false
		trail.Enabled = false
		arc = { trail = trail, token = 0 }
		arcs[tool] = arc
		tool.Destroying:Connect(function()
			arcs[tool] = nil
		end)
	end
	local current = arc :: { trail: Trail, token: number }
	current.token += 1
	local token = current.token
	current.trail.Color = ColorSequence.new(look.color)
	current.trail.Enabled = true
	task.delay(seconds, function()
		if current.token == token then
			current.trail.Enabled = false
		end
	end)
end

-- The end of a character's weapon muzzle nearest along `aim`, or nil without one.
local function muzzle(character: Model, aim: Vector3): Vector3?
	local tool = character:FindFirstChildOfClass("Tool")
	local part = tool and tool:FindFirstChild("Muzzle")
	if not part or not part:IsA("BasePart") then
		return nil
	end
	local half = part.CFrame.LookVector * part.Size.Z / 2
	return if half:Dot(aim) >= 0 then part.Position + half else part.Position - half
end

-- Raycasts that only the arena stops: shots and throws pass players and solid Barricades (WeaponService too).
local function arenaParams(character: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { character, effects }
	-- Enemy looks (client side) and the lobby's training dummies: strikes test their bodies, not their parts.
	for _, name in { BuildRules.DEFENSES_FOLDER, "EnemyVisuals" } do
		local folder = workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	return params
end

-- Each enemy visual's body part and radius.
type Body = { part: BasePart, radius: number, model: Instance }
-- This frame's enemy bodies (`enemyBodies`): built on first use, dropped each Heartbeat, so every flight and the
-- tracker share one list a frame.
local frameBodies: { Body }? = nil
RunService.Heartbeat:Connect(function()
	frameBodies = nil
end)

-- The enemies' visual bodies this frame. Read only: the list is shared.
local function enemyBodies(): { Body }
	if frameBodies then
		return frameBodies
	end
	local result = {}
	local visuals = workspace:FindFirstChild("EnemyVisuals")
	if visuals then
		for _, model in visuals:GetChildren() do
			local body = if model:IsA("Model") then model.PrimaryPart else nil
			local radius = model:GetAttribute(WeaponRules.RADIUS_ATTR)
			if body and typeof(radius) == "number" then
				table.insert(result, { part = body, radius = radius, model = model })
			end
		end
	end
	frameBodies = result
	return result
end

-- Where a screen ray first meets an enemy or the arena, up to `range` studs from the camera, and the enemy it
-- met there, if any. `fromCamera` goes through the parts ViewGhost has faded.
local function aimPoint(ray: Ray, character: Model, range: number, fromCamera: boolean?): (Vector3, Instance?)
	local direction = ray.Direction.Unit
	local params = arenaParams(character)
	local result = if fromCamera
		then ViewGhost.cast(ray.Origin, direction * range, params)
		else workspace:Raycast(ray.Origin, direction * range, params)
	local nearest = if result then (result.Position - ray.Origin).Magnitude else range
	local met: Instance? = nil
	-- Enemy visuals ignore queries, so test their bodies directly.
	for _, body in enemyBodies() do
		local distance = WeaponRules.raySphere(ray.Origin, direction, body.part.Position, body.radius)
		if distance and distance < nearest then
			nearest, met = distance, body.model
		end
	end
	return ray.Origin + direction * nearest, met
end

-- Characters whose thrown weapon is out; the LocalPlayer throws again only once theirs is back.
local thrownOut: { [Model]: true } = {}
-- Each tool hidden while its throws fly: how many are out and its parts' own transparency.
local hiddenTools: { [Instance]: { count: number, parts: { [BasePart]: number } } } = setmetatable({}, { __mode = "k" }) :: any

-- A thrown weapon flying from `character`'s shoulders along `aim`, bouncing `bounces` times and back
-- (WeaponRules.boomerangStep, as the server runs it), spinning, with its held copy hidden until it is back.
-- Plays `hitSound` at each enemy it hits.
local function flyThrown(character: Model, stats: Types.WeaponStats, aim: Vector3, bounces: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	local tool = character:FindFirstChildOfClass("Tool")
	local held = tool and tool:FindFirstChild("Boomerang")
	if not root or not root:IsA("BasePart") or not tool or not held then
		return
	end
	local origin = WeaponRules.aimOrigin(root.Position)
	local params = arenaParams(character)
	local flight = {
		speed = stats.speed or 0,
		range = stats.range,
		width = stats.width or 0,
		bounces = (stats.bounces or 0) + bounces,
		reach = stats.bounceReach or 0,
	}
	local function wall(from: Vector3, move: Vector3): Vector3?
		local result = workspace:Raycast(from, move, params)
		return result and result.Position
	end
	local function clear(from: Vector3, to: Vector3): boolean
		local result = workspace:Raycast(from, to - from, params)
		return result == nil or result.Distance >= (to - from).Magnitude - 1
	end
	-- A copy of the held one, laid flat; the original parts hide only on this client.
	-- Flights can overlap (a throw lands here after the next one left): the first saves the tool's look, the
	-- last one back restores it.
	local flying = Instance.new("Model")
	local hidden = hiddenTools[tool]
	if not hidden then
		local parts = {}
		for _, part in tool:GetDescendants() do
			if part:IsA("BasePart") then
				parts[part] = part.Transparency
			end
		end
		hidden = { count = 0, parts = parts }
		hiddenTools[tool] = hidden
	end
	hidden.count += 1
	for part, transparency in hidden.parts do
		if transparency < 1 then
			local copy = part:Clone()
			copy:ClearAllChildren()
			copy.Anchored = true
			copy.Transparency = transparency
			copy.Parent = flying
		end
		part.Transparency = 1
	end
	flying.PrimaryPart = flying:FindFirstChild(held.Name) :: BasePart?
	if flying.PrimaryPart then
		flightTrail(flying.PrimaryPart, Skins.heldLook(character))
	end
	flying.Parent = effects
	thrownOut[character] = true
	local boomerang = WeaponRules.newBoomerang(origin, aim)
	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		local bodies = {}
		for _, body in enemyBodies() do
			table.insert(bodies, { key = body.model, center = body.part.Position, radius = body.radius })
		end
		local home = if root.Parent then WeaponRules.aimOrigin(root.Position) else boomerang.position
		local hits, caught = WeaponRules.boomerangStep(boomerang, dt, flight, bodies, home, wall, clear)
		local position = boomerang.position
		local turn = CFrame.Angles(0, -boomerang.time * THROWN_SPIN * math.pi * 2, 0)
		-- Laid flat (the main part's own axes level), spinning.
		flying:PivotTo(CFrame.new(position) * turn)
		-- Its hit sound comes from the enemy it hurt (HitWeapon), for everyone.
		for _ in hits do
			Effects.burst(position, stats.color, 6, 15, 0.4)
		end
		if caught or not character.Parent then
			connection:Disconnect()
			thrownOut[character] = nil
			flying:Destroy()
			hidden.count -= 1
			if hidden.count == 0 then
				hiddenTools[tool] = nil
				for part, transparency in hidden.parts do
					part.Transparency = transparency
				end
			end
		end
	end)
end

-- Each enemy visual's last position and ground velocity, measured over ARROW_LEAD_SAMPLE seconds, for leading
-- arrows as the server does.
local tracked: { [Instance]: { position: Vector3, at: number, velocity: Vector3 } } = {}

-- A growing, fading ball at `point`, `radius` studs at its end.
local function blastBall(point: Vector3, color: Color3, radius: number)
	local blast = makeEffect(Vector3.one * 2, CFrame.new(point), color, Enum.PartType.Ball)
	local tween = TweenService:Create(blast, TweenInfo.new(Config.BOMB_BLAST_TIME, Enum.EasingStyle.Quad), {
		Size = Vector3.one * radius * 2,
		Transparency = 1,
	})
	tween.Completed:Once(function()
		blast:Destroy()
	end)
	tween:Play()
end

-- A bomb lobbed by `character` along `aim` onto the point the server picks the same way (WeaponService `lob`): a
-- dark ball on an arc that sits blinking through its fuse, then a growing fading ball the size of the blast. The
-- held one is gone from the hand for BOMB_REGROW seconds.
local function flyBomb(character: Model, stats: Types.WeaponStats, aim: Vector3)
	local root = character:FindFirstChild("HumanoidRootPart")
	local tool = character:FindFirstChildOfClass("Tool")
	local bomb = stats.bomb
	if not root or not root:IsA("BasePart") or not bomb then
		return
	end
	if tool and not hiddenTools[tool] then
		local parts = {}
		for _, part in tool:GetDescendants() do
			if part:IsA("BasePart") then
				parts[part] = part.Transparency
				part.Transparency = 1
			end
		end
		hiddenTools[tool] = { count = 1, parts = parts }
		task.delay(Config.BOMB_REGROW, function()
			hiddenTools[tool] = nil
			for part, transparency in parts do
				part.Transparency = transparency
			end
		end)
	end
	local origin = WeaponRules.aimOrigin(root.Position)
	local params = arenaParams(character)
	local function cast(from: Vector3, move: Vector3): Vector3?
		local result = workspace:Raycast(from, move, params)
		return result and result.Position
	end
	local inSight = {}
	for _, body in enemyBodies() do
		local offset = body.part.Position - origin
		local wall = workspace:Raycast(origin, offset, params)
		if not wall or wall.Distance >= offset.Magnitude - body.radius then
			local seen = tracked[body.model]
			local velocity = if seen then seen.velocity else Vector3.zero
			table.insert(inSight, { center = body.part.Position, radius = body.radius, velocity = velocity })
		end
	end
	local point = WeaponRules.bombPoint(origin, aim, stats.range, bomb, inSight, cast)
	local dark = Color3.fromRGB(45, 45, 55)
	local ball = makeEffect(Vector3.one * 1.5, CFrame.new(origin), dark, Enum.PartType.Ball)
	ball.Material = Enum.Material.SmoothPlastic
	ball.Transparency = 0
	local startedAt = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local t = os.clock() - startedAt
		ball.Position = WeaponRules.bombAt(origin, point, bomb.flight, t)
		if t > bomb.flight then
			local lit = math.floor((t - bomb.flight) / Config.BOMB_BLINK) % 2 == 0
			ball.Color = if lit then stats.color else dark
			ball.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
		if t < bomb.flight + bomb.fuse then
			return
		end
		connection:Disconnect()
		ball:Destroy()
		Sounds.play(bomb.sound, point)
		Effects.burst(point, stats.color, 24, 35, 0.7)
		blastBall(point, stats.color, bomb.radius)
	end)
end

-- A magic missile cast by `character` along `aim`, flown as the server flies it (WeaponService `cast`): from the
-- wand's tip, locked onto the enemy in sight nearest the aim, off at its own random angle and curving onto it, a
-- glowing ball with a sparkling trail that bursts on the first enemy it meets (`pierce` more go through) or a wall.
local function flyMissile(character: Model, stats: Types.WeaponStats, aim: Vector3, pierce: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local shoulders = WeaponRules.aimOrigin(root.Position)
	local origin = muzzle(character, aim) or shoulders
	local params = arenaParams(character)
	local speed = stats.speed or 0
	local width = stats.width or 0
	local inSight, candidates = {}, {}
	for _, body in enemyBodies() do
		local offset = body.part.Position - shoulders
		local wall = workspace:Raycast(shoulders, offset, params)
		if not wall or wall.Distance >= offset.Magnitude - body.radius then
			table.insert(inSight, body)
			table.insert(candidates, { center = body.part.Position, radius = body.radius })
		end
	end
	local pick = WeaponRules.missileTarget(shoulders, aim, candidates, stats.range)
	local target: Instance? = if pick then inSight[pick].model else nil
	local launch = WeaponRules.missileStart(stats, aim, Random.new(), function(heading)
		return workspace:Raycast(origin, heading * Config.MISSILE_LAUNCH_CLEAR, params) == nil
	end)
	local heading = launch
	local position = origin
	local travelled = 0
	local hit: { [Instance]: true } = {}
	local hits = 0

	local size = stats.boltSize or 0.7
	local ball = makeEffect(Vector3.one * size, CFrame.new(origin), stats.color, Enum.PartType.Ball)
	ball.Transparency = 0
	local front = Instance.new("Attachment")
	front.Position = Vector3.new(0, size * 0.43, 0)
	front.Parent = ball
	local back = Instance.new("Attachment")
	back.Position = Vector3.new(0, -size * 0.43, 0)
	back.Parent = ball
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = front, back
	trail.Color = ColorSequence.new(stats.color, Color3.new(1, 1, 1))
	trail.Transparency = NumberSequence.new(0.2, 1)
	trail.Lifetime = 0.3
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Parent = ball

	local started = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function(dt)
		local t = os.clock() - started
		local bodies = enemyBodies()
		local aimAt: Vector3? = nil
		if target then
			for _, body in bodies do
				if body.model == target then
					aimAt = body.part.Position
				end
			end
		end
		if not aimAt then
			target = nil
			local nearest = Config.MISSILE_RETARGET
			for _, body in bodies do
				local distance = (body.part.Position - position).Magnitude - body.radius
				if not hit[body.model] and distance <= nearest then
					target, aimAt, nearest = body.model, body.part.Position, distance
				end
			end
		end
		local toward = if t < Config.MISSILE_TURN_TIME then aim else heading
		if aimAt and (aimAt - position).Magnitude > 1e-3 then
			toward = (aimAt - position).Unit
		end
		heading = WeaponRules.missileSteer(stats, launch, heading, toward, t, dt)
		local before = position
		local move = heading * math.min(speed * dt, stats.range - travelled)
		local wall = workspace:Raycast(before, move, params)
		position = if wall then wall.Position else before + move
		travelled += move.Magnitude
		-- The trail's edge lies across the flight.
		ball.CFrame = CFrame.lookAt(position, position + heading) * CFrame.Angles(0, 0, math.pi / 2)
		local done = wall ~= nil or travelled >= stats.range
		local impact: Vector3? = if wall then position - heading * Config.MISSILE_BURST_BACK else nil
		for _, body in bodies do
			local center = body.part.Position
			if not hit[body.model] and WeaponRules.segmentDistance(before, position, center) <= body.radius + width then
				hit[body.model] = true
				hits += 1
				Effects.burst(position, stats.color, 8, 14, 0.4)
				if body.model == target then
					target = nil
				end
				if hits > pierce then
					done = true
					impact = center
					break
				end
			end
		end
		if done then
			connection:Disconnect()
			Effects.burst(position, stats.color, 6, 10, 0.3)
			local burst = stats.burst
			if burst and impact then
				if burst.sound then
					Sounds.play(burst.sound, impact)
				end
				Effects.burst(impact, stats.color, math.round(burst.radius * 1.5), burst.radius * 3, 0.45)
				blastBall(impact, stats.color, burst.radius)
			end
			ball.Transparency = 1
			-- Let the trail fade out behind it.
			task.delay(trail.Lifetime, ball.Destroy, ball)
		end
	end)
end

-- Each character's Sunbeam beam: a neon core and a soft glow from the staff's tip along its eased heading, kept up by
-- each tick (`fireBeam`) and shrinking away once the ticks stop; sparks fly from its end (one lasting emitter, so a
-- beam never uses up Effects.burst's budget).
type HeldBeam = {
	core: Part,
	glow: Part,
	sparks: Part,
	heading: Vector3,
	aim: Vector3,
	stats: Types.WeaponStats,
	lastAt: number,
}
local beams: { [Model]: HeldBeam } = {}
local BEAM_CORE = 0.3
local BEAM_GLOW = 0.9
local BEAM_EASE = 30 -- higher turns to a new aim faster
local BEAM_HOLD = 0.08 -- seconds past the next tick it stays up
local BEAM_FADE = 0.12 -- seconds it takes to shrink away
local BEAM_SPARKS = 60 -- particles a second at its end

local function fireBeam(character: Model, stats: Types.WeaponStats, aim: Vector3)
	local beam = beams[character]
	if not beam then
		local core = makeEffect(Vector3.one, CFrame.identity, Color3.new(1, 1, 1), Enum.PartType.Cylinder)
		core.Transparency = 0
		local glow = makeEffect(Vector3.one, CFrame.identity, stats.color, Enum.PartType.Cylinder)
		glow.Transparency = 0.55
		local sparks = Effects.sparks(core.Position, stats.color, BEAM_SPARKS, 10, 0.25)
		beam = { core = core, glow = glow, sparks = sparks, heading = aim, aim = aim, stats = stats, lastAt = 0 }
		beams[character] = beam
	end
	beam.aim, beam.stats, beam.lastAt = aim, stats, os.clock()
end

local function drawBeams(dt: number)
	local clock = os.clock()
	for character, beam in beams do
		local age = clock - beam.lastAt - beam.stats.interval - BEAM_HOLD
		local start = if character.Parent then muzzle(character, beam.aim) else nil
		if not start or age >= BEAM_FADE then
			beam.core:Destroy()
			beam.glow:Destroy()
			Effects.stopSparks(beam.sparks)
			beams[character] = nil
			continue
		end
		beam.heading = beam.heading:Lerp(beam.aim, 1 - math.exp(-BEAM_EASE * dt)).Unit
		local stop = aimPoint(Ray.new(start, beam.heading), character, beam.stats.range)
		local length = math.max((stop - start).Magnitude, 0.1)
		-- A cylinder runs along its X axis; a slight shimmer keeps it alive.
		local place = CFrame.lookAt(start, start + beam.heading)
			* CFrame.new(0, 0, -length / 2)
			* CFrame.Angles(0, math.pi / 2, 0)
		local thin = 1 - math.clamp(age / BEAM_FADE, 0, 1)
		local shimmer = 1 + 0.12 * math.sin(clock * 40)
		beam.core.Size = Vector3.new(length, BEAM_CORE * thin, BEAM_CORE * thin)
		beam.glow.Size = Vector3.new(length, BEAM_GLOW * thin * shimmer, BEAM_GLOW * thin * shimmer)
		beam.core.CFrame, beam.glow.CFrame = place, place
		beam.sparks.Position = stop
	end
end

local function trackEnemies()
	local clock = os.clock()
	local alive: { [Instance]: true } = {}
	for _, body in enemyBodies() do
		alive[body.model] = true
		local seen = tracked[body.model]
		if not seen then
			tracked[body.model] = { position = body.part.Position, at = clock, velocity = Vector3.zero }
		elseif clock - seen.at >= Config.ARROW_LEAD_SAMPLE then
			seen.velocity = (body.part.Position - seen.position) / (clock - seen.at)
			seen.position, seen.at = body.part.Position, clock
		end
	end
	for model in tracked do
		if not alive[model] then
			tracked[model] = nil
		end
	end
end

-- An arrow loosed by `character` along `aim`, flown as the server flies it (WeaponService `loose`): a copy of
-- the bow's nocked arrow from the bow, lofted to come down on what the aim points at (an enemy's middle, led to
-- where it will be by its `tracked` velocity), bursting on the first enemy
-- it meets (`pierce` more go through) and sticking in a wall or the floor for ARROW_STUCK seconds.
local function flyArrow(character: Model, stats: Types.WeaponStats, aim: Vector3, pierce: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	local tool = character:FindFirstChildOfClass("Tool")
	local nocked = tool and tool:FindFirstChild("Arrow")
	if not root or not root:IsA("BasePart") or not tool or not nocked or not nocked:IsA("BasePart") then
		return
	end
	local shoulders = WeaponRules.aimOrigin(root.Position)
	local speed = stats.speed or 0
	local width = stats.width or 0
	local wall = workspace:Raycast(shoulders, aim * stats.range, arenaParams(character))
	local reach = if wall then wall.Distance else stats.range
	local point = shoulders + aim * reach
	local aimed: Instance? = nil
	for _, body in enemyBodies() do
		local center = body.part.Position
		local distance = WeaponRules.raySphere(shoulders, aim, center, body.radius + width)
		if distance and distance < reach then
			reach, aimed = distance, body.model
			point = shoulders + aim * math.max(distance, (center - shoulders):Dot(aim))
		end
	end
	local seen = aimed and tracked[aimed]
	if seen then
		point = WeaponRules.arrowLead(shoulders, point, seen.velocity, speed)
	end
	local origin = muzzle(character, aim) or shoulders
	local heading = WeaponRules.arrowLoft(origin, point, speed, aim)
	local params = arenaParams(character)

	-- A copy of the nocked arrow, around the middle of its shaft.
	local arrow = Instance.new("Model")
	local shaft: BasePart? = nil
	for _, name in { "Arrow", "ArrowHead", "FletchA", "FletchB" } do
		local part = tool:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local copy = part:Clone()
			copy:ClearAllChildren()
			copy.Anchored = true
			copy.Transparency = 0
			copy.Parent = arrow
			if name == "Arrow" then
				shaft = copy
			end
		end
	end
	if not shaft then
		return
	end
	arrow.PrimaryPart = shaft
	local half = shaft.Size.Z / 2
	local front = Instance.new("Attachment")
	front.Position = Vector3.new(0, 0.05, 0)
	front.Parent = shaft
	local back = Instance.new("Attachment")
	back.Position = Vector3.new(0, -0.05, 0)
	back.Parent = shaft
	local look = Skins.heldLook(character)
	if look then
		glowTrail(front, back, look.color, Config.THEME_WEAPON.arcLifetime)
	else
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = front, back
		trail.Color = ColorSequence.new(Color3.new(1, 1, 1))
		trail.Transparency = NumberSequence.new(0.5, 1)
		trail.Lifetime = 0.15
		trail.FaceCamera = true
		trail.Parent = shaft
	end
	local function pose(at: Vector3, velocity: Vector3)
		local forward = if velocity.Magnitude > 1e-3 then velocity.Unit else heading
		arrow:PivotTo(CFrame.lookAt(at - forward * half, at))
	end
	pose(origin, heading)
	arrow.Parent = effects

	local position = origin
	local travelled = 0
	local hit: { [Instance]: true } = {}
	local hits = 0
	local started = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local before = position
		local after, velocity = WeaponRules.arrowAt(origin, heading, speed, os.clock() - started)
		local blocked = workspace:Raycast(before, after - before, params)
		position = if blocked then blocked.Position else after
		travelled += (position - before).Magnitude
		pose(position, velocity)
		for _, body in enemyBodies() do
			if
				not hit[body.model]
				and WeaponRules.segmentDistance(before, position, body.part.Position) <= body.radius + width
			then
				hit[body.model] = true
				hits += 1
				Effects.burst(body.part.Position, stats.color, 6, 12, 0.4)
				if hits > pierce then
					connection:Disconnect()
					arrow:Destroy()
					return
				end
			end
		end
		if blocked then
			connection:Disconnect()
			-- Sunk a little way in.
			pose(position + velocity.Unit * 0.6, velocity)
			Effects.burst(position, Color3.fromRGB(200, 190, 170), 4, 8, 0.3)
			task.delay(ARROW_STUCK, arrow.Destroy, arrow)
		elseif travelled >= stats.range + Config.ARROW_OVERFLY then
			connection:Disconnect()
			arrow:Destroy()
		end
	end)
end

-- Every arrow of one shot (a Volley Bow's fan, else the one).
local function flyArrows(character: Model, stats: Types.WeaponStats, aim: Vector3, pierce: number)
	for _, arrowAim in WeaponRules.fanAims(stats, aim) do
		flyArrow(character, stats, arrowAim, pierce)
	end
end

-- How many more enemies `player`'s `weapon` shots go through (Penetration).
local function pierceOf(player: Player, weapon: Types.WeaponId): number
	local threads = PerkRules.activeThreads(PerkRules.decodeSet(player:GetAttribute(PerkRules.ATTR.Perks)), weapon)
	return (PerkRules.pierce(threads))
end

local function bouncesOf(player: Player, weapon: Types.WeaponId): number
	local threads = PerkRules.activeThreads(PerkRules.decodeSet(player:GetAttribute(PerkRules.ATTR.Perks)), weapon)
	return PerkRules.bounces(threads)
end

function WeaponController.start(options: Options)
	local player = Players.LocalPlayer
	local requestAttack = Remotes.get("RequestAttack")
	-- The weapon lives in the hand; there is no backpack to switch it.
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.Backpack, false)
	effects.Parent = workspace

	-- The crosshair sits at the true middle of the screen, where the aim ray goes, so not in the safe area.
	local crosshairGui = Instance.new("ScreenGui")
	crosshairGui.Name = "Crosshair"
	crosshairGui.ResetOnSpawn = false
	crosshairGui.ScreenInsets = Enum.ScreenInsets.None
	local crosshair = Instance.new("Frame")
	crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshair.Position = UDim2.fromScale(0.5, 0.5)
	crosshair.Size = UDim2.fromOffset(8, 8)
	crosshair.BackgroundColor3 = COLOR.Cream
	crosshair.Visible = false
	crosshair.Parent = crosshairGui
	local crosshairCorner = Instance.new("UICorner")
	crosshairCorner.CornerRadius = UDim.new(1, 0)
	crosshairCorner.Parent = crosshair
	local crosshairStroke = Instance.new("UIStroke")
	crosshairStroke.Color = COLOR.Ink
	crosshairStroke.Thickness = 1.5
	crosshairStroke.Parent = crosshair
	crosshairGui.Parent = player:WaitForChild("PlayerGui")

	-- In the HUD's left column, top to bottom: the player's display name (cut short with "..."), the melee shield
	-- bar (while there is one), the HP bar, the cursor hint (unshown without a spot).
	local bars = options.healthSpot or Instance.new("Frame")
	local barsLayout = Instance.new("UIListLayout")
	barsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	barsLayout.Padding = UDim.new(0, 2)
	barsLayout.Parent = bars
	local nameLabel = Ui.label(bars, "PlayerName", player.DisplayName, "Small")
	nameLabel.Size = UDim2.new(1, 0, 0, 18)
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.TextWrapped = false
	nameLabel.TextColor3 = COLOR.Health
	nameLabel.LayoutOrder = 1
	local shieldBar, shieldFill, shieldLabel = Ui.bar(bars, "Shield")
	shieldBar.Size = UDim2.new(1, 0, 0, 10)
	shieldBar.LayoutOrder = 2
	shieldBar.Visible = false
	shieldFill.BackgroundColor3 = COLOR.Shield
	shieldLabel.Visible = false
	local bar, fill, barLabel = Ui.bar(bars, "Health")
	bar.Size = UDim2.new(1, 0, 0, 26)
	bar.LayoutOrder = 3
	fill.BackgroundColor3 = COLOR.Health
	-- How to free or relock the cursor.
	local cursorHint = Ui.label(bars, "CursorHint", nil, "Small")
	cursorHint.Size = UDim2.new(1, 40, 0, 20)
	cursorHint.TextXAlignment = Enum.TextXAlignment.Left
	cursorHint.TextTransparency = 0.2
	cursorHint.LayoutOrder = 4

	-- Other players' thrown weapons, missiles and arrows, from the aim of each attack.
	local function watch(other: Player)
		if other == player then
			return
		end
		other:GetAttributeChangedSignal(WeaponRules.ATTR.AttackAt):Connect(function()
			local weapon = WeaponRules.toWeapon(other:GetAttribute(WeaponRules.ATTR.Weapon))
			local stats = if weapon then Config.WEAPONS[weapon] else nil
			local aim = other:GetAttribute(WeaponRules.ATTR.Aim)
			local hit = if stats then WeaponRules.framework(stats).hit else nil
			local flies = hit == "Thrown" or hit == "Missile" or hit == "Arrow"
			local look = Skins.heldLook(other.Character)
			if stats and look and hit == "Arc" and other.Character then
				local last = stats.strikes[#stats.strikes].at
				swingArc(other.Character, look, last + Config.THEME_WEAPON.arcTime)
			end
			if weapon and stats and flies and typeof(aim) == "Vector3" then
				stats = themedStats(stats, look)
				task.delay(stats.strikes[1].at, function()
					local character = other.Character
					if character and stats.bomb then
						flyBomb(character, stats, aim)
					elseif character and stats.beam then
						fireBeam(character, stats, aim)
					elseif character and hit == "Thrown" then
						flyThrown(character, stats, aim, bouncesOf(other, weapon))
					elseif character and hit == "Missile" then
						flyMissile(character, stats, aim, pierceOf(other, weapon))
					elseif character then
						flyArrows(character, stats, aim, pierceOf(other, weapon))
					end
				end)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, other in Players:GetPlayers() do
		watch(other)
	end

	local attackPad = TouchControls.addPad("Attack", "Main")
	attackPad.label.Text = "ATTACK"

	local held = false
	local tappedAt: number? = nil
	local nextAttackAt = 0
	local diedAt: number? = nil
	-- os.clock() of the last frame attacking was blocked or off: a click that just placed a defense (and so cleared
	-- the pick before this handler saw it) doesn't also attack.
	local blockedAt = -math.huge

	UserInputService.InputBegan:Connect(function(input, processed)
		local free = not options.blocked() and options.fighting() and os.clock() - blockedAt > BLOCK_GRACE
		if input.UserInputType == Enum.UserInputType.MouseButton1 and not processed and free then
			held, tappedAt = true, os.clock()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			held = false
		end
	end)

	local function onCharacter(character: Model)
		diedAt = nil
		local humanoid = character:WaitForChild("Humanoid") :: Humanoid
		humanoid.Died:Connect(function()
			diedAt = os.clock()
		end)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end

	-- The unit aim from the shoulders, forward and pitched toward what is under the crosshair
	-- (WeaponRules.forwardAim), level when `level`, and the first thing that aim meets within `range`. Aim assist
	-- turns it toward the enemy under the crosshair, else the one in sight nearest the crosshair line, within
	-- `reach` (WeaponRules.assist), returned third. CameraController keeps the character facing the camera. `lead` moves the shoulders to where they will be
	-- when the strike leaves (a throw, missile or arrow flies from there, so aiming from the click's spot missed
	-- close enemies while strafing: playtest 2026-11-05).
	local function takeAim(
		character: Model,
		root: BasePart,
		range: number,
		reach: number,
		level: boolean,
		lead: Vector3
	): (Vector3, Vector3, { part: BasePart, radius: number }?)
		local camera = workspace.CurrentCamera
		local center = camera.ViewportSize / 2
		local ray = camera:ViewportPointToRay(center.X, center.Y)
		local origin = WeaponRules.aimOrigin(root.Position) + lead
		-- The Studio inspect camera can look from anywhere, so attacks go where the body faces.
		local target, under = origin + root.CFrame.LookVector * range, nil
		if player:GetAttribute("InspectCamera") ~= true then
			target, under = aimPoint(ray, character, range + (camera.CFrame.Position - origin).Magnitude, true)
		end
		local params = arenaParams(character)
		local targets, parts = {}, {}
		local aimed: number? = nil -- the enemy under the crosshair, among those in sight
		for _, body in enemyBodies() do
			local offset = body.part.Position - origin
			local wall = workspace:Raycast(origin, offset, params)
			if not wall or wall.Distance >= offset.Magnitude - body.radius then
				table.insert(targets, { center = body.part.Position, radius = body.radius })
				table.insert(parts, body.part)
				if under and body.model == under then
					aimed = #targets
				end
			end
		end
		local facing = root.CFrame.LookVector
		local pick = WeaponRules.assist(origin, facing, target, targets, reach, Ui.touchOnly(), level, aimed)
		-- The tutorial's hook (AnyWay): the aimed enemy, else the nearest, in reach whichever way it is.
		local anyWay = player:GetAttribute(WeaponRules.ATTR.AnyWay) == true
		if anyWay then
			pick = WeaponRules.nearest(origin, targets, reach, aimed) or pick
		end
		local aim = if pick
			then WeaponRules.forwardAim(
				facing,
				targets[pick].center - origin,
				if anyWay then 180 else Config.AIM_ASSIST_MAX_YAW
			)
			else WeaponRules.forwardAim(facing, target - origin)
		if level then
			local flat = Vector3.new(aim.X, 0, aim.Z)
			aim = if flat.Magnitude > 1e-3 then flat.Unit else facing
		end
		local picked = if pick then { part = parts[pick], radius = targets[pick].radius } else nil
		if RunService:IsStudio() and player:GetAttribute("DebugHits") == true then
			local seen = {}
			for _, body in enemyBodies() do
				table.insert(seen, `{body.model.Name} {body.part.Position}`)
			end
			print(
				`[DebugAim] origin {origin} facing {facing} crosshair on {target} ({if under then under.Name else "-"},`,
				`aimed {aimed or "-"}) in sight {#targets}/{#seen}`,
				`pick {if picked then picked.part.Parent and picked.part.Parent.Name else "-"} aim {aim}`,
				table.concat(seen, "; ")
			)
		end
		return aim, aimPoint(Ray.new(origin, aim), character, range), picked
	end

	-- Returns seconds until the next attack may start.
	local function fire(character: Model, root: BasePart, weapon: Types.WeaponId, stats: Types.WeaponStats): number
		local ray = WeaponRules.aims(stats)
		local threads = PerkRules.activeThreads(PerkRules.decodeSet(player:GetAttribute(PerkRules.ATTR.Perks)), weapon)
		local momentumUntil = player:GetAttribute(WeaponRules.ATTR.MomentumUntil)
		local moving = typeof(momentumUntil) == "number" and workspace:GetServerTimeNow() < momentumUntil
		local link =
			PerkRules.weaponLink(WeaponRules.link(stats, WeaponAnimator.attacked(stats.interval)), threads, moving)
		local reach = if ray then link.range else link.range + Config.MELEE_REACH_FORGIVE
		local hitShape = WeaponRules.framework(stats).hit
		local flies = hitShape == "Thrown" or hitShape == "Missile" or hitShape == "Arrow"
		local velocity = root.AssemblyLinearVelocity
		local lead = if flies
			then Vector3.new(velocity.X, 0, velocity.Z) * (link.strikes[1] and link.strikes[1].at or 0)
			else Vector3.zero
		local aim, target, picked = takeAim(character, root, stats.range, reach, not ray, lead)
		local origin = WeaponRules.aimOrigin(root.Position)
		requestAttack:FireServer(aim, origin)
		-- A themed skin: its colour on every flight, tracer and beam, and a swing arc on melee.
		local look = Skins.heldLook(character)
		stats = themedStats(stats, look)
		if look and hitShape == "Arc" then
			swingArc(character, look, link.strikes[#link.strikes].at + Config.THEME_WEAPON.arcTime)
		end
		local flat = Vector3.new(aim.X, 0, aim.Z)
		local sounds = WeaponSounds.of(weapon, player)
		local function strikeSound(at: Vector3)
			if sounds.strike then
				Sounds.play(sounds.strike, at)
			end
		end
		if sounds.start then
			Sounds.play(sounds.start, root.Position)
		end
		-- Each strike as it lands: a throw, a missile, an arrow, a tracer from the muzzle, or a melee
		-- swing's sound.
		local function strike()
			CameraController.kick(stats.recoil)
			local hit = WeaponRules.framework(stats).hit
			if stats.bomb then
				strikeSound(origin)
				flyBomb(character, stats, aim)
			elseif stats.beam then
				strikeSound(origin)
				fireBeam(character, stats, aim)
			elseif hit == "Thrown" then
				strikeSound(origin)
				flyThrown(character, stats, aim, PerkRules.bounces(threads))
			elseif hit == "Missile" then
				strikeSound(origin)
				flyMissile(character, stats, aim, (PerkRules.pierce(threads)))
			elseif hit == "Arrow" then
				strikeSound(origin)
				flyArrows(character, stats, aim, (PerkRules.pierce(threads)))
			elseif ray then
				-- A burst follows the enemy aim assist picked, as the server does (WeaponRules.track).
				local follow = if picked and picked.part.Parent
					then WeaponRules.track(origin, aim, picked.part.Position, picked.radius)
					else nil
				local shotTarget = if follow then aimPoint(Ray.new(origin, follow), character, stats.range) else target
				local start = muzzle(character, aim) or origin + aim * 1.5
				local length = math.min((shotTarget - start).Magnitude, stats.range)
				local direction = (shotTarget - start).Unit
				Effects.burst(start, stats.color, 3, 10, 0.4)
				strikeSound(start)
				flash(
					Vector3.new(stats.tracerWidth or 0.25, stats.tracerWidth or 0.25, length),
					CFrame.lookAt(start, start + direction) * CFrame.new(0, 0, -length / 2),
					stats.color,
					Enum.PartType.Block
				)
			else
				-- Melee: just the swing's sound (no flash; user 2026-11-05).
				strikeSound(root.Position + flat.Unit * link.range / 2)
			end
		end
		for _, step in link.strikes do
			if step.at > 0 then
				task.delay(step.at, strike)
			else
				strike()
			end
		end
		return link.interval
	end

	RunService.RenderStepped:Connect(function(dt)
		trackEnemies()
		drawBeams(dt)
		crosshairGui.Enabled = options.showCrosshair()
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local weapon = WeaponRules.toWeapon(player:GetAttribute(WeaponRules.ATTR.Weapon))
		local stats = if weapon then Config.WEAPONS[weapon] else nil
		local alive = character ~= nil and humanoid ~= nil and humanoid.Health > 0
		local fighting = options.fighting()
		local blocked = options.blocked()
		if blocked or not fighting then
			held, tappedAt = false, nil
			blockedAt = os.clock()
		end
		attackPad.label.Visible = fighting and not blocked
		-- Attacks and placing both aim at screen center, so show it whenever alive.
		crosshair.Visible = CameraController.isMouseLocked() or alive
		local hint = CameraController.cursorHint()
		-- Its line stays (blank) while aiming, so what's under it doesn't jump.
		cursorHint.Visible = not Ui.touchOnly()
		cursorHint.Text = hint or ""

		local shieldAttr = player:GetAttribute(WeaponRules.ATTR.Shield)
		local shieldMaxAttr = player:GetAttribute(WeaponRules.ATTR.ShieldMax)
		local shield = if typeof(shieldAttr) == "number" then shieldAttr else 0
		local shieldMax = if typeof(shieldMaxAttr) == "number" then shieldMaxAttr else 0
		local shielded = alive and shieldMax > 0
		shieldBar.Visible = shielded
		if shielded then
			shieldFill.Size = UDim2.fromScale(math.clamp(shield / shieldMax, 0, 1), 1)
		end
		if humanoid and alive then
			fill.Size = UDim2.fromScale(math.clamp(humanoid.Health / humanoid.MaxHealth, 0, 1), 1)
			local extra = if shielded and shield >= 1 then ` +{math.floor(shield)}` else ""
			barLabel.Text = `{math.ceil(humanoid.Health)}/{humanoid.MaxHealth}{extra}`
		else
			fill.Size = UDim2.fromScale(0, 1)
			local left = if diedAt then Config.PLAYER_RESPAWN_TIME - (os.clock() - diedAt) else 0
			barLabel.Text = `Respawning in {math.max(0, math.ceil(left))}`
		end

		local padUsable = attackPad.label.Visible
		if attackPad.pressed and padUsable then
			tappedAt = os.clock()
		end
		attackPad.pressed = false
		local clock = os.clock()
		local wantsAttack =
			WeaponRules.wantsAttack(held or (attackPad.held and padUsable), tappedAt, clock, nextAttackAt)
		if clock >= nextAttackAt then
			-- Used now, or too early to count.
			tappedAt = nil
		end
		local ready = not (character and thrownOut[character])
		local allowed = fighting and not blocked
		if
			wantsAttack
			and allowed
			and ready
			and alive
			and weapon
			and stats
			and character
			and root
			and root:IsA("BasePart")
		then
			if options.onAttack then
				options.onAttack()
			end
			nextAttackAt = clock + fire(character, root, weapon, stats)
		end
	end)
end

return WeaponController
