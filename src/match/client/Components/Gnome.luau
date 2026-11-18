--!strict
-- Draws a gnome (a Folder tagged Gnome, SummonRules) from its attributes: a little body glided to Position, a small
-- HP bar, and procedural moves: it pops up out of the ground, waddles on stepping boots, breathes when still, winds
-- up before each expected attack and strikes (Brawlers smash a club, Slingshots draw and snap a pebble off, Jinxers
-- raise their orb and thrust it), flinches when hit, and topples over into a puff when it goes. Iron Caps (Armor) give it an iron
-- helmet that sparks when hit; War Drums (Beat) a drum on its back that thumps in time with every boosted gnome,
-- with embers and a glow that grow with its boost. It cheers when a wave is cleared (WaveClear). Off-screen, or far
-- in low detail, it's redrawn less often (ViewRate.move), one batch move a redraw (6 players' Gnome Huts field 48).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Detail = require(ReplicatedStorage.Shared.Detail)
local Effects = require(ReplicatedStorage.Shared.Effects)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local Sounds = require(ReplicatedStorage.Shared.Sounds)
local SummonRules = require(ReplicatedStorage.Shared.SummonRules)
local Types = require(ReplicatedStorage.Shared.Types)
local ViewRate = require(ReplicatedStorage.Shared.ViewRate)
local WaveClear = require(script.Parent.Parent.WaveClear)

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
-- Moves (studs, radians, seconds). The attack timeline runs from AttackAt: wind (finishing any pre-wind), strike,
-- hold, recover; the pre-wind starts PREWIND before the next expected attack (every contract `interval`) and gives
-- up PREWIND_LATE after it.
local WIND_TIME = 0.06
local STRIKE_TIME = 0.1
local HOLD_TIME = 0.1
local RECOVER_TIME = 0.3
local PREWIND = 0.35
local PREWIND_LATE = 0.25
local STRIDE = 1.1 -- studs per step
local STEP_BOB = 0.14
local STEP_ROLL = 0.14
local STEP_LIFT = 0.22
local STEP_REACH = 0.22
local GAIT_RATE = 10
local BREATHE = 0.035
local FLINCH = 0.35
local FLINCH_TIME = 0.25
-- Studs around its feet that count for the view check (ViewRate).
local VIEW_RADIUS = 2
local RISE = 1.6 -- how far under the floor it starts
local RISE_TIME = 0.35
local TOPPLE_TIME = 0.3
-- Wave clear (WaveClear): two hops with the tool thrust up overhead, wiggling.
local CHEER_HOP = 0.55
local CHEER_LIFT = 0.85
local CHEER_TURN = -0.5 -- tips the tool forward, upright over its head
local CHEER_ROLL = 0.12
local HAND = Vector3.new(0.75, 1, -0.3)
local BACK_EDGE = CFrame.new(0, 0, 0.6)
-- Per contract: the tool's turn about the hand (X: + tips it back) and lift at full wind-up and at the strike, and
-- the body's lean (X: + leans back) and hop.
type Move = {
	windTurn: number,
	strikeTurn: number,
	windLift: number,
	strikeLift: number,
	windLean: number,
	strikeLean: number,
	hop: number,
}
local MOVES: { [string]: Move } = {
	Brawlers = {
		windTurn = 1.4,
		strikeTurn = -1.3,
		windLift = 0.25,
		strikeLift = -0.1,
		windLean = 0.2,
		strikeLean = -0.35,
		hop = 0.12,
	},
	Slingshot = {
		windTurn = -1.2,
		strikeTurn = -1,
		windLift = 0.2,
		strikeLift = 0.2,
		windLean = 0.25,
		strikeLean = -0.1,
		hop = 0,
	},
	Jinxer = {
		windTurn = 0,
		strikeTurn = -0.6,
		windLift = 0.9,
		strikeLift = 0.3,
		windLean = 0.15,
		strikeLean = -0.25,
		hop = 0.25,
	},
}
local BOOT = Color3.fromRGB(80, 55, 35)
local WOOD = Color3.fromRGB(110, 75, 45)
local DIRT = Color3.fromRGB(120, 95, 65)
local CLOVER = Color3.fromRGB(70, 190, 80)
local CHARM_GOLD = Color3.fromRGB(255, 215, 90)
local SHARD = Color3.fromRGB(150, 150, 150)
local RIPPLE_TIME = 0.5
local SKIN = Color3.fromRGB(240, 200, 170)
local BEARD = Color3.fromRGB(235, 235, 230)

-- Body pieces follow the body's pose, Tool pieces the hand's on top of it, Left/Right boots step on the ground.
type Group = "Body" | "Tool" | "Left" | "Right"
type Piece = { part: Part, offset: CFrame, group: Group }

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

return function(instance: Instance): Types.Cleanup
	local contract = instance:GetAttribute(ATTR.Contract) :: string? or "Brawlers"
	local move = MOVES[contract] or MOVES.Brawlers
	local contractStats = (Config.CONTRACTS :: any)[contract] :: Types.ContractStats?
	local coat = if contractStats then contractStats.color else Config.CONTRACTS.Brawlers.color
	local interval = if contractStats then contractStats.interval else 1
	local model = Instance.new("Model")
	model.Name = "Gnome"
	local pieces: { Piece } = {}
	-- The pieces' parts, and where a redraw moves them (BulkMoveTo), in the same order.
	local parts: { BasePart } = {}
	local frames: { CFrame } = {}
	-- Seconds since the last redraw.
	local unmoved = math.huge

	local function piece(
		size: Vector3,
		color: Color3,
		offset: CFrame,
		shape: Enum.PartType?,
		material: Enum.Material?,
		group: Group?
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
		table.insert(pieces, { part = part, offset = offset, group = group or "Body" })
		table.insert(parts, part)
		return part
	end

	local ball = Enum.PartType.Ball
	local root = piece(Vector3.new(1.3, 1.3, 1.3), coat, CFrame.new(0, 0.75, 0), ball)
	-- Boots, each stepping on its own; a hand holding the tool.
	for _, side in { -1, 1 } do
		piece(
			Vector3.new(0.38, 0.3, 0.52),
			BOOT,
			CFrame.new(side * 0.33, 0.2, -0.12),
			nil,
			nil,
			if side < 0 then "Left" else "Right"
		)
	end
	piece(Vector3.new(0.32, 0.32, 0.32), SKIN, CFrame.new(HAND), ball, nil, "Tool")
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
	-- The Slingshot's stick, where its pebbles start.
	local tool: BasePart? = nil
	if contract == "Jinxer" then
		piece(Vector3.new(0.45, 0.45, 0.45), coat, CFrame.new(0.75, 1.2, -0.4), ball, Enum.Material.Neon, "Tool")
	elseif contract == "Slingshot" then
		local stick = CFrame.new(0.75, 1, -0.4) * CFrame.Angles(0.2, 0, 0.2)
		tool = piece(Vector3.new(0.14, 0.8, 0.14), WOOD, stick, nil, nil, "Tool")
		-- The fork's two prongs.
		for _, side in { -1, 1 } do
			piece(
				Vector3.new(0.1, 0.36, 0.1),
				WOOD,
				stick * CFrame.new(side * 0.09, 0.5, 0) * CFrame.Angles(0, 0, -side * 0.45),
				nil,
				nil,
				"Tool"
			)
		end
	else
		piece(Vector3.new(0.3, 1.2, 0.3), WOOD, CFrame.new(0.8, 1, -0.3) * CFrame.Angles(0.5, 0, 0.3), nil, nil, "Tool")
	end
	model.PrimaryPart = root

	-- Lucky Charm: a four-leaf clover pinned to a Jinxer's chest; a blessed gnome sparkles gold while it lasts.
	local charmRadius = instance:GetAttribute(ATTR.CharmRadius) :: number?
	if charmRadius then
		for index = 0, 3 do
			local angle = index * math.pi / 2 + math.pi / 4
			piece(
				Vector3.new(0.17, 0.17, 0.17),
				CLOVER,
				CFrame.new(-0.25 + math.cos(angle) * 0.08, 0.85 + math.sin(angle) * 0.08, -0.6),
				ball,
				Enum.Material.SmoothPlastic
			)
		end
	end
	local blessing = Instance.new("ParticleEmitter")
	blessing.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	blessing.Color = ColorSequence.new(CHARM_GOLD, CLOVER)
	blessing.LightEmission = 1
	blessing.LightInfluence = 0
	blessing.Rate = 8
	blessing.Lifetime = NumberRange.new(0.5, 0.8)
	blessing.Speed = NumberRange.new(1, 2)
	blessing.SpreadAngle = Vector2.new(180, 180)
	blessing.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(1, 0),
	})
	blessing.Enabled = false
	blessing.Parent = root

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

	-- A flat ring spreading from `at` (feet) to `radius` studs and fading.
	local function ripple(at: Vector3, radius: number)
		local ring = Instance.new("Part")
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.1, 1, 1)
		ring.Color = CHARM_GOLD
		ring.Material = Enum.Material.Neon
		ring.Transparency = 0.5
		ring.Anchored = true
		ring.CanCollide = false
		ring.CanQuery = false
		ring.CanTouch = false
		ring.CastShadow = false
		-- Cylinders stand along X: lie it flat, a little over the floor.
		ring.CFrame = CFrame.new(at + Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Parent = model.Parent
		local tween = TweenService:Create(
			ring,
			TweenInfo.new(RIPPLE_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Size = Vector3.new(0.1, radius * 2, radius * 2), Transparency = 1 }
		)
		tween.Completed:Once(function()
			ring:Destroy()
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

	local flinchAt = -math.huge
	local lastHp = instance:GetAttribute(ATTR.Hp) :: number? or 0
	local function showHp()
		local hp = instance:GetAttribute(ATTR.Hp) :: number? or 0
		local maxHp = math.max(instance:GetAttribute(ATTR.MaxHp) :: number? or 1, 1)
		fill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
		if hp < lastHp and hp > 0 then
			flinchAt = os.clock()
			-- Iron Caps: a blow rings off the helmet in sparks.
			if armored then
				Effects.burst(position + Vector3.new(0, 2.2, 0), SPARK, 6, 10, 0.15)
			end
		end
		lastHp = hp
	end
	showHp()
	showBeat()
	local facing = -Vector3.zAxis
	local lungeAt = -math.huge
	local bornAt = os.clock()
	local gait, walked, windFrom = 0, 0, 0
	local cheerAt = -math.huge
	Effects.burst(position + Vector3.new(0, 0.3, 0), DIRT, 8, 8, 0.4)

	local function attacked()
		lungeAt = os.clock()
		local aim = instance:GetAttribute(ATTR.AimAt) :: Vector3?
		if not aim then
			return
		end
		if contract == "Slingshot" then
			-- Sharp Stones: a sharp pebble is bigger and white, and sparks where it lands.
			local sharp = instance:GetAttribute(ATTR.CritAt) == instance:GetAttribute(ATTR.AttackAt)
			local pebble = Instance.new("Part")
			pebble.Shape = Enum.PartType.Ball
			pebble.Size = if sharp then Vector3.new(0.45, 0.45, 0.45) else Vector3.new(0.3, 0.3, 0.3)
			pebble.Color = if sharp then Color3.fromRGB(235, 240, 250) else Color3.fromRGB(130, 130, 130)
			pebble.Anchored = true
			pebble.CanCollide = false
			pebble.CanQuery = false
			pebble.CanTouch = false
			pebble.Position = if tool then tool.Position else position + Vector3.new(0, 1.2, 0)
			pebble.Parent = model.Parent
			local tween = TweenService:Create(pebble, TweenInfo.new(PEBBLE_TIME), { Position = aim })
			-- Scatter Shot: it bursts into shards over the enemies round its target.
			local scatter = instance:GetAttribute(ATTR.Scatter) :: number?
			tween.Completed:Once(function()
				pebble:Destroy()
				if sharp then
					Effects.burst(aim, SPARK, 10, 14, 0.2)
				end
				if scatter then
					Effects.burst(aim, SHARD, 12, scatter * 2.5, 0.25)
				end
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
		-- Lucky Charm: a gold ring ripples out to the blessing's reach.
		instance:GetAttributeChangedSignal(ATTR.CharmAt):Connect(function()
			if charmRadius and not Detail.low() then
				ripple(position, charmRadius)
			end
		end),
		-- Brawlers: a bonk thumps and kicks up a ring of dust as the enemies round it fly back.
		instance:GetAttributeChangedSignal(ATTR.BonkAt):Connect(function()
			Sounds.play("WallThud", position)
			Effects.burst(position + Vector3.new(0, 0.3, 0), DIRT, 16, 16, 0.8)
		end),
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
			local clock = os.clock()
			local alpha = (clock - lungeAt) / LUNGE_TIME
			local lunge = if alpha < 1 then math.sin(alpha * math.pi) * LUNGE else 0

			-- Waddle: steps by distance walked, easing in and out; breathing when still.
			local moved = Vector3.new(position.X - before.X, 0, position.Z - before.Z).Magnitude
			local moving = dt > 0 and moved / dt > 0.5
			gait += ((if moving then 1 else 0) - gait) * (1 - math.exp(-GAIT_RATE * dt))
			walked += moved
			local phase = walked / STRIDE * math.pi
			local bob = math.abs(math.sin(phase)) * STEP_BOB * gait + (math.sin(clock * 2.5) + 1) * BREATHE * (1 - gait)
			local roll = math.sin(phase) * STEP_ROLL * gait

			-- Attack: wind-up and strike shares (0..1) along the timeline from AttackAt.
			local wind, strike = 0, 0
			local attackAt = instance:GetAttribute(ATTR.AttackAt)
			if typeof(attackAt) == "number" then
				local age = MatchClock.now() - attackAt
				if age < WIND_TIME then
					wind = windFrom + (1 - windFrom) * math.max(age, 0) / WIND_TIME
				elseif age < WIND_TIME + STRIKE_TIME then
					strike = 1 - (1 - (age - WIND_TIME) / STRIKE_TIME) ^ 2
					wind = 1 - strike
				elseif age < WIND_TIME + STRIKE_TIME + HOLD_TIME then
					strike = 1
				else
					strike = 1 - smooth((age - WIND_TIME - STRIKE_TIME - HOLD_TIME) / RECOVER_TIME)
					local untilNext = attackAt + interval - MatchClock.now()
					if untilNext < PREWIND and untilNext > -PREWIND_LATE then
						wind = smooth(1 - untilNext / PREWIND) * (1 - strike)
					end
					windFrom = wind
				end
			end
			-- Wave clear: arms up, eased in and out, with two hops.
			local cheer = (clock - cheerAt) / WaveClear.TIME
			local raised, cheerHop = 0, 0
			if cheer >= 0 and cheer < 1 then
				raised = smooth(cheer / 0.15) * (1 - smooth((cheer - 0.75) / 0.25))
				cheerHop = math.abs(math.sin(cheer * 2 * math.pi)) * CHEER_HOP * raised
				roll += math.sin(cheer * 6 * math.pi) * CHEER_ROLL * raised
			end
			local turn = move.windTurn * wind + move.strikeTurn * strike + CHEER_TURN * raised
			local lift = move.windLift * wind + move.strikeLift * strike + CHEER_LIFT * raised
			local hop = move.hop * (wind + strike * 0.5) + cheerHop
			local flinch = math.max(1 - (clock - flinchAt) / FLINCH_TIME, 0)
			local lean = move.windLean * wind + move.strikeLean * strike + FLINCH * flinch * flinch

			-- Pops up out of the ground when it arrives.
			local rise = -RISE * (1 - smooth((clock - bornAt) / RISE_TIME))
			local base = CFrame.lookAt(position, position + facing) * CFrame.new(0, rise, 0)
			local body = base * CFrame.new(0, bob + hop, -lunge) * CFrame.Angles(lean, 0, roll)
			local hand = body
				* CFrame.new(HAND + Vector3.new(0, lift, 0))
				* CFrame.Angles(turn, 0, 0)
				* CFrame.new(-HAND)
			local step = math.sin(phase) * gait
			local feet = {
				Left = base * CFrame.new(0, math.max(step, 0) * STEP_LIFT, -step * STEP_REACH),
				Right = base * CFrame.new(0, math.max(-step, 0) * STEP_LIFT, step * STEP_REACH),
			}
			local charmUntil = instance:GetAttribute(ATTR.CharmUntil)
			blessing.Enabled = typeof(charmUntil) == "number" and MatchClock.now() < charmUntil
			unmoved += dt
			local camera = workspace.CurrentCamera
			local away = (position - camera.CFrame.Position).Magnitude
			if unmoved >= ViewRate.move(ViewRate.inView(camera, position, VIEW_RADIUS), away) then
				unmoved = 0
				for i, item in pieces do
					local frame = if item.group == "Body"
						then body
						elseif item.group == "Tool" then hand
						else feet[item.group]
					frames[i] = frame * item.offset
				end
				workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
			end
			-- War Drums: on each shared beat while boosted, the drum swells, the glow flares and a shock puffs out.
			if drum then
				local now = MatchClock.now()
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

	local stopCheer = WaveClear.listen(function()
		cheerAt = WaveClear.start(position) or cheerAt
	end)

	return function()
		stopCheer()
		for _, connection in connections do
			connection:Disconnect()
		end
		-- Topples over backwards about its feet, then goes up in a puff.
		bar.Enabled = false
		local pivot = CFrame.lookAt(position, position + facing)
		local rest: { [BasePart]: CFrame } = {}
		for _, item in pieces do
			rest[item.part] = pivot:ToObjectSpace(item.part.CFrame)
		end
		local start = os.clock()
		local topple: RBXScriptConnection
		topple = RunService.RenderStepped:Connect(function()
			local t = (os.clock() - start) / TOPPLE_TIME
			if t >= 1 or not model.Parent then
				topple:Disconnect()
				Effects.burst(position + Vector3.new(0, 0.6, 0), coat, 10, 10, 0.3)
				model:Destroy()
				return
			end
			-- About its back edge, so it lies down on the floor rather than into it.
			local turned = pivot * BACK_EDGE * CFrame.Angles(1.4 * t * t, 0, 0) * BACK_EDGE:Inverse()
			for part, frame in rest do
				part.CFrame = turned * frame
			end
		end)
	end
end
