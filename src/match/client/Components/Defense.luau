--!strict
-- Animates one placed defense when it fires (BuildRules.ATTR FiredAt). A trap pushes a striker plate out of its
-- face, across its zone and back: the Spring Pad's top hops, the Wall Puncher's glove shoots out, the Bonker's
-- mallet drops to the floor. A tower draws a beam to its Target. Each plays its sound and bursts in its
-- element's color where the hit lands. An HP bar shows above it once it is damaged. Local to this client.
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local Effects = require(script.Parent.Parent.Effects)
local Sounds = require(script.Parent.Parent.Sounds)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = BuildRules.ATTR
local STRIKER_THICKNESS = 0.4
local MIN_STRIKE = 1 -- studs
local MIN_OUT_TIME = 0.06
local BACK_TIME = 0.35
local BEAM_TIME = 0.12
local BEAM_WIDTH = 0.3
local HP_COLOR = Color3.fromRGB(90, 230, 110)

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

return function(instance: Instance): Types.Cleanup
	local stats = Config.DEFENSES[instance:GetAttribute(ATTR.Defense) :: string]
	local body = instance:WaitForChild("Body", 5)
	local zone = DefenseRules.readZone(instance:GetAttributes())
	if not stats or not body or not body:IsA("BasePart") or not zone then
		return function() end
	end
	local bodyPart = body
	local element = Config.ELEMENT_COLORS[stats.element]
	local connections: { RBXScriptConnection } = {}

	-- Traps: a plate resting on the body's outer face.
	local striker: Part? = nil
	local rest, strike = CFrame.identity, CFrame.identity
	if stats.kind == "Trap" then
		local size = bodyPart.Size
		local plate = makePart(
			"Striker",
			Vector3.new(size.X * 0.8, STRIKER_THICKNESS, size.Z * 0.8),
			stats.color:Lerp(Color3.new(1, 1, 1), 0.4),
			instance
		)
		rest = bodyPart.CFrame * CFrame.new(0, (size.Y + STRIKER_THICKNESS) / 2, 0)
		local reach = math.max(MIN_STRIKE, zone.size.Y - size.Y - STRIKER_THICKNESS)
		strike = rest * CFrame.new(0, reach, 0)
		plate.CFrame = rest
		striker = plate
	end

	local function fire()
		Sounds.play(stats.sound, bodyPart.Position)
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
		task.delay(stats.windup, function()
			if not instance.Parent then
				return
			end
			local from = bodyPart.Position
			local length = (target - from).Magnitude
			local beam = makePart("Beam", Vector3.new(BEAM_WIDTH, BEAM_WIDTH, length), element, workspace)
			beam.Material = Enum.Material.Neon
			beam.CFrame = CFrame.lookAt(from, target) * CFrame.new(0, 0, -length / 2)
			Debris:AddItem(beam, BEAM_TIME)
			Effects.burst(target, element, 8, 14, 0.5)
		end)
	end

	local hpGui, hpFill = buildHpBar(bodyPart)
	local function showHp()
		local hp, maxHp = instance:GetAttribute(ATTR.Hp), instance:GetAttribute(ATTR.MaxHp)
		if typeof(hp) ~= "number" or typeof(maxHp) ~= "number" or maxHp <= 0 then
			return
		end
		hpGui.Enabled = hp < maxHp
		hpFill.Size = UDim2.fromScale(hp / maxHp, 1)
	end
	showHp()

	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.FiredAt):Connect(fire))
	table.insert(connections, instance:GetAttributeChangedSignal(ATTR.Hp):Connect(showHp))

	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
		if striker then
			striker:Destroy()
		end
		hpGui:Destroy()
	end
end
