--!strict
-- The daily box's chest (LobbyVip; attribute Box "Free"): its prompt (E, or a tap) opens the box menu there
-- (LobbyHud.openBox). While the local player's box or an earned roll is ready it gives off gold sparkles. When anyone
-- opens a roll (the chest's DailyBoxRules.ATTR.Chest, user 2026-11-18 juice), after the roll's build-up the lid swings
-- open and a burst flies out in the rarity's colour (more for a rarer one), and an Epic roll sends a beam of light up
-- that the hub can see; nearby players only (BURST_RANGE). Local parts only, gone in a few seconds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local BoxMenu = require(script.Parent.Parent.BoxMenu)
local DailyBoxRules = require(ReplicatedStorage.Shared.DailyBoxRules)
local LobbyHud = require(script.Parent.Parent.LobbyHud)
local Sounds = require(ReplicatedStorage.Shared.Sounds)

local PROMPT_DISTANCE = 10
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
-- Studs from the camera within which the burst plays.
local BURST_RANGE = 150
-- The lid's swing: open angle (degrees), seconds to open, held, to close.
local LID_ANGLE = 110
local LID_OPEN, LID_HOLD, LID_CLOSE = 0.3, 1.2, 0.35
-- Particles per rarity.
local BURST: { [string]: number } = { Common = 25, Rare = 45, Epic = 80 }
-- The Epic beam: height, width, seconds.
local BEAM_HEIGHT, BEAM_WIDTH, BEAM_TIME = 40, 1.6, 2.5

-- The Back easing's overshoot (0 to 1 in, a little past 1 then back).
local function backOut(t: number): number
	local c = 1.7
	local u = t - 1
	return 1 + (c + 1) * u * u * u + c * u * u
end

return function(chest: Instance): () -> ()
	local box = chest:GetAttribute("Box")
	local body = if chest:IsA("Model") then chest.PrimaryPart else nil
	if not body or box ~= "Free" then
		warn(`[DailyChest] {chest:GetFullName()} needs a Model with a PrimaryPart and a Box attribute`)
		return function() end
	end
	local player = Players.LocalPlayer
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Open"
	prompt.ObjectText = "Daily Box"
	prompt.MaxActivationDistance = PROMPT_DISTANCE
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
	local triggered = prompt.Triggered:Connect(function()
		LobbyHud.openBox(box :: string)
	end)

	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Texture = SPARKLE
	sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 225, 120))
	sparkles.LightEmission = 1
	sparkles.Size = NumberSequence.new(0.5, 0)
	sparkles.Lifetime = NumberRange.new(0.8, 1.4)
	sparkles.Speed = NumberRange.new(1.5, 3)
	sparkles.SpreadAngle = Vector2.new(60, 60)
	sparkles.EmissionDirection = Enum.NormalId.Top
	sparkles.Rate = 0
	sparkles.Parent = body
	local function refresh()
		local ready = BoxMenu.readyBox() ~= nil
		sparkles.Rate = if ready then 14 else 0
	end
	refresh()

	-- The lid: its parts and their resting frames, swung about the body's top back edge.
	local lid: { { part: BasePart, rest: CFrame } } = {}
	for _, child in chest:GetChildren() do
		if child:IsA("BasePart") and (child.Name == "Lid" or child.Name == "LidBand") then
			table.insert(lid, { part = child, rest = child.CFrame })
		end
	end
	local hinge = body.CFrame * CFrame.new(0, body.Size.Y / 2, body.Size.Z / 2)
	local function swing(angle: number)
		local turn = hinge * CFrame.Angles(math.rad(angle), 0, 0) * hinge:Inverse()
		for _, each in lid do
			each.part.CFrame = turn * each.rest
		end
	end
	local burst = Instance.new("ParticleEmitter")
	burst.Name = "Burst"
	burst.Texture = SPARKLE
	burst.LightEmission = 0.8
	burst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) })
	burst.Lifetime = NumberRange.new(1, 1.6)
	burst.Speed = NumberRange.new(10, 18)
	burst.SpreadAngle = Vector2.new(35, 35)
	burst.Acceleration = Vector3.new(0, -25, 0)
	burst.RotSpeed = NumberRange.new(-200, 200)
	burst.EmissionDirection = Enum.NormalId.Top
	burst.Rate = 0
	burst.Parent = body
	-- A play in progress (a newer one waits for none: it restarts the swing).
	local playing = 0
	local function play(rarity: DailyBoxRules.Rarity)
		local camera = workspace.CurrentCamera
		if not camera or (camera.CFrame.Position - body.Position).Magnitude > BURST_RANGE then
			return
		end
		playing += 1
		local mine = playing
		local color = DailyBoxRules.RARITY_COLOR[rarity]
		-- The build-up first, so it lands with the opener's reveal.
		task.wait(DailyBoxRules.BUILDUP[rarity])
		if mine ~= playing then
			return
		end
		burst.Color = ColorSequence.new(color, Color3.new(1, 1, 1))
		burst:Emit(BURST[rarity] or 25)
		Sounds.play("CorkThunk", body.Position, 1.3)
		if rarity == "Epic" then
			Sounds.play("Achievement", body.Position)
			local top = body.Position + Vector3.new(0, body.Size.Y / 2 + 0.3, 0)
			local beam = Instance.new("Part")
			beam.Name = "EpicBeam"
			beam.Shape = Enum.PartType.Cylinder
			beam.Material = Enum.Material.Neon
			beam.Color = color
			beam.Anchored = true
			beam.CanCollide, beam.CanQuery, beam.CanTouch = false, false, false
			beam.CastShadow = false
			beam.Transparency = 0.25
			beam.Size = Vector3.new(BEAM_HEIGHT, BEAM_WIDTH, BEAM_WIDTH)
			beam.CFrame = CFrame.new(top + Vector3.new(0, BEAM_HEIGHT / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			local light = Instance.new("PointLight")
			light.Color = color
			light.Range = 16
			light.Brightness = 3
			light.Parent = beam
			beam.Parent = workspace
			TweenService:Create(
				beam,
				TweenInfo.new(BEAM_TIME, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Transparency = 1, Size = Vector3.new(BEAM_HEIGHT, BEAM_WIDTH * 2.5, BEAM_WIDTH * 2.5) }
			):Play()
			TweenService:Create(light, TweenInfo.new(BEAM_TIME), { Brightness = 0 }):Play()
			task.delay(BEAM_TIME, function()
				beam:Destroy()
			end)
		end
		-- The lid: springs open, holds, eases shut.
		local started = os.clock()
		while mine == playing do
			local t = os.clock() - started
			local angle
			if t < LID_OPEN then
				angle = LID_ANGLE * backOut(t / LID_OPEN)
			elseif t < LID_OPEN + LID_HOLD then
				angle = LID_ANGLE
			elseif t < LID_OPEN + LID_HOLD + LID_CLOSE then
				local u = (t - LID_OPEN - LID_HOLD) / LID_CLOSE
				angle = LID_ANGLE * (1 - u * u)
			else
				break
			end
			swing(angle)
			RunService.RenderStepped:Wait()
		end
		if mine == playing then
			swing(0)
		end
	end
	local lastOpened = chest:GetAttribute(DailyBoxRules.ATTR.Chest)

	local connections = {
		player:GetAttributeChangedSignal(DailyBoxRules.ATTR.State):Connect(refresh),
		chest:GetAttributeChangedSignal(DailyBoxRules.ATTR.Chest):Connect(function()
			local value = chest:GetAttribute(DailyBoxRules.ATTR.Chest)
			if type(value) ~= "string" or value == lastOpened then
				return
			end
			lastOpened = value
			local rarity = string.split(value, ",")[2]
			if DailyBoxRules.BUILDUP[rarity :: DailyBoxRules.Rarity] then
				task.spawn(play, rarity :: DailyBoxRules.Rarity)
			end
		end),
	}
	-- A new UTC day readies the box: look again now and then.
	local alive = true
	task.spawn(function()
		while alive do
			task.wait(30)
			if alive then
				refresh()
			end
		end
	end)

	return function()
		alive = false
		triggered:Disconnect()
		for _, connection in connections do
			connection:Disconnect()
		end
		playing += 1
		swing(0)
		prompt:Destroy()
		sparkles:Destroy()
		burst:Destroy()
	end
end
