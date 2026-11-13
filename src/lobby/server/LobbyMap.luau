--!strict
-- The lobby (DESIGN: Lobby), built in code when the lobby server starts, as `Workspace.Lobby` (any older copy is
-- replaced). Shaped like a gear: a round hub (floor top at y 0) walled at RIM, with SPOKES wings as its teeth, each
-- behind an archway whose sign (LobbySign, drawn by the client) faces the hub. Every label is such a sign board in
-- the world (no floating text). The hub holds the spawn on a brass gear
-- inlay, the loadout stall (LoadoutStall), the unlock, daily goals and season kiosks (LobbyKiosk) and the leaderboard
-- (LeaderboardBoard) and its toys (LobbyPlay). A spoke holds a queue pad (QueuePad), the VIP lounge (behind a gold VipGate only VIP pass
-- owners walk through), the Style and Shop kiosks, the training yard (its
-- TrainingYard zone and the training dummies, in `Workspace.EnemyVisuals` where weapons aim: TrainingService), or a
-- closed gate until its task builds it. Spoke angles run clockwise seen from above, 0 pointing -Z (the way the spawn faces).
-- An enclosed building (0.5.1.0): spokes roofed at HEIGHT with a glass skylight strip, the hub walled to HUB_HEIGHT
-- under a wooden ring ceiling round a glass dome (carved with GeometryService), windows in every wall onto the yard
-- trees between the wings (TreeSpot parts, planted by Scenery on the client), wall lanterns.
-- No two faces share a plane: spoke floors sit 0.2 under the hub's, walls meet inside pillars, and pieces standing
-- on a floor only touch it.
local GeometryService = game:GetService("GeometryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local PartyRules = require(ReplicatedStorage.Shared.PartyRules)

local LobbyClutter = require(script.Parent.LobbyClutter)
local LobbyDecor = require(script.Parent.LobbyDecor)
local LobbyLife = require(script.Parent.LobbyLife)
local LobbyPlay = require(script.Parent.LobbyPlay)
local LobbyWalls = require(script.Parent.LobbyWalls)

local LobbyMap = {}

-- 0.5.2.0 (playtest 2026-11-05): a bigger cog, each wing wide enough for two things side by side (its left and
-- right bays, BAY either side of its axis), room to grow.
local RIM = 66 -- the hub wall's middle, from the centre
local HALF = 19 -- a spoke wall's middle, from the spoke's axis (its floor is 36 wide inside)
local BAY = 9.5 -- a bay's middle, from the spoke's axis
local LENGTH = 50 -- how far a spoke reaches past the rim
local WALL = 2 -- wall thickness
local HEIGHT = 20 -- a spoke's walls and its roof's underside (playtest 2026-11-05: enclosed, no jumping out)
local HUB_HEIGHT = 24 -- the hub's walls and its ceiling's underside
local DOME = 36 -- the glass dome's outer radius; the hub ceiling is a ring from it out to the rim
local SILL, HEAD = 4, 15 -- windows' bottom and top
local SKYLIGHT = 5 -- half the width of a spoke roof's glass strip
local WINDOW_OUT = { 78, 100 } -- a spoke's side windows' middles, from the centre
local YARD_TREE = 98 -- a yard tree between two wings, from the centre
local PILLAR = 3
local PILLAR_HEIGHT = 13 -- a spoke's corner pillars (its gate pillars reach the hub ceiling)
local SPOKE_FLOOR = -0.2 -- a spoke floor's top
local GROUND = -0.6 -- the grass outside's top
local STATION_RADIUS = 40 -- where the hub's stalls and boards stand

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
-- A closed spoke's roller shutter (user 2026-11-06: like the match shop stall's, ShopStall).
local SHUTTER = look("969BA5", Enum.Material.DiamondPlate)
local SHUTTER_BOX = look("969BA5", Enum.Material.Metal)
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
local GLASS = look("CDE6EE", Enum.Material.Glass)
local CEILING = look("9A7650", Enum.Material.WoodPlanks)
local LANTERN = look("FFD9A0", Enum.Material.Neon)

-- The training dummies, as big as a Goblin, an Orc and an Ogre (Config.ENEMIES sizes), left to right seen from the
-- gate, and how far right of the yard's middle each stands.
local DUMMIES = {
	{ name = "Small", label = "SMALL", radius = 1.25, side = -12 },
	{ name = "Medium", label = "MEDIUM", radius = 2, side = 0 },
	{ name = "Large", label = "LARGE", radius = 3.5, side = 12 },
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
	fill: "Range" | "Vip" | "Style" | "Training" | "Closed" | "Map" | "Modes",
	-- The banner over its archway (LobbyWalls): cloth colour and icon (an Icons kind).
	banner: { color: string, icon: string },
}
-- The eight spokes (user 2026-11-04): the maps beside each other in front of the spawn, the modes behind it (Versus
-- until it moved after launch; the Weekly Challenge, then Endless, 0.6.17.0); the Training yard away from the VIP
-- lounge (0.5.2.0).
local SPOKES: { Spoke } = {
	-- The map spokes, left to right seen from the spawn: Map1 (easy maps) left of the front, Map2 (normal) the
	-- front, Map3 (hard) right of it (user 2026-11-06, groups 2026-11-13; Tinker's Keep is a test level, its pad in
	-- the Range).
	{
		name = "Map2",
		angle = 0,
		title = "NEW MAP",
		icon = "Lock",
		note = "Coming soon",
		fill = "Closed",
		banner = { color = "6E7078", icon = "Lock" },
	},
	{
		name = "Map3",
		angle = 45,
		title = "NEW MAP",
		icon = "Lock",
		note = "Coming soon",
		fill = "Closed",
		banner = { color = "6E7078", icon = "Lock" },
	},
	{
		name = "Training",
		angle = 90,
		title = "WEAPON YARD",
		icon = "Hurt",
		note = "Try your weapon",
		fill = "Training",
		banner = { color = "B43C32", icon = "Hurt" },
	},
	{
		name = "Style",
		angle = 135,
		title = "STYLE",
		icon = "Palette",
		fill = "Style",
		banner = { color = "9A4EA8", icon = "Palette" },
	},
	{
		name = "Modes",
		angle = 180,
		title = "MODES",
		icon = "Trophy",
		fill = "Modes",
		banner = { color = "C85A28", icon = "Trophy" },
	},
	{ name = "Vip", angle = 225, title = "VIP LOUNGE", fill = "Vip", banner = { color = "C9A23A", icon = "Star" } },
	{
		name = "Range",
		angle = 270,
		title = "TEST LEVELS",
		icon = "Trap",
		fill = "Range",
		banner = { color = "8A5AD7", icon = "Trap" },
	},
	{
		name = "Map1",
		angle = 315,
		title = "NEW MAP",
		icon = "Lock",
		note = "Coming soon",
		fill = "Closed",
		banner = { color = "6E7078", icon = "Lock" },
	},
}

local model: Model

-- The map spokes' banner, sign icon and colour, the same on all three (user 2026-11-06).
local MAP_BANNER = { color = "3C5A8C", icon = "Map" }

-- Spoke `spec` as built: a map spoke ("Map1" to "Map3") opens with its pad slots (user 2026-11-06: all three,
-- empty slots locked), titled with its map group (EASY MAPS, MapRules.spokeGroup) under the map banner.
local function opened(spec: Spoke): Spoke
	local group = MapRules.spokeGroup(spec.name)
	if not group then
		return spec
	end
	return {
		name = spec.name,
		angle = spec.angle,
		title = `{string.upper(group)} MAPS`,
		icon = MAP_BANNER.icon,
		fill = "Map",
		banner = MAP_BANNER,
	}
end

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

-- See-through glass: solid, no shadow (the sun comes through).
local function glass(parent: Instance, name: string, cframe: CFrame, size: Vector3): BasePart
	local pane = part(parent, name, cframe, size, GLASS)
	pane.Transparency = 0.7
	pane.CastShadow = false
	return pane
end

-- A window `width` wide centred `along` studs from a wall's start, in wall frame `base` (-Z along the wall, at
-- ground height): a pane inside the wall's thickness (its edges buried in the wall), a cross of mullions (each a
-- different size, so no faces share a plane) and a sill sticking out both sides.
type Window = { along: number, width: number }
local function window(parent: Instance, base: CFrame, w: Window)
	local tall = HEAD - SILL
	local middle = base * CFrame.new(0, (SILL + HEAD) / 2, -w.along)
	glass(parent, "Window", middle, Vector3.new(0.3, tall + 0.3, w.width + 0.4))
	part(parent, "Mullion", middle, Vector3.new(0.6, tall, 0.4), BEAM)
	part(parent, "Mullion", middle, Vector3.new(0.5, 0.4, w.width + 0.2), BEAM)
	part(parent, "Sill", base * CFrame.new(0, SILL, -w.along), Vector3.new(WALL + 0.6, 0.4, w.width + 0.6), BEAM)
end

-- A wall block from `a` to `b` (ground points), from under the floor to `height` (HEIGHT), with `windows`: then
-- a strip under them, one over them, and jambs between.
local function wallBetween(
	parent: Instance,
	name: string,
	a: Vector3,
	b: Vector3,
	height: number?,
	windows: { Window }?
)
	local top = height or HEIGHT
	local length = (b - a).Magnitude
	local base = CFrame.lookAt(a, b)
	local function block(blockName: string, from: number, to: number, bottom: number, upper: number)
		if to - from > 0.01 then
			part(
				parent,
				blockName,
				base * CFrame.new(0, (bottom + upper) / 2, -(from + to) / 2),
				Vector3.new(WALL, upper - bottom, to - from),
				WALL_LOOK
			)
		end
	end
	if not windows then
		block(name, 0, length, -2, top)
		return
	end
	block(name, 0, length, -2, SILL)
	block(`{name}Top`, 0, length, HEAD, top)
	local from = 0
	for _, w in windows do
		block(`{name}Jamb`, from, w.along - w.width / 2, SILL, HEAD)
		window(parent, base, w)
		from = w.along + w.width / 2
	end
	block(`{name}Jamb`, from, length, SILL, HEAD)
end

local function pillar(parent: Instance, name: string, ground: Vector3, height: number?)
	local top = height or PILLAR_HEIGHT
	part(
		parent,
		name,
		CFrame.new(ground + Vector3.new(0, (top - 2) / 2, 0)),
		Vector3.new(PILLAR, top + 2, PILLAR),
		PILLAR_LOOK
	)
end

-- A wall lantern at `frame` (on the wall's face, -Z into the room): a brass bracket and a glowing lamp.
local function lamp(parent: Instance, frame: CFrame)
	part(parent, "LampBracket", frame * CFrame.new(0, 0, -0.4), Vector3.new(0.6, 0.6, 0.8), BRASS)
	local glow = part(parent, "Lamp", frame * CFrame.new(0, -0.3, -1.2), Vector3.new(1, 1.4, 1), LANTERN)
	glow.CastShadow = false
	local light = Instance.new("PointLight")
	light.Color = LANTERN.color
	light.Range = 24
	light.Brightness = 1.2
	light.Parent = glow
end

-- `whole` minus `cuts` (GeometryService), named, styled and anchored in `parent`; if the cut fails, `whole` uncut
-- when `keepWhole`, else nothing.
local function carve(parent: Instance, name: string, whole: BasePart, cuts: { BasePart }, keepWhole: boolean)
	local ok, result = pcall(function()
		return GeometryService:SubtractAsync(whole, cuts, { SplitApart = false })
	end)
	if ok and result[1] then
		local carved = result[1] :: BasePart
		carved.Name = name
		carved.Anchored = true
		carved.Color, carved.Material = whole.Color, whole.Material
		carved.Transparency, carved.CastShadow = whole.Transparency, whole.CastShadow
		carved.Parent = parent
	else
		warn(`LobbyMap: couldn't carve {name}: {result}`)
		if keepWhole then
			whole.Parent = parent
		end
	end
	if whole.Parent ~= parent then
		whole:Destroy()
	end
	for _, cut in cuts do
		cut:Destroy()
	end
end

-- A flat ring (a disc with a hole) from `y0` to `y1`.
-- A flat ring (a disc with a hole) from `y0` to `y1`; a whole disc if it can't be carved.
local function ring(parent: Instance, name: string, inner: number, outer: number, y0: number, y1: number, style: Look)
	local whole = disc(Instance.new("Folder"), name, outer, y1, y1 - y0, style)
	local hole = disc(Instance.new("Folder"), "Hole", inner, y1 + 1, y1 - y0 + 2, style)
	carve(parent, name, whole, { hole }, true)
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
	-- An invisible box from the counter up to the awning, so players can't jump onto the counter beside its gnome
	-- (user 2026-11-07); nothing queries it, so the prompt and the camera pass through.
	local blocker =
		part(counter, "CounterBlocker", frame * CFrame.new(0, floor + 5.5, 0), Vector3.new(10, 5, 4), styles.counter)
	blocker.Transparency, blocker.CastShadow = 1, false
	blocker.CanQuery, blocker.CanTouch = false, false
	-- Its sign stands on the awning's front half, facing the players.
	signBoard(counter, "Sign", frame * CFrame.new(0, floor + 9.6, -1), Vector3.new(10, 2, 0.4), title, icon)
	return counter
end

-- A pad's sign (`name`, QueuePad writes a queue pad's Note) on two posts `side` studs right of the spoke's axis and
-- `out` from the hub's centre, facing the hub, high enough to walk under.
local function padSign(
	parent: Instance,
	frame: CFrame,
	name: string,
	side: number,
	out: number,
	title: string,
	icon: string?,
	note: string
)
	signBoard(
		parent,
		name,
		at(frame, side, SPOKE_FLOOR + 7.5, out) * CFrame.Angles(0, math.pi, 0),
		Vector3.new(10, 3, 0.4),
		title,
		icon,
		note
	)
	for _, post in { -1, 1 } do
		part(
			parent,
			"SignPost",
			at(frame, side + post * 5.3, SPOKE_FLOOR + 4.75, out),
			Vector3.new(0.6, 9.5, 0.6),
			BEAM
		)
	end
end

-- A map spoke pad slot's signs (user 2026-11-06), for the slot `side` studs right of the axis and `out` from the
-- centre: `name` across its window, facing in over the pad (on brass brackets into the jambs, clear of the sill),
-- and `<name>Hang` hanging from the roof on two rods over the pad's near edge, facing the hub (seen from the hub at
-- eye height, the near ones pass under the far ones' sight lines). QueuePad writes both Notes.
local function slotSigns(
	parent: Instance,
	frame: CFrame,
	name: string,
	side: number,
	out: number,
	title: string,
	icon: string?,
	note: string
)
	local wall = math.sign(side)
	local face = HALF - WALL / 2 -- the side wall's inner face, from the axis
	local inward = frame:VectorToWorldSpace(Vector3.new(-wall, 0, 0))
	local y = SPOKE_FLOOR + 7.2
	local across = CFrame.lookAlong(at(frame, wall * (face - 0.5), y, out).Position, inward)
	signBoard(parent, name, across, Vector3.new(11, 3, 0.4), title, icon, note)
	for _, along in { -5.2, 5.2 } do
		part(parent, "SignBracket", across * CFrame.new(along, 0, 0.375), Vector3.new(0.5, 0.5, 0.45), BRASS)
	end
	local near = out - 5
	local hangY = 12
	signBoard(
		parent,
		`{name}Hang`,
		at(frame, side, hangY, near) * CFrame.Angles(0, math.pi, 0),
		Vector3.new(9, 2.6, 0.4),
		title,
		icon,
		note
	)
	local rodFrom = hangY + 1.3 - 0.2
	local rodTo = HEIGHT + 0.2
	for _, rod in { -3.5, 3.5 } do
		local p = part(
			parent,
			"SignRod",
			at(frame, side + rod, (rodFrom + rodTo) / 2, near),
			Vector3.new(0.2, rodTo - rodFrom, 0.2),
			BRASS
		)
		p.CanCollide, p.CanQuery = false, false
	end
end

-- A 12-stud queue pad for `mode` (a Survival one for `map`, its Map attribute), its centre `side` studs right of the
-- spoke's axis (a bay) and `out` from the hub's centre (default: mid-spoke). Named `<map>Pad`, else `<mode>Pad`.
-- Its sign (`<pad name>Sign`) stands past its far edge, or, `inSlot` (a map spoke's pad slot), the slot's signs.
local function queuePad(
	parent: Instance,
	frame: CFrame,
	mode: string,
	color: Color3,
	side: number,
	out: number?,
	map: string?,
	inSlot: boolean?
)
	local name = `{map or mode}Pad`
	local middle = out or RIM + LENGTH * 0.55
	local pad = part(
		parent,
		name,
		at(frame, side, SPOKE_FLOOR + 0.5, middle),
		Vector3.new(12, 1, 12),
		{ color = color, material = Enum.Material.Neon }
	)
	pad:AddTag("QueuePad")
	pad:SetAttribute("Mode", mode)
	pad:SetAttribute("Map", map)
	local title = PartyRules.modeTitle(mode, map)
	if inSlot then
		slotSigns(parent, frame, `{name}Sign`, side, middle, title, nil, "Step on to play")
	else
		padSign(parent, frame, `{name}Sign`, side, middle + 6.5, title, nil, "Step on to play")
	end
end

-- Map spoke pad slot `slot` (1 to Config.MAP_PADS): in front of a side window, the near pair first, left before
-- right.
local SLOT_SIDE = HALF - WALL / 2 - 1 - 6 -- a slot's middle from the axis: 1 stud clear of the wall
local function slotSpot(slot: number): (number, number)
	local row = math.ceil(slot / 2)
	return (if slot % 2 == 1 then -1 else 1) * SLOT_SIDE, WINDOW_OUT[row]
end

-- An empty pad slot: a dull slab where a pad will go and locked "coming soon" signs (no QueuePad).
local function lockedSlot(parent: Instance, frame: CFrame, slot: number)
	local side, out = slotSpot(slot)
	part(parent, `Slot{slot}Locked`, at(frame, side, SPOKE_FLOOR + 0.5, out), Vector3.new(12, 1, 12), PILLAR_LOOK)
	slotSigns(parent, frame, `Slot{slot}Sign`, side, out, "NEW MAP", "Lock", "Coming soon")
end

-- A closed spoke's metal roller shutter at `out`, between the side walls' inner faces and under their tops: the
-- plate, a slat ridge every SLAT studs on its hub side, a bottom rail and the roll's box at its top. No face shares
-- a plane with another (the box's top sits under the plate's, the rail's foot over the floor).
local SLAT = 1.5
local function shutter(parent: Instance, frame: CFrame, floorTop: number, out: number)
	local width = 2 * HALF - WALL
	local top = HEIGHT - 1
	part(
		parent,
		"Shutter",
		at(frame, 0, floorTop + (top - floorTop) / 2, out),
		Vector3.new(width, top - floorTop, 0.5),
		SHUTTER
	)
	local boxHeight = 1.6
	local boxTop = top - 0.1
	for y = floorTop + 1.5, boxTop - boxHeight - 0.4, SLAT do
		part(parent, "ShutterSlat", at(frame, 0, y, out - 0.3), Vector3.new(width - 0.6, 0.2, 0.2), SHUTTER_BOX)
	end
	part(parent, "ShutterRail", at(frame, 0, floorTop + 0.4, out), Vector3.new(width - 0.4, 0.6, 0.9), SHUTTER_BOX)
	part(
		parent,
		"ShutterBox",
		at(frame, 0, boxTop - boxHeight / 2, out),
		Vector3.new(width - 0.2, boxHeight, 1.3),
		SHUTTER_BOX
	)
end

local function vipLounge(parent: Instance, frame: CFrame)
	part(
		parent,
		"Carpet",
		at(frame, 0, SPOKE_FLOOR + 0.1, RIM + LENGTH / 2 + 4),
		Vector3.new(16, 0.2, LENGTH - 8),
		CARPET
	)
	for _, side in { -1, 1 } do
		for _, out in { 80, 98 } do
			-- Seats face the carpet; their backs stand off the wall (inside face at HALF - 1).
			local seatFrame = at(frame, side * (HALF - 3.5), 0, out) * CFrame.Angles(0, side * math.pi / 2, 0)
			local seat =
				part(parent, "Seat", seatFrame * CFrame.new(0, SPOKE_FLOOR + 1, 0), Vector3.new(8, 2, 3), SEAT, "Seat")
			part(seat, "Back", seatFrame * CFrame.new(0, SPOKE_FLOOR + 2.5, 1.7), Vector3.new(8, 5, 0.4), SEAT)
			part(seat, "Trim", seatFrame * CFrame.new(0, SPOKE_FLOOR + 5.15, 1.7), Vector3.new(8.4, 0.3, 0.6), GOLD)
		end
	end -- The Core statue at the far end, on the carpet (its top 0.2 over the floor), facing the hub.
	LobbyDecor.coreStatue(parent, at(frame, 0, SPOKE_FLOOR + 0.2, LobbyDecor.STATUE_OUT))
end

local function styleWing(parent: Instance, frame: CFrame)
	local back = RIM + LENGTH
	-- The Style and Shop kiosks in the two bays, facing the hub; the mirror hangs 0.1 off the end wall between them.
	stall(
		parent,
		"StyleKiosk",
		at(frame, -BAY, 0, back - 14) * CFrame.Angles(0, math.pi, 0),
		SPOKE_FLOOR,
		"Cosmetics",
		"LobbyKiosk",
		"STYLE",
		"Palette"
	)
	stall(
		parent,
		"ShopKiosk",
		at(frame, BAY, 0, back - 14) * CFrame.Angles(0, math.pi, 0),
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

-- The training yard (players read WEAPON YARD; user 2026-11-06: its Training pad went, the Testing Range pad
-- covers it): the TrainingYard zone filling the wing past the gate (in it, players hold their weapon), and the
-- dummies near its end, facing the gate.
local function trainingYard(parent: Instance, frame: CFrame, gate: number, back: number)
	local start = gate + 2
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
		at(frame, 0, floorTop - 0.5, (RIM - 8 + back + WALL - 0.2) / 2),
		Vector3.new(2 * HALF + WALL - 0.2, 1, back + WALL - 0.2 - (RIM - 8)),
		SPOKE_LOOK
	)
	for _, side in { -1, 1 } do
		-- Two windows a side, onto the yard trees between the wings, and a lantern between them.
		wallBetween(
			wing,
			if side < 0 then "WallLeft" else "WallRight",
			at(frame, side * HALF, 0, gate).Position,
			at(frame, side * HALF, 0, back + WALL).Position,
			HEIGHT,
			{ { along = WINDOW_OUT[1] - gate, width = 10 }, { along = WINDOW_OUT[2] - gate, width = 10 } }
		)
		pillar(wing, "GatePillar", at(frame, side * HALF, 0, gate).Position, HUB_HEIGHT)
		pillar(wing, "CornerPillar", at(frame, side * HALF, 0, back + WALL / 2).Position)
		local face = at(frame, side * (HALF - WALL / 2), HEAD - 2, (WINDOW_OUT[1] + WINDOW_OUT[2]) / 2)
		lamp(wing, CFrame.lookAlong(face.Position, frame:VectorToWorldSpace(Vector3.new(-side, 0, 0))))
	end
	-- Over the archway, a wall up to the hub ceiling; then the roof, its planks either side of a glass strip with
	-- cross beams, from inside that wall to the end wall's back.
	part(
		wing,
		"ArchWall",
		at(frame, 0, (PILLAR_HEIGHT + 2 + HUB_HEIGHT) / 2, gate),
		Vector3.new(2 * HALF, HUB_HEIGHT - PILLAR_HEIGHT - 2, WALL),
		WALL_LOOK
	)
	local roofFrom, roofTo = gate, back + WALL
	local outer = HALF + WALL / 2
	for _, side in { -1, 1 } do
		part(
			wing,
			"Roof",
			at(frame, side * (outer + SKYLIGHT) / 2, HEIGHT + 0.5, (roofFrom + roofTo) / 2),
			Vector3.new(outer - SKYLIGHT, 1, roofTo - roofFrom),
			CEILING
		)
	end
	local skyFrom, skyTo = gate + 3, back - 1
	part(wing, "Roof", at(frame, 0, HEIGHT + 0.5, (roofFrom + skyFrom) / 2), Vector3.new(2 * SKYLIGHT, 1, 3), CEILING)
	part(
		wing,
		"Roof",
		at(frame, 0, HEIGHT + 0.5, (skyTo + roofTo) / 2),
		Vector3.new(2 * SKYLIGHT, 1, roofTo - skyTo),
		CEILING
	)
	glass(
		wing,
		"Skylight",
		at(frame, 0, HEIGHT + 0.5, (skyFrom + skyTo) / 2),
		Vector3.new(2 * SKYLIGHT + 0.4, 0.4, skyTo - skyFrom + 0.4)
	)
	for out = skyFrom + 5, skyTo - 3, 7 do
		part(wing, "RoofBeam", at(frame, 0, HEIGHT + 0.35, out), Vector3.new(2 * (HALF - WALL / 2), 1.7, 1), BEAM)
	end
	-- The end wall fits between the side walls' inner faces.
	wallBetween(
		wing,
		"WallEnd",
		at(frame, -(HALF - WALL / 2), 0, back + WALL / 2).Position,
		at(frame, HALF - WALL / 2, 0, back + WALL / 2).Position
	)
	-- The archway's beam runs into the gate pillars, a little thinner than them (no shared faces); its sign hangs 0.1
	-- in front of it, facing the hub.
	local beam = PILLAR - 0.4
	part(wing, "Arch", at(frame, 0, PILLAR_HEIGHT + 1, gate), Vector3.new(2 * HALF + beam, 2, beam), BEAM)
	local sign = part(
		wing,
		"Sign",
		at(frame, 0, PILLAR_HEIGHT - 0.6, gate - beam / 2 - 0.3) * CFrame.Angles(0, math.pi, 0),
		Vector3.new(16, 3.6, 0.4),
		SIGN_BOARD
	)
	sign:AddTag("LobbySign")
	sign:SetAttribute("Title", spec.title)
	-- Its banner hangs on the arch wall's hub face above the beam.
	LobbyWalls.banner(
		wing,
		at(frame, 0, 0, gate - WALL / 2) * CFrame.Angles(0, math.pi, 0),
		spec.banner.color,
		spec.banner.icon
	)
	if spec.icon then
		sign:SetAttribute("Icon", spec.icon)
	end
	if spec.note then
		sign:SetAttribute("Note", spec.note)
	end

	if spec.fill == "Range" then
		-- The test levels: the Testing Range in the left bay, a test map (Tinker's Keep, MapRules "Range") in
		-- the right. The Testing Range is for development (user 2026-11-13: new players found it confusing): its
		-- pad only in Studio and in a test build's private servers.
		if RunService:IsStudio() or Config.TEST_BUILD and game.PrivateServerOwnerId ~= 0 then
			queuePad(wing, frame, "Range", Color3.fromRGB(138, 90, 215), -BAY)
		end
		for _, info in MapRules.inSpoke("Range") do
			queuePad(wing, frame, "Survival", Color3.fromHex(info.color), BAY, nil, info.id)
		end
	elseif spec.fill == "Map" then
		-- An open map spoke: its group's maps' pads in its slots, in unlock order, the rest locked.
		local maps = MapRules.inSpoke(spec.name)
		for slot = 1, Config.MAP_PADS do
			local info = maps[slot]
			if info then
				local side, out = slotSpot(slot)
				queuePad(wing, frame, "Survival", Color3.fromHex(info.color), side, out, info.id, true)
			else
				lockedSlot(wing, frame, slot)
			end
		end
	elseif spec.fill == "Modes" then
		-- The Weekly Challenge in the left bay, Endless in the right.
		queuePad(wing, frame, "Challenge", Color3.fromRGB(230, 170, 50), -BAY)
		queuePad(wing, frame, "Endless", Color3.fromRGB(150, 80, 220), BAY)
	elseif spec.fill == "Vip" then
		vipLounge(wing, frame)
		-- The VIP gate, where a closed spoke's gate stands (the lounge's carpet starts behind it).
		local vipGate = part(
			wing,
			"VipGate",
			at(frame, 0, floorTop + (HEIGHT - 1 - floorTop) / 2, gate + 6),
			Vector3.new(2 * HALF - WALL + 0.4, HEIGHT - 1 - floorTop, 1),
			VIP_GATE
		)
		vipGate.Transparency = 0.2
		vipGate:AddTag("VipGate")
	elseif spec.fill == "Style" then
		styleWing(wing, frame)
	elseif spec.fill == "Training" then
		trainingYard(wing, frame, gate, back)
	else
		shutter(wing, frame, floorTop, gate + 6)
	end
end

-- The hub's wall between spoke `a`'s right gate pillar and spoke `b`'s left one: a window onto the yard tree
-- between the two wings, a lantern over it. And that tree's spot (Scenery plants it, client side), as big as
-- fits clear of both wings and the hub ceiling's edge.
local function rim(a: Spoke, b: Spoke, index: number)
	local gate = math.sqrt(RIM * RIM - HALF * HALF)
	local from = at(spokeFrame(a.angle), HALF, 0, gate).Position
	local to = at(spokeFrame(b.angle), -HALF, 0, gate).Position
	local length = (to - from).Magnitude
	wallBetween(model, `Rim{a.name}`, from, to, HUB_HEIGHT, { { along = length / 2, width = 5 } })
	local middle = (from + to) / 2
	local inward = -Vector3.new(middle.X, 0, middle.Z).Unit
	lamp(model, CFrame.lookAlong(middle + inward * (WALL / 2) + Vector3.new(0, HEAD + 3, 0), inward))
	LobbyWalls.trophies(model, CFrame.lookAlong(middle + inward * (WALL / 2), inward), index)

	local half = math.rad(22.5)
	local spot = part(
		model,
		"TreeSpot",
		CFrame.new(polar(YARD_TREE, a.angle + 22.5) + Vector3.new(0, GROUND, 0)),
		Vector3.one,
		GRASS
	)
	spot.Transparency = 1
	spot.CanCollide, spot.CanQuery, spot.CanTouch = false, false, false
	local clearWings = YARD_TREE * math.sin(half) - (HALF + PILLAR) - 1
	spot:SetAttribute("Room", math.min(clearWings, YARD_TREE - (RIM + 3) - 1))
end

-- The hub's roof: a wooden ring ceiling from the rim in to the glass dome (a shell carved from a ball), the dome on
-- a brass ring, with brass ribs over it meeting at a cap.
local function roof()
	local base = HUB_HEIGHT + 1
	ring(model, "Ceiling", DOME - 0.6, RIM + 3, HUB_HEIGHT, base, CEILING)
	local function ball(radius: number): BasePart
		local b = part(Instance.new("Folder"), "Dome", CFrame.new(0, base, 0), Vector3.one * 2 * radius, GLASS);
		(b :: Part).Shape = Enum.PartType.Ball
		return b
	end
	local shell = ball(DOME)
	shell.Transparency = 0.75
	shell.CastShadow = false
	local below = part(
		Instance.new("Folder"),
		"Below",
		CFrame.new(0, base - DOME, 0),
		Vector3.new(2 * DOME + 2, 2 * DOME, 2 * DOME + 2),
		GLASS
	)
	carve(model, "Dome", shell, { ball(DOME - 0.6), below }, false)
	local dome = model:FindFirstChild("Dome") :: BasePart?
	if dome then
		dome.CanCollide, dome.CanQuery, dome.CanTouch = false, false, false
	end
	ring(model, "DomeRing", DOME - 0.8, DOME + 0.8, base, base + 1, BRASS)

	local ribs, segments = 16, 8
	local radius = DOME + 0.3
	local center = Vector3.new(0, base, 0)
	for i = 0, ribs - 1 do
		local out = polar(1, i * 360 / ribs)
		local function point(t: number): Vector3
			local up = t * math.pi / 2 / segments
			return center + (out * math.cos(up) + Vector3.yAxis * math.sin(up)) * radius
		end
		for k = 0, segments - 1 do
			local p0, p1 = point(k), point(k + 1)
			local middle = (p0 + p1) / 2
			local rib = part(
				model,
				"Rib",
				CFrame.lookAt(middle, p1, (middle - center).Unit),
				-- Neighbours overlap at their ends, so every other one is a little thinner (no shared side planes).
				Vector3.new(
					if k % 2 == 0 then 0.8 else 0.72,
					if k % 2 == 0 then 0.6 else 0.54,
					(p1 - p0).Magnitude + 0.3
				),
				BRASS
			)
			rib.CanCollide, rib.CanQuery = false, false
		end
	end
	local cap = part(model, "DomeCap", CFrame.new(center + Vector3.yAxis * radius), Vector3.one * 2.4, BRASS);
	(cap :: Part).Shape = Enum.PartType.Ball
	cap.CanCollide, cap.CanQuery = false, false
end

local function hub()
	disc(model, "Floor", RIM + 2, 0, 1.9, HUB_FLOOR)
	roof()
	part(model, "Grass", CFrame.new(0, GROUND - 0.5, 0), Vector3.new(380, 1, 380), GRASS)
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
	local board = part(model, "LeaderboardBoard", facing(157.5, 8), Vector3.new(16, 12, 0.8), BEAM)
	board.Transparency = 1
	board.CanCollide, board.CanQuery, board.CanTouch, board.CastShadow = false, false, false, false
	board:AddTag("LeaderboardBoard")
	LobbyPlay.build(model)
	LobbyClutter.build(model)
	LobbyLife.build(model)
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
	for _, problem in MapRules.problems() do
		warn(`[LobbyMap] {problem}`)
	end
	for i, spec in SPOKES do
		spoke(opened(spec))
		rim(spec, SPOKES[i % #SPOKES + 1], i)
	end
	model.Parent = workspace
	return model
end

return LobbyMap
