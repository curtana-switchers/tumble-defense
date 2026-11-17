--!strict
-- Cathedral Gardens (DESIGN: Maps), built in code when the match server starts. BLOCKOUT 3 (rework 2026-11-10,
-- directed by the user): flat colours, no dressing yet.
-- The Cathedral (blue, roofed) stands in the middle of spacious lawns, ringed by tall iron fences instead of walls.
-- Its only way in is the South Door (24 studs wide, narrowed 2026-11-12); inside, well-spaced pews (brown) stand in the nave and two side ramps climb
-- to the raised Stage (orange) holding the Core, the shop in the apse behind it. A low gallery over the door's inner
-- side deepens its passage so ceiling traps of any size fit above the doorway.
-- The Graveyard fills the north (laid out by the user): grave fields (dark green turf, spaced headstones) on the grass,
-- a cobblestone path from each north gate straight down to its fence gap, and one across between them. Short fences
-- run from the Cathedral's sides to the border fence, each with one gap: the chokepoints between the Graveyard and the
-- south lawns.
-- Lanes: 1 (north-west gate) and 2 (north-east gate) are the primary lanes, through the Graveyard, the chokepoints and
-- round to the South Door. 3 (west gate) and 4 (east gate), low on the side fences, join them on the south lawns.
-- Each gate has a tomb entrance behind it. Tumble Pits run along both sides of the Cathedral from the short fences
-- to its south end; two pillars stand on the Stage either side of the Core (both marked by the user).
-- The sub-core (user 2026-11-12; redesigned the same day: was a solid crypt the crystal floated on, too high to hit)
-- is a crystal over a low pedestal just before the South Door: two hedges a row out from the Cathedral's front (so its
-- wall stays buildable) close the lawn but for a 4-cell gap, and every route passes the pedestal at the gap's mouth,
-- where melee enemies stop to hit the crystal. It holds lanes 3 and 4 shut until they shatter it.
-- x -120..120, z -120..120 (z +north). Layout: MapPlan, read the rows below as a top-down picture.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local MapKit = require(script.Parent.MapKit)
local MapPlan = require(script.Parent.MapPlan)
local SeeOnly = require(game:GetService("ReplicatedStorage").Shared.SeeOnly)

local ID = "CathedralGardens"
local WEST, NORTH = -120, 120
local NAVE_ROOF = 32 -- underside of the Cathedral's roof (high enough that the Core's chandelier clears it)
local CHURCH_WALL = NAVE_ROOF + 3 -- its walls (a stud over its 2-thick roof)
local CURB = 2 -- the fence's stone curb (too low for a trap grid)
local FENCE = 16 -- the border fence's top
local FENCE_BLOCK = 64 -- its unseen wall's top: higher than any jump or knock
local SHORT = 8 -- the short fences' top
local STAGE = 8 -- the Stage's floor: two rows of wall grid on its front (6 until 0.9.44.0)
local PEW = 3 -- the pews' top (too low for a trap grid)
local GRAVE_TOP = 1 -- a grave plot's raised turf (too low for a trap grid)
local CELLAR = 14 -- a gate cellar's top
local CORE_Z = 36
local DOOR_TOP = 18 -- the South Door's opening; its passage (lintel and gallery) has a 2-deep ceiling grid there
local PLINTH = 2 -- the sub-core's pedestal top: low, so the crystal over it floats at enemy height (a Goblin's head)
local HEDGE = 8 -- the hedges before the South Door: two rows of wall grid each side, for 2x2 traps (4 until 0.9.40.0)

-- Looks: pale limestone Cathedral with a dark slate roof, marble chancel, oak pews; dusky lawns, mossy grave turf.
local look = MapKit.look
local LAWN = look("6A9450", Enum.Material.Grass)
local NAVE = look("8C8479", Enum.Material.Slate) -- the nave's flagstones
local CHURCH = look("B3AB9C", Enum.Material.Limestone)
local STONE = look("A39C8F", Enum.Material.Limestone)
local IRON = look("2B2B30", Enum.Material.Metal)
local ROOFS = look("4A4F58", Enum.Material.Slate)
local TRIM = look("7A746C", Enum.Material.Slate)
local CORE = look("5AD8FF", Enum.Material.Neon)
local CRYPT_LOOK = look("5C5866", Enum.Material.Slate)
local HEDGES = look("3D6B2C", Enum.Material.LeafyGrass)
local GRAVE = look("3E5E35", Enum.Material.LeafyGrass)
local GRASS = look("587E46", Enum.Material.Grass)
local PATH = look("8E8A84", Enum.Material.Cobblestone)
local HEAD = look("A9A69E", Enum.Material.Slate)
local HEAD_PALE = look("C6C1B6", Enum.Material.Marble)
local STAGE_LOOK = look("D6CFC2", Enum.Material.Marble)
local PEWS = look("6B4428", Enum.Material.WoodPlanks)
local COBBLE = look("6F6B66", Enum.Material.Cobblestone)
local DARK = look("1C1B1A", Enum.Material.Slate)
local CARPET = look("8E2630", Enum.Material.Fabric)
local GOLD = look("D8B04A", Enum.Material.Metal)
local BARK = look("3B2E25", Enum.Material.Wood)
local FLAME = look("FFB347", Enum.Material.Neon)
local LAMP = look("FFD9A0", Enum.Material.Neon)
local LIGHT = Color3.fromRGB(255, 196, 130)
local FOREST_FLOOR = look("3A4A30", Enum.Material.Grass) -- matches Scenery's spooky ground
local GLASS = {
	look("3E5BA8", Enum.Material.Glass),
	look("9A3446", Enum.Material.Glass),
	look("C9A13B", Enum.Material.Glass),
	look("3F8A5C", Enum.Material.Glass),
}

local KEYS: { [string]: MapPlan.Key } = {
	F = { kind = "Solid", top = CURB, look = STONE }, -- the border fence's curb
	f = { kind = "Solid", top = CURB, look = STONE }, -- a short fence's curb
	["+"] = { kind = "Solid", top = CHURCH_WALL, look = CHURCH },
	g = { kind = "Floor", top = 0, look = LAWN },
	y = { kind = "Floor", top = 0, look = GRASS }, -- the Graveyard's grass
	w = { kind = "Floor", top = 0, look = PATH }, -- the cobblestone paths round its plots
	h = { kind = "Solid", top = GRAVE_TOP, look = GRAVE }, -- a grave plot (headstones: `headstones`)
	k = { kind = "Floor", top = 0, look = NAVE },
	p = { kind = "Solid", top = PEW, look = PEWS },
	s = { kind = "Floor", top = STAGE, look = STAGE_LOOK, cap = CHURCH },
	r = { kind = "Ramp", top = 0, look = STAGE_LOOK },
	o = { kind = "Pit", top = 0 },
	P = { kind = "Solid", top = NAVE_ROOF, look = STONE }, -- a pillar, up to the roof
	a = { kind = "Solid", top = PLINTH, look = CRYPT_LOOK }, -- the sub-core's pedestal
	H = { kind = "Solid", top = HEDGE, look = HEDGES }, -- the hedges before the South Door
}

-- col 0         1         2         3         4         5
--     012345678901234567890123456789012345678901234567890123456789
local ROWS = {
	"FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF", -- 0
	"FyyyyyyywwwyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyyywwwyyyyyyyF", -- 1
	"FyyyyyyywwwyyhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhyywwwyyyyyyyF", -- 2
	"FyyhhhhhwwwyyhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhyywwwhhhhhyyF", -- 3
	"FyyhhhhhwwwyyhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhyywwwhhhhhyyF", -- 4
	"FyyhhhhhwwwyyhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhyywwwhhhhhyyF", -- 5
	"FyyhhhhhwwwyyhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhyywwwhhhhhyyF", -- 6
	"FyyhhhhhwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwhhhhhyyF", -- 7
	"FyyhhhhhwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwwhhhhhyyF", -- 8
	"FyyhhhhhwwwyhhhhhhhhhhhhhhyyyyyyyyhhhhhhhhhhhhhhywwwhhhhhyyF", -- 9
	"FyyhhhhhwwwyhhhhhhhhhhhhhhyyyyyyyyhhhhhhhhhhhhhhywwwhhhhhyyF", -- 10
	"Fyyhhhhhwwwyhhhhhhhhhhhhhhy++++++yhhhhhhhhhhhhhhywwwhhhhhyyF", -- 11
	"Fyyhhhhhwwwyhhhhhhhhhhhhhhy+ssss+yhhhhhhhhhhhhhhywwwhhhhhyyF", -- 12
	"Fyyhhhhhwwwyhhhhhyyyyyyyyyy+ssss+yyyyyyyyyyhhhhhywwwhhhhhyyF", -- 13
	"Fyyyyyyywwwyhhhhhyyyyyyyyyy+ssss+yyyyyyyyyyhhhhhywwwyyyyyyyF", -- 14
	"Fyyhhhhhwwwyhhhhhy++++++++++ssss++++++++++yhhhhhywwwhhhhhyyF", -- 15
	"Fyyhhhhhwwwyhhhhhy+ssssssssssssssssssssss+yhhhhhywwwhhhhhyyF", -- 16
	"Fyyhhhhhwwwyhhhhhy+ssssssssssssssssssssss+yhhhhhywwwhhhhhyyF", -- 17
	"Fyyhhhhhwwwyhhhhhy+ssssssssssssssssssssss+yhhhhhywwwhhhhhyyF", -- 18
	"Fyyhhhhhwwwyhhhhhy+ssssssssssssssssssssss+yhhhhhywwwhhhhhyyF", -- 19
	"Fyyhhhhhwwwyhhhhhy+sssPPssssssssssssPPsss+yhhhhhywwwhhhhhyyF", -- 20
	"Fyyhhhhhwwwyhhhhhy+sssPPssssssssssssPPsss+yhhhhhywwwhhhhhyyF", -- 21
	"Fyyhhhhhwwwyhhhhhy+ssssssssssssssssssssss+yhhhhhywwwhhhhhyyF", -- 22
	"Fyyhhhhhwwwyhhhhhy+ssssssssssssssssssssss+yhhhhhywwwhhhhhyyF", -- 23
	"Fyyhhhhhwwwyhhhhhy+ssssssssssssssssssssss+yhhhhhywwwhhhhhyyF", -- 24
	"Fyyhhhhhwwwyhhhhhy+ssssssssssssssssssssss+yhhhhhywwwhhhhhyyF", -- 25
	"Fyyhhhhhwwwyhhhhhy+rrrssssssssssssssssrrr+yhhhhhywwwhhhhhyyF", -- 26
	"Fyyyyyyywwwyyyyyyy+rrrkkkkkkkkkkkkkkkkrrr+yyyyyyywwwyyyyyyyF", -- 27
	"Ffffffffgggfffffff+rrrkkkkkkkkkkkkkkkkrrr+fffffffgggfffffffF", -- 28
	"Fggggggggggggggggg+rrrkkkkkkkkkkkkkkkkrrr+gggggggggggggggggF", -- 29
	"Fggggggggggggggooo+kkkkkkkkkkkkkkkkkkkkkk+oooggggggggggggggF", -- 30
	"Fggggggggggggggooo+kkkkkkkkkkkkkkkkkkkkkk+oooggggggggggggggF", -- 31
	"Fggggggggggggggooo+kkkppppppkkkkppppppkkk+oooggggggggggggggF", -- 32
	"Fggggggggggggggooo+kkkkkkkkkkkkkkkkkkkkkk+oooggggggggggggggF", -- 33
	"Fggggggggggggggooo+kkkkkkkkkkkkkkkkkkkkkk+oooggggggggggggggF", -- 34
	"Fggggggggggggggooo+kkkkkkkkkkkkkkkkkkkkkk+oooggggggggggggggF", -- 35
	"Fggggggggggggggooo+kkkppppppkkkkppppppkkk+oooggggggggggggggF", -- 36
	"Fggggggggggggggooo+kkkkkkkkkkkkkkkkkkkkkk+oooggggggggggggggF", -- 37
	"Fggggggggggggggooo+kkkkkkkkkkkkkkkkkkkkkk+oooggggggggggggggF", -- 38
	"Fggggggggggggggooo+kkkkkkkkkkkkkkkkkkkkkk+oooggggggggggggggF", -- 39
	"Fggggggggggggggooo+kkkppppppkkkkppppppkkk+oooggggggggggggggF", -- 40
	"Fggggggggggggggooo+kkkkkkkkkkkkkkkkkkkkkk+oooggggggggggggggF", -- 41
	"Fggggggggggggggooo+kkkkkkkkkkkkkkkkkkkkkk+oooggggggggggggggF", -- 42
	"Fggggggggggggggooo+kkkkkkkkkkkkkkkkkkkkkk+oooggggggggggggggF", -- 43
	"Fggggggggggggggooo+kkkkkkkkkkkkkkkkkkkkkk+oooggggggggggggggF", -- 44
	"Fggggggggggggggooo+++++++++kkkkkk+++++++++oooggggggggggggggF", -- 45
	"FggggggggggggggoooggggggggggggggggggggggggoooggggggggggggggF", -- 46
	"FgggggggggggggggggHHHHHHHHHHggggHHHHHHHHHHgggggggggggggggggF", -- 47
	"FggggggggggggggggggggggggggggaaggggggggggggggggggggggggggggF", -- 48
	"FggggggggggggggggggggggggggggaaggggggggggggggggggggggggggggF", -- 49
	"FggggggggggggggggggggggggggggggggggggggggggggggggggggggggggF", -- 50
	"FggggggggggggggggggggggggggggggggggggggggggggggggggggggggggF", -- 51
	"FggggggggggggggggggggggggggggggggggggggggggggggggggggggggggF", -- 52
	"FggggggggggggggggggggggggggggggggggggggggggggggggggggggggggF", -- 53
	"FggggggggggggggggggggggggggggggggggggggggggggggggggggggggggF", -- 54
	"FggggggggggggggggggggggggggggggggggggggggggggggggggggggggggF", -- 55
	"FggggggggggggggggggggggggggggggggggggggggggggggggggggggggggF", -- 56
	"FggggggggggggggggggggggggggggggggggggggggggggggggggggggggggF", -- 57
	"FggggggggggggggggggggggggggggggggggggggggggggggggggggggggggF", -- 58
	"FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF", -- 59
}

-- Ceilings: { c0, r0, c1, r1, underside }.
local ROOFS_AT = {
	{ 19, 16, 40, 44, NAVE_ROOF }, -- the nave
	{ 28, 12, 31, 15, NAVE_ROOF }, -- the apse (the shop)
	{ 27, 44, 32, 45, DOOR_TOP }, -- the South Door's passage: under the lintel and the gallery just inside it
}

-- The gates' openings: the north ones at x ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬ÃƒÂ¢Ã¢â‚¬Å¾Ã‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã‚Â¦ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã¢â‚¬Â ÃƒÂ¢Ã¢â€šÂ¬Ã¢â€žÂ¢ÃƒÆ’Ã†â€™Ãƒâ€šÃ‚Â¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡Ãƒâ€šÃ‚Â¬ÃƒÆ’Ã¢â‚¬Â¦Ãƒâ€šÃ‚Â¡ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â±(GATE_N0..GATE_N1), the side ones at z GATE_S0..GATE_S1.
local GATE_N0, GATE_N1 = 76, 88
local GATE_S0, GATE_S1 = -102, -90
local EDGE = 120 -- the border fence's outer edge
local APRON = 30 -- forest floor beyond it

local CathedralGardensMap = {}

-- An iron fence on a curb from x0, z0 to x1, z1: a bar every 2 studs (none where `skip(u)`), two rails, and an unseen
-- wall to `top` so nothing gets over.
local function fenceRun(
	f: Instance,
	x0: number,
	z0: number,
	x1: number,
	z1: number,
	top: number,
	skip: ((number) -> boolean)?
)
	local blocker = MapKit.box(f, "FenceBlocker", x0, CURB, z0, x1, top, z1, IRON)
	blocker.Transparency = 1
	local alongX = x1 - x0 >= z1 - z0
	local mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
	for _, y in { CURB + (top - CURB) * 0.35, top - 1 } do
		if alongX then
			MapKit.ghost(MapKit.box(f, "Rail", x0, y - 0.3, mz - 0.15, x1, y + 0.3, mz + 0.15, IRON))
		else
			MapKit.ghost(MapKit.box(f, "Rail", mx - 0.15, y - 0.3, z0, mx + 0.15, y + 0.3, z1, IRON))
		end
	end
	local length = if alongX then x1 - x0 else z1 - z0
	for k = 0, length / 2 do
		local u = (if alongX then x0 else z0) + k * 2
		if skip and skip(u) then
			continue
		end
		local px, pz = if alongX then u else mx, if alongX then mz else u
		MapKit.ghost(MapKit.box(f, "Bar", px - 0.2, CURB, pz - 0.2, px + 0.2, top, pz + 0.2, IRON))
	end
end

-- A square stone post on the fence's curb, centred at x, z, `half` its half-width (a hair wider than the curb, so no
-- face lies in the curb's plane), from the curb to `top`, a stone ball on it.
local function fencePost(parent: Instance, x: number, z: number, half: number, top: number)
	MapKit.box(parent, "FencePost", x - half, CURB, z - half, x + half, top, z + half, STONE)
	local ball = math.min(half * 1.1, 2.2)
	local cap = MapKit.ghost(
		MapKit.part(parent, "PostBall", Vector3.new(x, top + ball / 2 - 0.1, z), Vector3.one * ball, nil, TRIM)
	) :: Part
	cap.Shape = Enum.PartType.Ball
end

-- The tall fence round the border (gaps across the gates), and a short one on every run of 'f' cells, with stone
-- posts at the border's corners and at each short run's ends.
local function fences(parent: Instance, plan: MapPlan.Plan)
	local f = MapKit.folder(parent, "Fence")
	local x0, z0, x1, z1 = MapPlan.rect(plan, 0, 0, plan.columns - 1, #ROWS - 1)
	local function northGap(u: number): boolean
		return math.abs(u) >= GATE_N0 and math.abs(u) <= GATE_N1
	end
	local function sideGap(u: number): boolean
		return u >= GATE_S0 and u <= GATE_S1
	end
	fenceRun(f, x0, z1 - 4, x1, z1, FENCE, northGap)
	fenceRun(f, x0, z0, x1, z0 + 4, FENCE)
	fenceRun(f, x0, z0 + 4, x0 + 4, z1 - 4, FENCE, sideGap)
	fenceRun(f, x1 - 4, z0 + 4, x1, z1 - 4, FENCE, sideGap)
	-- Unseen walls from the fence's top up to FENCE_BLOCK, so no player jumps or gets knocked out of the map (user
	-- 2026-11-10). They only collide: camera, build and hit rays pass through. An approved exception to "no invisible
	-- walls" (ROBLOX.md, Maps; user 2026-11-16).
	for _, s in
		{
			{ x0, z1 - 4, x1, z1 },
			{ x0, z0, x1, z0 + 4 },
			{ x0, z0 + 4, x0 + 4, z1 - 4 },
			{ x1 - 4, z0 + 4, x1, z1 - 4 },
		}
	do
		local wall = MapKit.box(f, "FenceBlockerHigh", s[1], FENCE, s[2], s[3], FENCE_BLOCK, s[4], IRON)
		wall.Transparency, wall.CanQuery, wall.CanTouch, wall.CastShadow = 1, false, false, false
	end
	-- A tall post in each corner of the border.
	for _, corner in { { x0 + 2, z0 + 2 }, { x0 + 2, z1 - 2 }, { x1 - 2, z0 + 2 }, { x1 - 2, z1 - 2 } } do
		fencePost(f, corner[1], corner[2], 2.25, FENCE + 2)
	end
	for r, text in ROWS do
		local c = 1
		while c <= #text do
			if string.sub(text, c, c) == "f" then
				local last = c
				while string.sub(text, last + 1, last + 1) == "f" do
					last += 1
				end
				local a, b, d, e = MapPlan.rect(plan, c - 1, r - 1, last - 1, r - 1)
				fenceRun(f, a, b, d, e, SHORT)
				-- A post at each end: a tall one in the border fence where the run meets it, else a short one in the
				-- run's end cell (beside a gap or against the Cathedral).
				local mz = (b + e) / 2
				for _, ending in { { a, a - 2, a + 2 }, { d, d + 2, d - 2 } } do
					local touchesBorder = ending[1] == x0 + 4 or ending[1] == x1 - 4
					if touchesBorder then
						fencePost(f, ending[2], mz, 2.25, FENCE + 2)
					else
						fencePost(f, ending[3], mz, 1.5, SHORT + 1.5)
					end
				end
				c = last + 1
			else
				c += 1
			end
		end
	end
end

-- A stone post either side of a gate in the fence: `v` is the fence's middle line.
local function gatePosts(parent: Instance, along: string, u0: number, u1: number, v: number)
	for _, u in { u0 - 1.5, u1 + 1.5 } do
		local p0 = MapKit.at(along, u - 1.5, CURB, v - 2)
		local p1 = MapKit.at(along, u + 1.5, FENCE + 2, v + 2)
		MapKit.box(parent, "GatePost", p0.X, p0.Y, p0.Z, p1.X, p1.Y, p1.Z, STONE)
		local urn = MapKit.ghost(
			MapKit.part(parent, "PostUrn", MapKit.at(along, u, FENCE + 3, v), Vector3.new(2.2, 2.2, 2.2), nil, TRIM)
		) :: Part
		urn.Shape = Enum.PartType.Ball
	end
end

-- A cobblestone tomb entrance behind a gate (looks only), from the fence's outer edge `outer` away from the map
-- (`out`): a stone frame round a dark mouth, then a mound sloping down to the ground, as if the way led underground.
local TOMB_SLOPE = 20 -- how far the mound runs back
local function cellar(parent: Instance, along: string, u0: number, u1: number, outer: number, out: number)
	local f = MapKit.folder(parent, "Cellar")
	local function slab(name: string, a: number, b: number, y0: number, y1: number, d0: number, d1: number, style)
		local v0, v1 = outer + out * d0, outer + out * d1
		local p0 = MapKit.at(along, a, y0, math.min(v0, v1))
		local p1 = MapKit.at(along, b, y1, math.max(v0, v1))
		MapKit.ghost(MapKit.box(f, name, p0.X, p0.Y, p0.Z, p1.X, p1.Y, p1.Z, style))
	end
	slab("CellarFrame", u0 - 3, u0, -2, CELLAR, 0, 3, COBBLE)
	slab("CellarFrame", u1, u1 + 3, -2, CELLAR, 0, 3, COBBLE)
	-- The mouth and lintel reach in over the curb to the gate's door (4 studs in, between the posts), and a stone head
	-- closes the gateway up to the posts' tops, so no gap shows between the gate and the tomb.
	slab("CellarLintel", u0, u1, 12, CELLAR, -4, 3, COBBLE)
	slab("CellarMouth", u0, u1, -2, 12, -4, 3, DARK)
	slab("GateHead", u0, u1, CELLAR, FENCE + 2, -4, 0, STONE)
	-- A wedge: full height against the frame, down to the ground at the far end (its front, -Z, points away).
	local away = MapKit.at(along, 0, 0, out)
	MapKit.ghost(
		MapKit.part(
			f,
			"CellarSlope",
			MapKit.at(along, (u0 + u1) / 2, (CELLAR - 2) / 2, outer + out * (3 + TOMB_SLOPE / 2)),
			Vector3.new(u1 - u0 + 6, CELLAR + 2, TOMB_SLOPE),
			CFrame.lookAt(Vector3.zero, away),
			COBBLE,
			nil,
			"WedgePart"
		)
	)
end

-- See-only dressing (BuildRules.blockDecor: under 0.6 off a face it blocks no cell).
local function decor(
	parent: Instance,
	name: string,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	style: MapKit.Look
): BasePart
	return MapKit.ghost(MapKit.box(parent, name, x0, y0, z0, x1, y1, z1, style))
end

-- A see-only part of any shape at `cframe`.
local function shape(
	parent: Instance,
	name: string,
	cframe: CFrame,
	size: Vector3,
	style: MapKit.Look,
	className: string?,
	form: Enum.PartType?
): BasePart
	local p = MapKit.ghost(MapKit.part(parent, name, Vector3.zero, size, nil, style, nil, className))
	p.CFrame = cframe
	if form then
		(p :: Part).Shape = form
	end
	return p
end

-- Dressing people bump into (headstones, pew backs, the mausoleum, tree trunks): solid like a wall (SeeOnly.solid).
-- All of it stands off enemy routes (grave fields, pews, corners), but for the dais step, low enough to step onto.
local function solidify(p: BasePart): BasePart
	return SeeOnly.solid(p)
end

local function prop(
	parent: Instance,
	name: string,
	x0: number,
	y0: number,
	z0: number,
	x1: number,
	y1: number,
	z1: number,
	style: MapKit.Look
): BasePart
	return solidify(decor(parent, name, x0, y0, z0, x1, y1, z1, style))
end

local function glow(p: BasePart, range: number, brightness: number)
	p.CastShadow = false
	local light = Instance.new("PointLight")
	light.Range, light.Brightness, light.Color = range, brightness, LIGHT
	light.Parent = p
end

-- Grave fields' headstones: every other row and column (counted from the nearer side, so both halves match), in three
-- kinds (round-topped, cross, low slab) taken in turn; none under the mausoleum (x -12..12 in rows 2-5).
local function headstones(parent: Instance, plan: MapPlan.Plan)
	local f = MapKit.folder(parent, "Headstones")
	local y = GRAVE_TOP
	for r, text in ROWS do
		for c = 1, #text do
			local mirrored = math.min(c - 1, #text - c)
			if string.sub(text, c, c) == "h" and r % 2 == 0 and mirrored % 2 == 1 then
				local x0, z0, x1, z1 = MapPlan.rect(plan, c - 1, r - 1, c - 1, r - 1)
				local x, z = (x0 + x1) / 2, (z0 + z1) / 2
				if math.abs(x) < 12 and r <= 6 then
					continue
				end
				local kind = (r // 2 + mirrored // 2) % 3
				if kind == 0 then
					prop(f, "Headstone", x - 1.2, y, z - 0.4, x + 1.2, y + 2.6, z + 0.4, HEAD)
					solidify(
						shape(
							f,
							"HeadstoneTop",
							CFrame.new(x, y + 2.6, z) * CFrame.Angles(0, math.pi / 2, 0),
							Vector3.new(0.7, 2.4, 2.4),
							HEAD,
							"Part",
							Enum.PartType.Cylinder
						)
					)
				elseif kind == 1 then
					prop(f, "Cross", x - 0.3, y, z - 0.3, x + 0.3, y + 4, z + 0.3, HEAD_PALE)
					prop(f, "CrossArm", x - 1.2, y + 2.6, z - 0.25, x + 1.2, y + 3.2, z + 0.25, HEAD_PALE)
				else
					prop(f, "GraveSlab", x - 1.4, y, z - 0.5, x + 1.4, y + 1.6, z + 0.5, HEAD)
					decor(f, "GraveMound", x - 1.1, y, z - 1.9, x + 1.1, y + 0.4, z - 0.5, GRAVE)
				end
			end
		end
	end
end

-- The mausoleum in the middle of the north grave field: a stone house with a columned porch, a gabled slate roof and
-- a dark door, facing the Cathedral.
local function mausoleum(parent: Instance)
	local f = MapKit.folder(parent, "Mausoleum")
	local y = GRAVE_TOP
	prop(f, "Steps", -9, y, 96.5, 9, y + 0.5, 99, TRIM)
	prop(f, "Body", -9, y, 99, 9, y + 10, 110, STONE)
	decor(f, "Door", -2.5, y + 0.5, 98.8, 2.5, y + 7, 99, DARK)
	for _, x in { -7.5, -3.5, 3.5, 7.5 } do
		prop(f, "Column", x - 0.6, y + 0.5, 97, x + 0.6, y + 10, 98.2, HEAD_PALE)
	end
	prop(f, "Entablature", -9.5, y + 10, 96.5, 9.5, y + 11, 110.5, TRIM)
	for _, side in { -1, 1 } do
		-- Each half of the roof: a wedge falling away from the ridge (its front, -Z, toward the eave).
		solidify(
			shape(
				f,
				"Roof",
				CFrame.lookAt(Vector3.new(side * 4.75, y + 13, 103.5), Vector3.new(side * 10, y + 13, 103.5)),
				Vector3.new(14, 4, 9.5),
				ROOFS,
				"WedgePart"
			)
		)
	end
	decor(f, "Ridge", -0.3, y + 15, 96.5, 0.3, y + 15.4, 110.5, TRIM)
end

-- A bare dead tree: a trunk and three crooked branches.
local function deadTree(parent: Instance, x: number, z: number, turn: number)
	local f = MapKit.folder(parent, "DeadTree")
	prop(f, "Trunk", x - 0.7, 0, z - 0.7, x + 0.7, 9, z + 0.7, BARK)
	for i, b in { { 6, 0.7, 4.5 }, { 7.5, -0.8, 4 }, { 8.6, 0.5, 3.2 } } do
		local yaw = turn + i * 2.1
		local cf = CFrame.new(x, b[1], z) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(0, 0, b[2])
		shape(f, "Branch", cf * CFrame.new(b[3] / 2, 0, 0), Vector3.new(b[3], 0.45, 0.45), BARK)
	end
end

-- An iron lamp post with a warm lantern.
local function lampPost(parent: Instance, x: number, z: number)
	local f = MapKit.folder(parent, "LampPost")
	decor(f, "Foot", x - 0.6, 0, z - 0.6, x + 0.6, 0.5, z + 0.6, IRON)
	decor(f, "Pole", x - 0.2, 0.5, z - 0.2, x + 0.2, 9, z + 0.2, IRON)
	decor(f, "Cap", x - 0.8, 10.4, z - 0.8, x + 0.8, 10.8, z + 0.8, IRON)
	glow(decor(f, "Lantern", x - 0.5, 9, z - 0.5, x + 0.5, 10.4, z + 0.5, LAMP), 24, 1.4)
end

-- An iron chandelier hanging from the roof at x, z, its ring at y.
local function chandelier(parent: Instance, x: number, z: number, y: number)
	local f = MapKit.folder(parent, "Chandelier")
	decor(f, "Chain", x - 0.15, y, z - 0.15, x + 0.15, NAVE_ROOF, z + 0.15, IRON)
	decor(f, "Ring", x - 3, y - 0.3, z - 3, x + 3, y, z - 2.4, IRON)
	decor(f, "Ring", x - 3, y - 0.3, z + 2.4, x + 3, y, z + 3, IRON)
	decor(f, "Ring", x - 3, y - 0.3, z - 2.4, x - 2.4, y, z + 2.4, IRON)
	decor(f, "Ring", x + 2.4, y - 0.3, z - 2.4, x + 3, y, z + 2.4, IRON)
	for _, c in { { -2.7, -2.7 }, { 2.7, -2.7 }, { -2.7, 2.7 }, { 2.7, 2.7 } } do
		local cx, cz = x + c[1], z + c[2]
		decor(f, "Candle", cx - 0.2, y, cz - 0.2, cx + 0.2, y + 0.8, cz + 0.2, FLAME).CastShadow = false
	end
	glow(decor(f, "Glow", x - 0.2, y - 0.7, z - 0.2, x + 0.2, y - 0.4, z + 0.2, FLAME), 44, 1.3)
end

-- A tall iron candle stand on the Stage.
local function candelabra(parent: Instance, x: number, z: number)
	local f = MapKit.folder(parent, "Candelabra")
	local y = STAGE
	decor(f, "Foot", x - 0.7, y, z - 0.7, x + 0.7, y + 0.4, z + 0.7, IRON)
	decor(f, "Stem", x - 0.15, y + 0.4, z - 0.15, x + 0.15, y + 6, z + 0.15, IRON)
	decor(f, "Arms", x - 1.4, y + 6, z - 0.15, x + 1.4, y + 6.3, z + 0.15, GOLD)
	for _, dx in { -1.2, 0, 1.2 } do
		decor(f, "Candle", x + dx - 0.18, y + 6.3, z - 0.18, x + dx + 0.18, y + 7.2, z + 0.18, FLAME).CastShadow = false
	end
	glow(decor(f, "Glow", x - 0.1, y + 7.3, z - 0.1, x + 0.1, y + 7.5, z + 0.1, FLAME), 22, 1.2)
end

-- A pointed stained-glass window flat on a wall face (under 0.6 proud, so it blocks no trap cell): `along` the face,
-- centred at u, from y0 up, the face at v looking `out`.
local function window(
	parent: Instance,
	along: string,
	u: number,
	y0: number,
	v: number,
	out: number,
	glass: MapKit.Look
)
	local f = MapKit.folder(parent, "Window")
	local function panel(name: string, half: number, y1: number, y2: number, off0: number, off1: number, style)
		local a, b = v + out * off0, v + out * off1
		local p0 = MapKit.at(along, u - half, y1, math.min(a, b))
		local p1 = MapKit.at(along, u + half, y2, math.max(a, b))
		decor(f, name, p0.X, p0.Y, p0.Z, p1.X, p1.Y, p1.Z, style)
	end
	local function point(name: string, side: number, top: number, off0: number, off1: number, style)
		-- A square turned 45 degrees about the wall's normal, its lower half inside the panel below.
		local center = MapKit.at(along, u, top, v + out * (off0 + off1) / 2)
		local normal = MapKit.at(along, 0, 0, 1)
		local size = Vector3.new(side, side, off1 - off0)
		shape(f, name, CFrame.lookAt(center, center + normal) * CFrame.Angles(0, 0, math.pi / 4), size, style)
	end
	panel("Frame", 3, y0, y0 + 9, 0, 0.3, TRIM)
	point("FrameArch", 4.24, y0 + 9, 0, 0.28, TRIM)
	panel("Glass", 2.3, y0 + 0.6, y0 + 9, 0.05, 0.4, glass)
	point("GlassArch", 3.25, y0 + 9, 0.05, 0.38, glass)
	panel("Mullion", 0.15, y0 + 0.6, y0 + 9.6, 0.4, 0.5, TRIM)
end

-- The Cathedral: flat pilasters with pinnacles above the wall top along its sides, stained-glass windows inside and
-- out, a carved lintel and rose window over the South Door, a bell tower on each front corner, and inside a red
-- carpet up the aisle to the Stage, pew backs, chandeliers, candle stands and trims round the pillars and the dais.
local function dressCathedral(parent: Instance)
	local f = MapKit.folder(parent, "Cathedral")
	local top = CHURCH_WALL
	-- Side walls: outer faces at x = ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â±48, inner at ÃƒÆ’Ã†â€™Ãƒâ€ Ã¢â‚¬â„¢ÃƒÆ’Ã‚Â¢ÃƒÂ¢Ã¢â‚¬Å¡Ã‚Â¬Ãƒâ€¦Ã‚Â¡ÃƒÆ’Ã†â€™ÃƒÂ¢Ã¢â€šÂ¬Ã…Â¡ÃƒÆ’Ã¢â‚¬Å¡Ãƒâ€šÃ‚Â±44, from z -64 to 60.
	for side = -1, 1, 2 do
		for i, z in { -52, -36, -20, -4, 12, 28, 44 } do
			window(f, "Z", z, 11, side * 48, side, GLASS[(i - 1) % #GLASS + 1])
			window(f, "Z", z, if z > 12 then STAGE + 4 else 8, side * 44, -side, GLASS[(i + 1) % #GLASS + 1])
		end
		for _, z in { -44, -28, -12, 4, 20, 36, 52 } do
			local x0, x1 = if side < 0 then -48.5 else 48, if side < 0 then -48 else 48.5
			decor(f, "Pilaster", x0, 0, z - 1, x1, top, z + 1, TRIM)
			local x = side * 46
			decor(f, "Pinnacle", x - 1, top, z - 1, x + 1, top + 3, z + 1, TRIM)
			decor(f, "PinnacleTip", x - 0.5, top + 3, z - 0.5, x + 0.5, top + 5, z + 0.5, TRIM)
		end
	end
	-- The north wall's outer face (z 60, toward the Graveyard) and inner face (z 56, behind the Stage).
	for i, x in { -38, -22, 22, 38 } do
		window(f, "X", x, 11, 60, 1, GLASS[i])
		window(f, "X", x, STAGE + 4, 56, -1, GLASS[5 - i])
	end
	-- Behind the shop, in the apse.
	window(f, "X", 0, 11, 72, -1, GLASS[3])

	-- The South Door: a lintel over the passage's ceiling grid (its 2-thick slab, DOOR_TOP up), a rose window over it.
	decor(f, "DoorLintel", -12.2, DOOR_TOP + 2, -64.2, 12.2, top + 4, -59.8, CHURCH)
	decor(f, "LintelCornice", -13, top + 4, -64.6, 13, top + 5, -59.4, TRIM)
	-- The gallery over the door's inner side (its slab is the passage's ceiling grid): a balustrade on its edge.
	decor(f, "GalleryRail", -12, DOOR_TOP + 2, -56.5, 12, DOOR_TOP + 5, -56, TRIM)
	local rose = CFrame.new(0, top - 2, -64.3) * CFrame.Angles(0, math.pi / 2, 0)
	shape(f, "RoseFrame", rose, Vector3.new(0.3, 12, 12), TRIM, "Part", Enum.PartType.Cylinder)
	shape(f, "Rose", rose * CFrame.new(0.2, 0, 0), Vector3.new(0.2, 10, 10), GLASS[2], "Part", Enum.PartType.Cylinder)
	shape(
		f,
		"RoseHeart",
		rose * CFrame.new(0.35, 0, 0),
		Vector3.new(0.1, 3.5, 3.5),
		GLASS[3],
		"Part",
		Enum.PartType.Cylinder
	)
	for _, x in { -12.8, 12.2 } do
		decor(f, "DoorJamb", x, 0, -64.5, x + 0.6, DOOR_TOP, -64, TRIM)
	end

	-- Bell towers on the front corners, standing on the walls (above the roof).
	for side = -1, 1, 2 do
		local x0, x1 = if side < 0 then -48 else 40, if side < 0 then -40 else 48
		local cx = (x0 + x1) / 2
		decor(f, "Tower", x0, top, -64, x1, top + 14, -56, CHURCH)
		decor(f, "TowerCornice", x0 - 0.5, top + 14, -64.5, x1 + 0.5, top + 15, -55.5, TRIM)
		decor(f, "Belfry", cx - 1.2, top + 7, -64.3, cx + 1.2, top + 12, -64, DARK)
		decor(f, "Belfry", x0 - 0.3, top + 7, -61.2, x0, top + 12, -58.8, DARK)
		decor(f, "Belfry", x1, top + 7, -61.2, x1 + 0.3, top + 12, -58.8, DARK)
		for k, w in { 3, 2.2, 1.4, 0.7 } do
			local y = top + 15 + (k - 1) * 3
			decor(f, "Spire", cx - w, y, -60 - w, cx + w, y + 3, -60 + w, ROOFS)
		end
		decor(f, "SpireCross", cx - 0.2, top + 27, -60.2, cx + 0.2, top + 31, -59.8, GOLD)
		decor(f, "SpireCrossArm", cx - 1, top + 29.4, -60.25, cx + 1, top + 29.9, -59.75, GOLD)
	end

	-- Inside: the carpet from the door to the Stage and on up to the dais.
	decor(f, "Carpet", -4, 0, -64, 4, 0.1, 12, CARPET)
	decor(f, "CarpetEdge", -4.4, 0, -64, -4, 0.1, 12, GOLD)
	decor(f, "CarpetEdge", 4, 0, -64, 4.4, 0.1, 12, GOLD)
	decor(f, "StageCarpet", -4, STAGE, 12, 4, STAGE + 0.1, CORE_Z - 8, CARPET)
	prop(f, "DaisStep", -8, STAGE, CORE_Z - 8, 8, STAGE + 1, CORE_Z + 8, TRIM)
	decor(f, "StageEdge", -32, STAGE - 0.4, 11.6, 32, STAGE, 12, GOLD)
	-- Pew backs, on each pew's south edge (the congregation faces the Stage).
	for _, z in { -12, -28, -44 } do
		for _, x in { -32, 8 } do
			prop(f, "PewBack", x, PEW, z, x + 24, PEW + 2.5, z + 0.5, look("5A3820", Enum.Material.WoodPlanks))
		end
	end
	-- The pillars beside the Core: a foot and a capital.
	for _, x in { -32, 24 } do
		decor(f, "PillarFoot", x - 0.5, STAGE, 31.5, x + 8.5, STAGE + 0.5, 40.5, TRIM)
		decor(f, "PillarHead", x - 0.5, NAVE_ROOF - 1.5, 31.5, x + 8.5, NAVE_ROOF, 40.5, TRIM)
	end
	chandelier(f, 0, -12, 22)
	chandelier(f, 0, -40, 22)
	chandelier(f, 0, CORE_Z, 25)
	candelabra(f, -12, CORE_Z - 6)
	candelabra(f, 12, CORE_Z - 6)
end

-- A stone lip round each Tumble Pit's open sides (the Cathedral's wall closes the rest).
local function dressPits(parent: Instance)
	local f = MapKit.folder(parent, "PitLips")
	for side = -1, 1, 2 do
		local inner, outer = side * 48, side * 60
		local lo, hi = math.min(inner, outer), math.max(inner, outer)
		local outerLip = if side < 0 then outer - 0.6 else outer
		decor(f, "PitLip", outerLip, 0, -68.6, outerLip + 0.6, 0.3, 0.6, TRIM)
		decor(f, "PitLip", lo, 0, 0, hi, 0.3, 0.6, TRIM)
		decor(f, "PitLip", lo, 0, -68.6, hi, 0.3, -68, TRIM)
		local innerLip = if side < 0 then inner else inner - 0.6
		decor(f, "PitLip", innerLip, 0, -68, innerLip + 0.6, 0.3, -64, TRIM)
	end
end

-- The hedges before the South Door (rows `H`, x 8..48 each side, z -72..-68): a clipped topiary ball on each end,
-- inside its footprint; and the sub-core's pedestal (`a`, x -4..4, z -80..-72) gets a slate cap set in from its edges
-- and a step round its foot. All see-only, so lanes and building are untouched.
local function dressSubCore(parent: Instance)
	local f = MapKit.folder(parent, "SubCoreGrounds")
	for side = -1, 1, 2 do
		for _, x in { 10, 46 } do
			shape(
				f,
				"Topiary",
				CFrame.new(side * x, HEDGE + 1, -70),
				Vector3.one * 2.6,
				HEDGES,
				"Part",
				Enum.PartType.Ball
			)
		end
	end
	decor(f, "PlinthCap", -3.6, PLINTH, -79.6, 3.6, PLINTH + 0.3, -72.4, TRIM)
	decor(f, "PlinthStep", -4.6, 0, -80.6, 4.6, 0.4, -71.4, STONE)
end

-- Graveyard and lawn props: dead trees, lamp posts by the paths and the door, stone urns on the gate posts.
local function dressGrounds(parent: Instance)
	local f = MapKit.folder(parent, "Grounds")
	for side = -1, 1, 2 do
		deadTree(f, side * 110, 62, if side < 0 then 0.4 else 0.4 + math.pi)
		deadTree(f, side * 100, -108, if side < 0 then 1.3 else 1.3 + math.pi)
		lampPost(f, side * 74, 82)
		lampPost(f, side * 74, 10)
		lampPost(f, side * 30, -96) -- out on the south lawn, clear of the way to the South Door
	end
end

local function build(model: Model)
	local plan = MapPlan.build(model, WEST, NORTH, ROWS, KEYS, ROOFS_AT, ROOFS)
	fences(model, plan)
	-- Forest floor outside the fence, under the tomb entrances, out to where the client's spooky wood (Scenery)
	-- begins; a hair under the map's floors.
	local apron = MapKit.folder(model, "Apron")
	local out = EDGE + APRON
	for _, r in
		{
			{ -out, EDGE, out, out },
			{ -out, -out, out, -EDGE },
			{ -out, -EDGE, -EDGE, EDGE },
			{ EDGE, -EDGE, out, EDGE },
		}
	do
		MapKit.box(apron, "ForestFloor", r[1], -2, r[2], r[3], -0.2, r[4], FOREST_FLOOR)
	end
	local dressing = MapKit.folder(model, "Dressing")
	headstones(dressing, plan)
	mausoleum(dressing)
	dressCathedral(dressing)
	dressPits(dressing)
	dressGrounds(dressing)
	dressSubCore(dressing)

	-- The Stage's two ramps, up the nave's side aisles: open toward the nave, so closed underneath like the Stage.
	MapPlan.ramp(plan, "StageWestRamp", 19, 26, 21, 29, 0, STAGE, "N", STAGE_LOOK, CHURCH)
	MapPlan.ramp(plan, "StageEastRamp", 38, 26, 40, 29, 0, STAGE, "N", STAGE_LOOK, CHURCH)

	-- Gates, numbered in the order they open (Config.MAP_GROUP_RUNS `lanes`): the two north ones are the primary lanes.
	local gates = MapKit.folder(model, "Gates")
	local face, mid = EDGE - 4, EDGE - 2
	local nMid, sMid = (GATE_N0 + GATE_N1) / 2, (GATE_S0 + GATE_S1) / 2
	MapKit.gate(gates, "Lane1NorthWest", "X", -GATE_N1, -GATE_N0, face, -1, -nMid)
	MapKit.gate(gates, "Lane2NorthEast", "X", GATE_N0, GATE_N1, face, -1, nMid)
	MapKit.gate(gates, "Lane3West", "Z", GATE_S0, GATE_S1, -face, 1, sMid)
	MapKit.gate(gates, "Lane4East", "Z", GATE_S0, GATE_S1, face, -1, sMid)
	gatePosts(gates, "X", -GATE_N1, -GATE_N0, mid)
	gatePosts(gates, "X", GATE_N0, GATE_N1, mid)
	gatePosts(gates, "Z", GATE_S0, GATE_S1, -mid)
	gatePosts(gates, "Z", GATE_S0, GATE_S1, mid)
	cellar(gates, "X", -GATE_N1, -GATE_N0, EDGE, 1)
	cellar(gates, "X", GATE_N0, GATE_N1, EDGE, 1)
	cellar(gates, "Z", GATE_S0, GATE_S1, -EDGE, -1)
	cellar(gates, "Z", GATE_S0, GATE_S1, EDGE, 1)

	-- A checkpoint in the South Door, the Cathedral's only way in.
	MapKit.marker(model, "CheckpointSouthDoor", Vector3.new(0, 3, -62), Vector3.new(23.8, 6, 4), {
		"Checkpoint",
		"NoBuild",
	})

	-- The sub-core (Config.SUB_CORE) on its pedestal: it holds lanes 3 and 4 shut until it falls. Every route passes
	-- it on the way through the hedges' gap to the South Door, where melee enemies stop to hit its crystal.
	MapKit.marker(model, "SubCoreCrypt", Vector3.new(0, PLINTH / 2, -76), Vector3.new(8, PLINTH, 8), { "SubCore" })
		:SetAttribute("Holds", 2)

	-- The Core on the Stage, the shop in the apse behind it (its front, -Z, toward the nave).
	MapKit.coreDais(model, 0, STAGE, CORE_Z, 1, TRIM)
	MapKit.part(model, "Core", Vector3.new(0, STAGE + 8, CORE_Z), Vector3.new(6, 6, 6), nil, CORE, { "Core" }).CanCollide =
		false
	MapKit.marker(
		model,
		"PlayerSpawn",
		Vector3.new(0, STAGE + 0.5, CORE_Z + 12),
		Vector3.new(8, 1, 8),
		{ "PlayerSpawn" }
	)
	MapKit.marker(
		model,
		"ShopStall",
		Vector3.new(0, STAGE + 5.5, 66.5),
		Vector3.new(9, 11, 7),
		{ "ShopStall", "NoBuild" }
	)
	MapKit.marker(model, "ShopStallNoBuild", Vector3.new(0, STAGE + 5.5, 66), Vector3.new(12, 11, 12), { "NoBuild" })

	-- Early dusk: a low warm sun, cool shade, the Cathedral's candles and the lamps just lit.
	model:SetAttribute("LightingClockTime", 17.3)
	model:SetAttribute("LightingBrightness", 1.9)
	model:SetAttribute("LightingAmbient", Color3.fromRGB(86, 86, 100))
	model:SetAttribute("LightingOutdoorAmbient", Color3.fromRGB(124, 124, 142))
	model:SetAttribute("LightingExposureCompensation", 0.15)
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
