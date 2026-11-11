--!strict
-- Draws a gnome (a Folder tagged Gnome, SummonRules) from its attributes: a little body glided to Position, a lunge
-- and a pebble or spark on each attack, a small HP bar, and a puff when it goes. Iron Caps (Armor) give it an iron
-- helmet that sparks when hit; War Drums (Beat) a drum on its back that thumps in time with every boosted gnome,
-- with embers and a glow that grow with its boost.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Detail = require(ReplicatedStorage.Shared.Detail)
local Effects = require(ReplicatedStorage.Shared.Effects)
local SummonRules = require(ReplicatedStorage.Shared.SummonRules)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = SummonRules.ATTR
local GLIDE = 12
local LUNGE_TIME = 0.22
local LUNGE = 0.7
local PEBBLE_TIME = 0.2
local IRON = Color3.fromRGB(125, 130, 140)
local BRASS = Color3.fromRGB(200, 160, 70)
local SPARK = Color3.fromRGB(255, 230, 160)
local DRUM = Color3.fromRGB(150, 100, 55)
local DRUM_HEAD = Color3.fromRGB(245, 235, 210)
local EMBER = Color3.fromRGB(255, 150, 50)
-- War Drums: one beat for every boosted gnome at once, on the server clock; the drum's thump, the shock it puffs
-- out, and the glow and embers per gnome boosting it.
local BEAT_TIME = 0.6
local THUMP_TIME = 0.15
local THUMP = 0.3
local SHOCK_TIME = 0.35
local SHOCK_SIZE = 3
local GLOW_PER_BEAT = 0.6
local EMBERS_PER_BEAT = 3
local SKIN = Color3.fromRGB(240, 200, 170)
local BEARD = Color3.fromRGB(235, 235, 230)
local COAT: { [string]: Color3 } = {
	Brawlers = Color3.fromRGB(190, 70, 60),
	Slingshot = Color3.fromRGB(70, 140, 80),
	Jinxer = Color3.fromRGB(120, 70, 190),
}

type Piece = { part: Part, offset: CFrame }

return function(instance: Instance): Types.Cleanup
	local contract = instance:GetAttribute(ATTR.Contract) :: string? or "Brawlers"
	local coat = COAT[contract] or COAT.Brawlers
	local model = Instance.new("Model")
	model.Name = "Gnome"
	local pieces: { Piece } = {}

	local function piece(
		size: Vector3,
		color: Color3,
		offset: CFrame,
		shape: Enum.PartType?,
		material: Enum.Material?
	): BasePart
		local part = Instance.new("Part")
		part.Size = size
		part.Color = color
		part.Shape = shape or Enum.PartType.Block
		part.Material = material or Enum.Material.SmoothPlastic
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Parent = model
		table.insert(pieces, { part = part, offset = offset })
		return part
	end

	local ball = Enum.PartType.Ball
	local root = piece(Vector3.new(1.3, 1.3, 1.3), coat, CFrame.new(0, 0.75, 0), ball)
	piece(Vector3.new(0.9, 0.9, 0.9), SKIN, CFrame.new(0, 1.65, 0), ball)
	piece(Vector3.new(0.7, 0.7, 0.7), BEARD, CFrame.new(0, 1.4, -0.3), ball)
	-- Iron Caps: the hat is iron plate, with a brass-riveted rim round its base.
	local armored = (instance:GetAttribute(ATTR.Armor) :: number? or 0) > 0
	local hat = if armored then IRON else coat
	local plate = if armored then Enum.Material.DiamondPlate else nil
	piece(Vector3.new(1.05, 0.3, 1.05), hat, CFrame.new(0, 2, 0) * CFrame.Angles(0, math.pi / 4, 0), nil, plate)
	piece(Vector3.new(0.68, 0.42, 0.68), hat, CFrame.new(0, 2.28, 0) * CFrame.Angles(0, 0.3, 0), nil, plate)
	piece(Vector3.new(0.34, 0.46, 0.34), hat, CFrame.new(0, 2.6, 0) * CFrame.Angles(0, 1, 0), nil, plate)
	if armored then
		-- Cylinders stand along their X axis.
		local rim = CFrame.new(0, 1.86, 0)
		piece(
			Vector3.new(0.14, 1.56, 1.56),
			IRON,
			rim * CFrame.Angles(0, 0, math.pi / 2),
			Enum.PartType.Cylinder,
			Enum.Material.Metal
		)
		for index = 0, 3 do
			-- Between the hat brim's corners, where the rim shows.
			local angle = index * math.pi / 2 + math.pi / 4
			piece(
				Vector3.new(0.14, 0.14, 0.14),
				BRASS,
				rim * CFrame.new(math.cos(angle) * 0.78, 0, math.sin(angle) * 0.78),
				ball,
				Enum.Material.Metal
			)
		end
	end
	if contract == "Jinxer" then
		piece(Vector3.new(0.45, 0.45, 0.45), coat, CFrame.new(0.75, 1.2, -0.4), ball, Enum.Material.Neon)
	elseif contract == "Slingshot" then
		piece(
			Vector3.new(0.14, 0.8, 0.14),
			Color3.fromRGB(110, 75, 45),
			CFrame.new(0.75, 1, -0.4) * CFrame.Angles(0.2, 0, 0.2)
		)
	else
		piece(
			Vector3.new(0.3, 1.2, 0.3),
			Color3.fromRGB(110, 75, 45),
			CFrame.new(0.8, 1, -0.3) * CFrame.Angles(0.5, 0, 0.3)
		)
	end
	model.PrimaryPart = root

	-- War Drums: a wooden drum slung on its back, pale heads top and bottom.
	local drum: Part?, glow: PointLight?, embers: ParticleEmitter? = nil, nil, nil
	if instance:GetAttribute(ATTR.Beat) ~= nil then
		local back = CFrame.new(0, 1, 0.68) * CFrame.Angles(0.25, 0, 0)
		local upright = CFrame.Angles(0, 0, math.pi / 2)
		drum =
			piece(Vector3.new(0.5, 0.6, 0.6), DRUM, back * upright, Enum.PartType.Cylinder, Enum.Material.Wood) :: Part
		for _, y in { -0.23, 0.23 } do
			piece(
				Vector3.new(0.06, 0.66, 0.66),
				DRUM_HEAD,
				back * CFrame.new(0, y, 0) * upright,
				Enum.PartType.Cylinder,
				Enum.Material.SmoothPlastic
			)
		end
		if not Detail.low() then
			local light = Instance.new("PointLight")
			light.Color = EMBER
			light.Range = 6
			light.Brightness = 0
			light.Parent = root
			glow = light
		end
		local particles = Instance.new("ParticleEmitter")
		particles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		particles.Color = ColorSequence.new(Color3.fromRGB(255, 220, 120), EMBER)
		particles.LightEmission = 1
		particles.LightInfluence = 0
		particles.Rate = 0
		particles.Lifetime = NumberRange.new(0.6, 1)
		particles.Speed = NumberRange.new(2, 3.5)
		particles.SpreadAngle = Vector2.new(25, 25)
		particles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 0),
		})
		particles.Parent = drum
		embers = particles
	end
	local beat = 0
	local lastBeat = -1

	local function showBeat()
		beat = instance:GetAttribute(ATTR.Beat) :: number? or 0
		if embers then
			embers.Rate = beat * EMBERS_PER_BEAT
		end
	end

	-- A puff of the drum's beat, growing with the boost.
	local function shock(at: Vector3)
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.new(0.6, 0.6, 0.6)
		part.Color = EMBER
		part.Material = Enum.Material.Neon
		part.Transparency = 0.6
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Position = at
		part.Parent = model.Parent
		local size = SHOCK_SIZE * (0.6 + beat * 0.1)
		local tween = TweenService:Create(
			part,
			TweenInfo.new(SHOCK_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(size, size, size), Transparency = 1 }
		)
		tween.Completed:Once(function()
			part:Destroy()
		end)
		tween:Play()
	end

	local bar = Instance.new("BillboardGui")
	bar.Size = UDim2.fromOffset(34, 5)
	bar.StudsOffset = Vector3.new(0, 2.6, 0)
	bar.AlwaysOnTop = true
	bar.Adornee = root
	bar.Parent = root
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = Color3.new(0.1, 0.1, 0.1)
	back.BorderSizePixel = 0
	back.Parent = bar
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(110, 220, 110)
	fill.BorderSizePixel = 0
	fill.Parent = back

	model.Parent = workspace:FindFirstChild("EnemyVisuals") or workspace
	local position = instance:GetAttribute(ATTR.Position) :: Vector3? or Vector3.zero

	local lastHp = instance:GetAttribute(ATTR.Hp) :: number? or 0
	local function showHp()
		local hp = instance:GetAttribute(ATTR.Hp) :: number? or 0
		local maxHp = math.max(instance:GetAttribute(ATTR.MaxHp) :: number? or 1, 1)
		fill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
		-- Iron Caps: a blow rings off the helmet in sparks.
		if armored and hp < lastHp and hp > 0 then
			Effects.burst(position + Vector3.new(0, 2.2, 0), SPARK, 6, 10, 0.15)
		end
		lastHp = hp
	end
	showHp()
	showBeat()
	local facing = -Vector3.zAxis
	local lungeAt = -math.huge

	local function attacked()
		lungeAt = os.clock()
		local aim = instance:GetAttribute(ATTR.AimAt) :: Vector3?
		if not aim then
			return
		end
		if contract == "Slingshot" then
			local pebble = Instance.new("Part")
			pebble.Shape = Enum.PartType.Ball
			pebble.Size = Vector3.new(0.3, 0.3, 0.3)
			pebble.Color = Color3.fromRGB(130, 130, 130)
			pebble.Anchored = true
			pebble.CanCollide = false
			pebble.CanQuery = false
			pebble.CanTouch = false
			pebble.Position = position + Vector3.new(0, 1.2, 0)
			pebble.Parent = model.Parent
			local tween = TweenService:Create(pebble, TweenInfo.new(PEBBLE_TIME), { Position = aim })
			tween.Completed:Once(function()
				pebble:Destroy()
			end)
			tween:Play()
		elseif contract == "Jinxer" then
			Effects.burst(aim, coat, 8, 8, 0.3)
		end
	end

	local connections = {
		instance:GetAttributeChangedSignal(ATTR.Hp):Connect(showHp),
		instance:GetAttributeChangedSignal(ATTR.AttackAt):Connect(attacked),
		instance:GetAttributeChangedSignal(ATTR.Beat):Connect(showBeat),
		RunService.RenderStepped:Connect(function(dt: number)
			local goal = instance:GetAttribute(ATTR.Position) :: Vector3? or position
			local before = position
			position = position:Lerp(goal, 1 - math.exp(-GLIDE * dt))
			local aim = instance:GetAttribute(ATTR.AimAt) :: Vector3?
			local look = if os.clock() - lungeAt < 1 and aim then aim - position else position - before
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 1e-3 then
				facing = flat.Unit
			end
			local alpha = (os.clock() - lungeAt) / LUNGE_TIME
			local lunge = if alpha < 1 then math.sin(alpha * math.pi) * LUNGE else 0
			local base = CFrame.lookAt(position, position + facing) * CFrame.new(0, 0, -lunge)
			for _, item in pieces do
				item.part.CFrame = base * item.offset
			end
			-- War Drums: on each shared beat while boosted, the drum swells, the glow flares and a shock puffs out.
			if drum then
				local now = workspace:GetServerTimeNow()
				local count = math.floor(now / BEAT_TIME)
				local since = now - count * BEAT_TIME
				if beat > 0 and count ~= lastBeat then
					lastBeat = count
					if not Detail.low() then
						shock(drum.Position)
					end
				end
				local thump = if beat > 0 and since < THUMP_TIME
					then math.sin(since / THUMP_TIME * math.pi) * THUMP
					else 0
				-- Only its girth swells, staying inside the heads' rims.
				local girth = 0.6 * (1 + thump * 0.2)
				drum.Size = Vector3.new(0.5, girth, girth)
				if glow then
					glow.Brightness = beat * GLOW_PER_BEAT * (1 + thump * 3)
				end
			end
		end),
	}

	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		Effects.burst(position + Vector3.new(0, 1, 0), coat, 10, 10, 0.3)
		model:Destroy()
	end
end
