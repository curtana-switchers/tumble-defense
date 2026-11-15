--!strict
-- What hangs on the hub's walls (DESIGN: Lobby, 0.5.4.6), called by LobbyMap with a frame on a wall's room face at
-- floor height (-Z into the room, +Y up):
-- - a banner over every archway (user 2026-11-06: all eight; closed ones grey with a lock): a cloth in the
--   spoke's colour with a point below, on a brass rod, its icon drawn by the client (`LobbyBanner`, Icon attribute);
-- - the trophy wall (user 2026-11-06: above the windows): two plaques on each wall stretch between the gates,
--   either side of its lantern, holding the bosses' heads, the Core skins' crystals, gold cups, crossed swords and
--   gear medals.
-- None of it collides (no climbing onto it). No two faces share a plane: the banner's point is thinner than its
-- cloth, a plaque's wood sits proud of its gold frame, and pieces on a plaque sink into it or stand off it.
local LobbyWalls = {}

type Look = { color: Color3, material: Enum.Material }
local function look(hex: string, material: Enum.Material): Look
	return { color = Color3.fromHex(hex), material = material }
end
local BRASS = look("CE9C42", Enum.Material.Metal)
local GOLD = look("E2B84A", Enum.Material.Metal)
local PLAQUE = look("5A3A26", Enum.Material.Wood)
local IRON = look("969BA5", Enum.Material.Metal)
local DARK_IRON = look("4A4A52", Enum.Material.Metal)
local GRIP = look("6E4A2E", Enum.Material.Fabric)
local TOOTH = look("F5F0DC", Enum.Material.SmoothPlastic)
local EYE = look("F5F0DC", Enum.Material.SmoothPlastic)
local PUPIL = look("1E1A16", Enum.Material.SmoothPlastic)
local HAIR = look("32281F", Enum.Material.SmoothPlastic)

-- The banner: cloth width and height (its top under the rod), its point's drop, the rod's height (y of its middle).
local BANNER = { width = 6, top = 23.05, cloth = 3.9, thick = 0.1, rod = 23.3 }
-- A plaque: middle height, how far each sits either side of the stretch's middle, its wood and gold frame.
local PLAQUE_AT = { y = 19.6, side = 3.3 }
local WOOD_SIZE = Vector3.new(2.6, 3.1, 0.25)
local FRAME_SIZE = Vector3.new(2.8, 3.3, 0.15)
local FRONT = 0.3 -- a plaque's wood front, off the wall

-- Each wall stretch's two trophies, left then right seen from the room, in the order LobbyMap builds the stretches
-- (after spokes 0°, 45°, …: the first is behind the workshop corner, the last behind the Loadout stall, both in front
-- of the spawn).
-- A trophy: a boss kind (SiegeTroll, GoblinWarchief, SiegeEngine), a Core skin (CORES) or Cup, Swords, Medal.
type Trophy = string
local TROPHIES: { { Trophy } } = {
	{ "SiegeEngine", "ChampionCore" },
	{ "Cup", "Swords" },
	{ "Medal", "Cup" },
	{ "Core", "Swords" },
	{ "Cup", "Medal" },
	{ "GildedCore", "Swords" },
	{ "Medal", "Cup" },
	{ "SiegeTroll", "GoblinWarchief" },
}
local CORES: { [Trophy]: Look } = {
	Core = look("5AD7FF", Enum.Material.Neon), -- the match Core's own look
	GildedCore = look("FFCD50", Enum.Material.Neon), -- Config.COSMETICS Gilded Core
	ChampionCore = look("FFF5D7", Enum.Material.Neon), -- Champion Core
}
-- Turns a cube so one body diagonal points straight up (the match Core's tilt).
local TILT = CFrame.Angles(0, 0, math.atan(1 / math.sqrt(2))) * CFrame.Angles(-math.pi / 4, 0, 0)
local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis upright
local FACING = CFrame.Angles(0, math.pi / 2, 0) -- turns a Cylinder's X axis out of the wall

local function part(
	parent: Instance,
	name: string,
	cframe: CFrame,
	size: Vector3,
	style: Look,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cframe
	p.Color, p.Material = style.color, style.material
	if shape then
		p.Shape = shape
	end
	p.Parent = parent
	return p
end

local function ball(parent: Instance, name: string, at: CFrame, radius: number, style: Look): Part
	return part(parent, name, at, Vector3.one * 2 * radius, style, Enum.PartType.Ball)
end

-- A banner over an archway: `wall` on the arch wall's room face at floor height; `color` a hex, `icon` an Icons
-- kind (drawn by the client).
function LobbyWalls.banner(parent: Instance, wall: CFrame, color: string, icon: string)
	local model = Instance.new("Model")
	model.Name = "Banner"
	local cloth = look(color, Enum.Material.Fabric)
	local z = -(0.05 + BANNER.thick / 2) -- its back 0.05 off the wall
	local middle = wall * CFrame.new(0, BANNER.top - BANNER.cloth / 2, z)
	local face = part(model, "Cloth", middle, Vector3.new(BANNER.width, BANNER.cloth, BANNER.thick), cloth)
	face:SetAttribute("Icon", icon)
	face:AddTag("LobbyBanner")
	-- The point: a square turned on its corner, thinner than the cloth so its faces hide inside it where they meet.
	local side = BANNER.width / math.sqrt(2)
	part(
		model,
		"Point",
		wall * CFrame.new(0, BANNER.top - BANNER.cloth, z) * CFrame.Angles(0, 0, math.pi / 4),
		Vector3.new(side, side, BANNER.thick - 0.02),
		cloth
	)
	part(
		model,
		"Hem",
		wall * CFrame.new(0, BANNER.top - 0.13, z), -- its top 0.02 over the cloth's
		Vector3.new(BANNER.width + 0.1, 0.3, BANNER.thick + 0.04),
		GOLD
	)
	local rodZ = -0.4
	part(
		model,
		"Rod",
		wall * CFrame.new(0, BANNER.rod, rodZ),
		Vector3.new(BANNER.width + 1.4, 0.3, 0.3),
		BRASS,
		Enum.PartType.Cylinder
	)
	for _, x in { -1, 1 } do
		ball(model, "Finial", wall * CFrame.new(x * (BANNER.width / 2 + 0.85), BANNER.rod, rodZ), 0.28, GOLD)
		part(
			model,
			"RodBracket",
			wall * CFrame.new(x * (BANNER.width / 2 + 0.3), BANNER.rod, -0.27),
			Vector3.new(0.22, 0.22, 0.54),
			BRASS
		)
	end
	model.Parent = parent
end

-- Two eyes on a head, `apart` either side of `at` (in the plaque's frame), looking out of the wall.
local function eyes(parent: Instance, at: CFrame, apart: number, size: number)
	for _, side in { -1, 1 } do
		local eye = at * CFrame.new(side * apart, 0, 0)
		ball(parent, "Eye", eye, size / 2, EYE)
		ball(parent, "Pupil", eye * CFrame.new(0, 0, -size * 0.38), size * 0.45 / 2, PUPIL)
	end
end

-- Boss heads, as the match bosses' (EnemyLook), mounted on the plaque's front `front` (-Z out of it).
local function trollHead(parent: Instance, front: CFrame)
	local skin = look("7C8A5A", Enum.Material.SmoothPlastic)
	local head = front * CFrame.new(0, 0.05, -0.55)
	ball(parent, "Head", head, 0.85, skin)
	ball(parent, "Nose", head * CFrame.new(0, -0.08, -0.72), 0.32, skin)
	part(parent, "Jaw", head * CFrame.new(0, -0.5, -0.5), Vector3.new(1.1, 0.36, 0.5), skin)
	part(parent, "Brow", head * CFrame.new(0, 0.38, -0.66), Vector3.new(1.05, 0.18, 0.2), HAIR)
	eyes(parent, head * CFrame.new(0, 0.17, -0.7), 0.3, 0.3)
	for _, side in { -1, 1 } do
		part(
			parent,
			"Tusk",
			head * CFrame.new(side * 0.34, -0.32, -0.78),
			Vector3.new(0.14, 0.4, 0.16),
			TOOTH,
			Enum.PartType.Wedge
		)
		ball(parent, "Ear", head * CFrame.new(side * 0.82, 0.1, 0.05), 0.24, skin)
	end
	-- Moss on top with a red-capped mushroom.
	ball(parent, "Moss", head * CFrame.new(0.2, 0.72, 0.1), 0.42, look("3C6930", Enum.Material.Grass))
	part(
		parent,
		"Mushroom",
		head * CFrame.new(0.3, 1.1, 0.05) * VERTICAL,
		Vector3.new(0.3, 0.12, 0.12),
		TOOTH,
		Enum.PartType.Cylinder
	)
	ball(parent, "MushroomCap", head * CFrame.new(0.3, 1.27, 0.05), 0.2, look("C8372D", Enum.Material.SmoothPlastic))
end

local function warchiefHead(parent: Instance, front: CFrame)
	local skin = look("6EA046", Enum.Material.SmoothPlastic)
	local head = front * CFrame.new(0, -0.1, -0.5)
	ball(parent, "Head", head, 0.8, skin)
	ball(parent, "Nose", head * CFrame.new(0, -0.05, -0.76), 0.2, skin)
	part(parent, "Mouth", head * CFrame.new(0, -0.3, -0.7), Vector3.new(0.38, 0.07, 0.1), HAIR)
	eyes(parent, head * CFrame.new(0, 0.15, -0.62), 0.24, 0.32)
	for _, side in { -1, 1 } do
		-- Long ears out to the sides.
		part(
			parent,
			"Ear",
			head
				* CFrame.new(side * 0.95, 0.15, 0)
				* CFrame.Angles(0, 0, -side * 0.35)
				* CFrame.Angles(0, side * math.pi / 2, 0),
			Vector3.new(0.1, 0.4, 0.75),
			skin,
			Enum.PartType.Wedge
		)
		part(
			parent,
			"Horn",
			head * CFrame.new(side * 0.5, 0.95, -0.05) * CFrame.Angles(0, 0, -side * 0.4),
			Vector3.new(0.14, 0.55, 0.22),
			TOOTH,
			Enum.PartType.Wedge
		)
	end
	-- His horned iron helmet.
	ball(parent, "Helmet", head * CFrame.new(0, 0.42, 0.06), 0.7, IRON)
end

local function engineHead(parent: Instance, front: CFrame)
	local skin = look("AF8255", Enum.Material.SmoothPlastic)
	local head = front * CFrame.new(0, 0, -0.55)
	ball(parent, "Head", head, 0.9, skin)
	ball(parent, "Nose", head * CFrame.new(0, -0.05, -0.82), 0.26, skin)
	part(parent, "Underbite", head * CFrame.new(0, -0.55, -0.48), Vector3.new(1.2, 0.34, 0.55), skin)
	for _, side in { -1, 1 } do
		part(
			parent,
			"Tooth",
			head * CFrame.new(side * 0.3, -0.3, -0.77),
			Vector3.new(0.16, 0.26, 0.12),
			TOOTH,
			Enum.PartType.Wedge
		)
		ball(parent, "Ear", head * CFrame.new(side * 0.88, 0, 0.05), 0.22, skin)
	end
	eyes(parent, head * CFrame.new(0, 0.2, -0.76), 0.3, 0.26)
	-- A riveted iron cap, as the Siege Engine's driver wears.
	part(
		parent,
		"Cap",
		head * CFrame.new(0, 0.62, 0.02) * VERTICAL,
		Vector3.new(0.4, 1.5, 1.5),
		DARK_IRON,
		Enum.PartType.Cylinder
	)
	for i = 0, 5 do
		local turn = head * CFrame.new(0, 0.62, 0.02) * CFrame.Angles(0, i * math.pi / 3, 0)
		ball(parent, "Rivet", turn * CFrame.new(0, 0, -0.76), 0.08, BRASS)
	end
end

-- A Core skin's crystal on a gold bracket.
local function crystal(parent: Instance, front: CFrame, style: Look)
	part(parent, "Bracket", front * CFrame.new(0, -0.75, -0.3), Vector3.new(0.9, 0.18, 0.6), GOLD)
	local cube = part(parent, "Crystal", front * CFrame.new(0, 0.05, -0.65) * TILT, Vector3.one * 1, style)
	cube.CastShadow = false
end

-- A gold cup on a little shelf.
local function cup(parent: Instance, front: CFrame)
	local shelf = front * CFrame.new(0, -0.95, -0.4)
	part(parent, "Shelf", shelf, Vector3.new(1.4, 0.16, 0.8), PLAQUE)
	local base = shelf * CFrame.new(0, 0.08, 0)
	part(
		parent,
		"CupFoot",
		base * CFrame.new(0, 0.1, 0) * VERTICAL,
		Vector3.new(0.2, 0.7, 0.7),
		GOLD,
		Enum.PartType.Cylinder
	)
	part(
		parent,
		"CupStem",
		base * CFrame.new(0, 0.45, 0) * VERTICAL,
		Vector3.new(0.5, 0.2, 0.2),
		GOLD,
		Enum.PartType.Cylinder
	)
	ball(parent, "CupBowl", base * CFrame.new(0, 1, 0), 0.5, GOLD)
	part(
		parent,
		"CupLip",
		base * CFrame.new(0, 1.3, 0) * VERTICAL,
		Vector3.new(0.12, 0.92, 0.92),
		GOLD,
		Enum.PartType.Cylinder
	)
	for _, side in { -1, 1 } do
		part(parent, "CupHandle", base * CFrame.new(side * 0.55, 1.05, 0), Vector3.new(0.12, 0.45, 0.12), GOLD)
	end
end

-- Two swords crossed over the plaque, at different depths so they never share a plane.
local function swords(parent: Instance, front: CFrame)
	for i, side in { -1, 1 } do
		local tilt = front * CFrame.new(0, 0, -0.06 - i * 0.07) * CFrame.Angles(0, 0, side * math.rad(38))
		part(parent, "Blade", tilt * CFrame.new(0, 0.25, 0), Vector3.new(0.18, 2.3, 0.05), IRON)
		part(parent, "Guard", tilt * CFrame.new(0, -0.95, 0), Vector3.new(0.7, 0.12, 0.08), BRASS)
		part(parent, "Grip", tilt * CFrame.new(0, -1.22, 0), Vector3.new(0.14, 0.42, 0.1), GRIP)
	end
end

-- A big brass gear medal with a darker hub, facing out.
local function medal(parent: Instance, front: CFrame)
	local disc = front * CFrame.new(0, 0, -0.08)
	part(parent, "Medal", disc * FACING, Vector3.new(0.12, 1.5, 1.5), GOLD, Enum.PartType.Cylinder)
	for i = 0, 7 do
		local turn = disc * CFrame.Angles(0, 0, i * math.pi / 4)
		part(parent, "Tooth", turn * CFrame.new(0, 0.8, 0), Vector3.new(0.3, 0.3, 0.1), GOLD)
	end
	part(
		parent,
		"MedalHub",
		disc * CFrame.new(0, 0, -0.04) * FACING,
		Vector3.new(0.12, 0.6, 0.6),
		DARK_IRON,
		Enum.PartType.Cylinder
	)
end

local BUILD: { [Trophy]: (Instance, CFrame) -> () } = {
	SiegeTroll = trollHead,
	GoblinWarchief = warchiefHead,
	SiegeEngine = engineHead,
	Cup = cup,
	Swords = swords,
	Medal = medal,
}

-- The two trophies of wall stretch `index` (1-8): `wall` on the stretch's room face at floor height, at its middle.
function LobbyWalls.trophies(parent: Instance, wall: CFrame, index: number)
	local pair = TROPHIES[(index - 1) % #TROPHIES + 1]
	local model = Instance.new("Model")
	model.Name = "Trophies"
	for i, trophy in pair do
		-- The frame looks into the room, so its +X is the room's left.
		local at = wall * CFrame.new((if i == 1 then 1 else -1) * PLAQUE_AT.side, PLAQUE_AT.y, 0)
		part(model, "PlaqueFrame", at * CFrame.new(0, 0, -FRAME_SIZE.Z / 2), FRAME_SIZE, GOLD)
		part(model, "Plaque", at * CFrame.new(0, 0, -(FRONT - WOOD_SIZE.Z / 2)), WOOD_SIZE, PLAQUE)
		local front = at * CFrame.new(0, 0, -FRONT)
		local core = CORES[trophy]
		if core then
			crystal(model, front, core)
		elseif BUILD[trophy] then
			BUILD[trophy](model, front)
		else
			warn(`LobbyWalls: no trophy {trophy}`)
		end
	end
	model.Parent = parent
end

return LobbyWalls
