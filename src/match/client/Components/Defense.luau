--!strict
-- Animates one placed defense when it fires (BuildRules.ATTR FiredAt), by its `shot` style. Striker: a plate
-- pushed out of its face, across its zone and back (the Spring Pad's top hops, the Wall Puncher's glove shoots
-- out, the Bonker's mallet drops to the floor). Drop: a blob falls to the floor (Magma Dropper). Beam: a
-- straight beam to its Target. Lob: droplets arc to the Target (Sprinkler). Bolt: a zigzag to the Target and on
-- along its Chain (Zapper Coil). Each plays its sound and bursts in its element's color where the hit lands,
-- timed to land with the windup. An HP bar shows above it once it is damaged; hits burst and clank, and at 0 HP
-- it breaks into flying chunks. Static sparks crackle off it while a Jamming aura is over it (Jam). Local to
-- this client. Gold pips on its back edge show its upgrade tier (Tier); an upgrade sparkles and chimes, and a
-- Striker's reach follows its new zone.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local Effects = require(script.Parent.Parent.Effects)
local Scatter = require(script.Parent.Parent.Scatter)
local Sounds = require(script.Parent.Parent.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

local ATTR = BuildRules.ATTR
local STRIKER_THICKNESS = 0.4
local MIN_STRIKE = 1 -- studs
local MIN_OUT_TIME = 0.06
local BACK_TIME = 0.35
local BEAM_TIME = 0.12
local BEAM_WIDTH = 0.3
local HP_COLOR = Color3.fromRGB(90, 230, 110)
local DROP_SIZE = 1.4
local DROPLETS = 5
local DROPLET_SIZE = 0.5
-- Seconds between droplets leaving; each takes the windup to arrive.
local DROPLET_GAP = 0.04
local MIN_FLIGHT = 0.15
local BOLT_SEGMENTS = 6
local BOLT_JITTER = 0.8 -- studs
-- Matches the Jamming aura's color (Config.AURAS).
local JAM_COLOR = Config.AURAS.Jamming.color
local JAM_SPARKS = 20 -- per second
-- Breaking apart: chunks fly this fast sideways and up, for this many seconds.
local BREAK_OUT = 18
local BREAK_UP = 25
local BREAK_LIFE = 1.5
local PIP_COLOR = Color3.fromRGB(255, 210, 70)
local PIP_SIZE = 0.3
local PIP_GAP = 0.55

local function makePart(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Parent = parent
	return part
end

-- Calls `step(alpha)` every frame for `duration` seconds (alpha 0 to 1), then `done`.
local function animate(duration: number, step: (alpha: number) -> (), done: () -> ())
	local started = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function()
		local alpha = math.min(1, (os.clock() - started) / duration)
		step(alpha)
		if alpha >= 1 then
			connection:Disconnect()
			done()
		end
	end)
end

-- A neon zigzag from `from` to `to` that vanishes after BEAM_TIME.
local function bolt(from: Vector3, to: Vector3, color: Color3)
	local points = { from }
	for i = 1, BOLT_SEGMENTS - 1 do
		local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * BOLT_JITTER
		table.insert(points, from:Lerp(to, i / BOLT_SEGMENTS) + jitter)
	end
	table.insert(points, to)
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local length = (b - a).Magnitude
		local segment = makePart("Bolt", Vector3.new(BEAM_WIDTH, BEAM_WIDTH, length), color, workspace)
		segment.Material = Enum.Material.Neon
		segment.CFrame = CFrame.lookAt(a, b) * CFrame.new(0, 0, -length / 2)
		Debris:AddItem(segment, BEAM_TIME)
	end
end

local function buildHpBar(body: BasePart): (BillboardGui, Frame)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Hp"
	gui.Adornee = body
	gui.Size = UDim2.fromOffset(60, 8)
	gui.StudsOffsetWorldSpace = Vector3.new(0, body.Size.Y / 2 + 2, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 120
	gui.Enabled = false
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	back.BorderSizePixel = 0
	back.Parent = gui
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = HP_COLOR
	fill.BorderSizePixel = 0
	fill.Parent = back
	gui.Parent = body
	return gui, fill
end

-- Static sparks crackling off a jammed defense's body (`size`), off until enabled.
local function buildJamSparks(attachment: Attachment, size: Vector3): ParticleEmitter
	local sparks = Instance.new("ParticleEmitter")
	sparks.Enabled = false
	sparks.Color = ColorSequence.new(JAM_COLOR)
	sparks.LightEmission = 1
	sparks.Rate = JAM_SPARKS
	sparks.Lifetime = NumberRange.new(0.15, 0.3)
	sparks.Speed = NumberRange.new(4, 8)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Shape = Enum.ParticleEmitterShape.Box
	sparks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	sparks.Size = NumberSequence.new(math.min(size.X, size.Z) * 0.08)
	sparks.Parent = attachment
	return sparks
end

-- A destroyed defense: local copies of its parts fly apart (Scatter) while the server removes the real ones.
local function breakApart(model: Instance, center: Vector3)
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			local chunk = part:Clone()
			chunk:ClearAllChildren()
			Scatter.fling("DefenseChunk", { chunk }, center, Vector3.zero, BREAK_OUT, BREAK_UP, BREAK_LIFE)
			part.Transparency = 1
		end
	end
end

return function(instance: Instance): Types.Cleanup
	local stats = Config.DEFENSES[instance:GetAttribute(ATTR.Defense) :: string]
	local body = instance:WaitForChild("Body", 5)
	local foundZone = DefenseRules.readZone(instance:GetAttributes())
	if not stats or not body or not body:IsA("BasePart") or not foundZone then
		return function() end
	end
	local zone: Types.Zone = foundZone
	local bodyPart = body
	local element = Config.ELEMENT_COLORS[stats.element]
	local connections: { RBXScriptConnection } = {}

	-- Striker: a plate resting on the body's outer face.
	local striker: Part? = nil
	local rest, strike = CFrame.identity, CFrame.identity
	if stats.shot == "Striker" then
		local size = bodyPart.Size
		local plate = makePart(
			"Striker",
			Vector3.new(size.X * 0.8, STRIKER_THICKNESS, size.Z * 0.8),
			stats.color:Lerp(Color3.new(1, 1, 1), 0.4),
			instance
		)
		rest = bodyPart.CFrame * CFrame.new(0, (size.Y + STRIKER_THICKNESS) / 2, 0)
		plate.CFrame = rest
		striker = plate
	end
	local function aimStriker()
		local reach = math.max(MIN_STRIKE, zone.size.Y - bodyPart.Size.Y - STRIKER_THICKNESS)
		strike = rest * CFrame.new(0, reach, 0)
	end
	aimStriker()

	local flight = math.max(stats.windup, MIN_FLIGHT)

	-- A blob from the body's outer face down across the zone to the floor.
	local function drop()
		local face = bodyPart.CFrame * CFrame.new(0, bodyPart.Size.Y / 2, 0)
		local fall = math.max(MIN_STRIKE, zone.size.Y - bodyPart.Size.Y)
		local land = face * CFrame.new(0, fall, 0)
		local blob = makePart("Drop", Vector3.one * DROP_SIZE, element, workspace)
		blob.Shape = Enum.PartType.Ball
		blob.Material = Enum.Material.Neon
		blob.CFrame = face
		animate(flight, function(alpha)
			blob.CFrame = face:Lerp(land, alpha * alpha)
		end, function()
			blob:Destroy()
			Effects.burst(land.Position, element, 16, 18, 0.7)
		end)
	end

	-- Droplets arcing from the top of the body to `target`, one after another.
	local function lob(target: Vector3)
		local from = bodyPart.Position + Vector3.new(0, bodyPart.Size.Y / 2, 0)
		for i = 1, DROPLETS do
			task.delay((i - 1) * DROPLET_GAP, function()
				local droplet = makePart("Droplet", Vector3.one * DROPLET_SIZE, element, workspace)
				droplet.Shape = Enum.PartType.Ball
				droplet.Material = Enum.Material.Glass
				droplet.Transparency = 0.2
				local spread = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 1.5
				animate(flight, function(alpha)
					droplet.Position = WeaponRules.arcPoint(from, target + spread, alpha)
				end, function()
					droplet:Destroy()
					if i == 1 then
						Effects.burst(target, element, 10, 12, 0.5)
					end
				end)
			end)
		end
	end

	local function fire()
		Sounds.play(stats.sound, bodyPart.Position)
		if stats.shot == "Drop" then
			drop()
			return
		end
		local plate = striker
		if plate then
			local out = math.max(stats.windup, MIN_OUT_TIME)
			local tween = TweenService:Create(
				plate,
				TweenInfo.new(out, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ CFrame = strike }
			)
			tween.Completed:Once(function()
				if plate.Parent then
					Effects.burst(plate.Position, element, 12, 20, 0.6)
					TweenService:Create(plate, TweenInfo.new(BACK_TIME, Enum.EasingStyle.Quad), { CFrame = rest })
						:Play()
				end
			end)
			tween:Play()
			return
		end
		local target = instance:GetAttribute(ATTR.Target)
		if typeof(target) ~= "Vector3" then
			return
		end
		if stats.shot == "Lob" then
			lob(target)
			return
		end
		local chain = DefenseRules.decodeChain(instance:GetAttribute(ATTR.Chain))
		task.delay(stats.windup, function()
			if not instance.Parent then
				return
			end
			local from = bodyPart.Position
			if stats.shot == "Bolt" then
				bolt(from, target, element)
				for _, jump in chain do
					bolt(jump[1], jump[2], element)
					Effects.burst(jump[2], element, 6, 12, 0.4)
				end
			else
				local length = (target - from).Magnitude
				local beam = makePart("Beam", Vector3.new(BEAM_WIDTH, BEAM_WIDTH, length), element, workspace)
				beam.Material = Enum.Material.Neon
				beam.CFrame = CFrame.lookAt(from, target) * CFrame.new(0, 0, -length / 2)
				Debris:AddItem(beam, BEAM_TIME)
			end
			Effects.burst(target, element, 8, 14, 0.5)
		end)
	end

	local hpGui, hpFill = buildHpBar(bodyPart)
	local lastHp = instance:GetAttribute(ATTR.Hp)
	local function showHp()
		local hp, maxHp = instance:GetAttribute(ATTR.Hp), instance:GetAttribute(ATTR.MaxHp)
		if typeof(hp) ~= "number" or typeof(maxHp) ~= "number" or maxHp <= 0 then
			return
		end
		hpGui.Enabled = hp < maxHp and hp > 0
		hpFill.Size = UDim2.fromScale(hp / maxHp, 1)
		if typeof(lastHp) == "number" and hp < lastHp then
			Effects.burst(bodyPart.Position, stats.color, 8, 18, 0.5)
			if hp > 0 then
				Sounds.play("DefenseHit", bodyPart.Position)
			else
				breakApart(instance, bodyPart.Position)
				Sounds.play("DefenseBreak", bodyPart.Position)
			end
		end
		lastHp = hp
	end
	showHp()

	local jamAttachment = Instance.new("Attachment")
	jamAttachment.Parent = bodyPart
	local jamSparks = buildJamSparks(jamAttachment, bodyPart.Size)
	local function showJam()
		jamSparks.Enabled = typeof(instance:GetAttribute(ATTR.Jam)) == "number"
	end
	showJam()

	-- One pip per tier in a row along the back edge of the outer face (the arrow points the other way).
	local pips = Instance.new("Folder")
	pips.Name = "Pips"
	pips.Parent = instance
	local shownTier = UpgradeRules.tier(instance:GetAttribute(ATTR.Tier))
	local function showTier()
		local tier = UpgradeRules.tier(instance:GetAttribute(ATTR.Tier))
		pips:ClearAllChildren()
		local size = bodyPart.Size
		for i = 1, tier do
			local pip = makePart("Pip", Vector3.one * PIP_SIZE, PIP_COLOR, pips)
			pip.Material = Enum.Material.Neon
			local x = (i - (tier + 1) / 2) * PIP_GAP
			pip.CFrame = bodyPart.CFrame * CFrame.new(x, size.Y / 2 + PIP_SIZE / 2, size.Z * 0.46)
		end
		zone = DefenseRules.readZone(instance:GetAttributes()) or zone
		aimStriker()
		if tier > shownTier then
			Effects.burst(bodyPart.Position, PIP_COLOR, 16, 16, 0.5)
			Sounds.play("UpgradeDefense", bodyPart.Position)
		end
		shownTier = tier
	end
	showTier()

	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.FiredAt):Connect(fire))
	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.Tier):Connect(showTier))
	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.Hp):Connect(showHp))
	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.Jam):Connect(showJam))

	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		if striker then
			striker:Destroy()
		end
		hpGui:Destroy()
		jamAttachment:Destroy()
		pips:Destroy()
	end
end
