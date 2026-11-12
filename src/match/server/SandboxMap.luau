--!strict
-- The Sandbox map (Config.RANGE_MAP, mode "Range"; DESIGN: Test range), built in code when the match server
-- starts so it can grow with the game: each station below is one function, authored with its mouth on the hall
-- (z 0) and its floor running north, then moved to its slot (STATIONS): along the hall's north side as authored,
-- or along its south side turned round, so the hall is half as long (playtest 2026-11-12). The spawn, the Core and a
-- free shop stand in a plaza in the hall's middle with no station mouth beside it, out of every dummy's reach.
-- Floors sit 4 studs apart behind walls, so each station's dummies only reach their own RouteGoal. Lanes 1-8 walk away from the hall (as the TTK tables were
-- measured); every station after them walks toward it (`walkIn`), so its dummies come at the players.
-- Lanes are the EnemySpawn markers, taken by name (Spawn01, Spawn02, ...). A spawn's attributes tell RangeService
-- how to run it: Fill (the enemy kind walking it on arrival), Still (its dummies stand where they spawn), Count
-- (how many at once, Gap studs apart along the lane), Pack (how many walk it together), Reach (its dummies reach its
-- end: the Core stand-in, walked away from the hall) and Sign (where its sign floats, from the spawn).
-- Each station has a TestSpot marker (attributes Station, Icon, Order) facing into it: where the Sandbox menu's
-- Go to and MCP tests put players. Lanes 1-8 and their part names never move: tests/TtkLive.luau places
-- defenses by them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local MapKit = require(script.Parent.MapKit)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

local LANES = 8
local GRID_STEP = 4 -- a grid cell, for laying out the lane pits
local PITCH = 20 -- lane floor (16) + divider (4)
local WIDTH = 16
local LENGTH = 64
local HEIGHT = 16
-- Each lane's pit, the east two cells of its width over MID_PIT's z span, and the wall behind it (BACK_WALL's z
-- span, BACK_HEIGHT tall, a grid on both faces): a grab trap on the wall reaches enemies across the pit. The west
-- two cells stay open to walk.
local MID_PIT = { 24, 32 }
local BACK_WALL = { 32, 36 }
local BACK_HEIGHT = 8
-- The hall: x HALL_WEST..HALL_EAST, z -HALL_DEPTH..0; the plaza over x PLAZA[1]..PLAZA[2].
local HALL_WEST = -16
local HALL_EAST = 396
-- 40 deep (28 before, user 2026-11-12): room all round the Core in the plaza.
local HALL_DEPTH = 40
local PLAZA = { 158, 206 }
-- RangeLanes' default sign offset from a lane's spawn (its SIGN_OFFSET), turned round for a south station.
local SOUTH_SIGN = Vector3.new(0, 22, 6)
-- How high a lane's sign floats over its mouth (RangeLanes puts lanes 1-8's there by default).
local SIGN_HEIGHT = Vector3.new(0, 22, 0)
-- A distance mark: how thick and wide, and how far short of the floor's sides (so its ends never meet a wall).
local MARK_SIZE = Vector2.new(0.05, 0.2)
local MARK_INSET = 0.1
-- Text on the floor and the height ruler, in pixels per stud.
local TEXT_PPS = 40

-- Rotations by which way the part's +Y face points.
local UP = CFrame.identity
local DOWN = CFrame.new(0, 0, 0, 1, 0, 0, 0, -1, 0, 0, 0, -1)
local EAST = CFrame.new(0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0) -- faces +X; size = (length along Z, 2, height)
local WEST = CFrame.new(0, 0, 0, 0, -1, 0, 0, 0, 1, -1, 0, 0) -- faces -X
local SOUTH = CFrame.new(0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0) -- faces -Z; size = (length along X, 2, height)
local FACE_NORTH = CFrame.new(0, 0, 0, 1, 0, 0, 0, 0, -1, 0, 1, 0) -- faces +Z; size = (length along X, 2, height)
-- Markers face north (+Z), into their station.
local NORTH = CFrame.Angles(0, math.pi, 0)

type Look = { color: Color3, material: Enum.Material }
local function look(hex: string, material: Enum.Material): Look
	return { color = Color3.fromHex(hex), material = material }
end
local FLOOR = look("B4AA96", Enum.Material.Concrete)
local WALL = look("9C7A54", Enum.Material.WoodPlanks)
local ROOF_LOOK = look("7A4A32", Enum.Material.WoodPlanks)
local HALL = look("8C8A86", Enum.Material.Cobblestone)
local PIT_LOOK = look("1A141F", Enum.Material.Slate)
local TRIM = look("6E5236", Enum.Material.Wood)
local STONE = look("707076", Enum.Material.Slate)
local MARK = look("F0E6D2", Enum.Material.SmoothPlastic)
local MARKER = look("FF00FF", Enum.Material.Plastic)

local SandboxMap = {}

local model: Model
local spawnCount = 0
local spotCount = 0

local function part(
	name: string,
	position: Vector3,
	size: Vector3,
	rotation: CFrame?,
	style: Look?,
	tags: { string }?,
	className: string?
): BasePart
	local p = Instance.new((className or "Part") :: any) :: BasePart
	p.Name = name
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = CFrame.new(position) * (rotation or UP)
	local s = style or TRIM
	p.Color, p.Material = s.color, s.material
	for _, tag in tags or {} :: { string } do
		p:AddTag(tag)
	end
	p.Parent = model
	return p
end

-- Seen but never touched, hit or walked around (enemies skip non-colliding parts).
local function ghost(p: BasePart): BasePart
	p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = false, false, false, false
	return p
end

local function marker(name: string, position: Vector3, size: Vector3, tags: { string }, rotation: CFrame?): BasePart
	local p = ghost(part(name, position, size, rotation, MARKER, tags))
	p.Transparency = 1
	return p
end

-- A floor grid from (x0, z0) to (x1, z1), its top at y 0.
local function floor(name: string, x0: number, z0: number, x1: number, z1: number, style: Look?): BasePart
	return part(
		name,
		Vector3.new((x0 + x1) / 2, -1, (z0 + z1) / 2),
		Vector3.new(x1 - x0, 2, z1 - z0),
		UP,
		style or FLOOR,
		{
			"GridSurface",
		}
	)
end

-- A plain block from (x0, z0) to (x1, z1) and from `bottom` (default under the floor, -2) up to `top` (default
-- the wall height). Blocks standing on a floor start at 0, so no face lies on the floor's.
local function block(
	name: string,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	top: number?,
	bottom: number?,
	style: Look?
)
	local y0, y1 = bottom or -2, top or HEIGHT
	part(
		name,
		Vector3.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		Vector3.new(x1 - x0, y1 - y0, z1 - z0),
		UP,
		style
	)
end

-- A station's walls round floor x0..x1, z 0..z1: both sides to z1 + 2, the north wall between them.
local function walls(name: string, x0: number, x1: number, z1: number)
	block(`{name}West`, x0 - 2, 0, x0, z1 + 2)
	block(`{name}East`, x1, 0, x1 + 2, z1 + 2)
	block(`{name}North`, x0, z1, x1, z1 + 2)
end

-- A lane: its EnemySpawn at ground point `from` and, if given, its RouteGoal at `to`, with RangeService's
-- attributes on the spawn.
local function lane(from: Vector3, to: Vector3?, attributes: { [string]: any }?)
	spawnCount += 1
	local id = string.format("%02d", spawnCount)
	local spawn = marker(`Spawn{id}`, from + Vector3.new(0, 0.5, 0), Vector3.new(8, 1, 8), { "EnemySpawn" })
	for key, value in attributes or {} :: { [string]: any } do
		spawn:SetAttribute(key, value)
	end
	if to then
		marker(`Goal{id}`, to + Vector3.new(0, 0.5, 0), Vector3.new(8, 1, 4), { "RouteGoal" })
	end
end

-- A lane walked toward the hall: from ground point `far` to `mouth`, its sign over the mouth like lanes 1-8's.
local function walkIn(mouth: Vector3, far: Vector3, attributes: { [string]: any }?)
	local all = table.clone(attributes or {})
	all.Sign = Vector3.new(mouth.X, 0, 0) - Vector3.new(far.X, 0, far.Z) + SIGN_HEIGHT
	lane(far, mouth, all)
end

-- A station's TestSpot at ground point `at`, facing north, with its name and icon (an Icons kind).
local function spot(station: string, icon: string, at: Vector3)
	spotCount += 1
	local p = marker(`Spot{(station:gsub(" ", ""))}`, at + Vector3.new(0, 0.5, 0), Vector3.new(4, 1, 4), {
		RangeRules.SPOT_TAG,
	}, NORTH)
	p:SetAttribute("Station", station)
	p:SetAttribute("Icon", icon)
	p:SetAttribute("Order", spotCount)
end

-- Distance marks across floor x0..x1 every grid cell from z0, and `numbers` (studs from z0) written beside them.
-- Between z `gap`[1] and `gap`[2] they only cross x `gap`[3]..`gap`[4] (the way past a lane's pit).
local function marks(x0: number, x1: number, z0: number, z1: number, numbers: { number }?, gap: { number }?)
	local cell = Config.GRID_CELL_SIZE
	for z = z0 + cell, z1 - cell, cell do
		local from, to = x0, x1
		if gap and z >= gap[1] and z <= gap[2] then
			from, to = gap[3], gap[4]
		end
		local stripe = ghost(
			part(
				"Mark",
				Vector3.new((from + to) / 2, MARK_SIZE.X / 2, z),
				Vector3.new(to - from - 2 * MARK_INSET, MARK_SIZE.X, MARK_SIZE.Y),
				UP,
				MARK
			)
		)
		stripe.Transparency = 0.5
	end
	for _, studs in numbers or {} :: { number } do
		local plate =
			ghost(part(`Distance{studs}`, Vector3.new(x0 + 3, MARK_SIZE.X, z0 + studs), Vector3.new(4, MARK_SIZE.X, 3)))
		-- Its top just over the stripes, so the text never lies on theirs.
		plate.Transparency = 1
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Top
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = TEXT_PPS
		gui.LightInfluence = 0
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Size = UDim2.fromScale(1, 1)
		text.Font = Ui.FONT
		text.TextScaled = true
		text.TextColor3 = Ui.COLOR.Cream
		text.TextStrokeColor3 = Ui.COLOR.Ink
		text.TextStrokeTransparency = 0
		text.Text = tostring(studs)
		text.Parent = gui
		gui.Parent = plate
	end
end

-- A post `height` studs tall at ground point `at`, marked every grid cell with its height on the face toward
-- the hall (-Z).
local function ruler(at: Vector3, height: number)
	local post = part("HeightRuler", at + Vector3.new(0, height / 2, 0), Vector3.new(1, height, 1), UP, TRIM)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = TEXT_PPS
	gui.LightInfluence = 0
	local cell = Config.GRID_CELL_SIZE
	for y = cell, height, cell do
		local share = 1 - y / height
		local tick = Instance.new("Frame")
		tick.BorderSizePixel = 0
		tick.BackgroundColor3 = Ui.COLOR.Cream
		tick.AnchorPoint = Vector2.new(0, 0.5)
		tick.Position = UDim2.fromScale(0, math.max(share, 0.01))
		tick.Size = UDim2.new(1, 0, 0, 4)
		tick.Parent = gui
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.AnchorPoint = Vector2.new(0, 0)
		text.Position = UDim2.new(0, 0, share, 6)
		text.Size = UDim2.new(1, 0, 0, TEXT_PPS * 0.8)
		text.Font = Ui.FONT
		text.TextScaled = true
		text.TextColor3 = Ui.COLOR.Cream
		text.TextStrokeColor3 = Ui.COLOR.Ink
		text.TextStrokeTransparency = 0
		text.Text = tostring(y)
		text.Parent = gui
	end
	gui.Parent = post
end

-- One lane's mid-lane pit over x px0..px1 with the wall behind it, and the floors around them (way past: x0..x1 minus
-- the pit). Lane{n}Floor stays the piece the lane starts on, Lane{n}FloorNorth the one past the pit (tests/TtkLive.luau).
local function lanePit(n: number, x0: number, px0: number, px1: number)
	local z0, z1, wall0, wall1 = MID_PIT[1], MID_PIT[2], BACK_WALL[1], BACK_WALL[2]
	local x1 = x0 + WIDTH
	floor(`Lane{n}Floor`, x0, 0, x1, z0)
	floor(`Lane{n}FloorNorth`, x0, wall1, x1, LENGTH)
	if px0 > x0 then
		floor(`Lane{n}FloorSide`, x0, z0, px0, wall1)
	end
	if px1 < x1 then
		floor(`Lane{n}FloorSide`, px1, z0, x1, wall1)
	end
	local xMid, zMid = (px0 + px1) / 2, (z0 + z1) / 2
	marker(`Lane{n}Pit`, Vector3.new(xMid, -22, zMid), Vector3.new(px1 - px0, 36, z1 - z0), { "TumblePit" })
	block(`Lane{n}PitWest`, px0 - 2, z0, px0, z1, -2, -40, PIT_LOOK)
	block(`Lane{n}PitEast`, px1, z0, px1 + 2, z1, -2, -40, PIT_LOOK)
	if px1 >= x1 and n < LANES then
		-- A pit up against the divider: closes the slit under it (the dividers start at 0, with no floor below).
		block(`Lane{n}PitLip`, px1, z0, px1 + PITCH - WIDTH, z1, 0, -2, PIT_LOOK)
	end
	block(`Lane{n}PitSouth`, px0 - 2, z0 - 2, px1 + 2, z0, -2, -40, PIT_LOOK)
	block(`Lane{n}PitNorth`, px0 - 2, z1, px1 + 2, z1 + 2, -2, -40, PIT_LOOK)
	-- The wall stands on this, in place of floor (it takes no floor traps), with a grid on each face.
	block(`Lane{n}BackBase`, px0, wall0, px1, wall1, 0, -2, FLOOR)
	local y, length = BACK_HEIGHT / 2, px1 - px0
	part(
		`Lane{n}BackSouth`,
		Vector3.new(xMid, y, wall0 + 1),
		Vector3.new(length, 2, BACK_HEIGHT),
		SOUTH,
		WALL,
		{ "GridSurface" }
	)
	part(
		`Lane{n}BackNorth`,
		Vector3.new(xMid, y, wall1 - 1),
		Vector3.new(length, 2, BACK_HEIGHT),
		FACE_NORTH,
		WALL,
		{ "GridSurface" }
	)
end

-- Lanes 1-8: walled lanes with floor, wall and ceiling grids, a roof over the whole lane and a pit mid-lane with
-- a wall behind it.
local LANE_FILL = { "Goblin", "Goblin", "Orc", "Ogre" }
local function trapLanes()
	for i = 0, LANES - 1 do
		local x0 = i * PITCH
		local mid = x0 + WIDTH / 2
		local n = i + 1
		local px0 = x0 + WIDTH - 2 * GRID_STEP
		lanePit(n, x0, px0, x0 + WIDTH)
		part(
			`Lane{n}Roof`,
			Vector3.new(mid, HEIGHT + 1, LENGTH / 2),
			Vector3.new(WIDTH, 2, LENGTH),
			DOWN,
			ROOF_LOOK,
			{ "GridSurface" }
		)
		lane(Vector3.new(mid, 0, 6), Vector3.new(mid, 0, LENGTH - 4), { Fill = LANE_FILL[n] })
		marks(x0, x0 + WIDTH, 0, LENGTH, nil, { MID_PIT[1], BACK_WALL[2], x0, px0 })
		if i < LANES - 1 then
			-- The divider: one grid face toward each lane, its top a 4-stud walkway.
			part(
				`Divider{n}West`,
				Vector3.new(x0 + WIDTH + 1, HEIGHT / 2, LENGTH / 2),
				Vector3.new(LENGTH, 2, HEIGHT),
				WEST,
				WALL,
				{ "GridSurface" }
			)
			part(
				`Divider{n}East`,
				Vector3.new(x0 + WIDTH + 3, HEIGHT / 2, LENGTH / 2),
				Vector3.new(LENGTH, 2, HEIGHT),
				EAST,
				WALL,
				{ "GridSurface" }
			)
		end
	end

	local east = LANES * PITCH - 4 -- lane 8's east edge (156)
	part(
		"WestWall",
		Vector3.new(-1, HEIGHT / 2, LENGTH / 2),
		Vector3.new(LENGTH, 2, HEIGHT),
		EAST,
		WALL,
		{ "GridSurface" }
	)
	-- The far wall: a grid across each lane's end, cell for cell with its floor (one wall across all eight sat
	-- half a cell off, its cells straddling the dividers, so they took no trap), and plain wall between them.
	for i = 0, LANES - 1 do
		local x0 = i * PITCH
		part(
			`Lane{i + 1}End`,
			Vector3.new(x0 + WIDTH / 2, HEIGHT / 2, LENGTH + 1),
			Vector3.new(WIDTH, 2, HEIGHT),
			SOUTH,
			WALL,
			{ "GridSurface" }
		)
		local x1 = if i < LANES - 1 then x0 + PITCH else x0 + WIDTH + 2
		block(`NorthWall{i + 1}`, x0 + WIDTH, LENGTH, x1, LENGTH + 2, HEIGHT, 0, WALL)
	end
	block("NorthWall0", -2, LENGTH, 0, LENGTH + 2, HEIGHT, 0, WALL)
	part(
		"EastWall",
		Vector3.new(east + 1, HEIGHT / 2, LENGTH / 2),
		Vector3.new(LENGTH, 2, HEIGHT),
		WEST,
		WALL,
		{ "GridSurface" }
	)
	spot("Trap lanes", "Trap", Vector3.new(east / 2, 0, -8))
end

-- Lane 9 and on, x 160..192: the weapon range, an open floor with plain walls (no grid) so it stays a firing
-- range. A dummy walks its east side; still dummies stand on its west side 10, 20, 40 and 60 studs from the
-- mouth (lanes 10-13), with their distances on the floor.
local STILL_DISTANCES = { 10, 20, 40, 60 }
local function weaponRange()
	local x0, x1, length = 160, 192, 72
	floor("GalleryFloor", x0, 0, x1, length)
	walls("Gallery", x0, x1, length)
	walkIn(Vector3.new(176, 0, 6), Vector3.new(176, 0, 52), { Fill = "Orc" })
	for _, studs in STILL_DISTANCES do
		lane(Vector3.new(166, 0, studs), nil, { Fill = "Goblin", Still = true, Sign = Vector3.new(0, 9, 0) })
	end
	marks(x0, x1, 0, length, STILL_DISTANCES)
	spot("Weapon range", "Range", Vector3.new(168, 0, -4))
end

-- x 196..220: a crowd of still dummies packed close, for area, cleave and pierce.
local function crowdPen()
	local x0, x1, length = 196, 220, 32
	floor("CrowdFloor", x0, 0, x1, length)
	walls("Crowd", x0, x1, length)
	lane(Vector3.new(208, 0, 8), Vector3.new(208, 0, 28), { Fill = "Goblin", Still = true, Count = 8, Gap = 2 })
	spot("Crowd", "Area", Vector3.new(208, 0, -6))
end

-- x 224..272: an open floor with a slam wall to the west, a Tumble Pit trench to the east, a ramp for players
-- in the north-west corner; its dummy walks the middle, 16 studs from both.
local function knockYard()
	local x0, x1, length = 224, 272, 48
	local pit = { 256, 268, 12, 36 } -- x0, x1, z0, z1
	floor("KnockFloor", x0, 0, pit[1], length)
	floor("KnockFloorSouth", pit[1], 0, x1, pit[3])
	floor("KnockFloorNorth", pit[1], pit[4], x1, length)
	floor("KnockLedge", pit[2], pit[3], x1, pit[4])
	walls("Knock", x0, x1, length)
	local pitMid, pitLength = (pit[3] + pit[4]) / 2, pit[4] - pit[3]
	marker("KnockPit", Vector3.new((pit[1] + pit[2]) / 2, -22, pitMid), Vector3.new(pit[2] - pit[1], 36, pitLength), {
		"TumblePit",
	})
	block("KnockPitWest", pit[1] - 2, pit[3], pit[1], pit[4], -2, -40, PIT_LOOK)
	block("KnockPitEast", pit[2], pit[3], pit[2] + 2, pit[4], -2, -40, PIT_LOOK)
	block("KnockPitSouth", pit[1] - 2, pit[3] - 2, pit[2] + 2, pit[3], -2, -40, PIT_LOOK)
	block("KnockPitNorth", pit[1] - 2, pit[4], pit[2] + 2, pit[4] + 2, -2, -40, PIT_LOOK)
	part("KnockRamp", Vector3.new(228, 3, 42), Vector3.new(8, 6, 12), UP, TRIM, nil, "WedgePart")
	walkIn(Vector3.new(240, 0, 6), Vector3.new(240, 0, 44), { Fill = "Orc" })
	marks(x0, pit[1], 0, length)
	spot("Knock yard", "Knockback", Vector3.new(240, 0, -6))
end

-- x 276..308: platforms 8, 16 and 32 studs up on the west side, each climbed by a truss, and a height ruler;
-- its dummy walks the east side.
local function heightTower()
	local x0, x1, length = 276, 308, 48
	floor("TowerFloor", x0, 0, x1, length)
	walls("Tower", x0, x1, length)
	for at, height in { 8, 16, 32 } do
		local z = at * 12 - 4 -- platforms from z 8, 20 and 32
		part(`Platform{height}`, Vector3.new(280, height - 0.5, z + 4), Vector3.new(8, 1, 8), UP, STONE)
		part(
			`Truss{height}`,
			Vector3.new(280, height / 2, z - 1),
			Vector3.new(2, height, 2),
			UP,
			TRIM,
			nil,
			"TrussPart"
		)
	end
	ruler(Vector3.new(277, 0, 2), 32)
	walkIn(Vector3.new(298, 0, 6), Vector3.new(298, 0, 44), { Fill = "Goblin" })
	spot("Tower", "Airborne", Vector3.new(292, 0, -6))
	spot("Tower top", "Airborne", Vector3.new(280, 32, 36))
end

-- x 312..352: an open floor with two pillars for cover, its dummy (an archer) shooting whoever stands in it.
local function duel()
	local x0, x1, length = 312, 352, 40
	floor("DuelFloor", x0, 0, x1, length)
	walls("Duel", x0, x1, length)
	block("DuelCoverWest", 318, 18, 322, 22, 8, 0, STONE)
	block("DuelCoverEast", 342, 18, 346, 22, 8, 0, STONE)
	-- Pillars take traps (MapKit.gridFaces): these show it in the Sandbox.
	MapKit.gridFaces(model, "DuelCoverWestGrid", 318, 18, 322, 22, 0, 8)
	MapKit.gridFaces(model, "DuelCoverEastGrid", 342, 18, 346, 22, 0, 8)
	walkIn(Vector3.new(332, 0, 6), Vector3.new(332, 0, 36), { Fill = "GoblinArcher" })
	spot("Duel", "Hurt", Vector3.new(332, 0, -6))
end

-- x 356..420: a wide floor for bosses, empty until one is sent.
local function bossPad()
	local x0, x1, length = 356, 420, 64
	floor("BossFloor", x0, 0, x1, length)
	walls("Boss", x0, x1, length)
	walkIn(Vector3.new(388, 0, 6), Vector3.new(388, 0, 60))
	spot("Boss pad", "Boss", Vector3.new(388, 0, -6))
end

-- x 424..456: a wide floor grid for building mazes the dummy walks round.
local function mazeLane()
	local x0, x1, length = 424, 456, 64
	floor("MazeFloor", x0, 0, x1, length)
	walls("Maze", x0, x1, length)
	walkIn(Vector3.new(440, 0, 4), Vector3.new(440, 0, 60), { Fill = "Goblin" })
	spot("Maze", "Barricade", Vector3.new(440, 0, -6))
end

-- x 460..520: the worst-case lanes. One cell wide; 12 wide stepping in to 8 and 4; and one turning a corner.
local function tightLanes()
	floor("NarrowFloor", 460, 0, 464, LENGTH)
	walls("Narrow", 460, 464, LENGTH)
	walkIn(Vector3.new(462, 0, 4), Vector3.new(462, 0, 60), { Fill = "Ogre" })

	floor("SteppedFloor", 468, 0, 480, LENGTH)
	walls("Stepped", 468, 480, LENGTH)
	block("StepEight", 476, 20, 480, 40, HEIGHT, 0)
	block("StepFour", 472, 40, 480, LENGTH, HEIGHT, 0)
	walkIn(Vector3.new(474, 0, 4), Vector3.new(470, 0, 60), { Fill = "Orc" })

	floor("CornerFloorSouth", 484, 0, 496, 36)
	floor("CornerFloorEast", 484, 36, 520, 48)
	block("CornerWest", 482, 0, 484, 48)
	block("CornerNorth", 482, 48, 522, 50)
	block("CornerInner", 496, 0, 498, 34)
	block("CornerSouth", 496, 34, 522, 36)
	block("CornerEnd", 520, 36, 522, 48)
	walkIn(Vector3.new(490, 0, 4), Vector3.new(516, 0, 42), { Fill = "Goblin" })
	-- Across the open mouth east of the corner lane's.
	block("TightRail", 498, 0, 522, 2, 4, 0)
	spot("Tight lanes", "Place", Vector3.new(474, 0, -6))
end

-- x 528..544: a pack of dummies walking together (Pack), for splash, pulls and knocks.
local function packLane()
	local x0, x1 = 528, 544
	floor("PackFloor", x0, 0, x1, LENGTH)
	walls("Pack", x0, x1, LENGTH)
	walkIn(Vector3.new(536, 0, 4), Vector3.new(536, 0, 60), { Fill = "Goblin", Pack = 6 })
	marks(x0, x1, 0, LENGTH)
	spot("Pack lane", "Wave", Vector3.new(536, 0, -6))
end

-- x 548..564: a checkpoint gate across the lane (CheckpointService): the pack stops at it and hits it; it stands again
-- Config.RANGE_GATE_BACK after it breaks (RangeService).
local function gateLane()
	local x0, x1 = 548, 564
	floor("GateFloor", x0, 0, x1, LENGTH)
	walls("Gate", x0, x1, LENGTH)
	marker("GateCheckpoint", Vector3.new(556, 3, 26), Vector3.new(15.8, 6, 4), { "Checkpoint", "NoBuild" })
	walkIn(Vector3.new(556, 0, 4), Vector3.new(556, 0, 60), { Fill = "Goblin", Pack = 3 })
	spot("Checkpoint", "Stop", Vector3.new(556, 0, -6))
end

-- x 568..584: walked away from the hall to a Core stand-in, which its dummies reach (Reach: they leak, and the
-- lane's sign counts them and the Core damage they bring; the stand-in is only a look, enemies walk through it).
local function coreLane()
	local x0, x1 = 568, 584
	floor("CoreLaneFloor", x0, 0, x1, LENGTH)
	walls("CoreLane", x0, x1, LENGTH)
	lane(Vector3.new(576, 0, 6), Vector3.new(576, 0, LENGTH - 4), { Fill = "Goblin", Pack = 3, Reach = true })
	ghost(part("CoreStandInBase", Vector3.new(576, 1, 58), Vector3.new(8, 2, 8), UP, STONE))
	ghost(part("CoreStandIn", Vector3.new(576, 5, 58), Vector3.new(5, 5, 5), UP, look("5AD7FF", Enum.Material.Neon)))
	marks(x0, x1, 0, LENGTH)
	spot("Core", "Core", Vector3.new(576, 0, -6))
end

-- x 588..604: flyers over a floor grid, with grids on both side walls: floor traps miss them until a hit grounds one.
local function flyerLane()
	local x0, x1 = 588, 604
	floor("FlyerFloor", x0, 0, x1, LENGTH)
	part(
		"FlyerWallWest",
		Vector3.new(x0 - 1, HEIGHT / 2, LENGTH / 2),
		Vector3.new(LENGTH, 2, HEIGHT),
		EAST,
		WALL,
		{ "GridSurface" }
	)
	part(
		"FlyerWallEast",
		Vector3.new(x1 + 1, HEIGHT / 2, LENGTH / 2),
		Vector3.new(LENGTH, 2, HEIGHT),
		WEST,
		WALL,
		{ "GridSurface" }
	)
	block("FlyerNorth", x0 - 2, LENGTH, x1 + 2, LENGTH + 2)
	walkIn(Vector3.new(596, 0, 4), Vector3.new(596, 0, 60), { Fill = "GliderGoblin", Pack = 3 })
	marks(x0, x1, 0, LENGTH)
	spot("Flyers", "Flying", Vector3.new(596, 0, -6))
end

-- x 608..644: two ways round a wall in the middle, walked by a pack: a Barricade on one sends it round the other.
local function forkLane()
	local x0, x1 = 608, 644
	floor("ForkFloor", x0, 0, x1, LENGTH)
	walls("Fork", x0, x1, LENGTH)
	block("ForkMiddle", 624, 16, 628, 48, HEIGHT, 0)
	walkIn(Vector3.new(626, 0, 4), Vector3.new(626, 0, 60), { Fill = "Goblin", Pack = 6 })
	spot("Fork", "Map", Vector3.new(626, 0, -6))
end

-- Where each station goes: its authored x span (walls included), its side of the hall and the x its span starts at
-- there. The plaza is kept clear of mouths; the archer's duel and the boss pad sit at the far ends.
type Slot = { build: () -> (), from: number, to: number, side: "North" | "South", at: number }
local STATIONS: { Slot } = {
	{ build = weaponRange, from = 158, to = 194, side = "North", at = 206 },
	{ build = crowdPen, from = 194, to = 222, side = "North", at = 242 },
	{ build = knockYard, from = 222, to = 274, side = "North", at = 270 },
	{ build = heightTower, from = 274, to = 310, side = "North", at = 322 },
	{ build = duel, from = 310, to = 354, side = "South", at = 350 },
	{ build = bossPad, from = 354, to = 422, side = "South", at = 14 },
	{ build = mazeLane, from = 422, to = 458, side = "South", at = 82 },
	{ build = tightLanes, from = 458, to = 522, side = "South", at = 246 },
	{ build = packLane, from = 526, to = 546, side = "South", at = 138 },
	{ build = gateLane, from = 546, to = 566, side = "South", at = 118 },
	{ build = coreLane, from = 566, to = 586, side = "South", at = 206 },
	{ build = flyerLane, from = 586, to = 606, side = "South", at = 226 },
	{ build = forkLane, from = 606, to = 646, side = "South", at = 310 },
}

-- Builds `slot`'s station in a Model of its own and moves it there: a south one turned round, so its mouth is on
-- the hall's south side, its signs' offsets turned with it. Returns the hall span it covers.
local function placeStation(slot: Slot, name: string): { number }
	local main = model
	local station = Instance.new("Model")
	station.Name = name
	model = station
	slot.build()
	model = main
	local width = slot.to - slot.from
	local move = if slot.side == "North"
		then CFrame.new(slot.at - slot.from, 0, 0)
		else CFrame.new(slot.at + slot.to, 0, -HALL_DEPTH) * CFrame.Angles(0, math.pi, 0)
	station.WorldPivot = CFrame.identity
	station:PivotTo(move)
	if slot.side == "South" then
		for _, spawn in station:GetDescendants() do
			if spawn:HasTag("EnemySpawn") then
				local sign = spawn:GetAttribute("Sign")
				spawn:SetAttribute(
					"Sign",
					if typeof(sign) == "Vector3" then move:VectorToWorldSpace(sign) else SOUTH_SIGN
				)
			end
		end
	end
	station.WorldPivot = CFrame.identity
	station.Parent = main
	return { slot.at, slot.at + width }
end

-- A wall along a hall side (z0..z1) over every x stretch of the hall that `covered` (station spans) leaves open.
local function hallWall(name: string, covered: { { number } }, from: number, z0: number, z1: number, height: number)
	table.sort(covered, function(a, b)
		return a[1] < b[1]
	end)
	local x = from
	local function wall(to: number)
		if to > x then
			block(name, x, z0, to, z1, height, 0, TRIM)
		end
	end
	for _, span in covered do
		wall(span[1])
		x = math.max(x, span[2])
	end
	wall(HALL_EAST)
end

-- The hall, with the balcony over the lane mouths, its walls between the stations and, in the plaza, the Core,
-- the player spawn and the shop.
local function hall(north: { { number } }, south: { { number } })
	local length, middle = HALL_EAST - HALL_WEST, (HALL_WEST + HALL_EAST) / 2
	part("HallFloor", Vector3.new(middle, -1, -HALL_DEPTH / 2), Vector3.new(length, 2, HALL_DEPTH), UP, HALL)
	part("HallWest", Vector3.new(HALL_WEST - 1, 8, -HALL_DEPTH / 2), Vector3.new(2, 16, HALL_DEPTH), UP, TRIM)
	part("HallEast", Vector3.new(HALL_EAST + 1, 8, -HALL_DEPTH / 2), Vector3.new(2, 16, HALL_DEPTH), UP, TRIM)
	-- West of lane 1: a rail under the balcony.
	part("RailWest", Vector3.new(-9, 2, 1), Vector3.new(14, 4, 2), UP, TRIM)
	hallWall("HallNorth", north, -2, 0, 2, HEIGHT)
	hallWall("HallSouth", south, HALL_WEST, -HALL_DEPTH - 2, -HALL_DEPTH, HEIGHT)
	-- Balcony over lanes 1-8's mouths at wall-top height, and the ramp up to it.
	part("Balcony", Vector3.new(71, HEIGHT - 1, -2), Vector3.new(174, 2, 4), UP, TRIM)
	part("Ramp", Vector3.new(-12, HEIGHT / 2, -16), Vector3.new(8, HEIGHT, 24), UP, TRIM, nil, "WedgePart")

	local plaza = (PLAZA[1] + PLAZA[2]) / 2
	marker("PlayerSpawn", Vector3.new(plaza - 12, 0.5, -HALL_DEPTH / 2), Vector3.new(8, 1, 8), { "PlayerSpawn" })
	part("CorePedestal", Vector3.new(plaza + 12, 1, -HALL_DEPTH / 2), Vector3.new(10, 2, 10), UP, STONE)
	part(
		"Core",
		Vector3.new(plaza + 12, 5, -HALL_DEPTH / 2),
		Vector3.new(6, 6, 6),
		UP,
		look("5AD7FF", Enum.Material.Neon),
		{ "Core" }
	)
	-- The shop against the plaza's north wall, its front (-Z) toward the hall: every good free (ShopService).
	marker("ShopStall", Vector3.new(plaza, 5.5, -4.5), Vector3.new(9, 11, 7), { "ShopStall", "NoBuild" })
end

-- Builds the map as a Model named Config.RANGE_MAP, authored at the origin.
function SandboxMap.build(): Model
	model = Instance.new("Model")
	model.Name = Config.RANGE_MAP
	spawnCount, spotCount = 0, 0
	-- Stations in lane order: their spawns are numbered as they are made. Lanes 1-8 stay where they were built
	-- (tests/TtkLive.luau finds their parts by name and place).
	trapLanes()
	local north: { { number } } = { { -2, PLAZA[1] } }
	local south: { { number } } = {}
	for i, slot in STATIONS do
		local span = placeStation(slot, `Station{i}`)
		table.insert(if slot.side == "North" then north else south, span)
	end
	hall(north, south)
	model.WorldPivot = CFrame.identity
	return model
end

return SandboxMap
