--!strict
-- The Practice Yard map (Config.PRACTICE_MAP, mode "Practice"; DESIGN: Practice Yard), built in code when the match
-- server starts. An underground room shaped like a gear (user 2026-11-13): a square hub, open and lit, holding the
-- weapon dummies, with its teeth on three sides being trap lanes, two side by side, and the stairs up to the lobby on
-- the fourth (south). From the hub every lane is in view.
-- Each side is authored in its own frame (`SIDES`): local +Z points out of the hub, the lane mouths on the hub's edge
-- at local z HUB, a lane's floor running out to HUB + LANE_LENGTH. Frames turn by whole quarter turns, so every
-- grid stays on the world's axes (the walk grid's).
-- A lane (EnemySpawn Spawn01..06, filled with Config.PRACTICE's first kind in its pack, walking toward the hub to its
-- RouteGoal by the mouth) is 80 long (user 2026-11-13) with floor, wall and ceiling grids, its whole width a path,
-- its pit in a recess of its outer wall (open to the ceiling, PIT along it, a wall grid across it for grab traps and a
-- ceiling grid over it), and a PracticeLane marker (attribute Lane) filling it and the recess: the box its owner builds in (PracticeService, PracticeRules). A
-- PracticeReset post by each mouth opens the lane menu (PracticeMenu). The
-- hub's floor is a grid only so walk cells reach the alcoves; a NoBuild box covers it. The weapon dummies (user
-- 2026-11-13) stand in two alcoves in the south wall either side of the stairs (Still lanes 7 and 8, their boards
-- on the wall over each), each with a PracticeDummyButton post in front (attributes Lane, Kind: its first enemy) that
-- cycles its enemy
-- (PracticeService). The PracticeExit pad at the top of the stairs sends a player back to the lobby. The Core sits out of
-- sight under the floor (every map needs one; nothing walks to it).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Ui = require(ReplicatedStorage.Shared.Ui)

local HUB = 32 -- the hub's half width: its floor spans -HUB..HUB both ways
local HUB_HEIGHT = 24
local LANE_WIDTH = 16
local LANE_LENGTH = 80
local LANE_HEIGHT = 16
local WALL = 2
-- A side's two lanes, across its frame: x LANES[i][1]..LANES[i][2]; the divider (4 thick) between them.
local LANE_SPANS = { { -18, -2 }, { 2, 18 } }
-- Each lane's pit, in a recess of its outer wall PIT studs along from the mouth, RECESS_DEEP across from the lane's
-- edge (through the wall), open up to the ceiling.
local PIT = { 24, 56 }
local PIT_DEPTH = 40
local RECESS_DEEP = 8
-- The exit stairs: 16 wide, STEPS steps of 1 up and 2 along, then a landing up to the end wall.
local STAIR_HALF = 8
local STEPS = 12
local STAIR_START = HUB + 2
local SPOKE_END = HUB + LANE_LENGTH
local STAIR_END = HUB + 40
local LIGHT_RANGE = 36
-- The weapon dummies' alcoves in the south wall: centred ALCOVE_X either side of the stairs, ALCOVE_HALF wide each
-- way, ALCOVE_DEEP behind the wall, ALCOVE_HEIGHT tall; their first enemies.
local ALCOVE_X = 21
local ALCOVE_HALF = 6
local ALCOVE_DEEP = 10
local ALCOVE_HEIGHT = 12
local ALCOVE_FILL = { "Goblin", "Ogre" }
-- The boss dummy's board hangs this high over the gear's middle; its button post stands BOSS_POST south of it.
local BOSS_SIGN_Y = 19
local BOSS_POST = 12

-- Rotations by which way the part's +Y face points, in a side's frame.
local DOWN = CFrame.new(0, 0, 0, 1, 0, 0, 0, -1, 0, 0, 0, -1)
local EAST = CFrame.new(0, 0, 0, 0, 1, 0, 0, 0, 1, 1, 0, 0) -- faces +X; size = (length along Z, 2, height)
local WEST = CFrame.new(0, 0, 0, 0, -1, 0, 0, 0, 1, -1, 0, 0) -- faces -X
local SOUTH = CFrame.new(0, 0, 0, 1, 0, 0, 0, 0, 1, 0, -1, 0) -- faces -Z; size = (length along X, 2, height)

-- Each side's frame: local +Z out of the hub. West, north and east hold lanes 1-2, 3-4 and 5-6; south the stairs.
local function frame(out: Vector3, across: Vector3): CFrame
	return CFrame.fromMatrix(Vector3.zero, across, Vector3.yAxis, out)
end
local SIDES = {
	West = frame(-Vector3.xAxis, Vector3.zAxis),
	North = CFrame.identity,
	East = frame(Vector3.xAxis, -Vector3.zAxis),
	South = frame(-Vector3.zAxis, -Vector3.xAxis),
}

type Look = { color: Color3, material: Enum.Material }
local function look(hex: string, material: Enum.Material): Look
	return { color = Color3.fromHex(hex), material = material }
end
local HUB_FLOOR = look("8C8A86", Enum.Material.Cobblestone)
local LANE_FLOOR = look("B4AA96", Enum.Material.Concrete)
local LANE_WALL = look("9C7A54", Enum.Material.WoodPlanks)
local ROOF = look("7A4A32", Enum.Material.WoodPlanks)
local STONE = look("6A6560", Enum.Material.Slate)
local TRIM = look("6E5236", Enum.Material.Wood)
local PIT_LOOK = look("1A141F", Enum.Material.Slate)
local BRASS = look("8A6A34", Enum.Material.Metal)
local EXIT = look("5AE07A", Enum.Material.Neon)
local RESET = look("E0A040", Enum.Material.Neon)
-- The weapon dummies' buttons, apart from the lanes' posts.
local DUMMY_BUTTON = look("5AB4FF", Enum.Material.Neon)
local LAMP = look("FFE0A0", Enum.Material.Neon)
local MARKER = look("FF00FF", Enum.Material.Plastic)

local PracticeMap = {}

local model: Model
local spawnCount = 0

local function part(
	name: string,
	cframe: CFrame,
	size: Vector3,
	style: Look,
	tags: { string }?,
	className: string?
): BasePart
	local p = Instance.new((className or "Part") :: any) :: BasePart
	p.Name = name
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cframe
	p.Color, p.Material = style.color, style.material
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

local function marker(name: string, cframe: CFrame, size: Vector3, tags: { string }): BasePart
	local p = ghost(part(name, cframe, size, MARKER, tags))
	p.Transparency = 1
	return p
end

-- A box in side frame `f` from (x0, y0, z0) to (x1, y1, z1).
local function block(
	f: CFrame,
	name: string,
	x0: number,
	x1: number,
	y0: number,
	y1: number,
	z0: number,
	z1: number,
	style: Look,
	tags: { string }?
): BasePart
	return part(
		name,
		f * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
		Vector3.new(x1 - x0, y1 - y0, z1 - z0),
		style,
		tags
	)
end

-- A part in side frame `f` at `center`, turned `rotation` (which way its +Y face points).
local function faced(
	f: CFrame,
	name: string,
	center: Vector3,
	size: Vector3,
	rotation: CFrame,
	style: Look,
	tags: { string }?
): BasePart
	return part(name, f * CFrame.new(center) * rotation, size, style, tags)
end

-- A light with nothing seen: a lit room without lamp parts in the way of ceiling traps.
local function light(name: string, position: Vector3, range: number, brightness: number)
	local p = ghost(part(name, CFrame.new(position), Vector3.one, MARKER))
	p.Transparency = 1
	local glow = Instance.new("PointLight")
	glow.Range = range
	glow.Brightness = brightness
	glow.Color = LAMP.color
	glow.Shadows = false
	glow.Parent = p
end

-- A wooden board facing `cframe`'s look way, `text` on its front.
local function sign(name: string, cframe: CFrame, size: Vector2, text: string, color: Color3)
	local board = part(name, cframe, Vector3.new(size.X, size.Y, 0.4), TRIM)
	board.CanCollide, board.CanQuery, board.CanTouch = false, false, false
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Ui.FONT
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeColor3 = Ui.COLOR.Ink
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = gui
	gui.Parent = board
end

-- One trap lane in side frame `f`, across x0..x1 (its outer wall on the `outer` side, -1 or 1), number `n`.
local function lane(f: CFrame, n: number, x0: number, x1: number, outer: number)
	local mid = (x0 + x1) / 2
	local z0, z1 = HUB, SPOKE_END
	local pz0, pz1 = HUB + PIT[1], HUB + PIT[2]
	block(f, `Lane{n}Floor`, x0, x1, -2, 0, z0, z1, LANE_FLOOR, { "GridSurface" })
	-- The recess beyond the lane's outer edge (user 2026-11-13: open up to the ceiling, PIT along): the pit from the
	-- edge out RECESS_DEEP (through the outer wall's line), its far wall a grid facing the lane (grab traps reach
	-- across the pit from it), its ends (beside the wall's line above the floor, under it below), a ceiling grid over
	-- it, caps over its walls, and the pit's inner wall under the floor's edge. Spans are ordered either side (`span`).
	local edge = if outer < 0 then x0 else x1
	local far = edge + outer * RECESS_DEEP
	local line = edge + outer * WALL -- the outer wall's far face
	local function span(a: number, b: number): (number, number)
		return math.min(a, b), math.max(a, b)
	end
	local pa, pb = span(edge, far)
	local ba, bb = span(far, far + outer * WALL)
	local ea, eb = span(line, far + outer * WALL)
	local ua, ub = span(edge, line)
	local ia, ib = span(edge, edge - outer * WALL)
	block(f, `Lane{n}PitBackUnder`, ba, bb, -PIT_DEPTH, 0, pz0, pz1, PIT_LOOK)
	faced(
		f,
		`Lane{n}PitWall`,
		Vector3.new((ba + bb) / 2, LANE_HEIGHT / 2, (pz0 + pz1) / 2),
		Vector3.new(pz1 - pz0, 2, LANE_HEIGHT),
		if outer < 0 then EAST else WEST,
		LANE_WALL,
		{ "GridSurface" }
	)
	block(f, `Lane{n}PitWallCap`, ba, bb, LANE_HEIGHT, LANE_HEIGHT + 2, pz0, pz1, ROOF)
	block(f, `Lane{n}PitInner`, ia, ib, -PIT_DEPTH, -2, pz0, pz1, PIT_LOOK)
	for _, z in { pz0 - WALL, pz1 } do
		block(f, `Lane{n}PitEnd`, ea, eb, -PIT_DEPTH, LANE_HEIGHT, z, z + WALL, PIT_LOOK)
		block(f, `Lane{n}PitEndUnder`, ua, ub, -PIT_DEPTH, 0, z, z + WALL, PIT_LOOK)
		block(f, `Lane{n}PitEndCap`, ea, eb, LANE_HEIGHT, LANE_HEIGHT + 2, z, z + WALL, ROOF)
	end
	faced(
		f,
		`Lane{n}PitRoof`,
		Vector3.new((pa + pb) / 2, LANE_HEIGHT + 1, (pz0 + pz1) / 2),
		Vector3.new(pb - pa, 2, pz1 - pz0),
		DOWN,
		ROOF,
		{ "GridSurface" }
	)
	marker(
		`Lane{n}Pit`,
		f * CFrame.new((pa + pb) / 2, -22, (pz0 + pz1) / 2),
		Vector3.new(pb - pa, 36, pz1 - pz0),
		{ "TumblePit" }
	)
	-- The far wall's grid, cell for cell with the floor, and the ceiling's.
	faced(
		f,
		`Lane{n}End`,
		Vector3.new(mid, LANE_HEIGHT / 2, z1 + 1),
		Vector3.new(LANE_WIDTH, 2, LANE_HEIGHT),
		SOUTH,
		LANE_WALL,
		{ "GridSurface" }
	)
	block(f, `Lane{n}RoofEnd`, x0, x1, LANE_HEIGHT, LANE_HEIGHT + 2, z1, z1 + 2, ROOF)
	faced(
		f,
		`Lane{n}Roof`,
		Vector3.new(mid, LANE_HEIGHT + 1, (z0 + z1) / 2),
		Vector3.new(LANE_WIDTH, 2, z1 - z0),
		DOWN,
		ROOF,
		{ "GridSurface" }
	)
	-- Dummies walk in from the far end to its mouth (what and how many: the lane menu, PracticeService).
	spawnCount += 1
	local id = string.format("%02d", spawnCount)
	local spawn = marker(`Spawn{id}`, f * CFrame.new(mid, 0.5, z1 - 4), Vector3.new(8, 1, 8), { "EnemySpawn" })
	spawn:SetAttribute("Fill", Config.PRACTICE.kinds[1])
	spawn:SetAttribute("Pack", Config.PRACTICE.pack)
	-- Its readout board (RangeLanes, 0.4 thick, 5.5 tall) on the hub wall over the mouth, 0.1 off it.
	spawn:SetAttribute("Sign", f:VectorToWorldSpace(Vector3.new(0, 21, HUB - 0.3 - (z1 - 4))))
	marker(`Goal{id}`, f * CFrame.new(mid, 0.5, z0 + 3), Vector3.new(8, 1, 4), { "RouteGoal" })
	-- The box its owner builds in: the floor up to the ceiling, wall to wall, out to the pit's far wall.
	local bx0, bx1 = math.min(x0, far), math.max(x1, far)
	local box = marker(
		`PracticeLane{n}`,
		f * CFrame.new((bx0 + bx1) / 2, LANE_HEIGHT / 2, (z0 + z1 + 2) / 2),
		Vector3.new(bx1 - bx0, LANE_HEIGHT, z1 + 2 - z0),
		{ "PracticeLane" }
	)
	box:SetAttribute("Lane", n)
	-- Its reset post in the hub, against the hub wall beside the pair (PracticeService puts the prompt on it).
	local postX = (x0 + x1) / 2 + outer * 14
	local post = block(f, `Lane{n}ResetPost`, postX - 0.6, postX + 0.6, 0, 3, HUB - 3.2, HUB - 2, TRIM)
	local button = block(f, `Lane{n}Reset`, postX - 0.9, postX + 0.9, 3, 3.6, HUB - 3.5, HUB - 1.7, RESET, {
		"PracticeReset",
	})
	button:SetAttribute("Lane", n)
	post.CanQuery = false
	for _, share in { 0.25, 0.75 } do
		light(`Lane{n}Light`, (f * CFrame.new(mid, LANE_HEIGHT - 3, z0 + share * (z1 - z0))).Position, 30, 1.4)
	end
end

-- A side's two lanes (numbers `first` and `first` + 1), their walls and roof, and the hub wall either side.
local function laneSide(f: CFrame, first: number)
	for i, span in LANE_SPANS do
		lane(f, first + i - 1, span[1], span[2], if i == 1 then -1 else 1)
	end
	local z0, z1 = HUB, SPOKE_END
	local length = z1 - z0
	-- Outer walls, a grid on the lane side either side of the pit's recess (open to the ceiling), and the divider.
	local pz0, pz1 = HUB + PIT[1], HUB + PIT[2]
	for i, x in { -19, 19 } do
		local turn = if i == 1 then EAST else WEST
		local n = first + i - 1
		for k, piece in { { z0, pz0 }, { pz1, z1 } } do
			faced(
				f,
				`Wall{n}Outer{k}`,
				Vector3.new(x, LANE_HEIGHT / 2, (piece[1] + piece[2]) / 2),
				Vector3.new(piece[2] - piece[1], 2, LANE_HEIGHT),
				turn,
				LANE_WALL,
				{ "GridSurface" }
			)
		end
	end
	faced(
		f,
		`Divider{first}West`,
		Vector3.new(-1, LANE_HEIGHT / 2, (z0 + z1) / 2),
		Vector3.new(length, 2, LANE_HEIGHT),
		WEST,
		LANE_WALL,
		{ "GridSurface" }
	)
	faced(
		f,
		`Divider{first}East`,
		Vector3.new(1, LANE_HEIGHT / 2, (z0 + z1) / 2),
		Vector3.new(length, 2, LANE_HEIGHT),
		EAST,
		LANE_WALL,
		{ "GridSurface" }
	)
	-- The end wall's corners and the stub behind the divider, then the roof over the walls' tops.
	block(f, `EndWall{first}`, -20, -18, 0, LANE_HEIGHT, z1, z1 + 2, LANE_WALL)
	block(f, `EndWall{first}Middle`, -2, 2, 0, LANE_HEIGHT, z1, z1 + 2, LANE_WALL)
	block(f, `EndWall{first + 1}`, 18, 20, 0, LANE_HEIGHT, z1, z1 + 2, LANE_WALL)
	block(f, `RoofBeam{first}`, -2, 2, LANE_HEIGHT, LANE_HEIGHT + 2, z0, z1 + 2, ROOF)
	-- Over the outer walls, either side of the pit's ceiling.
	for _, x in { -20, 18 } do
		block(f, `RoofBeam{first}`, x, x + 2, LANE_HEIGHT, LANE_HEIGHT + 2, z0, pz0, ROOF)
		block(f, `RoofBeam{first}`, x, x + 2, LANE_HEIGHT, LANE_HEIGHT + 2, pz1, z1 + 2, ROOF)
	end
	-- The hub wall either side of the pair, and over the mouths up to the hub ceiling.
	block(f, `HubWall{first}Left`, -HUB, -20, 0, HUB_HEIGHT, HUB, HUB + WALL, STONE)
	block(f, `HubWall{first}Right`, 20, HUB, 0, HUB_HEIGHT, HUB, HUB + WALL, STONE)
	block(f, `HubWall{first}Over`, -20, 20, LANE_HEIGHT + 2, HUB_HEIGHT, HUB, HUB + WALL, STONE)
end

-- The south side: stairs up to a landing with the exit pad, under its own ceiling.
local function exitSide(f: CFrame)
	local z1 = STAIR_END
	-- The hub wall either side of the stairs, round each dummy alcove's opening.
	local a0, a1 = ALCOVE_X - ALCOVE_HALF, ALCOVE_X + ALCOVE_HALF
	for _, side in { -1, 1 } do
		local function span(x0: number, x1: number): (number, number)
			return math.min(side * x0, side * x1), math.max(side * x0, side * x1)
		end
		local ox0, ox1 = span(a1, HUB)
		local ix0, ix1 = span(STAIR_HALF + WALL, a0)
		block(f, "HubWallSouthOuter", ox0, ox1, 0, HUB_HEIGHT, HUB, HUB + WALL, STONE)
		block(f, "HubWallSouthInner", ix0, ix1, 0, HUB_HEIGHT, HUB, HUB + WALL, STONE)
		-- The alcove: a lintel over its opening, its floor (a grid only for walk cells; NoBuild), sides, back and
		-- ceiling; its standing dummy with its board on the lintel, the button post in front, a light.
		local cx = side * ALCOVE_X
		local back = HUB + WALL + ALCOVE_DEEP
		block(f, "AlcoveLintel", cx - ALCOVE_HALF, cx + ALCOVE_HALF, ALCOVE_HEIGHT, HUB_HEIGHT, HUB, HUB + WALL, STONE)
		block(f, "AlcoveFloor", cx - ALCOVE_HALF, cx + ALCOVE_HALF, -2, 0, HUB, back, HUB_FLOOR, { "GridSurface" })
		for _, edge in { -1, 1 } do
			local x = cx + edge * ALCOVE_HALF
			block(
				f,
				"AlcoveSide",
				math.min(x, x + edge * WALL),
				math.max(x, x + edge * WALL),
				0,
				ALCOVE_HEIGHT,
				HUB + WALL,
				back,
				STONE
			)
		end
		local outer = ALCOVE_HALF + WALL
		block(f, "AlcoveBack", cx - outer, cx + outer, 0, ALCOVE_HEIGHT, back, back + WALL, STONE)
		block(
			f,
			"AlcoveCeiling",
			cx - outer,
			cx + outer,
			ALCOVE_HEIGHT,
			ALCOVE_HEIGHT + 2,
			HUB + WALL,
			back + WALL,
			STONE
		)
		local middle = (HUB + back) / 2
		marker(
			"AlcoveNoBuild",
			f * CFrame.new(cx, ALCOVE_HEIGHT / 2, middle),
			Vector3.new(2 * ALCOVE_HALF, ALCOVE_HEIGHT + 4, back - HUB),
			{ "NoBuild" }
		)
		spawnCount += 1
		local id = string.format("%02d", spawnCount)
		local dummy = marker(`Spawn{id}`, f * CFrame.new(cx, 0.5, middle + 1), Vector3.new(4, 1, 4), { "EnemySpawn" })
		local fill = ALCOVE_FILL[if side < 0 then 1 else 2]
		dummy:SetAttribute("Fill", fill)
		dummy:SetAttribute("Still", true)
		-- Its board (RangeLanes, 0.4 thick) 0.1 off the lintel's hub face.
		dummy:SetAttribute("Sign", f:VectorToWorldSpace(Vector3.new(0, 18, HUB - 0.3 - (middle + 1))))
		-- The button post stands in the alcove's opening on the stairs' side (user 2026-11-13: away from the lane
		-- posts), clear of the line from the hub to the dummy.
		local postX, postZ = cx - side * (ALCOVE_HALF - 1.5), HUB + 1
		block(f, "DummyPost", postX - 0.6, postX + 0.6, 0, 3, postZ - 0.6, postZ + 0.6, TRIM).CanQuery = false
		local button = block(
			f,
			"DummyButton",
			postX - 0.9,
			postX + 0.9,
			3,
			3.6,
			postZ - 0.9,
			postZ + 0.9,
			DUMMY_BUTTON,
			{ "PracticeDummyButton" }
		)
		button:SetAttribute("Lane", spawnCount)
		button:SetAttribute("Kind", fill)
		light("AlcoveLight", (f * CFrame.new(cx, ALCOVE_HEIGHT - 2, middle)).Position, 16, 1.2)
	end
	block(f, "HubWallSouthOver", -STAIR_HALF, STAIR_HALF, 18, HUB_HEIGHT, HUB, HUB + WALL, STONE)
	for _, side in { -1, 1 } do
		local x0 = if side < 0 then -STAIR_HALF - WALL else STAIR_HALF
		block(f, if side < 0 then "StairWallLeft" else "StairWallRight", x0, x0 + WALL, 0, HUB_HEIGHT, HUB, z1, STONE)
	end
	block(f, "StairEnd", -STAIR_HALF - WALL, STAIR_HALF + WALL, 0, HUB_HEIGHT, z1, z1 + WALL, STONE)
	block(f, "StairFloor", -STAIR_HALF, STAIR_HALF, -2, 0, HUB, STAIR_START, STONE)
	for k = 1, STEPS do
		local from = STAIR_START + (k - 1) * 2
		block(f, `Step{k}`, -STAIR_HALF, STAIR_HALF, -2, k, from, from + 2, STONE)
	end
	local landing = STAIR_START + STEPS * 2
	block(f, "Landing", -STAIR_HALF, STAIR_HALF, -2, STEPS, landing, z1, STONE)
	-- The ceiling past the hub's.
	block(
		f,
		"StairCeiling",
		-STAIR_HALF - WALL,
		STAIR_HALF + WALL,
		HUB_HEIGHT,
		HUB_HEIGHT + 2,
		HUB + WALL,
		z1 + WALL,
		STONE
	)
	local padZ = (landing + z1) / 2
	local pad = block(f, "ExitPad", -5, 5, STEPS, STEPS + 1, padZ - 5, padZ + 5, EXIT, { "PracticeExit" })
	pad.CanCollide = true
	sign("ExitSign", f * CFrame.new(0, STEPS + 7, z1 - 0.3), Vector2.new(12, 3), "BACK TO THE LOBBY", Ui.COLOR.Cream)
	sign("YardSign", f * CFrame.new(0, HUB_HEIGHT - 3, HUB - 0.3), Vector2.new(14, 3), "PRACTICE YARD", Ui.COLOR.Brass)
	light("StairLight", (f * CFrame.new(0, STEPS + 8, padZ)).Position, 24, 1.2)
end

-- The hub: its floor (a grid only for the dummies' walk cells; NoBuild over it), corner pillars, ceiling, lights,
-- the spawn, the weapon dummies (Still lanes) and the hidden Core.
local function hub()
	part("HubFloor", CFrame.new(0, -1, 0), Vector3.new(2 * HUB, 2, 2 * HUB), HUB_FLOOR, { "GridSurface" })
	marker("HubNoBuild", CFrame.new(0, HUB_HEIGHT / 2, 0), Vector3.new(2 * HUB, HUB_HEIGHT + 4, 2 * HUB), { "NoBuild" })
	for _, corner in { Vector3.new(-1, 0, -1), Vector3.new(1, 0, -1), Vector3.new(-1, 0, 1), Vector3.new(1, 0, 1) } do
		local c = corner * (HUB + WALL / 2) + Vector3.new(0, HUB_HEIGHT / 2, 0)
		part("Corner", CFrame.new(c), Vector3.new(WALL, HUB_HEIGHT, WALL), STONE)
	end
	local span = 2 * (HUB + WALL)
	part("HubCeiling", CFrame.new(0, HUB_HEIGHT + 1, 0), Vector3.new(span, 2, span), STONE)
	-- A brass gear inlay round the middle, on the floor.
	local inlay = ghost(
		part("GearInlay", CFrame.new(0, 0.05, 0) * CFrame.Angles(0, 0, math.pi / 2), Vector3.new(0.1, 18, 18), BRASS)
	) :: Part
	inlay.Shape = Enum.PartType.Cylinder
	for _, at in { Vector3.new(-14, 0, -14), Vector3.new(14, 0, -14), Vector3.new(-14, 0, 14), Vector3.new(14, 0, 14) } do
		light("HubLight", at + Vector3.new(0, HUB_HEIGHT - 4, 0), LIGHT_RANGE, 1.6)
	end
	marker("PlayerSpawn", CFrame.new(0, 0.5, -HUB + 10), Vector3.new(8, 1, 8), { "PlayerSpawn" })
	-- The boss dummy on the gear (user 2026-11-13): Still lane 9, a boss standing (Config.PRACTICE.bosses, attribute
	-- Boss its size); its board hangs from the ceiling on two brass rods; a PracticeBossButton post in front of the
	-- gear (attributes Lane, Index into the bosses) turns it to the next.
	spawnCount += 1
	local first = 2
	local boss = Config.PRACTICE.bosses[first]
	local bossSpawn = marker(`Spawn{string.format("%02d", spawnCount)}`, CFrame.new(0, 0.5, 0), Vector3.new(4, 1, 4), {
		"EnemySpawn",
	})
	bossSpawn:SetAttribute("Fill", boss.kind)
	bossSpawn:SetAttribute("Boss", boss.size)
	bossSpawn:SetAttribute("Still", true)
	bossSpawn:SetAttribute("Sign", Vector3.new(0, BOSS_SIGN_Y, 0))
	local boardTop = BOSS_SIGN_Y + 5.5 / 2 -- RangeLanes' board is 5.5 tall
	for _, x in { -4, 4 } do
		part(
			"BossSignRod",
			CFrame.new(x, (boardTop + HUB_HEIGHT) / 2, 0),
			Vector3.new(0.3, HUB_HEIGHT - boardTop, 0.3),
			BRASS
		).CanCollide =
			false
	end
	local postZ = -BOSS_POST
	part("BossPost", CFrame.new(0, 1.5, postZ), Vector3.new(1.2, 3, 1.2), TRIM).CanQuery = false
	local button = part("BossButton", CFrame.new(0, 3.3, postZ), Vector3.new(1.8, 0.6, 1.8), DUMMY_BUTTON, {
		"PracticeBossButton",
	})
	button:SetAttribute("Lane", spawnCount)
	button:SetAttribute("Index", first)
	part("Core", CFrame.new(0, -PIT_DEPTH - 10, 0), Vector3.new(4, 4, 4), STONE, { "Core" }).Transparency = 1
end

-- Builds the map as a Model named Config.PRACTICE_MAP, authored at the origin.
function PracticeMap.build(): Model
	model = Instance.new("Model")
	model.Name = Config.PRACTICE_MAP
	spawnCount = 0
	-- Lanes first, so they are spawns 1-6 (lane n is spawn n).
	laneSide(SIDES.West, 1)
	laneSide(SIDES.North, 3)
	laneSide(SIDES.East, 5)
	exitSide(SIDES.South)
	hub()
	model.WorldPivot = CFrame.identity
	return model
end

return PracticeMap
