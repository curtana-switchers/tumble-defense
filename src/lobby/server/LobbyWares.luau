--!strict
-- A lobby stall's wares (user 2026-11-17: small clutter that matches each kiosk), built onto LobbyFittings's stall
-- by LobbyMap, by what the stall opens:
-- - Loadout (the Armorer's): a helmet on a stand, a dagger and a whetstone, a cup of arrows, a round shield leaning
--   on the counter's end, a sword and a buckler hung under the awning.
-- - Daily (the Clerk's): a pile of ledgers, a desk bell, an ink bottle and quill, a scroll, a spike of notes, a
--   basket of scrolls, a calendar board hung under the awning.
-- - Pass (the Jester's): juggling balls and a club, a roll of tickets, gift boxes on the counter and the floor,
--   bunting under the awning.
-- - Cosmetics (the Dandy's): a top hat on a hat stand, paint pots and a brush, bolts of cloth, a tailor's dummy,
--   three hats hung under the awning.
-- - Shop (the Tinker's): potions, a stack of coins, a crate of cogs, a pair of scales, a sack spilling cogs, a
--   wrench, a coil of rope and a flask hung under the awning.
-- Everything is small, stands clear of the keeper (he works left of the counter's middle, Shopkeeper.atCounter)
-- and collides with nothing. On the counter things only touch its top; things side by side are turned a little or
-- differ in size, and what lies on a face stands a different distance proud of it, so no two faces share a plane.
local LobbyWorks = require(script.Parent.LobbyWorks)

local LobbyWares = {}

type Look = LobbyWorks.Look
local look = LobbyWorks.look
local BRASS, IRON = LobbyWorks.looks.brass, LobbyWorks.looks.iron
local WOOD = look("A0763F", Enum.Material.WoodPlanks)
local DARK_WOOD = look("5A3A26", Enum.Material.Wood)
local PALE_WOOD = look("D9B38C", Enum.Material.Wood)
local PAPER = look("EDE3C8", Enum.Material.SmoothPlastic)
local CLOTH = look("B89A66", Enum.Material.Fabric)
local STONE = look("8E8578", Enum.Material.Slate)
local TIN = look("969BA5", Enum.Material.Metal)
local BLACK = look("2A2430", Enum.Material.SmoothPlastic)
local GLASS = look("CDE6EE", Enum.Material.Glass)
local function plain(hex: string): Look
	return look(hex, Enum.Material.SmoothPlastic)
end
local RED, BLUE, YELLOW, GREEN, PURPLE =
	plain("C8463C"), plain("3A7AD4"), plain("E8C03A"), plain("3E7A4A"), plain("7A4EC8")

local VERTICAL = CFrame.Angles(0, 0, math.pi / 2) -- turns a Cylinder's X axis upright
local TOP = 3 -- the counter's top over the stall's floor
local END = 5 -- the counter's ends, from its middle
-- What hangs under the awning hangs from a rail behind the posts, right of the keeper.
local RAIL = { y = 7.7, z = 2.4, from = 0.4, to = 4.1, awning = 8.1 }

local function yaw(degrees: number): CFrame
	return CFrame.Angles(0, math.rad(degrees), 0)
end

-- Makers in a stall's floor frame (-Z toward the players, Y up from the floor): each takes where its piece's
-- middle is (a post: its foot) and an optional turn about that point.
type Kit = {
	box: (name: string, x: number, y: number, z: number, size: Vector3, style: Look, turn: CFrame?) -> Part,
	-- An upright cylinder `height` tall and `across`, its foot at the point.
	post: (
		name: string,
		x: number,
		y: number,
		z: number,
		height: number,
		across: number,
		style: Look,
		turn: CFrame?
	) -> Part,
	-- A cylinder `length` long along X and `across`.
	rod: (
		name: string,
		x: number,
		y: number,
		z: number,
		length: number,
		across: number,
		style: Look,
		turn: CFrame?
	) -> Part,
	ball: (name: string, x: number, y: number, z: number, across: number, style: Look) -> Part,
}

local function kitFor(parent: Instance, base: CFrame): Kit
	local function made(name: string, cframe: CFrame, size: Vector3, style: Look, shape: Enum.PartType?): Part
		local p = LobbyWorks.part(parent, name, cframe, size, style, shape)
		p.CastShadow = false
		return p
	end
	local kit = {} :: Kit
	function kit.box(name, x, y, z, size, style, turn)
		return made(name, base * CFrame.new(x, y, z) * (turn or CFrame.identity), size, style)
	end
	function kit.post(name, x, y, z, height, across, style, turn)
		return made(
			name,
			base * CFrame.new(x, y, z) * (turn or CFrame.identity) * CFrame.new(0, height / 2, 0) * VERTICAL,
			Vector3.new(height, across, across),
			style,
			Enum.PartType.Cylinder
		)
	end
	function kit.rod(name, x, y, z, length, across, style, turn)
		return made(
			name,
			base * CFrame.new(x, y, z) * (turn or CFrame.identity),
			Vector3.new(length, across, across),
			style,
			Enum.PartType.Cylinder
		)
	end
	function kit.ball(name, x, y, z, across, style)
		return made(name, base * CFrame.new(x, y, z), Vector3.one * across, style, Enum.PartType.Ball)
	end
	return kit
end

-- The rail under the awning, on a hanger at each end; and a hook from it down to `y` at `x`.
local function rail(k: Kit)
	k.rod("WaresRail", (RAIL.from + RAIL.to) / 2, RAIL.y, RAIL.z, RAIL.to - RAIL.from, 0.1, IRON)
	for _, x in { RAIL.from + 0.15, RAIL.to - 0.15 } do
		k.box("RailHanger", x, (RAIL.y + RAIL.awning) / 2, RAIL.z, Vector3.new(0.08, RAIL.awning - RAIL.y, 0.08), IRON)
	end
end
local function hook(k: Kit, x: number, y: number)
	k.box("WaresHook", x, (y + RAIL.y) / 2, RAIL.z, Vector3.new(0.05, RAIL.y - y, 0.05), IRON)
end

-- A gift box `size` across standing on (x, y, z), turned `degrees`: two ribbons round it (one a hair bigger) and a
-- bow.
local function gift(k: Kit, x: number, y: number, z: number, size: number, style: Look, ribbon: Look, degrees: number)
	local turn = yaw(degrees)
	local middle = y + size / 2
	k.box("Gift", x, middle, z, Vector3.one * size, style, turn)
	k.box("GiftRibbon", x, middle, z, Vector3.new(size + 0.02, size + 0.02, size * 0.2), ribbon, turn)
	k.box("GiftRibbon", x, middle, z, Vector3.new(size * 0.2, size + 0.04, size + 0.04), ribbon, turn)
	k.ball("GiftBow", x, y + size + 0.04, z, size * 0.3, ribbon)
end

-- A hat hung at `x` under the rail, its brim's underside at `y`: a brim, and a crown that is a cylinder `tall`
-- high or, without `tall`, a dome (a ball on a short cylinder that hides its lower half); `band` rings a cylinder
-- crown.
local function hat(k: Kit, x: number, y: number, brim: number, crown: number, style: Look, tall: number?, band: Look?)
	k.post("HatBrim", x, y, RAIL.z, 0.06, brim, style)
	local top: number
	if tall then
		k.post("HatCrown", x, y + 0.03, RAIL.z, tall, crown, style)
		if band then
			k.post("HatBand", x, y + 0.1, RAIL.z, 0.12, crown + 0.04, band)
		end
		top = y + 0.03 + tall
	else
		k.post("HatCrown", x, y + 0.03, RAIL.z, crown / 2, crown, style)
		k.ball("HatDome", x, y + 0.03 + crown / 2, RAIL.z, crown - 0.02, style)
		top = y + 0.02 + crown
	end
	hook(k, x, top - 0.05)
end

-- The Armorer's. `side` (-1 or 1 along X) is the counter's free end, away from the boiler.
local function loadout(k: Kit, side: number)
	-- A helmet on a stand: a dome on a skirt (which hides the ball's lower half) over a brim, a nose guard and a
	-- red crest.
	k.post("HelmetStand", 2.6, TOP, -0.2, 0.25, 0.56, DARK_WOOD)
	k.post("HelmetBrim", 2.6, TOP + 0.18, -0.2, 0.1, 1.14, BRASS)
	k.post("HelmetSkirt", 2.6, TOP + 0.2, -0.2, 0.4, 0.98, TIN)
	k.ball("Helmet", 2.6, TOP + 0.6, -0.2, 0.96, TIN)
	k.box("HelmetGuard", 2.6, TOP + 0.44, -0.72, Vector3.new(0.14, 0.4, 0.1), BRASS)
	k.box("HelmetCrest", 2.6, TOP + 1.06, -0.2, Vector3.new(0.12, 0.2, 0.7), RED)
	-- A dagger and a whetstone.
	local lie = yaw(25)
	k.box("DaggerBlade", 1.35, TOP + 0.03, -1.05, Vector3.new(1.1, 0.06, 0.22), TIN, lie)
	k.box("DaggerGuard", 1.35, TOP + 0.06, -1.05, Vector3.new(0.1, 0.12, 0.5), BRASS, lie * CFrame.new(-0.58, 0, 0))
	k.rod("DaggerGrip", 1.35, TOP + 0.07, -1.05, 0.46, 0.14, DARK_WOOD, lie * CFrame.new(-0.84, 0, 0))
	k.ball(
		"DaggerPommel",
		1.35 - 1.1 * math.cos(math.rad(25)),
		TOP + 0.08,
		-1.05 + 1.1 * math.sin(math.rad(25)),
		0.2,
		BRASS
	)
	k.box("Whetstone", 3.5, TOP + 0.1, -1.3, Vector3.new(0.6, 0.2, 0.3), STONE, yaw(-15))
	-- A cup of arrows on the left end.
	k.post("ArrowCup", -4.2, TOP, -0.9, 0.6, 0.5, BRASS)
	for i, lean in { { 8, 0 }, { -6, 7 }, { -3, -9 } } do
		local turn = CFrame.Angles(math.rad(lean[1]), 0, math.rad(lean[2]))
		k.post("Arrow", -4.2, TOP + 0.1, -0.9, 1.3, 0.07, PALE_WOOD, turn)
		k.box(
			"ArrowFeather",
			-4.2,
			TOP + 0.1,
			-0.9,
			Vector3.new(0.03, 0.26, 0.16),
			RED,
			turn * CFrame.new(0, 1.2, 0) * yaw(i * 40)
		)
	end
	-- A round shield leaning on the counter's free end: its face a hair proud of its iron rim.
	local lean = CFrame.Angles(0, 0, math.rad(side * 12))
	k.rod("ShieldRim", side * (END + 0.5), 1.16, -0.7, 0.16, 2.36, IRON, lean)
	k.rod("Shield", side * (END + 0.5), 1.16, -0.7, 0.2, 2.2, WOOD, lean)
	k.ball("ShieldBoss", side * (END + 0.6), 1.18, -0.7, 0.5, BRASS)
	-- Hung: a sword, point down, and a buckler.
	rail(k)
	hook(k, 1.3, 7.45)
	k.post("SwordGrip", 1.3, 7.05, RAIL.z, 0.42, 0.14, DARK_WOOD)
	k.box("SwordGuard", 1.3, 7, RAIL.z, Vector3.new(0.6, 0.1, 0.16), BRASS)
	k.box("SwordBlade", 1.3, 6.26, RAIL.z, Vector3.new(0.2, 1.4, 0.06), TIN)
	hook(k, 3, 7.3)
	local facing = yaw(90) -- a rod's axis toward the players
	k.rod("BucklerRim", 3, 6.75, RAIL.z, 0.12, 1.24, IRON, facing)
	k.rod("Buckler", 3, 6.75, RAIL.z, 0.16, 1.1, WOOD, facing)
	k.ball("BucklerBoss", 3, 6.75, RAIL.z - 0.08, 0.3, BRASS)
end

-- The Clerk's.
local function daily(k: Kit, side: number)
	-- A pile of ledgers, each turned a little.
	for i, book in { { style = GREEN, turn = 10 }, { style = RED, turn = -8 }, { style = BLUE, turn = 4 } } do
		k.box(
			"Ledger",
			2.7,
			TOP + (i - 0.5) * 0.18,
			0.2,
			Vector3.new(1.02 - i * 0.06, 0.18, 0.72 - i * 0.04),
			book.style,
			yaw(book.turn)
		)
	end
	-- A desk bell, an ink bottle with a quill, a scroll tied with a ribbon.
	k.post("BellFoot", 1.2, TOP, -1, 0.08, 0.7, IRON)
	k.ball("Bell", 1.2, TOP + 0.08, -1, 0.6, BRASS)
	k.post("BellButton", 1.2, TOP + 0.36, -1, 0.1, 0.12, IRON)
	k.post("InkBottle", 3.6, TOP, -1.1, 0.34, 0.36, plain("1E2A44"))
	k.post("InkNeck", 3.6, TOP + 0.3, -1.1, 0.14, 0.16, plain("1E2A44"))
	k.box(
		"Quill",
		3.6,
		TOP + 0.4,
		-1.1,
		Vector3.new(0.04, 0.9, 0.16),
		PAPER,
		CFrame.Angles(math.rad(-18), 0, math.rad(-12)) * CFrame.new(0, 0.4, 0)
	)
	k.rod("Scroll", 1.9, TOP + 0.11, -0.1, 0.9, 0.22, PAPER, yaw(32))
	k.rod("ScrollRibbon", 1.9, TOP + 0.11, -0.1, 0.1, 0.26, RED, yaw(32))
	-- A spike of notes on the left end.
	k.post("SpikeFoot", -4.2, TOP, -0.8, 0.1, 0.5, BRASS)
	k.post("Spike", -4.2, TOP + 0.05, -0.8, 0.8, 0.05, IRON)
	for i, y in { 0.24, 0.38, 0.5 } do
		k.box("Note", -4.2, TOP + y, -0.8, Vector3.new(0.42 - i * 0.03, 0.02, 0.3), PAPER, yaw(i * 50))
	end
	-- A basket of scrolls by the counter's free end.
	local x = side * (END + 0.8)
	k.post("ScrollBasket", x, 0, -0.9, 1.2, 1.1, WOOD)
	k.post("BasketHoop", x, 1.06, -0.9, 0.12, 1.18, BRASS)
	for i, lean in { { 7, 4 }, { -8, 6 }, { 5, -9 }, { -6, -5 } } do
		local turn = CFrame.Angles(math.rad(lean[1]), 0, math.rad(lean[2]))
		k.post(
			"BasketScroll",
			x + (if i % 2 == 0 then 0.22 else -0.22),
			0.6,
			-0.9 + (if i > 2 then 0.22 else -0.22),
			0.95 + i * 0.07,
			0.24,
			PAPER,
			turn
		)
	end
	-- Hung: a calendar board, a red header over six sheets.
	rail(k)
	for _, at in { 1.5, 2.9 } do
		hook(k, at, 7.3)
	end
	k.box("CalendarBoard", 2.2, 6.6, RAIL.z, Vector3.new(2, 1.5, 0.12), DARK_WOOD)
	k.box("CalendarHeader", 2.2, 7.14, RAIL.z - 0.07, Vector3.new(1.8, 0.3, 0.06), RED)
	for column = -1, 1 do
		for row = 0, 1 do
			k.box(
				"CalendarSheet",
				2.2 + column * 0.6,
				6.72 - row * 0.5,
				RAIL.z - 0.07,
				Vector3.new(0.5, 0.4, 0.04),
				PAPER
			)
		end
	end
end

-- The Jester's.
local function pass(k: Kit, side: number)
	-- Juggling balls and a club.
	local balls = {
		{ x = 1, z = -1, style = RED },
		{ x = 1.52, z = -0.62, style = BLUE },
		{ x = 1.4, z = -1.32, style = YELLOW },
	}
	for _, spot in balls do
		k.ball("JugglingBall", spot.x, TOP + 0.2, spot.z, 0.4, spot.style)
	end
	local lie = yaw(-20)
	k.rod("Club", 2.9, TOP + 0.15, -0.9, 0.7, 0.3, PAPER, lie)
	k.rod("ClubBand", 2.9, TOP + 0.15, -0.9, 0.12, 0.33, RED, lie)
	k.rod("ClubGrip", 2.9, TOP + 0.15, -0.9, 0.56, 0.12, PAPER, lie * CFrame.new(-0.6, 0, 0))
	k.ball("ClubKnob", 2.9 - 0.9 * math.cos(math.rad(20)), TOP + 0.15, -0.9 - 0.9 * math.sin(math.rad(20)), 0.18, RED)
	-- A roll of tickets, a strip off it.
	k.post("TicketRoll", 3.3, TOP, 0.5, 0.3, 0.7, YELLOW)
	k.post("TicketCore", 3.3, TOP, 0.5, 0.33, 0.2, BRASS)
	k.box("TicketStrip", 3.3, TOP + 0.02, 0.5, Vector3.new(0.9, 0.03, 0.26), YELLOW, yaw(35) * CFrame.new(-0.7, 0, 0.2))
	-- A gift on the left end, two more stacked by the counter's free end.
	gift(k, -4.2, TOP, -0.7, 0.6, PURPLE, YELLOW, 12)
	local x = side * (END + 0.85)
	gift(k, x, 0, -0.9, 1.1, RED, YELLOW, -8)
	gift(k, x, 1.12, -0.9, 0.7, BLUE, PAPER, 22)
	-- Hung: bunting on a cord.
	k.rod("BuntingCord", (RAIL.from + RAIL.to) / 2, 7.6, RAIL.z, RAIL.to - RAIL.from, 0.05, PAPER)
	for _, at in { RAIL.from + 0.1, RAIL.to - 0.1 } do
		k.box("RailHanger", at, (7.6 + RAIL.awning) / 2, RAIL.z, Vector3.new(0.06, RAIL.awning - 7.6, 0.06), IRON)
	end
	local diamond = CFrame.Angles(0, 0, math.pi / 4)
	for i, style in { RED, YELLOW, BLUE, GREEN, PURPLE } do
		k.box("BuntingFlag", RAIL.from + 0.1 + i * 0.6, 7.3, RAIL.z, Vector3.new(0.4, 0.4, 0.04), style, diamond)
	end
end

-- The Dandy's.
local function cosmetics(k: Kit, side: number)
	-- A top hat on a hat stand.
	k.post("HatStandFoot", 2.7, TOP, 0.1, 0.1, 0.6, DARK_WOOD)
	k.post("HatStandPole", 2.7, TOP + 0.05, 0.1, 0.7, 0.12, DARK_WOOD)
	k.ball("HatStandHead", 2.7, TOP + 0.95, 0.1, 0.56, PALE_WOOD)
	k.post("TopHatBrim", 2.7, TOP + 1.16, 0.1, 0.06, 0.82, BLACK)
	k.post("TopHat", 2.7, TOP + 1.19, 0.1, 0.5, 0.52, BLACK)
	k.post("TopHatBand", 2.7, TOP + 1.26, 0.1, 0.12, 0.56, PURPLE)
	-- Paint pots, the paint a hair over each rim, and a brush.
	local pots = {
		{ x = 1, z = -1.1, paint = "E0457B" },
		{ x = 1.5, z = -1.28, paint = "38B6C8" },
		{ x = 1.26, z = -0.68, paint = "F2B632" },
	}
	for _, pot in pots do
		k.post("PaintPot", pot.x, TOP, pot.z, 0.32, 0.34, TIN)
		k.post("Paint", pot.x, TOP + 0.3, pot.z, 0.04, 0.28, plain(pot.paint))
	end
	local lie = yaw(15)
	k.rod("Brush", 2.2, TOP + 0.05, -1.25, 0.7, 0.08, PALE_WOOD, lie)
	k.rod("BrushFerrule", 2.2, TOP + 0.05, -1.25, 0.12, 0.11, BRASS, lie * CFrame.new(0.38, 0, 0))
	k.box(
		"BrushBristles",
		2.2,
		TOP + 0.05,
		-1.25,
		Vector3.new(0.2, 0.08, 0.12),
		plain("E0457B"),
		lie * CFrame.new(0.52, 0, 0)
	)
	-- Two bolts of cloth on the left end, one across the other.
	k.rod("ClothBolt", -4.2, TOP + 0.18, -0.5, 1.2, 0.36, look("7A4EC8", Enum.Material.Fabric), yaw(84))
	k.rod("ClothBolt", -4.2, TOP + 0.5, -0.5, 1.1, 0.3, look("38B6C8", Enum.Material.Fabric), yaw(62))
	-- A tailor's dummy by the counter's free end: a vest over a pale torso on a brass pole.
	local x = side * (END + 0.75)
	k.post("DummyFoot", x, 0, -0.9, 0.1, 0.9, IRON)
	k.post("DummyPole", x, 0.05, -0.9, 1.7, 0.1, BRASS)
	k.box("DummyTorso", x, 2.2, -0.9, Vector3.new(0.9, 1.1, 0.5), PAPER)
	k.box("DummyVest", x, 2.1, -0.9, Vector3.new(0.94, 0.7, 0.54), look("7A4EC8", Enum.Material.Fabric))
	k.post("DummyNeck", x, 2.7, -0.9, 0.22, 0.26, PAPER)
	k.ball("DummyKnob", x, 3, -0.9, 0.22, BRASS)
	-- Hung: a top hat, a feathered cap and a bowler.
	rail(k)
	hat(k, 1.1, 6.7, 0.8, 0.5, BLACK, 0.5, RED)
	hat(k, 2.4, 6.8, 0.86, 0.66, look("3E7A4A", Enum.Material.Fabric))
	k.box(
		"HatFeather",
		2.4,
		6.9,
		RAIL.z,
		Vector3.new(0.05, 0.6, 0.14),
		RED,
		CFrame.new(0.34, 0, 0) * CFrame.Angles(0, 0, math.rad(-24)) * CFrame.new(0, 0.26, 0)
	)
	hat(k, 3.6, 6.75, 0.8, 0.6, look("6E4A2E", Enum.Material.Fabric))
end

-- The Tinker's.
local function shop(k: Kit, side: number)
	-- Potions: a glowing round flask, a glass neck and a cork.
	local function potion(x: number, y: number, z: number, hex: string)
		k.ball("Potion", x, y + 0.2, z, 0.42, look(hex, Enum.Material.Neon))
		k.post("PotionNeck", x, y + 0.36, z, 0.2, 0.14, GLASS)
		k.post("PotionCork", x, y + 0.54, z, 0.08, 0.17, WOOD)
	end
	potion(1, TOP, -1.1, "E0457B")
	potion(1.56, TOP, -0.88, "5AE07A")
	potion(1.22, TOP, -0.42, "4FA3FF")
	-- A stack of coins, a crate of cogs.
	for i, shift in { { 0, 0 }, { 0.03, 0.02 }, { -0.02, 0.03 } } do
		k.post("Coin", 2.5 + shift[1], TOP + (i - 1) * 0.1, -1.15 + shift[2], 0.1, 0.4 - i * 0.02, BRASS)
	end
	local turn = yaw(12)
	k.box("WaresCrate", 3.2, TOP + 0.35, 0.3, Vector3.new(0.8, 0.7, 0.8), WOOD, turn)
	for _, z in { -0.26, 0.26 } do
		k.box(
			"WaresCrateBand",
			3.2,
			TOP + 0.35,
			0.3,
			Vector3.new(0.84, 0.74, 0.14),
			DARK_WOOD,
			turn * CFrame.new(0, 0, z)
		)
	end
	k.post("CrateCog", 3.1, TOP + 0.66, 0.24, 0.1, 0.5, BRASS)
	k.post("CrateCog", 3.34, TOP + 0.74, 0.42, 0.08, 0.36, IRON)
	-- A pair of scales on the left end.
	k.post("ScalesFoot", -4.2, TOP, -0.8, 0.08, 0.5, BRASS)
	k.post("ScalesPole", -4.2, TOP + 0.04, -0.8, 0.72, 0.08, BRASS)
	k.box("ScalesBeam", -4.2, TOP + 0.72, -0.8, Vector3.new(0.06, 0.06, 0.84), BRASS)
	for _, z in { -0.38, 0.38 } do
		k.box("ScalesCord", -4.2, TOP + 0.56, -0.8 + z, Vector3.new(0.02, 0.3, 0.02), IRON)
		k.post("ScalesPan", -4.2, TOP + 0.38, -0.8 + z, 0.04, 0.3, BRASS)
	end
	-- A sack by the counter's free end, cogs spilled beside it.
	local x = side * (END + 0.7)
	k.ball("Sack", x, 0.48, -0.9, 1.1, CLOTH)
	k.post("SackNeck", x, 0.9, -0.9, 0.3, 0.44, CLOTH)
	k.post("SackTie", x, 0.98, -0.9, 0.08, 0.5, DARK_WOOD)
	k.post("SpilledCog", x + side * 0.1, 0, -1.75, 0.08, 0.5, BRASS)
	k.post("SpilledCog", x - side * 0.35, 0.02, -1.6, 0.08, 0.4, BRASS, CFrame.Angles(math.rad(14), 0, 0))
	-- Hung: a wrench, a coil of rope and a flask.
	rail(k)
	hook(k, 1.1, 7.3)
	k.box("Wrench", 1.1, 6.8, RAIL.z, Vector3.new(0.14, 1, 0.06), TIN)
	k.box("WrenchJaw", 1.1, 6.3, RAIL.z, Vector3.new(0.38, 0.22, 0.08), TIN)
	hook(k, 2.4, 7.2)
	local facing = yaw(90)
	k.rod("RopeCoil", 2.4, 6.8, RAIL.z, 0.18, 0.86, CLOTH, facing)
	k.rod("RopeCoilEye", 2.4, 6.8, RAIL.z, 0.22, 0.4, DARK_WOOD, facing)
	hook(k, 3.6, 7.2)
	potion(3.6, 6.6, RAIL.z, "B57BFF")
end

local BUILDERS: { [string]: (k: Kit, side: number) -> () } = {
	Loadout = loadout,
	Daily = daily,
	Pass = pass,
	Cosmetics = cosmetics,
	Shop = shop,
}

-- Builds the wares of a `kind` stall (Loadout, Daily, Pass, Cosmetics or Shop) as children of its `counter`, in
-- the stall's `frame` (its -Z toward the players) on a floor whose top is `floor`; its boiler stands on its `tank`
-- side, so the floor pieces take the other.
function LobbyWares.build(counter: Instance, frame: CFrame, floor: number, kind: string, tank: number)
	local builder = BUILDERS[kind]
	if not builder then
		warn(`[LobbyWares] no wares for a {kind} stall`)
		return
	end
	local wares = Instance.new("Model")
	wares.Name = "Wares"
	builder(kitFor(wares, frame * CFrame.new(0, floor, 0)), -tank)
	wares.Parent = counter
end

return LobbyWares
