--!strict
-- Cathedral Gardens (DESIGN: Maps), built in code when the match server starts. A cross-shaped cathedral stands in
-- a ring of gardens, the Core on its raised choir at the west end. Four gates in the garden wall: east, north, south
-- and west. The east gate's path crosses the East Garden through the Great Door down the nave; the north and south paths come
-- in by the transept doors; the west gate's path rounds the cloister to join one of those. All climb the nave's
-- ramp to the choir. Players' shortcuts (plain floors): a stair from the cloister through the west wall onto the
-- choir, and stairs from the choir up onto the two side galleries, whose floors take towers over the nave.
-- x -80..80, z -72..72 (z +north). Layout: MapPlan, read the rows below as a top-down picture.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local MapKit = require(script.Parent.MapKit)
local MapPlan = require(script.Parent.MapPlan)

local ID = "CathedralGardens"
local CHOIR = 8 -- the choir's floor
local GALLERY = 12 -- the side galleries' floors
local CHURCH_WALL = 36 -- the cathedral's walls
local GARDEN_WALL = 20 -- the garden wall
local ROOF = 20 -- the nave's ceiling underside (the transepts and the choir too)

local look = MapKit.look
local GRASS = look("5E7A44", Enum.Material.Grass)
local PATH = look("A39A86", Enum.Material.Pebble)
local NAVE = look("8C8478", Enum.Material.Slate)
local MARBLE = look("D8D2C8", Enum.Material.Marble)
local WALLS = look("A8A092", Enum.Material.Brick)
local CHURCH = look("C2BBAE", Enum.Material.Limestone)
local TRIM = look("7C766C", Enum.Material.Slate)
local ROOFS = look("5A4636", Enum.Material.WoodPlanks)
local HEDGE = look("3E6A34", Enum.Material.Grass)
local WATER = look("4A8CC8", Enum.Material.Glass)
local BARK = look("6B4A30", Enum.Material.Wood)
local LEAVES = look("4F8A3C", Enum.Material.Grass)
local IRON = look("3A3A40", Enum.Material.Metal)
local GOLD = look("E2B84A", Enum.Material.Metal)
local CANDLE = look("FFD27A", Enum.Material.Neon)
local CORE = look("5AD8FF", Enum.Material.Neon)
local GLASS = {
	look("6A4FC8", Enum.Material.Glass),
	look("C84A4A", Enum.Material.Glass),
	look("3C8AD0", Enum.Material.Glass),
}

local KEYS: { [string]: MapPlan.Key } = {
	W = { kind = "Solid", top = GARDEN_WALL, look = WALLS, cap = TRIM },
	["#"] = { kind = "Solid", top = CHURCH_WALL, look = CHURCH, cap = TRIM },
	K = { kind = "Solid", top = GALLERY + 4, look = CHURCH, cap = TRIM }, -- beside the nave ramp
	P = { kind = "Solid", top = CHURCH_WALL, look = TRIM },
	h = { kind = "Solid", top = 6, look = HEDGE },
	g = { kind = "Floor", top = 0, look = GRASS },
	["."] = { kind = "Floor", top = 0, look = NAVE },
	["="] = { kind = "Floor", top = CHOIR, look = MARBLE },
	B = { kind = "Floor", top = GALLERY, look = MARBLE },
	_ = { kind = "Plain", top = 0, look = PATH },
	u = { kind = "Plain", top = CHOIR, look = PATH },
	o = { kind = "Pit", top = 0 },
	r = { kind = "Ramp", top = 0, look = NAVE },
}

-- col 0         1         2         3
--     0123456789012345678901234567890123456789
local ROWS = {
	"WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW", -- 0
	"WggggggggggggggggggggggggggggggggggggggW", -- 1  the North Garden
	"WggggggggggggggggggggggggggggggggggggggW", -- 2
	"WggggggggggghhhhhhhhgggggggggggggggggggW", -- 3
	"WggggggggggghhhhhhhhgggggggggggggggggggW", -- 4
	"WggggggggggggggggggggggggggggggggggggggW", -- 5
	"WggggggggggggggggggggggggggggggggggggggW", -- 6
	"Wgggggg################....####ggggggggW", -- 7  the north transept door
	"Wgggggg###############.....####ggggggggW", -- 8  the north transept
	"Wgggggg###############.....####ggggggggW", -- 9
	"Wgggggg###############.....####ggggggggW", -- 10
	"Wgggggg###############.....####ggooggggW", -- 11 the East Garden's pond
	"Wgggggg#=======__BBBBB.....####ggooggggW", -- 12 the choir and the north gallery
	"Wgggggg#=======__BBBBB.....####ggggggggW", -- 13
	"Wgggggg#=======KKKKKK......PP##ggggggggW", -- 14 the nave
	"Wgggggg#=======KKKKKK......PP##ggggggggW", -- 15
	"Wgggggg#=======rrrrrr...oo.....ggggggggW", -- 16 the choir's ramp, the Great Door
	"Wgg____u=======rrrrrr...oo.....ggggggggW", -- 17 the cloister stair (west), the crypt pit
	"Wgg____u=======rrrrrr..........ggggggggW", -- 18
	"Wgggggg#=======rrrrrr..........ggggggggW", -- 19
	"Wgggggg#=======KKKKKK......PP##ggggggggW", -- 20
	"Wgggggg#=======KKKKKK......PP##ggggggggW", -- 21
	"Wgggggg#=======__BBBBB.....####ggggggggW", -- 22 the south gallery
	"Wgggggg#=======__BBBBB.....####ggggggggW", -- 23
	"Wgggggg###############.....####ggggggggW", -- 24 the south transept
	"Wgggggg###############.....####ggggggggW", -- 25
	"Wgggggg###############.....####ggggggggW", -- 26
	"Wgggggg###############.....####ggggggggW", -- 27
	"Wgggggg################....####ggggggggW", -- 28 the south transept door
	"WggggggggggggggggggggggggggggggggggggggW", -- 29 the South Garden
	"WggggggggggggggggggggggggggggggggggggggW", -- 30
	"WgggggggggggggggggggggghhhhhhhhggggggggW", -- 31
	"WgggggggggggggggggggggghhhhhhhhggggggggW", -- 32
	"WggggggggggggggggggggggggggggggggggggggW", -- 33
	"WggggggggggggggggggggggggggggggggggggggW", -- 34
	"WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW", -- 35
}

local CathedralGardensMap = {}

local function chandelier(parent: Instance, x: number, z: number, y: number)
	MapKit.ghost(MapKit.box(parent, "ChandelierChain", x - 0.15, y + 1, z - 0.15, x + 0.15, ROOF, z + 0.15, IRON))
	MapKit.ghost(MapKit.box(parent, "ChandelierRing", x - 2.5, y, z - 2.5, x + 2.5, y + 0.5, z + 2.5, GOLD))
	local candle = MapKit.ghost(
		MapKit.box(parent, "ChandelierCandles", x - 1.5, y + 0.5, z - 1.5, x + 1.5, y + 1, z + 1.5, CANDLE)
	)
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color = 40, 1.4, Color3.fromRGB(255, 214, 160)
	light.Parent = candle
end

local function tree(parent: Instance, x: number, z: number)
	MapKit.box(parent, "TreeTrunk", x - 1, 0, z - 1, x + 1, 8, z + 1, BARK)
	local crown =
		MapKit.ghost(MapKit.part(parent, "TreeCrown", Vector3.new(x, 10, z), Vector3.one * 9, nil, LEAVES)) :: Part
	crown.Shape = Enum.PartType.Ball
end

local function build(model: Model)
	local plan = MapPlan.build(model, -80, 72, ROWS, KEYS, {
		{ 8, 12, 28, 23, ROOF }, -- the choir, the nave and the galleries
		{ 22, 8, 26, 11, ROOF }, -- the north transept
		{ 22, 24, 26, 27, ROOF }, -- the south transept
		{ 23, 7, 26, 7, ROOF }, -- the transept doors
		{ 23, 28, 26, 28, ROOF },
		{ 29, 16, 30, 19, ROOF }, -- the Great Door
	}, ROOFS)

	local nave = MapKit.folder(model, "Nave")
	local gardens = MapKit.folder(model, "Gardens")

	-- The nave's ramp, up to the choir at its west end.
	MapPlan.ramp(plan, "ChoirRamp", 15, 16, 20, 19, CHOIR, 0, "E", MARBLE)

	-- Players' stairs: from the cloister through the west wall, and from the choir onto each gallery.
	local x0, z0, x1, z1 = MapPlan.rect(plan, 3, 17, 6, 18)
	MapKit.slope(model, "CloisterStair", x0, z0, x1, z1, 0, 0, CHOIR, "E", PATH)
	for _, r in { 12, 22 } do
		x0, z0, x1, z1 = MapPlan.rect(plan, 15, r, 16, r + 1)
		MapKit.slope(model, `GalleryStair{r}`, x0, z0, x1, z1, 0, CHOIR, GALLERY, "E", MARBLE)
	end

	-- Gates, numbered in the order they open (Config.LANE_WAVES).
	local gates = MapKit.folder(model, "Gates")
	MapKit.gate(gates, "Lane1East", "Z", -6, 6, 76, -1, 0)
	MapKit.gate(gates, "Lane2North", "X", 34, 46, 68, -1, 40)
	MapKit.gate(gates, "Lane3South", "X", -38, -26, -68, 1, -32)
	MapKit.gate(gates, "Lane4West", "Z", 34, 46, -76, 1, 40)

	local quarter = CFrame.Angles(0, math.pi / 2, 0)
	local stay = Vector3.new(15.8, 6, 4)
	MapKit.marker(model, "CheckpointGreatDoor", Vector3.new(40, 3, 0), stay, { "Checkpoint", "NoBuild" }, quarter)
	MapKit.marker(model, "CheckpointNorth", Vector3.new(20, 3, 42), stay, { "Checkpoint", "NoBuild" })
	MapKit.marker(model, "CheckpointSouth", Vector3.new(20, 3, -42), stay, { "Checkpoint", "NoBuild" })

	-- The choir: the Core on its dais before the rose window (flat on the west wall).
	MapKit.box(nave, "Dais", -46, CHOIR, -6, -34, CHOIR + 2, 6, TRIM)
	local rose = MapKit.ghost(
		MapKit.part(nave, "RoseWindow", Vector3.new(-47.7, CHOIR + 9, 0), Vector3.new(0.2, 11, 11), nil, GLASS[1])
	) :: Part
	rose.Shape = Enum.PartType.Cylinder
	rose.Transparency = 0.1
	local heart = MapKit.ghost(
		MapKit.part(nave, "RoseHeart", Vector3.new(-47.45, CHOIR + 9, 0), Vector3.new(0.2, 4, 4), nil, GLASS[2])
	) :: Part
	heart.Shape = Enum.PartType.Cylinder
	MapKit.part(model, "Core", Vector3.new(-40, CHOIR + 6, 0), Vector3.new(6, 6, 6), nil, CORE, { "Core" }).CanCollide =
		false
	MapKit.marker(model, "PlayerSpawn", Vector3.new(-24, CHOIR + 0.5, 0), Vector3.new(8, 1, 8), { "PlayerSpawn" })
	local front = CFrame.Angles(0, -math.pi / 2, 0) -- its front (-Z) toward +X
	MapKit.marker(
		model,
		"ShopStall",
		Vector3.new(-42, CHOIR + 5.5, 20),
		Vector3.new(9, 11, 7),
		{ "ShopStall", "NoBuild" },
		front
	)
	MapKit.marker(model, "ShopStallNoBuild", Vector3.new(-41, CHOIR + 5.5, 20), Vector3.new(12, 11, 12), { "NoBuild" })
	for _, x in { -18, 4, 24 } do
		chandelier(nave, x, 0, 13)
	end

	-- Windows on the choir's side walls, flat so wall traps still fit.
	for i, x in { -42, -28 } do
		local north =
			MapKit.ghost(MapKit.box(nave, "Window", x - 3, CHOIR + 2, 23.7, x + 3, CHOIR + 10, 24, GLASS[i])) :: Part
		north.Transparency = 0.2
		local south =
			MapKit.ghost(MapKit.box(nave, "Window", x - 3, CHOIR + 2, -24, x + 3, CHOIR + 10, -23.7, GLASS[i])) :: Part
		south.Transparency = 0.2
	end

	-- The gardens: trees, and water down in the East Garden's pond.
	tree(gardens, 52, 44)
	tree(gardens, -60, 54)
	tree(gardens, 60, -54)
	tree(gardens, -60, -60)
	local water = MapKit.ghost(MapKit.box(gardens, "PondWater", 52, -3.4, 20, 60, -3, 28, WATER)) :: Part
	water.Transparency = 0.3
end

function CathedralGardensMap.build(): Model
	local model = Instance.new("Model")
	model.Name = ID
	build(model)
	model.WorldPivot = Config.ARENA_ORIGIN
	return model
end

CathedralGardensMap.ID = ID

return CathedralGardensMap
