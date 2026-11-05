--!strict
-- The lobby (DESIGN: Lobby), built in code when the lobby server starts, as `Workspace.Lobby` (any older copy is
-- replaced). Shaped like a gear: a round hub (floor top at y 0) walled at RIM, with SPOKES wings as its teeth, each
-- behind an archway whose sign (LobbySign, drawn by the client) faces the hub. Every label is such a sign board in
-- the world (no floating text). The hub holds the spawn on a brass gear
-- inlay, the loadout stall (LoadoutStall), the unlock, daily goals and season kiosks (LobbyKiosk) and the leaderboard
-- (LeaderboardBoard). A spoke holds a queue pad (QueuePad), the VIP lounge (behind a gold VipGate only VIP pass
-- owners walk through), the Style and Shop kiosks, the training yard (its
-- TrainingYard zone and the training dummies, in `Workspace.EnemyVisuals` where weapons aim: TrainingService; the
-- Training queue pad by its archway, outside the zone), or a
-- closed gate until its task builds it. Spoke angles run clockwise seen from above, 0 pointing -Z (the way the spawn faces).
-- No two faces share a plane: spoke floors sit 0.2 under the hub's, walls meet inside pillars, and pieces standing
-- on a floor only touch it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PartyRules = require(ReplicatedStorage.Shared.PartyRules)

local LobbyMap = {}

local RIM = 48 -- the hub wall's middle, from the centre
local HALF = 13 -- a spoke wall's middle, from the spoke's axis (its floor is 24 wide inside)
local LENGTH = 42 -- how far a spoke reaches past the rim
local WALL = 2 -- wall thickness
local HEIGHT = 10 -- wall height
local PILLAR = 3
local PILLAR_HEIGHT = 12
local SPOKE_FLOOR = -0.2 -- a spoke floor's top
local GROUND = -0.6 -- the grass outside's top
local STATION_RADIUS = 30 -- where the hub's stalls and boards stand

type Look = { color: Color3, material: Enum.Material }
local function look(hex: string, material: Enum.Material): Look
	return { color = Color3.fromHex(hex), material = material }
end
local HUB_FLOOR = look("A39E93", Enum.Material.Cobblestone)
local SPOKE_LOOK = look("B08A5E", Enum.Material.WoodPlanks)
local WALL_LOOK = look("8E8578", Enum.Material.Slate)
local PILLAR_LOOK = look("6E655A", Enum.Material.Slate)
local BEAM = look("6E4A2E", Enum.Material.Wood)
local GRASS = look("6FA052", Enum.Material.Grass)
local BRASS = look("CE9C42", Enum.Material.Metal)
local GATE = look("7A5634", Enum.Material.WoodPlanks)
local SIGN_BOARD = look("4A2F1E", Enum.Material.Wood)
local CARPET = look("8E2F3C", Enum.Material.Fabric)
local GOLD = look("E2B84A", Enum.Material.Metal)
local VIP_GATE = look("FFCD32", Enum.Material.ForceField)
local SEAT = look("5A3A26", Enum.Material.Wood)
local MIRROR = look("CFE3EA", Enum.Material.Glass)
local BURLAP = look("C8A86B", Enum.Material.Fabric)
local STRAW = look("D9BE84", Enum.Material.Fabric)
local ROPE = look("8A6A3E", Enum.Material.Fabric)
local TARGET = look("C0392B", Enum.Material.SmoothPlastic)
local TARGET_MIDDLE = look("F2E6C8", Enum.Material.SmoothPlastic)

-- The training dummies, as big as a Goblin, an Orc and an Ogre (Config.ENEMIES sizes), left to right seen from the
-- gate, and how far right of the yard's middle each stands.
local DUMMIES = {
	{ name = "Small", label = "SMALL", radius = 1.25, side = -7 },
	{ name = "Medium", label = "MEDIUM", radius = 2, side = 0 },
	{ name = "Large", label = "LARGE", radius = 3.5, side = 7.5 },
}

-- A stall's counter colour and its awning's, by what it opens.
local STALLS = {
	Loadout = { counter = look("8C5F37", Enum.Material.Wood), awning = look("C8463C", Enum.Material.Fabric) },
	Unlocks = { counter = look("8C5F37", Enum.Material.Wood), awning = look("3C6EA8", Enum.Material.Fabric) },
	Daily = { counter = look("8C5F37", Enum.Material.Wood), awning = look("4E9A46", Enum.Material.Fabric) },
	Cosmetics = { counter = look("8C5F37", Enum.Material.Wood), awning = look("9A4EA8", Enum.Material.Fabric) },
	Shop = { counter = look("8C5F37", Enum.Material.Wood), awning = look("348C54", Enum.Material.Fabric) },
	Season = { counter = look("8C5F37", Enum.Material.Wood), awning = look("D4A93A", Enum.Material.Fabric) },
}

type Spoke = {
	name: string,
	angle: number,
	title: string,
	icon: string?,
	note: string?,
	fill: "Survival" | "Range" | "Vip" | "Style" | "Training" | "Closed",
}
-- The eight spokes (user 2026-11-04): the maps beside each other in front of the spawn, Versus behind it.
local SPOKES: { Spoke } = {
	{ name = "Survival", angle = 0, title = "TINKER'S KEEP", icon = "Core", note = "Survival", fill = "Survival" },
	{ name = "Map2", angle = 45, title = "NEW MAP", icon = "Lock", note = "Coming soon", fill = "Closed" },
	{ name = "Range", angle = 90, title = "TESTING RANGE", icon = "Trap", fill = "Range" },
	{ name = "Style", angle = 135, title = "STYLE", icon = "Palette", fill = "Style" },
	{ name = "Versus", angle = 180, title = "VERSUS", icon = "Damage", note = "Coming soon", fill = "Closed" },
	{ name = "Vip", angle = 225, title = "VIP LOUNGE", fill = "Vip" },
	{
		name = "Training",
		angle = 270,
		title = "TRAINING",
		icon = "Hurt",
		note = "Weapons and traps",
		fill = "Training",
	},
	{ name = "Map3", angle = 315, title = "NEW MAP", icon = "Lock", note = "Coming soon", fill = "Closed" },
}

local model: Model

local function part(
	parent: Instance,
	name: string,
	cframe: CFrame,
	size: Vector3,
	style: Look,
	className: string?
): BasePart
	local p = Instance.new((className or "Part") :: any) :: BasePart
	p.Name = name
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cframe
	p.Color, p.Material = style.color, style.material
	p.Parent = parent
	return p
end

-- A flat disc of `radius` with its top at `top`.
local function disc(parent: Instance, name: string, radius: number, top: number, thick: number, style: Look): BasePart
	local p = part(
		parent,
		name,
		CFrame.new(0, top - thick / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(thick, 2 * radius, 2 * radius),
		style
	)
	local cylinder = p :: Part
	cylinder.Shape = Enum.PartType.Cylinder
	return p
end

-- A ground point `radius` out at clockwise angle `degrees` (0 is -Z).
local function polar(radius: number, degrees: number): Vector3
	local a = math.rad(degrees)
	return Vector3.new(radius * math.sin(a), 0, -radius * math.cos(a))
end

-- A frame at the centre turned to `degrees`: -Z points out along the spoke, +X to its right.
local function spokeFrame(degrees: number): CFrame
	return CFrame.lookAlong(Vector3.zero, polar(1, degrees))
end

-- In spoke frame `frame`: `side` studs right, `y` up, `out` studs from the centre.
local function at(frame: CFrame, side: number, y: number, out: number): CFrame
	return frame * CFrame.new(side, y, -out)
end

-- A wall block from `a` to `b` (ground points), from under the floor to HEIGHT.
local function wallBetween(parent: Instance, name: string, a: Vector3, b: Vector3, height: number?)
	local top = height or HEIGHT
	local middle = (a + b) / 2 + Vector3.new(0, (top - 2) / 2, 0)
	local length = (b - a).Magnitude
	part(parent, name, CFrame.lookAt(middle, middle + (b - a)), Vector3.new(WALL, top + 2, length), WALL_LOOK)
end

local function pillar(parent: Instance, name: string, ground: Vector3)
	part(
		parent,
		name,
		CFrame.new(ground + Vector3.new(0, (PILLAR_HEIGHT - 2) / 2, 0)),
		Vector3.new(PILLAR, PILLAR_HEIGHT + 2, PILLAR),
		PILLAR_LOOK
	)
end

-- A wooden sign board (LobbySign draws its face, the -Z side): `title`, an optional Icons kind and note. Not
-- solid to walk into, rays or touches.
local function signBoard(
	parent: Instance,
	name: string,
	cframe: CFrame,
	size: Vector3,
	title: string,
	icon: string?,
	note: string?
): BasePart
	local board = part(parent, name, cframe, size, SIGN_BOARD)
	board.CanCollide, board.CanQuery, board.CanTouch = false, false, false
	board:AddTag("LobbySign")
	board:SetAttribute("Title", title)
	board:SetAttribute("Icon", icon)
	board:SetAttribute("Note", note)
	return board
end

-- A stall at `frame` (its -Z toward the players): a counter (the tagged part, its prompt added by the client) on
-- the floor at `floor`, two posts behind it, an awning on them and a sign with `title` and `icon` on that.
local function stall(
	parent: Instance,
	name: string,
	frame: CFrame,
	floor: number,
	kind: string,
	tag: string,
	title: string,
	icon: string
)
	local styles = STALLS[kind]
	local counter = part(parent, name, frame * CFrame.new(0, floor + 1.5, 0), Vector3.new(10, 3, 4), styles.counter)
	counter:AddTag(tag)
	if tag == "LobbyKiosk" then
		counter:SetAttribute("Menu", kind)
	end
	for _, side in { -1, 1 } do
		part(counter, "Post", frame * CFrame.new(side * 4.5, floor + 4, 1.5), Vector3.new(0.6, 8, 0.6), styles.counter)
	end
	part(counter, "Awning", frame * CFrame.new(0, floor + 8.3, 0.5), Vector3.new(11, 0.6, 5), styles.awning)
	-- Its sign stands on the awning's front half, facing the players.
	signBoard(counter, "Sign", frame * CFrame.new(0, floor + 9.6, -1), Vector3.new(10, 2, 0.4), title, icon)
	return counter
end

-- A 12-stud queue pad for `mode`, its centre `out` studs from the hub's centre (default: mid-spoke).
local function queuePad(parent: Instance, frame: CFrame, mode: string, color: Color3, out: number?)
	local pad = part(
		parent,
		`{mode}Pad`,
		at(frame, 0, SPOKE_FLOOR + 0.5, out or RIM + LENGTH * 0.55),
		Vector3.new(12, 1, 12),
		{ color = color, material = Enum.Material.Neon }
	)
	pad:AddTag("QueuePad")
	pad:SetAttribute("Mode", mode)
	-- Its sign (`<mode>PadSign`, QueuePad writes its Note) on two posts past the pad's far edge, facing the hub,
	-- high enough to walk under.
	local back = (out or RIM + LENGTH * 0.55) + 6.5
	local facingHub = CFrame.Angles(0, math.pi, 0)
	signBoard(
		parent,
		`{mode}PadSign`,
		at(frame, 0, SPOKE_FLOOR + 7.5, back) * facingHub,
		Vector3.new(10, 3, 0.4),
		PartyRules.modeTitle(mode),
		nil,
		"Step on to play"
	)
	for _, side in { -1, 1 } do
		part(parent, "SignPost", at(frame, side * 5.3, SPOKE_FLOOR + 4.75, back), Vector3.new(0.6, 9.5, 0.6), BEAM)
	end
end

local function vipLounge(parent: Instance, frame: CFrame)
	part(
		parent,
		"Carpet",
		at(frame, 0, SPOKE_FLOOR + 0.1, RIM + LENGTH / 2 + 4),
		Vector3.new(12, 0.2, LENGTH - 8),
		CARPET
	)
	for _, side in { -1, 1 } do
		for _, out in { 60, 76 } do
			-- Seats face the carpet; their backs stand off the wall (inside face at 12).
			local seatFrame = at(frame, side * 9.5, 0, out) * CFrame.Angles(0, side * math.pi / 2, 0)
			local seat =
				part(parent, "Seat", seatFrame * CFrame.new(0, SPOKE_FLOOR + 1, 0), Vector3.new(8, 2, 3), SEAT, "Seat")
			part(seat, "Back", seatFrame * CFrame.new(0, SPOKE_FLOOR + 2.5, 1.7), Vector3.new(8, 5, 0.4), SEAT)
			part(seat, "Trim", seatFrame * CFrame.new(0, SPOKE_FLOOR + 5.15, 1.7), Vector3.new(8.4, 0.3, 0.6), GOLD)
		end
	end
end

local function styleWing(parent: Instance, frame: CFrame)
	local back = RIM + LENGTH
	-- The Style and Shop kiosks side by side, facing the hub, their awnings a stud apart and a half stud inside the
	-- side walls; the mirror hangs 0.1 off the end wall.
	stall(
		parent,
		"StyleKiosk",
		at(frame, -6, 0, back - 14) * CFrame.Angles(0, math.pi, 0),
		SPOKE_FLOOR,
		"Cosmetics",
		"LobbyKiosk",
		"STYLE",
		"Palette"
	)
	stall(
		parent,
		"ShopKiosk",
		at(frame, 6, 0, back - 14) * CFrame.Angles(0, math.pi, 0),
		SPOKE_FLOOR,
		"Shop",
		"LobbyKiosk",
		"SHOP",
		"Shop"
	)
	-- The frame pokes out round the mirror; its back sits 0.05 off the end wall, the mirror's 0.1.
	part(parent, "Mirror", at(frame, 0, 5, back - 0.3), Vector3.new(10, 8, 0.4), MIRROR).Reflectance = 0.5
	part(parent, "MirrorFrame", at(frame, 0, 5, back - 0.15), Vector3.new(11, 9, 0.2), GOLD)
end

-- A straw dummy on a post, standing on the floor at `ground` (a frame facing the way it looks), its hit ball of
-- `radius` centred `radius` up (the Body part, unseen: weapons aim at it, as at an enemy).
local function dummy(parent: Instance, spec: typeof(DUMMIES[1]), ground: CFrame)
	local r = spec.radius
	local figure = Instance.new("Model")
	figure.Name = `Dummy{spec.name}`
	local center = ground * CFrame.new(0, r, 0)
	local body = part(figure, "Body", center, Vector3.one * 2 * r, BURLAP)
	body.Transparency = 1
	body.CanCollide, body.CanTouch, body.CastShadow = false, false, false
	(body :: Part).Shape = Enum.PartType.Ball
	-- Tilts round its foot (TrainingDummies' wobble).
	body.PivotOffset = CFrame.new(0, -r, 0)
	figure.PrimaryPart = body
	-- A round base, the post from it into the torso (a straw sack), its rope belts, the head, the arm bar, and the
	-- target on its front (+Z of `ground`), the middle touching the ring and the ring the sack.
	local function round(name: string, cframe: CFrame, length: number, diameter: number, style: Look): BasePart
		local p = part(figure, name, cframe, Vector3.new(length, diameter, diameter), style);
		(p :: Part).Shape = Enum.PartType.Cylinder
		return p
	end
	local upright = CFrame.Angles(0, 0, math.pi / 2)
	local facing = CFrame.Angles(0, math.pi / 2, 0)
	round("Base", ground * CFrame.new(0, 0.15, 0) * upright, 0.3, 1.6 * r, BEAM)
	round("Post", ground * CFrame.new(0, (0.3 + r) / 2, 0) * upright, r - 0.3, 0.3 + 0.12 * r, BEAM)
	part(figure, "Torso", center, Vector3.new(1.4 * r, 1.4 * r, r), BURLAP)
	for _, y in { -0.45, 0.45 } do
		part(figure, "Rope", center * CFrame.new(0, y * r, 0), Vector3.new(1.46 * r, 0.12 * r, 1.06 * r), ROPE)
	end
	(part(figure, "Head", center * CFrame.new(0, 1.05 * r, 0), Vector3.one * 0.8 * r, STRAW) :: Part).Shape =
		Enum.PartType.Ball
	part(figure, "Arms", center * CFrame.new(0, 0.3 * r, 0), Vector3.new(2.2 * r, 0.25 * r, 0.25 * r), STRAW)
	round("Target", center * CFrame.new(0, 0, 0.5 * r + 0.05) * facing, 0.1, 0.7 * r, TARGET)
	round("TargetMiddle", center * CFrame.new(0, 0, 0.5 * r + 0.15) * facing, 0.1, 0.3 * r, TARGET_MIDDLE)
	for _, piece in figure:GetDescendants() do
		if piece:IsA("BasePart") then
			-- Strikes hit its ball, not its parts (weapon rays skip EnemyVisuals; it stays solid to walk into).
			piece.CanQuery = false
		end
	end
	figure:SetAttribute("Radius", r)
	figure:AddTag("TrainingDummy")
	-- What strikes hit, for TrainingService.
	local key = Instance.new("Folder")
	key.Name = "HitKey"
	key.Parent = figure
	figure.Parent = parent
end

-- The training yard: the Training queue pad just past the gate (to the Range map with your own forms), then the
-- TrainingYard zone filling the rest of the wing (in it, players hold their weapon), and the dummies near its end,
-- facing the gate.
local function trainingYard(parent: Instance, frame: CFrame, gate: number, back: number)
	local padOut = gate + 8
	queuePad(parent, frame, "Training", Color3.fromRGB(230, 150, 60), padOut)
	-- 1 stud of floor between the pad's far edge and the zone, so standing on the pad never hands out the weapon.
	local start = padOut + 7
	local zone = part(
		parent,
		"TrainingYard",
		at(frame, 0, 7, (start + back) / 2),
		Vector3.new(2 * HALF - WALL, 16, back - start),
		BEAM
	)
	zone.Transparency = 1
	zone.CanCollide, zone.CanQuery, zone.CanTouch, zone.CastShadow = false, false, false, false
	zone:AddTag("TrainingYard")
	local visuals = Instance.new("Folder")
	visuals.Name = "EnemyVisuals"
	visuals.Parent = workspace
	for _, spec in DUMMIES do
		dummy(visuals, spec, at(frame, spec.side, SPOKE_FLOOR, back - 12))
		-- Its name on the end wall over it, 0.1 off the wall, facing the gate.
		signBoard(
			parent,
			`{spec.name}Sign`,
			at(frame, spec.side, 8, back - 0.3) * CFrame.Angles(0, math.pi, 0),
			Vector3.new(5.5, 1.6, 0.4),
			spec.label
		)
	end
end

local function spoke(spec: Spoke)
	local wing = Instance.new("Model")
	wing.Name = spec.name
	wing.Parent = model
	local frame = spokeFrame(spec.angle)
	local gate = math.sqrt(RIM * RIM - HALF * HALF) -- the archway pillars' distance out
	local back = RIM + LENGTH
	local floorTop = SPOKE_FLOOR

	part(
		wing,
		"Floor",
		at(frame, 0, floorTop - 0.5, (RIM - 8 + back + WALL) / 2),
		Vector3.new(2 * HALF + WALL, 1, back + WALL - (RIM - 8)),
		SPOKE_LOOK
	)
	for _, side in { -1, 1 } do
		wallBetween(
			wing,
			if side < 0 then "WallLeft" else "WallRight",
			at(frame, side * HALF, 0, gate).Position,
			at(frame, side * HALF, 0, back + WALL).Position
		)
		pillar(wing, "GatePillar", at(frame, side * HALF, 0, gate).Position)
		pillar(wing, "CornerPillar", at(frame, side * HALF, 0, back + WALL / 2).Position)
	end
	-- The end wall fits between the side walls' inner faces.
	wallBetween(
		wing,
		"WallEnd",
		at(frame, -(HALF - WALL / 2), 0, back + WALL / 2).Position,
		at(frame, HALF - WALL / 2, 0, back + WALL / 2).Position
	)
	-- The archway's beam rests on the gate pillars; its sign hangs 0.1 in front of it, facing the hub.
	part(wing, "Arch", at(frame, 0, PILLAR_HEIGHT + 1, gate), Vector3.new(2 * HALF + PILLAR, 2, PILLAR), BEAM)
	local sign = part(
		wing,
		"Sign",
		at(frame, 0, PILLAR_HEIGHT - 0.6, gate - PILLAR / 2 - 0.3) * CFrame.Angles(0, math.pi, 0),
		Vector3.new(16, 3.6, 0.4),
		SIGN_BOARD
	)
	sign:AddTag("LobbySign")
	sign:SetAttribute("Title", spec.title)
	if spec.icon then
		sign:SetAttribute("Icon", spec.icon)
	end
	if spec.note then
		sign:SetAttribute("Note", spec.note)
	end

	if spec.fill == "Survival" then
		queuePad(wing, frame, "Survival", Color3.fromRGB(77, 217, 102))
	elseif spec.fill == "Range" then
		queuePad(wing, frame, "Range", Color3.fromRGB(138, 90, 215))
	elseif spec.fill == "Vip" then
		vipLounge(wing, frame)
		-- The VIP gate, where a closed spoke's gate stands (the lounge's carpet starts behind it).
		local vipGate = part(
			wing,
			"VipGate",
			at(frame, 0, floorTop + (HEIGHT - 1 - floorTop) / 2, gate + 6),
			Vector3.new(2 * HALF - WALL, HEIGHT - 1 - floorTop, 1),
			VIP_GATE
		)
		vipGate.Transparency = 0.2
		vipGate:AddTag("VipGate")
	elseif spec.fill == "Style" then
		styleWing(wing, frame)
	elseif spec.fill == "Training" then
		trainingYard(wing, frame, gate, back)
	else
		-- A closed gate between the side walls' inner faces, under their tops.
		part(
			wing,
			"Gate",
			at(frame, 0, floorTop + (HEIGHT - 1 - floorTop) / 2, gate + 6),
			Vector3.new(2 * HALF - WALL, HEIGHT - 1 - floorTop, 1),
			GATE
		)
	end
end

-- The hub's wall between spoke `a`'s right gate pillar and spoke `b`'s left one.
local function rim(a: Spoke, b: Spoke)
	local gate = math.sqrt(RIM * RIM - HALF * HALF)
	local from = at(spokeFrame(a.angle), HALF, 0, gate).Position
	local to = at(spokeFrame(b.angle), -HALF, 0, gate).Position
	wallBetween(model, `Rim{a.name}`, from, to)
end

local function hub()
	disc(model, "Floor", RIM + 2, 0, 2, HUB_FLOOR)
	part(model, "Grass", CFrame.new(0, GROUND - 0.5, 0), Vector3.new(320, 1, 320), GRASS)
	-- The gear inlay round the spawn: a disc and teeth at three heights, so none share a top.
	disc(model, "Inlay", 10, 0.1, 0.4, BRASS)
	for i = 0, 7 do
		local degrees = 22.5 + 45 * i
		part(model, "Tooth", CFrame.lookAlong(polar(10.5, degrees), polar(1, degrees)), Vector3.new(3, 0.4, 3), BRASS)
	end
	local spawnPart = part(
		model,
		"SpawnLocation",
		CFrame.new(0, -0.2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(1, 12, 12),
		look("F2E6C8", Enum.Material.Marble),
		"SpawnLocation"
	) :: SpawnLocation
	spawnPart.Shape = Enum.PartType.Cylinder
	spawnPart.Duration = 0
	spawnPart.Neutral = true

	-- Stations between the spokes, each facing the centre.
	local function facing(degrees: number, y: number): CFrame
		local ground = polar(STATION_RADIUS, degrees)
		return CFrame.lookAt(ground + Vector3.new(0, y, 0), Vector3.new(0, y, 0))
	end
	stall(model, "LoadoutStall", facing(-22.5, 0), 0, "Loadout", "LoadoutStall", "LOADOUT", "Loadout")
	stall(model, "UnlockKiosk", facing(22.5, 0), 0, "Unlocks", "LobbyKiosk", "UNLOCKS", "Upgrade")
	stall(model, "DailyKiosk", facing(-157.5, 0), 0, "Daily", "LobbyKiosk", "DAILY GOALS", "Calendar")
	stall(model, "SeasonKiosk", facing(-112.5, 0), 0, "Season", "LobbyKiosk", "SEASON PASS", "Season")
	local board = part(model, "LeaderboardBoard", facing(157.5, 7), Vector3.new(16, 10, 0.8), BEAM)
	board.Transparency = 1
	board.CanCollide, board.CanQuery, board.CanTouch, board.CastShadow = false, false, false, false
	board:AddTag("LeaderboardBoard")
end

-- Builds the lobby into Workspace (call before anything waits for `Workspace.Lobby`).
function LobbyMap.build(): Model
	for _, name in { "Lobby", "EnemyVisuals" } do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	model = Instance.new("Model")
	model.Name = "Lobby"
	hub()
	for i, spec in SPOKES do
		spoke(spec)
		rim(spec, SPOKES[i % #SPOKES + 1])
	end
	model.Parent = workspace
	return model
end

return LobbyMap
