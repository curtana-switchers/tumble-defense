--!strict
-- How an Elite shows it (Config.ELITE): a gold crown on its head (EnemyLook's Head mount, so it follows the head's
-- poses), sitting on top of a helmet while it wears one, plus a pulsing gold glow and gold glints rising off the
-- body. The crown flies off with the head when the enemy pops. Local to this client; the Enemy component builds it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local EnemyLook = require(script.Parent.EnemyLook)

export type Look = { crown: Weld?, base: CFrame, light: PointLight }

local EliteLook = {}

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local GEM = Color3.fromRGB(220, 40, 60)
local TINES = 5
-- In units of `s` = the head part's size, from the Head mount (the top of the head): the band's middle, and how
-- much higher it sits on a helmet (ArmorLook's dome), so neither hides it.
local BAND_DROP = -0.04
local HELMET_LIFT = 0.26
local GLOW = 1.5
local GLOW_PULSE = 0.8 -- brightness swing
local GLOW_RATE = 3 -- radians per second
local GLINTS = 2 -- per second per stud of body radius

local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis upright

local function newPart(name: string, shape: Enum.PartType, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.Metal
	part.Reflectance = 0.2
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	return part
end

local function weld(part0: BasePart, part1: BasePart, c0: CFrame): Weld
	local joint = Instance.new("Weld")
	joint.Part0 = part0
	joint.Part1 = part1
	joint.C0 = c0
	joint.Parent = part1
	return joint
end

-- Builds the crown on `look`'s head (raised onto a helmet when `helmeted`) and the glow on its body.
function EliteLook.build(look: EnemyLook.Look, helmeted: boolean): Look
	local color = Config.ELITE.color
	local radius = look.model:GetAttribute(EnemyLook.RADIUS_ATTR) :: number
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = radius * 3
	light.Brightness = GLOW
	light.Parent = look.root

	local attachment = Instance.new("Attachment")
	attachment.Parent = look.root
	local glints = Instance.new("ParticleEmitter")
	glints.Texture = SPARKLE
	glints.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
	glints.LightEmission = 1
	glints.LightInfluence = 0
	glints.Rate = GLINTS * radius
	glints.Lifetime = NumberRange.new(0.8, 1.2)
	glints.Speed = NumberRange.new(radius * 0.5, radius)
	glints.SpreadAngle = Vector2.new(180, 180)
	glints.Acceleration = Vector3.new(0, 3, 0)
	glints.RotSpeed = NumberRange.new(-120, 120)
	glints.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, radius * 0.25),
		NumberSequenceKeypoint.new(1, 0),
	})
	glints.Parent = attachment

	local mount = look.mounts.Head
	local head = if mount then mount.Parent else nil
	if not mount or not head or not head:IsA("BasePart") then
		return { base = CFrame.identity, light = light }
	end
	local s = math.min(head.Size.X, head.Size.Y)
	-- A band with tines around its top edge, each tipped with a ball, and a gem on the front.
	local band = newPart("CrownBand", Enum.PartType.Cylinder, Vector3.new(0.2, 0.62, 0.62) * s, color)
	local base = mount.CFrame * CFrame.new(0, BAND_DROP * s, 0)
	local crown = weld(head, band, (if helmeted then base * CFrame.new(0, HELMET_LIFT * s, 0) else base) * VERTICAL)
	band.Parent = look.model
	local upright = VERTICAL:Inverse()
	for i = 1, TINES do
		local angle = (i - 0.5) / TINES * math.pi * 2
		local out = Vector3.new(math.sin(angle), 0, -math.cos(angle)) * 0.25 * s
		-- A diamond (a block turned 45 degrees about the outward axis) standing on the band's top edge.
		local tine = newPart("CrownTine", Enum.PartType.Block, Vector3.new(0.13, 0.13, 0.05) * s, color)
		local at = CFrame.new(out + Vector3.new(0, 0.12 * s, 0))
			* CFrame.Angles(0, -angle, 0)
			* CFrame.Angles(0, 0, math.pi / 4)
		weld(band, tine, upright * at)
		tine.Parent = look.model
		local tip = newPart("CrownTip", Enum.PartType.Ball, Vector3.one * 0.07 * s, color)
		weld(band, tip, upright * CFrame.new(out + Vector3.new(0, 0.22 * s, 0)))
		tip.Parent = look.model
	end
	local gem = newPart("CrownGem", Enum.PartType.Ball, Vector3.one * 0.1 * s, GEM)
	gem.Material = Enum.Material.Neon
	gem.Reflectance = 0
	weld(band, gem, upright * CFrame.new(0, 0, -0.31 * s))
	gem.Parent = look.model
	return { crown = crown, base = base * VERTICAL, light = light }
end

-- Sets the crown down on the head once its helmet is gone.
function EliteLook.lower(look: Look)
	if look.crown then
		look.crown.C0 = look.base
	end
end

-- Pulses the glow.
function EliteLook.step(look: Look, time: number)
	look.light.Brightness = GLOW + math.sin(time * GLOW_RATE) * GLOW_PULSE
end

return EliteLook
