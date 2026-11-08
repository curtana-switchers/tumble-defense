--!strict
-- Draws a gnome (a Folder tagged Gnome, SummonRules) from its attributes: a little body glided to Position, a lunge
-- and a pebble or spark on each attack, a small HP bar, and a puff when it goes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Effects = require(ReplicatedStorage.Shared.Effects)
local SummonRules = require(ReplicatedStorage.Shared.SummonRules)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = SummonRules.ATTR
local GLIDE = 12
local LUNGE_TIME = 0.22
local LUNGE = 0.7
local PEBBLE_TIME = 0.2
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
	piece(Vector3.new(1.05, 0.3, 1.05), coat, CFrame.new(0, 2, 0) * CFrame.Angles(0, math.pi / 4, 0))
	piece(Vector3.new(0.68, 0.42, 0.68), coat, CFrame.new(0, 2.28, 0) * CFrame.Angles(0, 0.3, 0))
	piece(Vector3.new(0.34, 0.46, 0.34), coat, CFrame.new(0, 2.6, 0) * CFrame.Angles(0, 1, 0))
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

	local function showHp()
		local hp = instance:GetAttribute(ATTR.Hp) :: number? or 0
		local maxHp = math.max(instance:GetAttribute(ATTR.MaxHp) :: number? or 1, 1)
		fill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
	end
	showHp()

	model.Parent = workspace:FindFirstChild("EnemyVisuals") or workspace
	local position = instance:GetAttribute(ATTR.Position) :: Vector3? or Vector3.zero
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
