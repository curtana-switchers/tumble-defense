--!strict
-- How an Enchanted enemy shows off its aura, mostly with particles, all in the aura's color: twinkling stars
-- around the body, the aura's own signature (Gust: wisps streaming upward; Static: crackling sparks; Mend: slow
-- rising motes; Ward: a shimmering shell; Gloom: dark smoke sinking), motes
-- rising from the edge of the ground ring that marks how far the aura reaches, and a pulsing glow. It bursts in
-- its color when the enemy pops, and all of it switches off while the enemy is Hushed. In low detail (Detail) it
-- has no glow or edge motes. Local to this client; the Enemy component builds and moves it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Detail = require(ReplicatedStorage.Shared.Detail)
local Effects = require(ReplicatedStorage.Shared.Effects)
local Types = require(ReplicatedStorage.Shared.Types)

export type Look = {
	aura: Types.AuraStats,
	ring: Part,
	field: Part,
	light: PointLight?,
	attachment: Attachment,
	hushed: boolean,
}

local AuraLook = {}

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local RING_HEIGHT = 0.04
-- Above the floor, surface tiles and lane tints, so its see-through faces never z-fight them.
local RING_LIFT = 0.18
local RING_TRANSPARENCY = 0.8
local TWINKLES = 8 -- per second per stud of body radius
local EDGE_MOTES = 2 -- per second per stud of aura radius
-- Share of the aura radius the edge motes start from (the rest of the disc stays clear).
local EDGE_INNER = 0.85
local GLOW = 2
local GLOW_PULSE = 1.2 -- brightness swing
local GLOW_RATE = 4 -- radians per second

local function emitter(parent: Instance, color: Color3, texture: string): ParticleEmitter
	local particles = Instance.new("ParticleEmitter")
	particles.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.4), color)
	particles.LightEmission = 1
	particles.LightInfluence = 0
	particles.Texture = texture
	particles.Parent = parent
	return particles
end

local function flatPart(name: string, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

-- The aura's signature particles on the body (`radius` = body radius).
local function signature(attachment: Attachment, radius: number, aura: Types.AuraStats)
	if aura.look == "Gust" then
		local wisps = emitter(attachment, aura.color, SMOKE)
		wisps.Rate = 6 * radius
		wisps.Lifetime = NumberRange.new(0.6, 1)
		wisps.Speed = NumberRange.new(8, 12)
		wisps.EmissionDirection = Enum.NormalId.Top
		wisps.SpreadAngle = Vector2.new(30, 30)
		wisps.Orientation = Enum.ParticleOrientation.VelocityParallel
		wisps.Squash = NumberSequence.new(-1.5)
		wisps.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, radius * 0.25),
			NumberSequenceKeypoint.new(1, radius * 0.5),
		})
		wisps.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		})
	elseif aura.look == "Static" then
		local sparks = emitter(attachment, aura.color, SPARKLE)
		sparks.Rate = 14 * radius
		sparks.Lifetime = NumberRange.new(0.08, 0.2)
		sparks.Speed = NumberRange.new(10, 18)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
		sparks.Squash = NumberSequence.new(-2)
		sparks.Size = NumberSequence.new(radius * 0.18)
		sparks.Rotation = NumberRange.new(0, 360)
	elseif aura.look == "Mend" then
		local motes = emitter(attachment, aura.color, SPARKLE)
		motes.Rate = 5 * radius
		motes.Lifetime = NumberRange.new(1.2, 1.8)
		motes.Speed = NumberRange.new(2, 4)
		motes.EmissionDirection = Enum.NormalId.Top
		motes.SpreadAngle = Vector2.new(60, 60)
		motes.Acceleration = Vector3.new(0, 2, 0)
		motes.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(0.4, radius * 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
	elseif aura.look == "Ward" then
		-- Slow sparkles that stay with the body, a shimmering shell around it.
		local shell = emitter(attachment, aura.color, SPARKLE)
		shell.Rate = 10 * radius
		shell.Lifetime = NumberRange.new(0.6, 1)
		shell.Speed = NumberRange.new(radius * 2, radius * 2.4)
		shell.Drag = 8
		shell.SpreadAngle = Vector2.new(180, 180)
		shell.LockedToPart = true
		shell.RotSpeed = NumberRange.new(-90, 90)
		shell.Size = NumberSequence.new(radius * 0.22)
		shell.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.3, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
	elseif aura.look == "Gloom" then
		-- Dark smoke that doesn't glow, sinking and spreading.
		local smoke = emitter(attachment, aura.color, SMOKE)
		smoke.Color = ColorSequence.new(aura.color, Color3.new(0.05, 0.04, 0.08))
		smoke.LightEmission = 0
		smoke.Rate = 6 * radius
		smoke.Lifetime = NumberRange.new(1, 1.6)
		smoke.Speed = NumberRange.new(1, 3)
		smoke.EmissionDirection = Enum.NormalId.Bottom
		smoke.SpreadAngle = Vector2.new(70, 70)
		smoke.RotSpeed = NumberRange.new(-40, 40)
		smoke.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, radius * 0.4),
			NumberSequenceKeypoint.new(1, radius * 1.2),
		})
		smoke.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 0.4),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end

-- Builds the look on `body` (the enemy's root, `radius` = its body radius); ring and field go in `parent`.
function AuraLook.build(body: Part, radius: number, aura: Types.AuraStats, parent: Instance): Look
	local low = Detail.low()
	local light = nil
	if not low then
		light = Instance.new("PointLight")
		light.Color = aura.color
		light.Range = radius * 4
		light.Brightness = GLOW
		light.Parent = body
	end

	local attachment = Instance.new("Attachment")
	attachment.Parent = body
	local twinkles = emitter(attachment, aura.color, SPARKLE)
	twinkles.Rate = TWINKLES * radius
	twinkles.Lifetime = NumberRange.new(0.5, 0.9)
	twinkles.Speed = NumberRange.new(radius * 0.8, radius * 1.6)
	twinkles.SpreadAngle = Vector2.new(180, 180)
	twinkles.Drag = 3
	twinkles.RotSpeed = NumberRange.new(-180, 180)
	twinkles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.3, radius * 0.3),
		NumberSequenceKeypoint.new(1, 0),
	})
	signature(attachment, radius, aura)

	-- Cylinders stand along their X axis.
	local ring = flatPart("AuraRing", Vector3.new(RING_HEIGHT, aura.radius * 2, aura.radius * 2), parent)
	ring.Shape = Enum.PartType.Cylinder
	ring.Color = aura.color
	ring.Material = Enum.Material.Neon
	ring.Transparency = RING_TRANSPARENCY

	-- An invisible flat block whose disc edge the motes rise from.
	local field = flatPart("AuraField", Vector3.new(aura.radius * 2, RING_HEIGHT, aura.radius * 2), parent)
	field.Transparency = 1
	local motes = emitter(field, aura.color, SPARKLE)
	motes.Enabled = not low
	motes.Shape = Enum.ParticleEmitterShape.Disc
	motes.ShapePartial = EDGE_INNER
	motes.EmissionDirection = Enum.NormalId.Top
	motes.Rate = EDGE_MOTES * aura.radius
	motes.Lifetime = NumberRange.new(1, 1.6)
	motes.Speed = NumberRange.new(2, 4)
	motes.SpreadAngle = Vector2.new(10, 10)
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 0),
	})

	return { aura = aura, ring = ring, field = field, light = light, attachment = attachment, hushed = false }
end

-- Keeps the ring and edge motes on the floor at `ground` (under the enemy, even while it flies) and pulses the glow.
function AuraLook.step(look: Look, ground: Vector3, time: number)
	local base = CFrame.new(ground + Vector3.new(0, RING_LIFT + RING_HEIGHT / 2, 0))
	look.ring.CFrame = base * CFrame.Angles(0, 0, math.pi / 2)
	look.field.CFrame = base
	if look.light then
		look.light.Brightness = GLOW + math.sin(time * GLOW_RATE) * GLOW_PULSE
	end
end

-- Switches the whole look off while `hushed` (Hushed), back on after.
function AuraLook.hush(look: Look, hushed: boolean)
	if look.hushed == hushed then
		return
	end
	look.hushed = hushed
	if look.light then
		look.light.Enabled = not hushed
	end
	look.ring.Transparency = if hushed then 1 else RING_TRANSPARENCY
	for _, holder: Instance in { look.attachment, look.field } :: { Instance } do
		for _, particles in holder:GetChildren() do
			if particles:IsA("ParticleEmitter") and (holder ~= look.field or not Detail.low()) then
				particles.Enabled = not hushed
			end
		end
	end
end

-- The enemy popped: a burst in the aura's color, and the ring goes.
function AuraLook.pop(look: Look, center: Vector3, radius: number)
	Effects.burst(center, look.aura.color, 30, 40, radius * 0.5)
	look.ring:Destroy()
	look.field:Destroy()
end

return AuraLook
