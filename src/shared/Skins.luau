--!strict
-- Puts a skin (Config.COSMETICS, Types.Cosmetic) on a built model: DefenseModel and WeaponModel build with
-- `stats` (the form's colour swapped for the skin's `main`, so derived shades follow it) and then `paint` the
-- result (`mainMaterial` on the main-coloured parts, then the colour swaps, matched exactly by RGB, then the tint on
-- every visible part not swapped). Used on the
-- server (placed defenses, held weapons) and clients (previews, thumbnails).
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local Skins = {}

local function key(color: Color3): string
	return color:ToHex()
end

local function darken(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(0, 0, 0), amount)
end

-- The builders' cog colours (Config.SKIN_TRIM.gear, its pinions and pawls darkened 0.3) and how much darker a cog is
-- than the brass trim, by brightness.
local GEAR = Config.SKIN_TRIM.gear
local PINION = darken(GEAR, 0.3)
local GEAR_DARKEN = 0.3

-- The skin cosmetic `id` for a form (nil for none, an unknown id or a non-skin).
local function skinOf(id: string?, form: string?): Types.Cosmetic?
	local cosmetic: Types.Cosmetic? = if id then Config.COSMETICS[id] else nil
	if not cosmetic or (cosmetic.kind ~= "TrapSkin" and cosmetic.kind ~= "WeaponSkin") then
		return nil
	end
	if form and cosmetic.form ~= form then
		return nil
	end
	return cosmetic
end

-- `stats` with skin `id`'s main colour (a copy), or `stats` itself without one.
function Skins.stats<T>(stats: T, id: string?): T
	local cosmetic = skinOf(id)
	if not cosmetic or not cosmetic.main then
		return stats
	end
	local copy = table.clone(stats :: any)
	copy.color = cosmetic.main
	return copy :: any
end

-- Paints skin `id` over every part in `root` (nothing for nil or an unknown id). `root` gets the Skin attribute.
function Skins.paint(root: Instance, id: string?)
	local cosmetic = skinOf(id)
	if not cosmetic then
		return
	end
	root:SetAttribute("Skin", id)
	local main = if cosmetic.main and cosmetic.mainMaterial then key(cosmetic.main) else nil
	local swaps: { [string]: Types.ColorSwap } = {}
	local list: { Types.ColorSwap } = cosmetic.swaps or {}
	for _, swap in list do
		swaps[key(swap.from)] = swap
	end
	-- The cogs follow the brass trim's swap, darkened as GEAR is from BRASS (pinions darker again); a glowing trim's
	-- cogs are metal, so only the trim glows.
	local brass = swaps[key(Config.SKIN_TRIM.brass)]
	if brass then
		local material = if brass.material == Enum.Material.Neon then Enum.Material.Metal else brass.material
		local gear = darken(brass.to, GEAR_DARKEN)
		swaps[key(GEAR)] = swaps[key(GEAR)] or { from = GEAR, to = gear, material = material }
		swaps[key(PINION)] = swaps[key(PINION)] or { from = PINION, to = darken(gear, 0.3), material = material }
	end
	local parts: { BasePart } = {}
	if root:IsA("BasePart") then
		table.insert(parts, root)
	end
	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(parts, part)
		end
	end
	for _, part in parts do
		local color = key(part.Color)
		if color == main and cosmetic.mainMaterial then
			part.Material = cosmetic.mainMaterial
		end
		local swap = swaps[color]
		if swap then
			part.Color = swap.to
			if swap.material then
				part.Material = swap.material
			end
		elseif cosmetic.tint and part.Transparency < 1 then
			part.Color = part.Color:Lerp(cosmetic.tint.color, cosmetic.tint.amount)
		end
	end
	Skins.particles(root, id)
end

-- A ParticleEmitter giving off Config.SKIN_PARTICLES `particle` from inside `part` (nil for nil or an unknown key).
-- `scale` grows the particles and their rate (a Core is bigger than a trap's part).
function Skins.emitter(part: BasePart, particle: string?, scale: number?): ParticleEmitter?
	local look = if particle then Config.SKIN_PARTICLES[particle] else nil
	if not look then
		return nil
	end
	local grow = scale or 1
	local keypoints = {}
	for i, color in look.colors do
		table.insert(keypoints, ColorSequenceKeypoint.new((i - 1) / math.max(1, #look.colors - 1), color))
	end
	if #keypoints == 1 then
		table.insert(keypoints, ColorSequenceKeypoint.new(1, look.colors[1]))
	end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "SkinParticles"
	emitter.Texture = look.texture
	emitter.Color = ColorSequence.new(keypoints)
	emitter.LightEmission = look.light
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, look.size * grow),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Rate = look.rate * grow
	emitter.Lifetime = NumberRange.new(look.lifetime * 0.6, look.lifetime)
	emitter.Speed = NumberRange.new(look.speed * 0.5, look.speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Acceleration = Vector3.new(0, look.rise, 0)
	emitter.RotSpeed = NumberRange.new(-90, 90)
	emitter.LockedToPart = false
	if look.surface then
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
		emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	end
	emitter.Parent = part
	return emitter
end

-- The biggest visible part of `root` (itself when it's a part with no visible parts inside).
local function biggest(root: Instance): BasePart?
	local best: BasePart? = if root:IsA("BasePart") then root else nil
	local size = if best and best.Transparency < 1 then best.Size.X * best.Size.Y * best.Size.Z else 0
	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local volume = part.Size.X * part.Size.Y * part.Size.Z
			if volume > size then
				best, size = part, volume
			end
		end
	end
	return best
end

-- Gives `root` (a painted model) skin `id`'s particles, from its biggest part (nothing for a skin without any).
function Skins.particles(root: Instance, id: string?)
	local cosmetic = skinOf(id)
	local part = if cosmetic and cosmetic.particle then biggest(root) else nil
	if cosmetic and part then
		Skins.emitter(part, cosmetic.particle)
	end
end

-- A themed weapon skin's effect look (Config.THEME_WEAPON): the theme's brass swap colour and its particle key; nil
-- for nil, an unknown id or an untheme'd skin.
function Skins.weaponLook(id: string?): { color: Color3, particle: string }?
	local cosmetic = skinOf(id)
	local theme = if cosmetic
			and cosmetic.kind == "WeaponSkin"
			and cosmetic.theme
		then Config.COSMETIC_THEMES[cosmetic.theme]
		else nil
	if not theme then
		return nil
	end
	local color = theme.main
	for _, swap in theme.swaps do
		if swap.from == Config.SKIN_TRIM.brass then
			color = swap.to
		end
	end
	return { color = color, particle = theme.particle }
end

-- The themed look of the weapon `character` holds (its Tool's Skin attribute), or nil.
function Skins.heldLook(character: Instance?): { color: Color3, particle: string }?
	local tool = character and character:FindFirstChildOfClass("Tool")
	local skin = tool and tool:GetAttribute("Skin")
	return if typeof(skin) == "string" then Skins.weaponLook(skin) else nil
end

-- True when `id` is a skin for `form`.
function Skins.fits(id: string?, form: string): boolean
	return skinOf(id, form) ~= nil
end

return Skins
