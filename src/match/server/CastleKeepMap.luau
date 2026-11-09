--!strict
-- Castle Keep (DESIGN: Maps), built in code when the match server starts. The Core stands in the keep's hall on a
-- raised terrace in the east. Three gates: west into the grassy Bailey, south into the Barbican, both on to the
-- Ward and up the terrace's west ramp; north into the Yard and along the long covered Corridor to the terrace's
-- north ramp, so the keep has two fronts. Players' shortcuts (plain floors, no enemy walks them): the Postern from the
-- Corridor to the Ward, the sally stair from the terrace to the Barbican, a gap from the Bailey to the Barbican.
-- x -80..80, z -64..64 (z +north). Layout: MapPlan, read the rows below as a top-down picture.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local MapKit = require(script.Parent.MapKit)
local MapPlan = require(script.Parent.MapPlan)

local ID = "CastleKeep"
local WEST, NORTH = -80, 64
local WALL = 28 -- curtain walls' tops
local INNER = 24 -- inner walls and pillars
local TERRACE = 8 -- the keep terrace's floor
local LOW_ROOF = 16 -- underside of the gatehouses' and gallery roofs
local HALL_ROOF = 24 -- underside of the keep hall's roof

local look = MapKit.look
local STONE = look("8E8A84", Enum.Material.Cobblestone)
local WALLS = look("9A968E", Enum.Material.Brick)
local INNERS = look("86827B", Enum.Material.Brick)
local TRIM = look("707076", Enum.Material.Slate)
local HALL = look("7A5A3C", Enum.Material.WoodPlanks)
local GRASS = look("647648", Enum.Material.Grass)
local ROOFS = look("6E4A32", Enum.Material.WoodPlanks)
local PATH = look("A39A86", Enum.Material.Slate)
local BANNER = look("A8323A", Enum.Material.Fabric)
local GOLD = look("E2B84A", Enum.Material.Metal)
local THRONE = look("6B3E26", Enum.Material.Wood)
local CORE = look("5AD8FF", Enum.Material.Neon)

local KEYS: { [string]: MapPlan.Key } = {
	["#"] = { kind = "Solid", top = WALL, look = WALLS, cap = TRIM, merlons = true },
	["+"] = { kind = "Solid", top = INNER, look = INNERS, cap = TRIM },
	O = { kind = "Solid", top = INNER, look = TRIM },
	["."] = { kind = "Floor", top = 0, look = STONE },
	g = { kind = "Floor", top = 0, look = GRASS },
	["="] = { kind = "Floor", top = TERRACE, look = HALL },
	_ = { kind = "Plain", top = 0, look = PATH },
	o = { kind = "Pit", top = 0 },
	r = { kind = "Ramp", top = 0, look = PATH },
}

-- col 0         1         2         3
--     0123456789012345678901234567890123456789
local ROWS = {
	"########################################", -- 0
	"#######.............................####", -- 1  the Yard and the Corridor
	"#######.............................####", -- 2
	"#######.............................####", -- 3
	"#######........oo...................####", -- 4
	"#######........oo..+++++++_+++++rrrr####", -- 5  the north ramp, down to the terrace
	"#######........oo..+++++++_+++++rrrr####", -- 6
	"##########################_+++++rrrr####", -- 7
	"#gggggggggggg+++++++++++++_+++++rrrr####", -- 8  the Bailey
	"#gggggggggggg+++++++++++++_+++++rrrr####", -- 9
	"#gggggggggggg++..OO....+++_+++++rrrr####", -- 10 the Ward
	"#gggggOOggggg++..OO....______#=========#", -- 11 the keep terrace from here
	"#gggggOOggggg++........#_____#=========#", -- 12
	"#gggggggggggg++........######+=========#", -- 13
	"#gggggggggggg..........rrrrrr==========#", -- 14 west gate, the choke, the terrace's west ramp
	"#gggggggggggg..........rrrrrr==========#", -- 15
	"#gggggggggggg..........rrrrrr==========#", -- 16
	"#gggggggggggg..........rrrrrr==========#", -- 17
	"#gggggggggggg++........######+=========#", -- 18
	"#gggggggggggg++....oo..#######=========#", -- 19
	"#gggggOOggggg++....oo..#######=========#", -- 20
	"#gggggOOggggg++........#######=========#", -- 21
	"#gggggggggggg++........#######=========#", -- 22
	"#gggggggggggg++....###########=========#", -- 23 the Ward's south choke
	"#gggggggggggg++....###########____######", -- 24 the sally stair
	"#########___................##____######", -- 25 the Barbican
	"#########___................##____######", -- 26
	"############................##____######", -- 27
	"############................______######", -- 28
	"############...OO...........______######", -- 29
	"############...OO...........______######", -- 30
	"########################################", -- 31
}

local CastleKeepMap = {}

local function build(model: Model)
	local plan = MapPlan.build(model, WEST, NORTH, ROWS, KEYS, {
		{ 13, 14, 14, 17, LOW_ROOF }, -- the west choke
		{ 19, 1, 31, 4, LOW_ROOF }, -- the Corridor
		{ 15, 10, 22, 13, LOW_ROOF }, -- the Ward's north gallery
		{ 15, 23, 18, 24, LOW_ROOF }, -- the south choke
		{ 12, 25, 18, 30, LOW_ROOF }, -- the Barbican's west end
		{ 30, 11, 38, 23, HALL_ROOF }, -- the keep hall
		{ 29, 14, 29, 17, HALL_ROOF },
	}, ROOFS)

	-- Ramps between the levels.
	MapPlan.ramp(plan, "WestRamp", 23, 14, 28, 17, 0, TERRACE, "E", PATH)
	MapPlan.ramp(plan, "NorthRamp", 32, 5, 35, 10, TERRACE, 0, "N", PATH)

	-- The sally stair (solid wedge, players only): up from the landing to the terrace's south edge.
	local x0, z0, x1, z1 = MapPlan.rect(plan, 30, 24, 33, 27)
	MapKit.slope(model, "SallyStair", x0, z0, x1, z1, 0, 0, TERRACE, "N", PATH)

	local gates = MapKit.folder(model, "Gates")
	-- Numbered in the order they open (Config.LANE_WAVES).
	MapKit.gate(gates, "Lane1West", "Z", -6, 6, -76, 1, 0)
	MapKit.gate(gates, "Lane2South", "X", 2, 14, -60, 1, 8)
	MapKit.gate(gates, "Lane3North", "X", -42, -30, 60, -1, -36)

	local quarter = CFrame.Angles(0, math.pi / 2, 0)
	local stay = Vector3.new(15.8, 6, 4)
	MapKit.marker(model, "CheckpointWest", Vector3.new(-24, 3, 0), stay, { "Checkpoint", "NoBuild" }, quarter)
	MapKit.marker(model, "CheckpointSouth", Vector3.new(-12, 3, -32), stay, { "Checkpoint", "NoBuild" })
	MapKit.marker(model, "CheckpointNorth", Vector3.new(22, 3, 52), stay, { "Checkpoint", "NoBuild" }, quarter)

	-- The keep hall: the Core on its dais, the throne, banners along the far wall.
	local hall = MapKit.folder(model, "Hall")
	MapKit.box(hall, "Dais", 60, TERRACE, -6, 72, TERRACE + 2, 6, TRIM)
	MapKit.box(hall, "ThroneBack", 73, TERRACE, -3, 75, TERRACE + 11, 3, THRONE)
	MapKit.box(hall, "ThroneSeat", 71.5, TERRACE + 2, -3, 73, TERRACE + 5, 3, THRONE)
	for _, z in { -24, -12, 12 } do
		MapKit.ghost(MapKit.box(hall, "Banner", 75.7, TERRACE + 3, z - 2, 76, TERRACE + 14, z + 2, BANNER)).CastShadow =
			false
		MapKit.ghost(MapKit.box(hall, "BannerRod", 75.5, TERRACE + 14, z - 2.6, 76, TERRACE + 14.4, z + 2.6, GOLD))
	end

	MapKit.part(model, "Core", Vector3.new(66, TERRACE + 6, 0), Vector3.new(6, 6, 6), nil, CORE, { "Core" }).CanCollide =
		false
	MapKit.marker(model, "PlayerSpawn", Vector3.new(48, TERRACE + 0.5, 0), Vector3.new(8, 1, 8), { "PlayerSpawn" })
	-- The shop in the terrace's south-east corner, its front (-Z) toward -X.
	local front = CFrame.Angles(0, math.pi / 2, 0)
	MapKit.marker(
		model,
		"ShopStall",
		Vector3.new(68, TERRACE + 5.5, -26),
		Vector3.new(9, 11, 7),
		{ "ShopStall", "NoBuild" },
		front
	)
	MapKit.marker(
		model,
		"ShopStallNoBuild",
		Vector3.new(69, TERRACE + 5.5, -26),
		Vector3.new(12, 11, 12),
		{ "NoBuild" }
	)
end

function CastleKeepMap.build(): Model
	local model = Instance.new("Model")
	model.Name = ID
	build(model)
	model.WorldPivot = Config.ARENA_ORIGIN
	return model
end

CastleKeepMap.ID = ID

return CastleKeepMap
