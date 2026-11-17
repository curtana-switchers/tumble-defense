--!strict
-- A season's colours on a map or its scenery (0.5.14.2): every Grass-material part (ground, leaves, hedges, flower
-- beds) under `root`. Winter turns them to snow; Autumn turns green foliage to autumn colours (picked per part by its
-- place, so every player sees the same) and green ground (wide flat parts) to dry grass. Drifting leaves (parts
-- named "Leaf") turn autumn coloured, or hide in winter (the snowfall takes their place). Summer changes nothing. Cosmetic, so leaves pick at random.
-- The server runs it on the arena, each client on its Scenery (Config.MAP_VARIANTS).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local V = Config.MAP_VARIANTS

local SeasonLook = {}

local function green(color: Color3): boolean
	local h, s = color:ToHSV()
	return s > 0.15 and h > 0.15 and h < 0.45
end

-- A stable pick from `list` for a part at `position`.
local function pickAt(list: { Color3 }, position: Vector3): Color3
	local n = math.floor(position.X * 7.13 + position.Y * 3.71 + position.Z * 5.37)
	return list[n % #list + 1]
end

-- Wide and flat, or a slab at most 2 thick at least a cell wide (a narrow strip of floor, which the ratio alone took
-- for foliage and turned orange: Millbrook's Lookout, 2026-11-16).
local function ground(p: BasePart): boolean
	local narrow = math.min(p.Size.X, p.Size.Z)
	return p.Size.Y < narrow * 0.25 or (p.Size.Y <= 2 and narrow >= Config.GRID_CELL_SIZE)
end

-- Recolours one part for `season`.
function SeasonLook.part(p: BasePart, season: Types.MapSeason)
	if season == "Summer" then
		return
	end
	if p.Name == "Leaf" then
		if season == "Winter" then
			p.Transparency = 1
		else
			p.Color = V.autumnLeaves[math.random(1, #V.autumnLeaves)]
		end
		return
	end
	if p.Material ~= Enum.Material.Grass then
		return
	end
	if season == "Winter" then
		p.Material = Enum.Material.Snow
		p.Color = p.Color:Lerp(V.snow, V.snowShare)
	elseif green(p.Color) then
		p.Color = if ground(p)
			then p.Color:Lerp(V.autumnGround, V.autumnGroundShare)
			else pickAt(V.autumnLeaves, p.Position)
	end
end

-- Recolours everything under `root` for `season`, once (parts added later keep their colours: defenses).
function SeasonLook.apply(root: Instance, season: Types.MapSeason)
	if season == "Summer" then
		return
	end
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			SeasonLook.part(d, season)
		end
	end
end

return SeasonLook
