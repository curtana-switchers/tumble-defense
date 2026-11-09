--!strict
-- Night Market (DESIGN: Maps), built in code when the match server starts: a lantern-lit town at night. The Core
-- stands in the Lantern Plaza in the north-west corner. Three gates: east into the Lantern Road and on through the
-- Market Square; south-east up the Dye Avenue, which meets the Lantern Road and runs on along the Back Street; south-west
-- up the Tanners' Row straight to the plaza. Shop fronts run unbroken along every street, so every wall takes 2x2 traps
-- (their framed boards show where); canopies over the streets take ceiling traps. Players' shortcuts
-- (plain floors): the alley across the south blocks and the lane from it into the square.
-- x -80..80, z -72..72 (z +north). Layout: MapPlan, read the rows below as a top-down picture.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local MapKit = require(script.Parent.MapKit)
local MapPlan = require(script.Parent.MapPlan)

local ID = "NightMarket"
local CANOPY = 16 -- canopies' undersides
local WALL = 24 -- the town wall
local CELL = Config.GRID_CELL_SIZE

local look = MapKit.look
local STREET = look("6E6A66", Enum.Material.Cobblestone)
local SQUARE = look("8A6E58", Enum.Material.Brick)
local PLAZA = look("5E5A62", Enum.Material.Slate)
local ALLEY = look("4E4A48", Enum.Material.Cobblestone)
local TIMBER = look("4A3426", Enum.Material.Wood)
local WALLS = look("6A645E", Enum.Material.Cobblestone)
local TRIM = look("4A4440", Enum.Material.Slate)
local BEAMS = look("5A4030", Enum.Material.WoodPlanks)
local PLASTER = {
	look("C8B89A", Enum.Material.Plaster),
	look("B89A84", Enum.Material.Plaster),
	look("A8B0A0", Enum.Material.Plaster),
}
local ROOFS = {
	look("7A3A32", Enum.Material.Slate),
	look("3E5A5A", Enum.Material.Slate),
	look("5A4636", Enum.Material.Slate),
}
local CLOTH = {
	look("B83A3A", Enum.Material.Fabric),
	look("D8A040", Enum.Material.Fabric),
	look("3A7A8A", Enum.Material.Fabric),
	look("7A4A9A", Enum.Material.Fabric),
}
local LANTERNS = {
	look("FF7A4A", Enum.Material.Neon),
	look("FFC060", Enum.Material.Neon),
	look("FF5A6A", Enum.Material.Neon),
}
local LIT = look("FFC870", Enum.Material.Neon)
local DARK = look("2A3040", Enum.Material.Glass)
local CORD = look("2A2420", Enum.Material.Fabric)
local WOOD = look("7A5A3C", Enum.Material.WoodPlanks)
local CORE = look("5AD8FF", Enum.Material.Neon)
local LIGHT = Color3.fromRGB(255, 190, 120)

local part, ghost, box, folder = MapKit.part, MapKit.ghost, MapKit.box, MapKit.folder

local KEYS: { [string]: MapPlan.Key } = {
	W = { kind = "Solid", top = WALL, look = WALLS, cap = TRIM, merlons = true },
	H = { kind = "Solid", top = 20, look = PLASTER[1], cap = ROOFS[1] },
	I = { kind = "Solid", top = 24, look = PLASTER[2], cap = ROOFS[2] },
	J = { kind = "Solid", top = 16, look = PLASTER[3], cap = ROOFS[3] },
	S = { kind = "Solid", top = 3, look = WOOD },
	["."] = { kind = "Floor", top = 0, look = STREET },
	m = { kind = "Floor", top = 0, look = SQUARE },
	p = { kind = "Floor", top = 0, look = PLAZA },
	_ = { kind = "Plain", top = 0, look = ALLEY },
	o = { kind = "Pit", top = 0 },
}

-- col 0         1         2         3
--     0123456789012345678901234567890123456789
local ROWS = {
	"WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW", -- 0
	"WppppppppppppHHHHHHHHIIIIIIIIIJJJJJJJJJW", -- 1  the Lantern Plaza
	"WppppppppppppHHHHHHHHIIIIIIIIIJJJJJJJJJW", -- 2
	"Wpppppppppppp........................IIW", -- 3  the Back Street
	"Wpppppppppppp........................IIW", -- 4
	"Wpppppppppppp........................IIW", -- 5
	"Wpppppppppppp........................IIW", -- 6
	"Wpppppppppppp........................IIW", -- 7
	"WppppppppppppJJJJJJHHHHHHHHIIII......HHW", -- 8
	"Wpppppppppppp...JJJHHHHHHHHIIII......HHW", -- 9  the street from the square to the plaza
	"Wpppppppppppp...JJJHHHHHHHHIIII......HHW", -- 10
	"Wpppppppppppp...IIIIIIIIJJJJJJJ......HHW", -- 11
	"Wpppppppppppp...IIIIIIIIJJJJJJJH....HHHW", -- 12
	"Wpppppppppppp...mmmmmmmmmmmmHHHH....HJJW", -- 13 the Market Square
	"WII......HHHHHHHmmmmmmmmmmmmHHH......HHW", -- 14 the Lantern Road
	"WII......HHHHHHHmmSSmmmmSSmm...........W", -- 15
	"WII......HHHHHHHmmmmmmmmmmmm...........W", -- 16
	"WII......IIIIIIImmmmoooommmm...........W", -- 17
	"WII......IIIIIIImmmmoooommmm...........W", -- 18
	"WII......IIIIIIImmmmmmmmmmmmHHH......HHW", -- 19
	"WIII....IIJJJJJJmmmmmmmmmmmmHHH......JJW", -- 20 Tanners' Row's choke
	"WIII....IIJJJJJJmmSSmmmmSSmmHHH......JJW", -- 21
	"WJJ......JJJJJJJmmmmmmmmmmmmHHH......JJW", -- 22
	"WJJ......JJJJJJJmmmmmmmmmmmmHHH......JJW", -- 23
	"WJJ......HHHHHHHHHHH_HHHHHHHHHHH....HHJW", -- 24 Dye Avenue's choke
	"WJJ......HHHHHHHHHHH_HHHHHHHHHHH....HHJW", -- 25
	"WJJ......HHHHHHHHHHH_HHHHHHHHHH......HHW", -- 26
	"WHH......______________________......HHW", -- 27 the alley
	"WHH......IIIIIIIIIIIIIIIIIIIIII......HHW", -- 28
	"WHH......IIIIIIIIIIIIIIIIIIIIII......HHW", -- 29
	"WHH......IIIIIIIIIIIIIIIIIIIIII......HHW", -- 30
	"WHH......JJJJJJJJJJJJJJJJJJJJJJ......HHW", -- 31
	"WHH......JJJJJJJJJJJJJJJJJJJJJJ......HHW", -- 32
	"WHH......JJJJJJJJJJJJJJJJJJJJJJ......HHW", -- 33
	"WHH......JJJJJJJJJJJJJJJJJJJJJJ......HHW", -- 34
	"WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW", -- 35
}

local NightMarketMap = {}

-- The gates' doorways, kept clear of dressing: { along, v (the wall's face), u0, u1 }.
local GATE_ZONES = {
	{ along = "Z", v = 76, u0 = -6, u1 = 14 },
	{ along = "X", v = -68, u0 = 46, u1 = 66 },
	{ along = "X", v = -68, u0 = -66, u1 = -46 },
}

-- A ghost box on a wall face: `along` its run, v the face, `out` +1/-1 the way off it, from off0 to off1 off it.
local function onFace(
	parent: Instance,
	name: string,
	along: string,
	v: number,
	out: number,
	u0: number,
	u1: number,
	y0: number,
	y1: number,
	off0: number,
	off1: number,
	style: MapKit.Look
): BasePart
	local a, b = v + out * off0, v + out * off1
	local p0 = MapKit.at(along, u0, y0, math.min(a, b))
	local p1 = MapKit.at(along, u1, y1, math.max(a, b))
	return ghost(box(parent, name, p0.X, p0.Y, p0.Z, p1.X, p1.Y, p1.Z, style))
end

local function lantern(parent: Instance, at: Vector3, style: MapKit.Look, light: number?): BasePart
	local ball = ghost(part(parent, "Lantern", at, Vector3.one * 1.2, nil, style)) :: Part
	ball.Shape = Enum.PartType.Ball
	ball.CastShadow = false
	if light then
		local glow = Instance.new("PointLight")
		glow.Range, glow.Brightness, glow.Color = light, 0.9, LIGHT
		glow.Parent = ball
	end
	return ball
end

-- A sagging string of paper lanterns from a to b.
local function lanternString(parent: Instance, a: Vector3, b: Vector3, light: number?, seed: number)
	local f = folder(parent, "LanternString")
	local length = (b - a).Magnitude
	local sag = math.min(1.5, length * 0.06)
	local function at(t: number): Vector3
		return a:Lerp(b, t) - Vector3.yAxis * sag * 4 * t * (1 - t)
	end
	for i = 1, 4 do
		local p, q = at((i - 1) / 4), at(i / 4)
		local mid = (p + q) / 2
		local cord = ghost(part(f, "Cord", mid, Vector3.new(0.12, 0.12, (q - p).Magnitude), nil, CORD))
		cord.CFrame = CFrame.lookAt(mid, q)
		cord.CastShadow = false
	end
	local count = math.max(1, math.floor(length / 4))
	local middle = math.ceil(count / 2)
	for i = 1, count do
		local t = i / (count + 1)
		lantern(
			f,
			at(t) - Vector3.yAxis * 0.9,
			LANTERNS[(seed + i) % #LANTERNS + 1],
			if i == middle then light else nil
		)
	end
end

-- A canopy over a street: a ceiling grid under a cloth gable along its long side.
local function canopy(plan: MapPlan.Plan, parent: Instance, name: string, roof: { number }, seed: number)
	local x0, z0, x1, z1 = MapPlan.rect(plan, roof[1], roof[2], roof[3], roof[4])
	local cloth = CLOTH[seed % #CLOTH + 1]
	local top = CANOPY + 2 + 1.5
	if x1 - x0 >= z1 - z0 then
		local zm = (z0 + z1) / 2
		local size = Vector3.new(x1 - x0, 3, zm - z0)
		for _, s in { { (z0 + zm) / 2, -1 }, { (zm + z1) / 2, 1 } } do
			ghost(
				part(
					parent,
					`{name}Cloth`,
					Vector3.new((x0 + x1) / 2, top, s[1]),
					size,
					CFrame.lookAt(Vector3.zero, Vector3.zAxis * s[2]),
					cloth,
					nil,
					"WedgePart"
				)
			)
		end
	else
		local xm = (x0 + x1) / 2
		local size = Vector3.new(z1 - z0, 3, xm - x0)
		for _, s in { { (x0 + xm) / 2, -1 }, { (xm + x1) / 2, 1 } } do
			ghost(
				part(
					parent,
					`{name}Cloth`,
					Vector3.new(s[1], top, (z0 + z1) / 2),
					size,
					CFrame.lookAt(Vector3.zero, Vector3.xAxis * s[2]),
					cloth,
					nil,
					"WedgePart"
				)
			)
		end
	end
end

-- Dresses every wall grid: flat timber-framed boards marking a 2x2 spot every 6 cells, lit windows above them. Both
-- stand off the wall under 0.6 studs, so no cell is lost (BuildRules.blockDecor).
local function dressFronts(plan: MapPlan.Plan, parent: Instance)
	local seed = 0
	for _, face in plan.faces do
		if face.rows < 3 then
			continue
		end
		local u = face.u0 + CELL
		while u + 2 * CELL <= face.u1 do
			seed += 1
			local y0 = face.floor
			local v, out = face.v, face.out
			-- No dressing over a gate's bars.
			local onGate = false
			for _, g in GATE_ZONES do
				if g.along == face.along and g.v == v and u < g.u1 and u + 2 * CELL > g.u0 then
					onGate = true
				end
			end
			if onGate then
				u += 6 * CELL
				continue
			end
			local cloth = CLOTH[seed % #CLOTH + 1]
			onFace(parent, "Board", face.along, v, out, u + 0.5, u + 7.5, y0 + 0.5, y0 + 7.5, 0.05, 0.15, cloth)
			onFace(parent, "BoardRail", face.along, v, out, u, u + 8, y0, y0 + 0.5, 0.1, 0.4, TIMBER)
			onFace(parent, "BoardRail", face.along, v, out, u, u + 8, y0 + 7.5, y0 + 8, 0.1, 0.4, TIMBER)
			onFace(parent, "BoardStile", face.along, v, out, u, u + 0.5, y0 + 0.5, y0 + 7.5, 0.1, 0.4, TIMBER)
			onFace(parent, "BoardStile", face.along, v, out, u + 7.5, u + 8, y0 + 0.5, y0 + 7.5, 0.1, 0.4, TIMBER)
			if face.rows >= 3 then
				local lit = seed % 3 ~= 0
				onFace(
					parent,
					"Window",
					face.along,
					v,
					out,
					u + 2.9,
					u + 5.1,
					y0 + 9.4,
					y0 + 12,
					0.1,
					0.3,
					if lit then LIT else DARK
				)
			end
			u += 6 * CELL
		end
	end
end

-- Dressing on the stalls in the square: posts and a cloth roof over each counter, goods on top. The counters come
-- from the plan's S cells.
local function stall(parent: Instance, x0: number, z0: number, x1: number, z1: number, seed: number)
	local f = folder(parent, "Stall")
	for _, c in { { x0 + 0.2, z0 + 0.2 }, { x1 - 0.6, z0 + 0.2 }, { x0 + 0.2, z1 - 0.6 }, { x1 - 0.6, z1 - 0.6 } } do
		ghost(box(f, "StallPost", c[1], 3, c[2], c[1] + 0.4, 7, c[2] + 0.4, TIMBER))
	end
	ghost(box(f, "StallRoof", x0 - 0.5, 7, z0 - 0.5, x1 + 0.5, 7.4, z1 + 0.5, CLOTH[seed % #CLOTH + 1]))
end

local function build(model: Model)
	local plan = MapPlan.build(model, -80, 72, ROWS, KEYS, {
		{ 13, 3, 30, 7, CANOPY }, -- the Back Street
		{ 30, 15, 38, 18, CANOPY }, -- the Lantern Road
		{ 3, 22, 8, 26, CANOPY }, -- Tanners' Row
		{ 31, 26, 36, 30, CANOPY }, -- Dye Avenue
		{ 13, 9, 15, 13, CANOPY }, -- the plaza street
	}, BEAMS)

	local overhead = folder(model, "Overhead")
	local market = folder(model, "Market")
	for i, roof in plan.roofs do
		canopy(plan, overhead, `Canopy{i}`, roof, i)
	end
	dressFronts(plan, folder(model, "Fronts"))

	-- Gates, numbered in the order they open (Config.LANE_WAVES).
	local gates = folder(model, "Gates")
	MapKit.gate(gates, "Lane1East", "Z", -2, 10, 76, -1, 4)
	MapKit.gate(gates, "Lane2SouthEast", "X", 50, 62, -68, 1, 56)
	MapKit.gate(gates, "Lane3SouthWest", "X", -62, -50, -68, 1, -56)

	local quarter = CFrame.Angles(0, math.pi / 2, 0)
	local stay = Vector3.new(15.8, 6, 4)
	MapKit.marker(model, "CheckpointEast", Vector3.new(36, 3, 4), stay, { "Checkpoint", "NoBuild" }, quarter)
	MapKit.marker(model, "CheckpointBackStreet", Vector3.new(56, 3, 20), stay, { "Checkpoint", "NoBuild" })
	MapKit.marker(model, "CheckpointSouthEast", Vector3.new(56, 3, -28), stay, { "Checkpoint", "NoBuild" })
	MapKit.marker(model, "CheckpointSouthWest", Vector3.new(-56, 3, -12), stay, { "Checkpoint", "NoBuild" })

	-- The square's stalls: cloth and goods over the plan's counters.
	stall(market, -8, 8, 0, 12, 1)
	stall(market, 16, 8, 24, 12, 2)
	stall(market, -8, -16, 0, -12, 3)
	stall(market, 16, -16, 24, -12, 4)

	-- Lantern strings across the streets, the square and the plaza.
	for k, x in { -30, 0 } do
		lanternString(overhead, Vector3.new(x, 13, 52), Vector3.new(x, 13, 44), 30, k)
	end
	lanternString(overhead, Vector3.new(-16, 15, 12), Vector3.new(32, 15, 12), 36, 1)
	lanternString(overhead, Vector3.new(-16, 15, -8), Vector3.new(32, 15, -8), 36, 2)
	for k, z in { 28, 40, 52, 62 } do
		lanternString(overhead, Vector3.new(-76, 16, z), Vector3.new(-30, 16, z), 36, k)
	end

	-- The plaza: the Core on its dais, players start here, the shop against the north wall.
	box(market, "Dais", -70, 0, 44, -58, 2, 56, TRIM)
	part(model, "Core", Vector3.new(-64, 6, 50), Vector3.new(6, 6, 6), nil, CORE, { "Core" }).CanCollide = false
	MapKit.marker(model, "PlayerSpawn", Vector3.new(-44, 0.5, 44), Vector3.new(8, 1, 8), { "PlayerSpawn" })
	MapKit.marker(model, "ShopStall", Vector3.new(-40, 5.5, 62), Vector3.new(9, 11, 7), { "ShopStall", "NoBuild" })
	MapKit.marker(model, "ShopStallNoBuild", Vector3.new(-40, 5.5, 62), Vector3.new(12, 11, 12), { "NoBuild" })

	-- Night: the town lit by its lanterns (MapService.loadArena).
	model:SetAttribute("LightingClockTime", 20.6)
	model:SetAttribute("LightingBrightness", 1.2)
	model:SetAttribute("LightingAmbient", Color3.fromRGB(70, 66, 84))
	model:SetAttribute("LightingOutdoorAmbient", Color3.fromRGB(96, 100, 132))
	model:SetAttribute("LightingExposureCompensation", 0)
end

function NightMarketMap.build(): Model
	local model = Instance.new("Model")
	model.Name = ID
	build(model)
	model.WorldPivot = Config.ARENA_ORIGIN
	return model
end

NightMarketMap.ID = ID

return NightMarketMap
