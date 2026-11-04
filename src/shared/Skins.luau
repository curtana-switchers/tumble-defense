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
end

-- True when `id` is a skin for `form`.
function Skins.fits(id: string?, form: string): boolean
	return skinOf(id, form) ~= nil
end

return Skins
