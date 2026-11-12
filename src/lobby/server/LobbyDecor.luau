--!strict
-- The lobby's decoration (DESIGN: Lobby, 0.5.4.4+), built into the lobby model by LobbyMap.
-- The Core statue (0.5.4.4, user 2026-11-06: in the VIP lounge, not the hub): at the lounge's far end, a marble
-- plinth in two tiers with gold caps, the Core's glowing crystal floating over it on a corner (like the match's
-- Core) and bronze goblins (the match Goblin's shape, EnemyLook) tumbling off it: one clings to an upper face, one
-- hangs from a corner by one hand, one falls head over heels beside it, one lies dazed on the carpet in front.
-- The crystal and the three on it are a `CoreStatue` model (its PrimaryPart `Pivot` at the crystal's middle; each
-- goblin a Model with a `Motion` attribute and an unseen PrimaryPart `Grip` it moves round), turned and posed on
-- each client. None of it collides but the plinth, so the client's poses never disagree with the server's.
local LobbyDecor = {}

type Look = { color: Color3, material: Enum.Material }
local function look(hex: string, material: Enum.Material): Look
	return { color = Color3.fromHex(hex), material = material }
end
local MARBLE = look("F2E6C8", Enum.Material.Marble)
local GOLD = look("E2B84A", Enum.Material.Metal)
local CORE = look("5AD7FF", Enum.Material.Neon) -- the match Core's own look (SandboxMap)
local BRONZE = look("8C6239", Enum.Material.Metal)
local POLISH = look("D9B25C", Enum.Material.Metal) -- the eyes, rubbed bright
local DARK = look("3A2A18", Enum.Material.Metal) -- pupils and mouth

-- The plinth, from the carpet's top: the base drum and its gold cap, the upper drum and its gold top (radius, top).
local BASE = { radius = 5.5, top = 1 }
local BASE_CAP = { radius = 5.7, top = 1.25, thick = 0.35 }
local UPPER = { radius = 4, top = 2.7 }
local UPPER_CAP = { radius = 3.2, top = 2.85, thick = 0.25 }
local CRYSTAL = 6 -- the cube's edge, as the match Core's
local FLOAT = 0.8 -- gap under its lowest corner (the client bobs it by less)
LobbyDecor.STATUE_OUT = 105 -- from the hub's centre along the VIP spoke (its end wall's face is at 115)
local GOBLIN = 1.9 -- a statue goblin's radius (the match Goblin's is 1.25)

-- Turns the cube so one body diagonal points straight up (the match Core component's TILT).
local TILT = CFrame.Angles(0, 0, math.atan(1 / math.sqrt(2))) * CFrame.Angles(-math.pi / 4, 0, 0)
local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis upright

local function part(parent: Instance, name: string, cframe: CFrame, size: Vector3, style: Look): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cframe
	p.Color, p.Material = style.color, style.material
	p.Parent = parent
	return p
end

-- Decor that only looks: no collisions, touches or ray hits.
local function ghost(p: BasePart)
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
end

-- A drum on `ground` of `radius` from `bottom` to `top` (up from the ground).
local function drum(
	parent: Instance,
	name: string,
	ground: CFrame,
	radius: number,
	bottom: number,
	top: number,
	style: Look
)
	local p = part(
		parent,
		name,
		ground * CFrame.new(0, (bottom + top) / 2, 0) * VERTICAL,
		Vector3.new(top - bottom, 2 * radius, 2 * radius),
		style
	)
	p.Shape = Enum.PartType.Cylinder
end

-- A wedge ear on `side` of a head (EnemyLook's), point out and up.
local function ear(side: number, at: Vector3, tilt: number): CFrame
	return CFrame.new(at)
		* CFrame.Angles(0, 0, side * tilt)
		* CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, side), Vector3.yAxis)
end

-- A goblin's size (radius) and looks: skin, belt and legs, eyes, pupils and mouth; `girth` > 1 rounds its belly
-- (a bigger torso sitting a little higher, the belt round it, the legs apart under it).
export type GoblinStyle = { radius: number, skin: Look, cloth: Look, eye: Look, dark: Look, girth: number? }
local STATUE_STYLE: GoblinStyle = { radius = GOBLIN, skin = BRONZE, cloth = BRONZE, eye = POLISH, dark = DARK }

-- A goblin, the match Goblin's shape (EnemyLook) with arms to its `hands` (-X hand first), in units of its radius,
-- body centre at `body` facing -Z; bronze unless `looks` says otherwise. `grip` (same units) is where its Grip part
-- sits, if it moves.
local function goblin(
	parent: Instance,
	body: CFrame,
	hands: { Vector3 },
	grip: Vector3?,
	motion: string?,
	looks: GoblinStyle?
): Model
	local model = Instance.new("Model")
	model.Name = "Goblin"
	local s = looks or STATUE_STYLE
	local r = s.radius
	local function piece(name: string, shape: Enum.PartType, size: Vector3, at: CFrame, style: Look)
		local p = part(model, name, body * CFrame.new(at.Position * r) * at.Rotation, size * r, style)
		p.Shape = shape
		ghost(p)
	end
	local function ball(name: string, diameter: number, at: Vector3, style: Look)
		piece(name, Enum.PartType.Ball, Vector3.one * diameter, CFrame.new(at), style)
	end
	-- The belly: a girth-1 goblin's torso is 0.95 across at -0.4, its belt 0.15 under the torso's middle.
	local girth = s.girth or 1
	local torso = 0.95 * girth
	local torsoY = -0.4 + (girth - 1) * 0.3
	local beltY = torsoY - 0.15
	local belt = 2 * math.sqrt((torso / 2) ^ 2 - 0.15 ^ 2) + 0.08
	ball("Torso", torso, Vector3.new(0, torsoY, 0), s.skin)
	piece("Belt", Enum.PartType.Cylinder, Vector3.new(0.14, belt, belt), CFrame.new(0, beltY, 0) * VERTICAL, s.cloth)
	for i, side in { -1, 1 } do
		piece(
			"Leg",
			Enum.PartType.Cylinder,
			Vector3.new(0.35, 0.22, 0.22),
			CFrame.new(side * 0.22 * girth, -0.85, 0) * VERTICAL,
			s.cloth
		)
		local shoulder = Vector3.new(side * 0.4, -0.25, 0)
		local hand = hands[i]
		local middle = (shoulder + hand) / 2
		piece(
			"Arm",
			Enum.PartType.Cylinder,
			Vector3.new((hand - shoulder).Magnitude, 0.14, 0.14),
			CFrame.lookAt(middle, hand) * CFrame.Angles(0, math.pi / 2, 0),
			s.skin
		)
		ball("Hand", 0.28, hand, s.skin)
		piece(
			"Ear",
			Enum.PartType.Wedge,
			Vector3.new(0.08, 0.32, 0.6),
			ear(side, Vector3.new(side * 0.72, 0.5, 0), 0.35),
			s.skin
		)
		ball("Eye", 0.3, Vector3.new(side * 0.2, 0.52, -0.47), s.eye)
		ball("Pupil", 0.135, Vector3.new(side * 0.2, 0.52, -0.584), s.dark)
	end
	ball("Head", 1.05, Vector3.new(0, 0.38, -0.05), s.skin)
	ball("Nose", 0.24, Vector3.new(0, 0.32, -0.6), s.skin)
	piece("Mouth", Enum.PartType.Block, Vector3.new(0.3, 0.05, 0.05), CFrame.new(0, 0.12, -0.5), s.dark)
	if grip and motion then
		local holder = part(model, "Grip", body * CFrame.new(grip * r), Vector3.one * 0.2, s.skin)
		holder.Transparency = 1
		ghost(holder)
		model.PrimaryPart = holder
		model:SetAttribute("Motion", motion)
	end
	model.Parent = parent
	return model
end

LobbyDecor.goblin = goblin

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z).Unit
end

-- The Core statue on `ground` (on the carpet's top, +Z toward the hub).
function LobbyDecor.coreStatue(parent: Instance, ground: CFrame)
	local plinth = Instance.new("Model")
	plinth.Name = "CorePlinth"
	-- Each piece runs a little into the one under it, so no two faces share a plane.
	drum(plinth, "Plinth", ground, BASE.radius, -0.1, BASE.top, MARBLE)
	drum(plinth, "PlinthCap", ground, BASE_CAP.radius, BASE_CAP.top - BASE_CAP.thick, BASE_CAP.top, GOLD)
	drum(plinth, "Plinth", ground, UPPER.radius, BASE_CAP.top - 0.1, UPPER.top, MARBLE)
	drum(plinth, "PlinthCap", ground, UPPER_CAP.radius, UPPER_CAP.top - UPPER_CAP.thick, UPPER_CAP.top, GOLD)
	plinth.Parent = parent

	local statue = Instance.new("Model")
	statue.Name = "CoreStatue"
	local half = CRYSTAL * math.sqrt(3) / 2
	local centre = ground * CFrame.new(0, UPPER_CAP.top + FLOAT + half, 0)
	local pivot = part(statue, "Pivot", centre, Vector3.one * 0.2, CORE)
	pivot.Transparency = 1
	ghost(pivot)
	statue.PrimaryPart = pivot
	local crystal = part(statue, "Crystal", centre * TILT, Vector3.one * CRYSTAL, CORE)
	ghost(crystal)
	local light = Instance.new("PointLight")
	light.Color = CORE.color
	light.Range = 20
	light.Brightness = 1.5
	light.Shadows = false
	light.Parent = crystal

	-- The corners, highest first: the top, the upper three, the lower three, the bottom.
	local c = centre.Position
	local corners: { Vector3 } = {}
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				table.insert(corners, crystal.CFrame:PointToWorldSpace(Vector3.new(x, y, z) * CRYSTAL / 2))
			end
		end
	end
	table.sort(corners, function(a, b)
		return a.Y > b.Y
	end)
	-- The upper face turned most toward the hub.
	local toHub = ground:VectorToWorldSpace(Vector3.zAxis)
	local face = Vector3.yAxis
	local best = -math.huge
	for _, axis in { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis } do
		for _, sign in { -1, 1 } do
			local n = crystal.CFrame:VectorToWorldSpace(axis * sign)
			if n.Y > 0 and flat(n):Dot(toHub) > best then
				face, best = n, flat(n):Dot(toHub)
			end
		end
	end
	local up = Vector3.yAxis
	local r = GOBLIN

	-- Clinging to that face near the top, head up the slope, hands on it over its head; rocks round its hands.
	local faceMiddle = c + face * CRYSTAL / 2
	local slope = (corners[1] - faceMiddle).Unit
	goblin(
		statue,
		CFrame.fromMatrix(faceMiddle + slope * 1.5 + face * 0.65 * r, slope:Cross(face), slope, face),
		{ Vector3.new(-0.45, 1.1, -0.4), Vector3.new(0.45, 1.05, -0.4) },
		Vector3.new(0, 1.1, -0.4),
		"Rock"
	)

	-- Hanging by its right hand from the upper corner furthest from that face, its body under the hand, facing in;
	-- swings side to side round the hand.
	local corner = corners[2]
	for i = 3, 4 do
		if (corners[i] - faceMiddle).Magnitude > (corner - faceMiddle).Magnitude then
			corner = corners[i]
		end
	end
	local outward = flat(corner - c)
	local handLocal = Vector3.new(0.8, 1.25, -0.2)
	local torso = Vector3.new(0, -0.4, 0)
	local reach = handLocal - torso
	local hang = CFrame.fromMatrix(Vector3.zero, up:Cross(outward), up, outward)
		* CFrame.Angles(0, 0, math.atan2(reach.X, reach.Y))
	local hand = corner + outward * 0.3 + up * 0.1
	goblin(
		statue,
		hang + (hand - hang:VectorToWorldSpace(handLocal * r)),
		{ Vector3.new(-0.65, -0.15, -0.2), handLocal },
		handLocal,
		"Swing"
	)

	-- Falling beside the crystal's lower half on the third side, arms flung out; tumbles head over heels.
	local third = -(flat(face) + outward).Unit
	local fall = c + third * 7 - up * 1.2
	goblin(
		statue,
		CFrame.fromMatrix(fall, up:Cross(third), up, third),
		{ Vector3.new(-0.75, 0.55, -0.1), Vector3.new(0.8, 0.45, 0.1) },
		Vector3.new(0, -0.1, 0),
		"Tumble"
	)
	statue.Parent = parent
	statue:AddTag("CoreStatue")

	-- Landed: on its back on the carpet in front, head toward +X, a little sunk in the pile.
	local lying = ground * CFrame.new(2.5, 0.475 * r - 0.03, BASE_CAP.radius + 2)
	goblin(
		plinth,
		CFrame.fromMatrix(lying.Position, -lying.ZVector, lying.XVector, -lying.YVector),
		{ Vector3.new(-0.85, -0.2, -0.1), Vector3.new(0.85, -0.1, -0.15) }
	)
end

return LobbyDecor
