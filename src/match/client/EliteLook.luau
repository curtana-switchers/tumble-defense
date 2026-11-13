--!strict
-- How an Elite shows it (Config.ELITE): a gold crown on its head (EnemyLook's Head mount, so it follows the head's
-- poses), sitting on top of a helmet while it wears one, plus a pulsing gold glow and gold glints rising off the
-- body. The crown flies off with the head when the enemy pops. A Splitter's copies wear a silver crown with a
-- dimmer glow. Its trait (Config.ELITE_TRAITS) gives off motes in its color, many more while it is active
-- (Enraged, healing, charging); Rally also rings the ground as far as it reaches. No glow in low detail (Detail).
-- Local to this client; the Enemy component builds it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Detail = require(ReplicatedStorage.Shared.Detail)
local EnemyLook = require(ReplicatedStorage.Shared.EnemyLook)
local Types = require(ReplicatedStorage.Shared.Types)

export type Look = {
	crown: Weld?,
	base: CFrame,
	light: PointLight,
	glow: number,
	radius: number,
	motes: ParticleEmitter?,
	ring: Part?,
	active: boolean,
}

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
local SPLIT_GLOW = 0.6
-- Trait motes per second per stud of body radius, idle and active.
local MOTES = 1.5
local MOTES_ACTIVE = 12
-- Rally's ground ring: above an aura's ring (AuraLook, 0.18) so the two never share a plane.
local RING_HEIGHT = 0.04
local RING_LIFT = 0.26
local RING_TRANSPARENCY = 0.75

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

-- Builds the crown on `look`'s head (raised onto a helmet when `helmeted`) and the glow on its body, silver for
-- a Splitter's copy (`split`), and `trait`'s motes (and Rally's ring, in `parent`).
function EliteLook.build(
	look: EnemyLook.Look,
	helmeted: boolean,
	trait: Types.EliteTraitStats?,
	split: boolean?,
	parent: Instance
): Look
	local color = if split then Config.ELITE_TRAITS["Splitter" :: Types.EliteTrait].color else Config.ELITE.color
	local glow = if split then SPLIT_GLOW else GLOW
	local radius = look.model:GetAttribute(EnemyLook.RADIUS_ATTR) :: number
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = radius * 3
	light.Brightness = glow
	light.Enabled = not Detail.low()
	light.Parent = look.root
	local result: Look = { base = CFrame.identity, light = light, glow = glow, radius = radius, active = false }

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
	glints.Enabled = not split
	glints.Parent = attachment
	if trait then
		local motes = Instance.new("ParticleEmitter")
		motes.Color = ColorSequence.new(trait.color)
		motes.LightEmission = 0.6
		motes.LightInfluence = 0
		motes.Rate = MOTES * radius
		motes.Lifetime = NumberRange.new(0.6, 1)
		motes.Speed = NumberRange.new(radius * 0.5, radius * 1.5)
		motes.SpreadAngle = Vector2.new(180, 180)
		motes.Acceleration = Vector3.new(0, 5, 0)
		motes.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, radius * 0.2),
			NumberSequenceKeypoint.new(1, 0),
		})
		motes.Parent = attachment
		result.motes = motes
		if trait.radius then
			local ring = Instance.new("Part")
			ring.Name = "RallyRing"
			ring.Shape = Enum.PartType.Cylinder
			ring.Size = Vector3.new(RING_HEIGHT, trait.radius * 2, trait.radius * 2)
			ring.Color = trait.color
			ring.Material = Enum.Material.Neon
			ring.Transparency = RING_TRANSPARENCY
			ring.Anchored = true
			ring.CanCollide = false
			ring.CanQuery = false
			ring.CanTouch = false
			ring.CastShadow = false
			ring.Parent = parent
			result.ring = ring
		end
	end

	local mount = look.mounts.Head
	local head = if mount then mount.Parent else nil
	if not mount or not head or not head:IsA("BasePart") then
		return result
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
	result.crown = crown
	result.base = base * VERTICAL
	return result
end

-- Sets the crown down on the head once its helmet is gone.
function EliteLook.lower(look: Look)
	if look.crown then
		look.crown.C0 = look.base
	end
end

-- Whether its trait is active (more motes).
function EliteLook.setActive(look: Look, active: boolean)
	local motes = look.motes
	if motes and active ~= look.active then
		motes.Rate = (if active then MOTES_ACTIVE else MOTES) * look.radius
	end
	look.active = active
end

-- Pulses the glow and keeps Rally's ring on the floor at `ground` (under the enemy, even while it flies).
function EliteLook.step(look: Look, time: number, ground: Vector3)
	if look.light.Enabled then
		look.light.Brightness = look.glow + math.sin(time * GLOW_RATE) * GLOW_PULSE * look.glow / GLOW
	end
	if look.ring then
		look.ring.CFrame = CFrame.new(ground + Vector3.new(0, RING_LIFT + RING_HEIGHT / 2, 0))
			* CFrame.Angles(0, 0, math.pi / 2)
	end
end

-- The enemy popped: Rally's ring goes.
function EliteLook.pop(look: Look)
	if look.ring then
		look.ring:Destroy()
	end
end

return EliteLook
