--!strict
-- Client only, used by both places: small icons drawn from Frames in the UI's look (no image assets). `make` gives
-- a clear square `size` pixels across for the caller to place; every shape inside is sized by scale, so a resized
-- icon keeps its look. Filled shapes get an Ink silhouette under them as their outline, so overlapping shapes
-- read as one. The perk kinds' icons are cream, for their coloured badges. `tag` puts an icon before a label,
-- for prices, counters and stats; `tagList` lines several up (perk card rows, a defense's next tier).
local EmblemRules = require(script.Parent.EmblemRules)
local Ui = require(script.Parent.Ui)

export type Kind =
	"Coin"
	| "Cog"
	| "Gear"
	| "Menu"
	| "Core"
	| "Heart"
	| "Trophy"
	| "Skull"
	| "Clock"
	| "Upgrade"
	| "Repair"
	| "Sell"
	| "Wave"
	| "Player"
	| "Synergy"
	| "Common"
	| "Rare"
	| "Boon"
	| "Dare"
	| "Gift"
	| "Chest"
	| "DailyBox"
	| "Music"
	| "Piece"
	| "Lock"
	| "Medal"
	| "Palette"
	| "Emote"
	| "Shop"
	| "Calendar"
	| "Codex"
	| "Pass"
	| "Chart"
	| "Loadout"
	| "Weapon"
	| "Dice"
	| "Odds"
	| "Map"
	-- Map emblems (EmblemRules; Icons.paintEmblem draws any tier and crown).
	| "EmblemBronze"
	| "EmblemSilver"
	| "EmblemGold"
	| "EmblemLaurel"
	| "EmblemCrown"
	-- Trap families (Types.DefenseFamily) and the shop's offer markers.
	| "Kinetic"
	| "Elemental"
	| "Rune"
	| "Sentry"
	| "Ricochet"
	| "Barricade"
	| "Mechanical"
	| "Support"
	| "Summoning"
	| "Setup"
	| "Place"
	| "Swap"
	| "Preview"
	-- Stats (Types.StatId; Clock, Heart, Coin and Trophy above).
	| "Damage"
	| "Range"
	| "Knockback"
	| "Launch"
	| "Swing"
	| "Pierce"
	| "Bounces"
	| "Area"
	| "Chain"
	| "Stacks"
	| "Volley"
	-- Statuses (Config.STATUSES; named as they are).
	| "Frozen"
	| "Electrocuted"
	| "Shocked"
	| "Rooted"
	| "Staggered"
	| "Burning"
	| "Chilled"
	| "Slowed"
	| "Tarred"
	| "Rusted"
	| "Exposed"
	| "Weakened"
	| "Hushed"
	| "Bruised"
	| "Wet"
	| "Scalded"
	| "Slippery"
	-- Codex combos (CodexRules): surfaces (Config.SURFACES), reactions (Config.STATUS_COMBOS; Electrocuted is the
	-- status's) and Heavy hits.
	| "Puddle"
	| "Lava"
	| "Goo"
	| "IcePatch"
	| "ChargedPuddle"
	| "Steam"
	| "FlashFreeze"
	| "Shatter"
	| "ThawBurst"
	| "FrostCrack"
	| "SteamBurst"
	| "TarBlaze"
	| "Heavy"
	-- Perk row conditions (Types.ConditionId).
	| "LowHp"
	| "Big"
	| "Airborne"
	| "Crit"
	| "Trap"
	| "Speed"
	| "Shield"
	| "Caster"
	| "Ranged"
	| "Flying"
	| "AimFirst"
	| "Stop"
	-- Enemy traits (Types.TraitId).
	| "Elite"
	| "Boss"
	| "Armor"
	| "Aura"
	| "Marked"
	| "Bounty"
	-- Defenses, progress and match stats.
	| "Tier"
	| "Broken"
	| "Dazed"
	| "Xp"
	| "Level"
	| "Star"
	| "Slam"
	| "Juggle"
	| "Pit"
	| "Combo"
	| "Status"
	| "Control"
	| "Assist"
	| "Down"
	| "Hurt"
	-- Shop goods (Config.GOODS `icon`).
	| "Draught"
	| "Swiftness"
	| "Strength"
	| "IronSkin"
	| "RepairKit"
	| "BarricadeBundle"
	| "GreaterDraught"
	| "EnduringSwiftness"
	| "EnduringStrength"
	| "EnduringIronSkin"
	| "TeamRepairKit"
	| "BarricadeCrate"
	| "AutoRepair"
	-- The saved stock: a supply crate (Robux) and the tray's toggle.
	| "SupplyCrate"
	| "Satchel"
	-- A run's kind (MatchRules.kindOf): Casual or Competitive.
	| "Casual"
	| "Competitive"
	-- No enemies on a lane (the Practice Yard's and Testing Range's None tile).
	| "None"

export type Tag = {
	frame: Frame,
	label: TextLabel,
	-- Shows `kind`'s icon (none for nil) before `text`.
	set: (kind: Kind?, text: string) -> (),
}

-- One tag of a TagList: an icon (none for nil), its text and the text's colour (Cream for nil).
export type TagRow = { icon: Kind?, text: string, color: Color3? }

export type TagList = {
	frame: Frame,
	set: (rows: { TagRow }) -> (),
}

-- A shape in a unit square: its middle, size, corner rounding (scale; 0.5 = round) and rotation in degrees.
type Shape = {
	x: number,
	y: number,
	w: number,
	h: number,
	color: Color3,
	round: number?,
	turn: number?,
}

-- The UI's colours, with the old look's wood, brass and grey the drawings were approved in (Ui.WORLD).
local COLOR = table.clone(Ui.COLOR)
for name, color in Ui.WORLD do
	(COLOR :: any)[name] = color
end
table.freeze(COLOR)
-- A badge's glow: its rings' sizes (in badge widths), see-through-ness, and its disc's.
local GLOW_SIZES = { 1.7, 1.4, 1.15 }
local GLOW_GLASS = { 0.93, 0.86, 0.76 }
local DISC = Color3.fromRGB(20, 18, 24)
local DISC_GLASS = 0.15
local RING = 2.5
-- A menu's title icon, in panel pixels, and the room its title's text keeps on the left for it.
local MENU_ICON = 46
local MENU_ICON_ROOM = 42
-- How far in from the pill's left end the icon's middle sits (the rest spills out past it).
local MENU_ICON_IN = 8
-- Outline width, in icon widths.
local OUTLINE = 0.07
local STEEL = Color3.fromRGB(200, 206, 214)
-- An icon this many times its label's text size.
local TAG_ICON = 1.2
local TAG_GAP = 4
-- Between tags side by side, and between their wrapped lines.
local TAG_LIST_GAP = 6

local Icons = {}

local function s(x: number, y: number, w: number, h: number, color: Color3, round: number?, turn: number?): Shape
	return { x = x, y = y, w = w, h = h, color = color, round = round, turn = turn }
end

-- The Settings gear's hub.
local STEEL_DARK = Color3.fromRGB(122, 130, 140)
-- The trap families' materials.
local RUNE = Color3.fromRGB(128, 92, 190)
local STONE = Color3.fromRGB(160, 156, 150)
local PLANK = Color3.fromRGB(196, 140, 84)
local POST = Color3.fromRGB(96, 60, 34)
local FLAME_CORE = Color3.fromRGB(255, 226, 120)
local GNOME_HAT = Color3.fromRGB(214, 62, 52)
local GNOME_SKIN = Color3.fromRGB(240, 192, 150)
local GNOME_NOSE = Color3.fromRGB(226, 140, 120)

local function circle(x: number, y: number, d: number, color: Color3): Shape
	return s(x, y, d, d, color, 0.5)
end

-- The statuses' colours (as their Config colours, some deepened to read on wood).
local ICE = Color3.fromRGB(150, 220, 255)
local ICE_DEEP = Color3.fromRGB(100, 175, 235)
local FROST = Color3.fromRGB(190, 240, 255)
local SPARK = Color3.fromRGB(255, 240, 80)
local VINE = Color3.fromRGB(120, 160, 60)
local LEAF = Color3.fromRGB(150, 210, 80)
local DIZZY = Color3.fromRGB(255, 230, 140)
local FIRE = Color3.fromRGB(255, 120, 40)
local FIRE_DEEP = Color3.fromRGB(225, 70, 40)
local SNAIL = Color3.fromRGB(130, 200, 80)
local SNAIL_DEEP = Color3.fromRGB(80, 140, 50)
local SNAIL_BODY = Color3.fromRGB(230, 210, 160)
local TAR = Color3.fromRGB(78, 66, 50)
local RUST = Color3.fromRGB(200, 110, 50)
local RUST_DEEP = Color3.fromRGB(130, 64, 30)
local EXPOSED = Color3.fromRGB(255, 80, 120)
local WEAK = Color3.fromRGB(150, 140, 180)
local HUSH = Color3.fromRGB(200, 220, 255)
local BRUISE = Color3.fromRGB(120, 90, 200)
local BRUISE_DEEP = Color3.fromRGB(80, 55, 150)
local WET = Color3.fromRGB(80, 170, 255)
local STEAM = Color3.fromRGB(230, 230, 230)
local SLIP = Color3.fromRGB(200, 245, 255)
local WHITE = Color3.fromRGB(255, 255, 255)
-- Surfaces (as their Config colours) and the Heavy weight's iron.
local GOO = Color3.fromRGB(130, 230, 90)
local GOO_DEEP = Color3.fromRGB(80, 170, 60)
local WET_LIGHT = Color3.fromRGB(200, 235, 255)
local IRON = Color3.fromRGB(96, 102, 114)

-- A surface's pool on the floor in `color`: a wide flat blob (Puddle, Lava, Goo and the rest).
local function pool(color: Color3, y: number?): { Shape }
	local at = y or 0.7
	return { s(0.5, at, 0.92, 0.38, color, 0.5), s(0.34, at - 0.08, 0.5, 0.28, color, 0.5) }
end

-- A burst of three turned squares around (`x`, `y`), `size` across (Weakened's shape).
local function burst(x: number, y: number, size: number, color: Color3): { Shape }
	return {
		s(x, y, size, size, color, 0.08),
		s(x, y, size, size, color, 0.08, 30),
		s(x, y, size, size, color, 0.08, 60),
	}
end
-- Enemies (goblin green), Elite gold, an aura's glow, the Marked tag's red.
local ENEMY = Color3.fromRGB(120, 175, 80)
local AURA = Color3.fromRGB(110, 255, 190)
local XP = Color3.fromRGB(90, 200, 120)
local MARK = Color3.fromRGB(255, 80, 70)

-- A ">" chevron centred on `x` (Speed).
local function chevron(x: number, color: Color3): { Shape }
	return { s(x, 0.35, 0.14, 0.4, color, 0.4, -39), s(x, 0.65, 0.14, 0.4, color, 0.4, 39) }
end

-- A lightning bolt around (`x`, `y`), `scale` times full size.
local function bolt(x: number, y: number, scale: number, color: Color3): { Shape }
	return {
		s(x + 0.04 * scale, y - 0.21 * scale, 0.15 * scale, 0.5 * scale, color, 0.1, 30),
		s(x + 0.01 * scale, y, 0.3 * scale, 0.14 * scale, color, 0.1),
		s(x - 0.02 * scale, y + 0.21 * scale, 0.15 * scale, 0.5 * scale, color, 0.1, 30),
	}
end

-- A heart (as Heart) in `color`.
local function heart(color: Color3): { Shape }
	return {
		circle(0.323, 0.363, 0.5, color),
		circle(0.677, 0.363, 0.5, color),
		s(0.5, 0.54, 0.5, 0.5, color, 0.08, 45),
	}
end

-- A kite shield in `color` (Shield, Exposed).
local function shield(color: Color3): { Shape }
	return { s(0.5, 0.38, 0.72, 0.5, color, 0.2), s(0.5, 0.58, 0.5, 0.5, color, 0.15, 45) }
end

-- A "^" centred on (`x`, `y`) in `color` (Tier, Level, Slam's head upside down with `down`).
local function caret(x: number, y: number, color: Color3, down: boolean?): { Shape }
	local turn = if down then -45 else 45
	return { s(x - 0.1, y, 0.13, 0.34, color, 0.4, turn), s(x + 0.1, y, 0.13, 0.34, color, 0.4, -turn) }
end

-- A five-armed star around (0.5, 0.55) in `color` (mastery).
local function star(color: Color3): { Shape }
	local shapes = { circle(0.5, 0.55, 0.5, color) }
	for arm = 0, 4 do
		local angle = math.rad(arm * 72)
		table.insert(
			shapes,
			s(0.5 + 0.26 * math.sin(angle), 0.55 - 0.26 * math.cos(angle), 0.2, 0.4, color, 0.1, arm * 72)
		)
	end
	return shapes
end

-- The shop goods' colours: brews, the toolbox, rope and a glass glint.
local DRAUGHT = Color3.fromRGB(215, 70, 70)
local SWIFT = Color3.fromRGB(90, 190, 110)
local STRENGTH = Color3.fromRGB(235, 140, 50)
local KIT_RED = Color3.fromRGB(190, 70, 55)
local ROPE = Color3.fromRGB(226, 204, 150)
local CORK = Color3.fromRGB(150, 100, 60)
local LEATHER = Color3.fromRGB(150, 96, 56)
local LEATHER_DARK = Color3.fromRGB(110, 66, 36)
local GLINT = Color3.fromRGB(255, 245, 230)

-- A potion bottle's cork and neck, over a body drawn after it.
local function bottleTop(): { Shape }
	return { s(0.5, 0.12, 0.24, 0.12, CORK, 0.25), s(0.5, 0.25, 0.18, 0.18, Color3.fromRGB(205, 225, 235), 0.1) }
end

local function join(...: { Shape }): { Shape }
	local all = {}
	for _, list in { ... } do
		table.move(list, 1, #list, #all + 1, all)
	end
	return all
end

-- A map emblem's metals by level (EmblemRules.METALS), a dull one for none yet, and its shield's navy face.
local METALS = { Color3.fromRGB(205, 127, 50), Color3.fromRGB(214, 220, 230), COLOR.Coin }
local DULL = Color3.fromRGB(150, 140, 128)
local EMBLEM_FACE = Color3.fromRGB(38, 50, 92)

local LAUREL = Color3.fromRGB(96, 170, 72)
local GEM = Color3.fromRGB(220, 50, 80)

-- A map emblem (EmblemRules) at level `tier` (the stage cleared, 0: dull, nothing earned yet): a kite shield in its
-- metal (EmblemRules.metal) with an upright sword behind it (EmblemRules.swords 2) or two crossed swords (3); the
-- last stage adds a laurel wreath round it and a gem on its top (EmblemRules.laurel). On its navy face a crown in
-- level `crown`'s metal (a gem on it for the last stage; 0: a small boss instead).
local function emblem(level: number, crownLevel: number): { filled: { Shape }, details: { Shape } }
	local metal = METALS[EmblemRules.metal(level)] or DULL
	local tier = EmblemRules.swords(level)
	local filled: { Shape } = {}
	if EmblemRules.laurel(level) then
		-- A branch of leaves up each side, above the pommels, under the swords and shield: each leaf along the curve,
		-- leaning a little outward.
		for _, side in { -1, 1 } do
			for step = 0, 3 do
				local angle = 62 + step * 24
				local x = 0.5 + side * 0.44 * math.sin(math.rad(angle))
				local y = 0.5 + 0.44 * math.cos(math.rad(angle))
				table.insert(filled, s(x, y, 0.1, 0.19, LAUREL, 0.5, side * (90 - angle + 25)))
			end
		end
	end
	if tier == 2 then
		-- Hilt up: pommel, grip and crossguard over the shield's top, the blade behind it.
		table.insert(filled, circle(0.5, 0.07, 0.12, metal))
		table.insert(filled, s(0.5, 0.17, 0.09, 0.16, metal, 0.3))
		table.insert(filled, s(0.5, 0.26, 0.42, 0.09, metal, 0.4))
	elseif tier >= 3 then
		for _, side in { -1, 1 } do
			local turn = -side * 40
			table.insert(filled, s(0.5, 0.45, 0.11, 0.92, metal, 0.4, turn))
			table.insert(filled, s(0.5 + side * 0.27, 0.74, 0.28, 0.07, metal, 0.4, turn))
			table.insert(filled, circle(0.5 + side * 0.33, 0.83, 0.11, metal))
		end
	end
	table.insert(filled, s(0.5, 0.5, 0.56, 0.4, metal, 0.2))
	table.insert(filled, s(0.5, 0.66, 0.4, 0.4, metal, 0.15, 45))
	if EmblemRules.laurel(level) then
		table.insert(filled, s(0.5, 0.3, 0.15, 0.15, GEM, 0.15, 45))
	end
	local details: { Shape } = {
		s(0.5, 0.5, 0.42, 0.28, EMBLEM_FACE, 0.2),
		s(0.5, 0.65, 0.29, 0.29, EMBLEM_FACE, 0.15, 45),
	}
	if EmblemRules.laurel(level) then
		table.insert(details, s(0.475, 0.285, 0.04, 0.04, Color3.new(1, 1, 1), 0.5))
	end
	if crownLevel > 0 then
		-- The Elite crown, a third of its size.
		local gold = METALS[EmblemRules.metal(crownLevel)] or DULL
		local function at(x: number, y: number, w: number, h: number, round: number?): Shape
			return s(0.5 + (x - 0.5) * 0.36, 0.6 + (y - 0.5) * 0.36, w * 0.36, h * 0.36, gold, round)
		end
		table.insert(details, at(0.22, 0.54, 0.16, 0.38, 0.2))
		table.insert(details, at(0.5, 0.48, 0.16, 0.5, 0.2))
		table.insert(details, at(0.78, 0.54, 0.16, 0.38, 0.2))
		table.insert(details, at(0.22, 0.34, 0.2, 0.2, 0.5))
		table.insert(details, at(0.5, 0.22, 0.2, 0.2, 0.5))
		table.insert(details, at(0.78, 0.34, 0.2, 0.2, 0.5))
		table.insert(details, at(0.5, 0.74, 0.8, 0.26, 0.1))
		if EmblemRules.laurel(crownLevel) then
			table.insert(details, s(0.5, 0.6 + 0.24 * 0.36, 0.07, 0.07, GEM, 0.5))
		end
	else
		table.insert(details, circle(0.5, 0.6, 0.12, metal))
	end
	return { filled = filled, details = details }
end

-- Each kind: shapes with an outline, then details drawn over them without one.
local DRAWINGS: { [Kind]: { filled: { Shape }, details: { Shape }? } } = {
	-- The Codex's emblems: each metal (its middle stage), the laurel, and a gold one with a silver crown.
	EmblemBronze = emblem(2, 0),
	EmblemSilver = emblem(5, 0),
	EmblemGold = emblem(8, 0),
	EmblemLaurel = emblem(10, 0),
	EmblemCrown = emblem(9, 6),
	Coin = {
		filled = { circle(0.5, 0.5, 0.86, COLOR.Coin) },
		details = { circle(0.5, 0.5, 0.52, COLOR.BrassDark), circle(0.5, 0.5, 0.4, COLOR.Coin) },
	},
	-- A brass gear (Cogs, the saved currency): four teeth bars through a round body, a dark hub hole.
	Cog = {
		filled = {
			s(0.5, 0.5, 0.2, 0.92, COLOR.Brass, 0.15),
			s(0.5, 0.5, 0.2, 0.92, COLOR.Brass, 0.15, 45),
			s(0.5, 0.5, 0.2, 0.92, COLOR.Brass, 0.15, 90),
			s(0.5, 0.5, 0.2, 0.92, COLOR.Brass, 0.15, 135),
			circle(0.5, 0.5, 0.7, COLOR.Brass),
		},
		details = { circle(0.5, 0.5, 0.5, COLOR.BrassDark), circle(0.5, 0.5, 0.26, COLOR.Ink) },
	},
	-- A steel gear (Settings), told apart from the brass Cog by its colour and six fat teeth.
	Gear = {
		filled = {
			s(0.5, 0.5, 0.26, 0.94, STEEL, 0.15),
			s(0.5, 0.5, 0.26, 0.94, STEEL, 0.15, 60),
			s(0.5, 0.5, 0.26, 0.94, STEEL, 0.15, 120),
			circle(0.5, 0.5, 0.72, STEEL),
		},
		details = { circle(0.5, 0.5, 0.36, STEEL_DARK), circle(0.5, 0.5, 0.22, COLOR.Ink) },
	},
	-- Three cream bars (the match menu).
	Menu = {
		filled = {
			s(0.5, 0.24, 0.8, 0.16, COLOR.Cream, 0.5),
			s(0.5, 0.5, 0.8, 0.16, COLOR.Cream, 0.5),
			s(0.5, 0.76, 0.8, 0.16, COLOR.Cream, 0.5),
		},
	},
	Core = {
		filled = { s(0.5, 0.5, 0.6, 0.6, COLOR.Core, 0.12, 45) },
		details = { s(0.42, 0.42, 0.18, 0.18, Color3.fromRGB(210, 250, 255), 0.3, 45) },
	},
	Heart = {
		filled = {
			circle(0.323, 0.363, 0.5, COLOR.Low),
			circle(0.677, 0.363, 0.5, COLOR.Low),
			s(0.5, 0.54, 0.5, 0.5, COLOR.Low, 0.08, 45),
		},
		details = { circle(0.3, 0.34, 0.14, Color3.fromRGB(255, 170, 160)) },
	},
	Trophy = {
		filled = {
			circle(0.24, 0.3, 0.26, COLOR.Coin),
			circle(0.76, 0.3, 0.26, COLOR.Coin),
			s(0.5, 0.32, 0.58, 0.44, COLOR.Coin, 0.4),
			s(0.5, 0.64, 0.14, 0.24, COLOR.Coin),
			s(0.5, 0.82, 0.5, 0.14, COLOR.Coin, 0.3),
		},
		details = {
			circle(0.24, 0.3, 0.1, COLOR.BrassDark),
			circle(0.76, 0.3, 0.1, COLOR.BrassDark),
			s(0.42, 0.28, 0.1, 0.22, Color3.fromRGB(255, 240, 170), 0.5),
		},
	},
	Skull = {
		filled = { circle(0.5, 0.42, 0.74, COLOR.Cream), s(0.5, 0.74, 0.44, 0.3, COLOR.Cream, 0.3) },
		details = {
			circle(0.36, 0.45, 0.2, COLOR.Ink),
			circle(0.64, 0.45, 0.2, COLOR.Ink),
			s(0.5, 0.62, 0.09, 0.09, COLOR.Ink, 0.2, 45),
			s(0.42, 0.81, 0.05, 0.13, COLOR.Ink),
			s(0.58, 0.81, 0.05, 0.13, COLOR.Ink),
		},
	},
	Clock = {
		filled = { s(0.5, 0.1, 0.22, 0.12, COLOR.Brass, 0.2), circle(0.5, 0.54, 0.8, COLOR.Cream) },
		details = {
			s(0.5, 0.41, 0.08, 0.3, COLOR.Ink, 0.5),
			s(0.62, 0.54, 0.28, 0.08, COLOR.Ink, 0.5),
			circle(0.5, 0.54, 0.13, COLOR.Bad),
		},
	},
	Upgrade = {
		filled = {
			s(0.36, 0.33, 0.2, 0.5, COLOR.Health, 0.3, 45),
			s(0.64, 0.33, 0.2, 0.5, COLOR.Health, 0.3, -45),
			s(0.5, 0.6, 0.2, 0.62, COLOR.Health, 0.3),
		},
	},
	Repair = {
		filled = { s(0.42, 0.6, 0.18, 0.66, STEEL, 0.4, 45), circle(0.66, 0.34, 0.42, STEEL) },
		details = { s(0.76, 0.24, 0.2, 0.2, COLOR.Ink, 0.1, 45) },
	},
	Sell = {
		filled = { s(0.5, 0.62, 0.8, 0.5, COLOR.Coin, 0.3), s(0.5, 0.36, 0.8, 0.34, COLOR.Coin, 0.5) },
		details = {
			s(0.5, 0.36, 0.5, 0.14, COLOR.BrassDark, 0.5),
			s(0.5, 0.6, 0.76, 0.05, COLOR.BrassDark),
			s(0.5, 0.74, 0.76, 0.05, COLOR.BrassDark),
		},
	},
	Wave = {
		filled = { s(0.24, 0.52, 0.1, 0.84, COLOR.Brass, 0.4), s(0.56, 0.32, 0.54, 0.38, COLOR.Combat, 0.12) },
		details = { s(0.56, 0.32, 0.16, 0.16, COLOR.Cream, 0.5) },
	},
	Player = {
		filled = { circle(0.5, 0.3, 0.42, COLOR.Cream), s(0.5, 0.78, 0.72, 0.42, COLOR.Cream, 0.5) },
	},
	Synergy = {
		filled = { circle(0.34, 0.5, 0.56, COLOR.Cream), circle(0.66, 0.5, 0.56, COLOR.Cream) },
		details = { circle(0.34, 0.5, 0.26, COLOR.Ink), circle(0.66, 0.5, 0.26, COLOR.Ink) },
	},
	Boon = {
		filled = { s(0.5, 0.5, 0.6, 0.6, COLOR.Cream, 0.1), s(0.5, 0.5, 0.6, 0.6, COLOR.Cream, 0.1, 45) },
		details = { circle(0.5, 0.5, 0.26, COLOR.Coin) },
	},
	Dare = {
		filled = { s(0.5, 0.36, 0.22, 0.54, COLOR.Cream, 0.4), circle(0.5, 0.83, 0.22, COLOR.Cream) },
	},
	-- A spool of cream thread (a Common), and a gold gem with a bright facet (a Rare).
	Common = {
		filled = {
			s(0.5, 0.18, 0.6, 0.14, COLOR.Brass, 0.3),
			s(0.5, 0.82, 0.6, 0.14, COLOR.Brass, 0.3),
			s(0.5, 0.5, 0.42, 0.56, COLOR.Cream, 0.15),
		},
		details = { s(0.5, 0.42, 0.42, 0.06, COLOR.Brass), s(0.5, 0.58, 0.42, 0.06, COLOR.Brass) },
	},
	Rare = {
		filled = { s(0.5, 0.5, 0.62, 0.62, COLOR.Coin, 0.1, 45) },
		details = { s(0.42, 0.42, 0.18, 0.18, COLOR.Cream, 0.05, 45) },
	},
	-- The lobby tiles. A red gift with a gold ribbon (the reward track).
	Gift = {
		filled = {
			circle(0.37, 0.19, 0.26, COLOR.Coin),
			circle(0.63, 0.19, 0.26, COLOR.Coin),
			s(0.5, 0.65, 0.74, 0.54, COLOR.Bad, 0.12),
			s(0.5, 0.36, 0.86, 0.2, COLOR.Bad, 0.2),
		},
		details = { s(0.5, 0.6, 0.14, 0.64, COLOR.Coin), s(0.5, 0.36, 0.86, 0.06, Color3.fromRGB(200, 90, 74)) },
	},
	-- A wooden chest with brass bands and a gold lock, gold coins heaped over its lid (the rewards inbox).
	Chest = {
		filled = {
			circle(0.32, 0.3, 0.3, COLOR.Coin),
			circle(0.56, 0.24, 0.32, COLOR.Coin),
			circle(0.74, 0.32, 0.26, COLOR.Coin),
			s(0.5, 0.44, 0.86, 0.22, PLANK, 0.35),
			s(0.5, 0.7, 0.86, 0.4, PLANK, 0.12),
		},
		details = {
			s(0.26, 0.6, 0.08, 0.6, COLOR.BrassDark),
			s(0.74, 0.6, 0.08, 0.6, COLOR.BrassDark),
			s(0.5, 0.54, 0.86, 0.05, COLOR.BrassDark),
			s(0.5, 0.58, 0.16, 0.2, COLOR.Coin, 0.2),
			circle(0.5, 0.6, 0.06, COLOR.Ink),
		},
	},
	-- A wooden chest, its lid tipped open on a gold glow, two sparkles over it (the daily box).
	DailyBox = {
		filled = {
			s(0.5, 0.36, 0.86, 0.22, PLANK, 0.35, -8),
			s(0.5, 0.7, 0.86, 0.4, PLANK, 0.12),
			s(0.5, 0.49, 0.72, 0.08, COLOR.Coin, 0.5),
			circle(0.22, 0.14, 0.12, COLOR.Coin),
			circle(0.78, 0.12, 0.1, COLOR.Coin),
		},
		details = {
			s(0.26, 0.7, 0.08, 0.4, COLOR.BrassDark),
			s(0.74, 0.7, 0.08, 0.4, COLOR.BrassDark),
			s(0.5, 0.62, 0.16, 0.2, COLOR.Coin, 0.2),
			circle(0.5, 0.64, 0.06, COLOR.Ink),
		},
	},
	-- Two gold quavers joined by a beam (music: the DJ booth).
	Music = {
		filled = {
			circle(0.32, 0.76, 0.3, COLOR.Coin),
			circle(0.74, 0.68, 0.3, COLOR.Coin),
			s(0.44, 0.46, 0.08, 0.6, COLOR.Coin),
			s(0.86, 0.38, 0.08, 0.6, COLOR.Coin),
			s(0.65, 0.16, 0.5, 0.12, COLOR.Coin, nil, -10),
		},
		details = { circle(0.27, 0.72, 0.08, Color3.fromRGB(255, 240, 170)) },
	},
	-- A teal puzzle piece (a piece of a box-only cosmetic).
	Piece = {
		filled = {
			s(0.44, 0.58, 0.6, 0.6, COLOR.Core, 0.15),
			circle(0.44, 0.24, 0.26, COLOR.Core),
			circle(0.78, 0.58, 0.26, COLOR.Core),
		},
		details = { s(0.34, 0.48, 0.16, 0.16, Color3.fromRGB(200, 250, 255), 0.4) },
	},
	-- A brass padlock (unlocks).
	Lock = {
		filled = { circle(0.5, 0.36, 0.5, STEEL), s(0.5, 0.66, 0.72, 0.5, COLOR.Coin, 0.15) },
		details = {
			circle(0.5, 0.36, 0.26, COLOR.Ink),
			circle(0.5, 0.6, 0.16, COLOR.Ink),
			s(0.5, 0.72, 0.08, 0.18, COLOR.Ink, 0.3),
		},
	},
	-- A red no-sign: a ring with a bar across (no enemies).
	None = {
		filled = { circle(0.5, 0.5, 0.86, COLOR.Bad) },
		details = { circle(0.5, 0.5, 0.58, COLOR.Ink), s(0.5, 0.5, 0.7, 0.15, COLOR.Bad, 0.3, -45) },
	},
	-- A gold medal on a ribbon (achievements).
	Medal = {
		filled = {
			s(0.38, 0.26, 0.18, 0.46, COLOR.Blue, 0.1, -22),
			s(0.62, 0.26, 0.18, 0.46, COLOR.Bad, 0.1, 22),
			circle(0.5, 0.64, 0.6, COLOR.Coin),
		},
		details = {
			circle(0.5, 0.64, 0.4, COLOR.BrassDark),
			s(0.5, 0.64, 0.22, 0.22, COLOR.Coin, 0.1),
			s(0.5, 0.64, 0.22, 0.22, COLOR.Coin, 0.1, 45),
		},
	},
	-- A wooden paint palette with a thumb hole and four dabs of paint (cosmetics).
	Palette = {
		filled = { s(0.5, 0.52, 0.86, 0.7, PLANK, 0.5, -15) },
		details = {
			circle(0.66, 0.66, 0.16, COLOR.Ink),
			circle(0.3, 0.44, 0.18, COLOR.Bad),
			circle(0.48, 0.3, 0.18, COLOR.Coin),
			circle(0.7, 0.36, 0.18, COLOR.Blue),
			circle(0.38, 0.68, 0.18, LEAF),
		},
	},
	-- A gold smiling face with its eyes closed happily (emotes).
	Emote = {
		filled = { circle(0.5, 0.5, 0.84, COLOR.Coin) },
		details = {
			s(0.34, 0.38, 0.16, 0.07, COLOR.Ink, 0.5, -12),
			s(0.66, 0.38, 0.16, 0.07, COLOR.Ink, 0.5, 12),
			circle(0.5, 0.58, 0.44, COLOR.Ink),
			s(0.5, 0.5, 0.5, 0.2, COLOR.Coin),
			circle(0.5, 0.66, 0.2, COLOR.Bad),
		},
	},
	-- A red shopping bag with a brass handle and a gold coin on it (the Shop).
	Shop = {
		filled = { circle(0.5, 0.3, 0.4, COLOR.BrassDark), s(0.5, 0.64, 0.76, 0.6, COLOR.Bad, 0.14) },
		details = {
			circle(0.5, 0.28, 0.22, COLOR.Ink),
			s(0.5, 0.39, 0.76, 0.06, Color3.fromRGB(200, 90, 74)),
			circle(0.5, 0.67, 0.3, COLOR.Coin),
			circle(0.5, 0.67, 0.16, COLOR.BrassDark),
		},
	},
	-- A cream die showing five, tipped a little (rerolls).
	Dice = {
		filled = { s(0.5, 0.5, 0.74, 0.74, COLOR.Cream, 0.18, -12) },
		details = {
			circle(0.31, 0.35, 0.14, COLOR.Ink),
			circle(0.65, 0.28, 0.14, COLOR.Ink),
			circle(0.5, 0.5, 0.14, COLOR.Ink),
			circle(0.35, 0.72, 0.14, COLOR.Ink),
			circle(0.69, 0.65, 0.14, COLOR.Ink),
		},
	},
	-- A gold percent sign (the daily box's odds).
	Odds = {
		filled = {
			s(0.5, 0.5, 0.16, 0.92, COLOR.Coin, 0.5, 40),
			circle(0.27, 0.27, 0.34, COLOR.Coin),
			circle(0.73, 0.73, 0.34, COLOR.Coin),
		},
		details = { circle(0.27, 0.27, 0.15, COLOR.Ink), circle(0.73, 0.73, 0.15, COLOR.Ink) },
	},
	-- Trap families. Kinetic: an orange arrow flying up and away (it moves enemies).
	Kinetic = {
		filled = {
			s(0.47, 0.53, 0.17, 0.66, COLOR.Combat, 0.4, 45),
			s(0.6, 0.25, 0.4, 0.17, COLOR.Combat, 0.4),
			s(0.75, 0.4, 0.17, 0.4, COLOR.Combat, 0.4),
		},
	},
	-- Elemental: a flame (burns, frost, storms and spills).
	Elemental = {
		filled = { s(0.5, 0.4, 0.44, 0.44, COLOR.Combat, 0.15, 45), circle(0.5, 0.62, 0.6, COLOR.Combat) },
		details = { s(0.5, 0.58, 0.2, 0.2, FLAME_CORE, 0.15, 45), circle(0.5, 0.7, 0.3, FLAME_CORE) },
	},
	-- Rune: a purple stone with a cream glyph (glyphs on the floor that trigger under enemies).
	Rune = {
		filled = { s(0.5, 0.5, 0.7, 0.82, RUNE, 0.22) },
		details = {
			s(0.5, 0.5, 0.1, 0.52, COLOR.Cream, 0.5),
			s(0.4, 0.38, 0.1, 0.28, COLOR.Cream, 0.5, -45),
			s(0.6, 0.62, 0.1, 0.28, COLOR.Cream, 0.5, -45),
		},
	},
	-- Sentry: a stone tower with an arrow slit (towers that shoot).
	Sentry = {
		filled = {
			s(0.5, 0.62, 0.5, 0.66, STONE, 0.08),
			s(0.5, 0.3, 0.7, 0.16, STONE, 0.08),
			s(0.24, 0.18, 0.16, 0.16, STONE, 0.1),
			s(0.5, 0.18, 0.16, 0.16, STONE, 0.1),
			s(0.76, 0.18, 0.16, 0.16, STONE, 0.1),
		},
		details = { s(0.5, 0.6, 0.09, 0.26, COLOR.Ink, 0.5) },
	},
	-- Ricochet: a boulder bouncing off the ground (shots that bounce between enemies).
	Ricochet = {
		filled = {
			s(0.5, 0.88, 0.84, 0.08, STONE, 0.5),
			s(0.27, 0.54, 0.57, 0.08, COLOR.Build, 0.5, 58),
			s(0.61, 0.56, 0.57, 0.08, COLOR.Build, 0.5, -48),
			circle(0.8, 0.26, 0.34, STONE),
		},
		details = { circle(0.74, 0.2, 0.09, COLOR.Ink) },
	},
	-- Barricade: two posts and two planks (it blocks and reroutes).
	Barricade = {
		filled = {
			s(0.28, 0.56, 0.13, 0.76, POST, 0.2),
			s(0.72, 0.56, 0.13, 0.76, POST, 0.2),
			s(0.5, 0.42, 0.9, 0.18, PLANK, 0.2),
			s(0.5, 0.7, 0.9, 0.18, PLANK, 0.2),
		},
		details = { circle(0.28, 0.42, 0.07, COLOR.Ink), circle(0.72, 0.7, 0.07, COLOR.Ink) },
	},
	-- Mechanical: a steel wind-up key (contraptions).
	Mechanical = {
		filled = {
			circle(0.33, 0.28, 0.4, STEEL),
			circle(0.67, 0.28, 0.4, STEEL),
			s(0.5, 0.62, 0.15, 0.6, STEEL, 0.2),
			s(0.61, 0.72, 0.2, 0.09, STEEL, 0.2),
			s(0.61, 0.86, 0.2, 0.09, STEEL, 0.2),
		},
		details = { circle(0.33, 0.28, 0.16, COLOR.Ink), circle(0.67, 0.28, 0.16, COLOR.Ink) },
	},
	-- Support: a blue banner hung from a brass rod, a cream plus on it (auras that help what stands near).
	Support = {
		filled = {
			s(0.5, 0.48, 0.6, 0.66, COLOR.Blue, 0.06),
			s(0.35, 0.8, 0.21, 0.21, COLOR.Blue, 0.05, 45),
			s(0.65, 0.8, 0.21, 0.21, COLOR.Blue, 0.05, 45),
			s(0.5, 0.13, 0.82, 0.09, COLOR.Brass, 0.5),
			circle(0.11, 0.13, 0.14, COLOR.Brass),
			circle(0.89, 0.13, 0.14, COLOR.Brass),
		},
		details = { s(0.5, 0.47, 0.36, 0.12, COLOR.Cream, 0.3), s(0.5, 0.47, 0.12, 0.36, COLOR.Cream, 0.3) },
	},
	-- Summoning: a gnome's head, red pointed hat and cream beard (sends out helpers and decoys).
	Summoning = {
		filled = {
			s(0.5, 0.4, 0.44, 0.44, GNOME_HAT, 0.08, 45),
			circle(0.5, 0.54, 0.36, GNOME_SKIN),
			s(0.5, 0.4, 0.68, 0.12, GNOME_HAT, 0.5),
			circle(0.5, 0.73, 0.44, COLOR.Cream),
			s(0.5, 0.62, 0.48, 0.14, COLOR.Cream, 0.5),
			circle(0.5, 0.57, 0.15, GNOME_NOSE),
		},
		details = { circle(0.39, 0.5, 0.07, COLOR.Ink), circle(0.61, 0.5, 0.07, COLOR.Ink) },
	},
	-- Setup: a goblin squeezed between two brass chevrons (a form that slows, holds, pulls or weakens enemies for
	-- the damage forms; not a family).
	Setup = {
		filled = {
			s(0.16, 0.42, 0.26, 0.14, COLOR.Brass, 0.5, 40),
			s(0.16, 0.58, 0.26, 0.14, COLOR.Brass, 0.5, -40),
			s(0.84, 0.42, 0.26, 0.14, COLOR.Brass, 0.5, -40),
			s(0.84, 0.58, 0.26, 0.14, COLOR.Brass, 0.5, 40),
			circle(0.5, 0.5, 0.4, ENEMY),
		},
		details = { circle(0.43, 0.46, 0.08, COLOR.Ink), circle(0.57, 0.46, 0.08, COLOR.Ink) },
	},
	-- The shop. Place: a hammer (what a trap costs to place).
	Place = {
		filled = { s(0.4, 0.6, 0.14, 0.68, PLANK, 0.4, 45), s(0.64, 0.36, 0.56, 0.24, STEEL, 0.12, 45) },
		details = { s(0.78, 0.22, 0.14, 0.24, STEEL_DARK, 0.1, 45) },
	},
	-- Swap: two arrows passing (a bought weapon replaces yours).
	Swap = {
		filled = {
			s(0.44, 0.32, 0.56, 0.13, COLOR.Build, 0.5),
			s(0.68, 0.25, 0.22, 0.13, COLOR.Build, 0.5, 40),
			s(0.68, 0.39, 0.22, 0.13, COLOR.Build, 0.5, -40),
			s(0.56, 0.68, 0.56, 0.13, COLOR.Build, 0.5),
			s(0.32, 0.61, 0.22, 0.13, COLOR.Build, 0.5, -40),
			s(0.32, 0.75, 0.22, 0.13, COLOR.Build, 0.5, 40),
		},
	},
	-- Preview: an eye (a form you haven't unlocked, yours for this run only).
	Preview = {
		filled = { s(0.5, 0.5, 0.9, 0.52, COLOR.Cream, 0.5) },
		details = { circle(0.5, 0.5, 0.36, COLOR.Blue), circle(0.5, 0.5, 0.16, COLOR.Ink) },
	},
	-- Stats. Damage: a red burst with a hot core.
	Damage = {
		filled = {
			s(0.5, 0.5, 0.66, 0.66, COLOR.Bad, 0.08),
			s(0.5, 0.5, 0.66, 0.66, COLOR.Bad, 0.08, 30),
			s(0.5, 0.5, 0.66, 0.66, COLOR.Bad, 0.08, 60),
		},
		details = {
			s(0.5, 0.5, 0.38, 0.38, COLOR.Combat, 0.08, 15),
			s(0.5, 0.5, 0.38, 0.38, COLOR.Combat, 0.08, 60),
			circle(0.5, 0.5, 0.22, FLAME_CORE),
		},
	},
	-- Range: rings round a dot, with a reach line out to the edge.
	Range = {
		filled = { circle(0.5, 0.5, 0.9, COLOR.Build) },
		details = {
			circle(0.5, 0.5, 0.68, COLOR.Blue),
			circle(0.5, 0.5, 0.44, COLOR.Build),
			s(0.7, 0.5, 0.4, 0.08, COLOR.Cream, 0.5),
			circle(0.5, 0.5, 0.18, COLOR.Ink),
		},
	},
	-- Knockback: a cream arrow shoved right, speed lines behind it.
	Knockback = {
		filled = {
			s(0.55, 0.5, 0.5, 0.18, COLOR.Cream, 0.3),
			s(0.73, 0.39, 0.32, 0.16, COLOR.Cream, 0.4, 40),
			s(0.73, 0.61, 0.32, 0.16, COLOR.Cream, 0.4, -40),
			s(0.14, 0.3, 0.18, 0.09, COLOR.Build, 0.5),
			s(0.1, 0.7, 0.16, 0.09, COLOR.Build, 0.5),
		},
	},
	-- Launch: a ball flung up off a steel spring.
	Launch = {
		filled = {
			s(0.5, 0.9, 0.7, 0.09, COLOR.BrassDark, 0.4),
			s(0.5, 0.79, 0.46, 0.08, STEEL, 0.5, -14),
			s(0.5, 0.69, 0.46, 0.08, STEEL, 0.5, 14),
			s(0.5, 0.59, 0.46, 0.08, STEEL, 0.5, -14),
			s(0.5, 0.5, 0.56, 0.08, STEEL, 0.4),
			circle(0.5, 0.2, 0.3, COLOR.Combat),
		},
	},
	-- Swing: a fan of five blades from a brass hub (how wide a swing reaches).
	Swing = {
		filled = {
			s(0.258, 0.7, 0.15, 0.56, COLOR.Cream, 0.5, -60),
			s(0.36, 0.598, 0.15, 0.56, COLOR.Cream, 0.5, -30),
			s(0.5, 0.56, 0.15, 0.56, COLOR.Cream, 0.5),
			s(0.64, 0.598, 0.15, 0.56, COLOR.Cream, 0.5, 30),
			s(0.742, 0.7, 0.15, 0.56, COLOR.Cream, 0.5, 60),
			circle(0.5, 0.84, 0.22, COLOR.Brass),
		},
	},
	-- Pierce: an arrow through a red disc.
	Pierce = {
		filled = {
			circle(0.5, 0.5, 0.48, COLOR.Bad),
			s(0.47, 0.5, 0.78, 0.1, STEEL, 0.4),
			s(0.79, 0.42, 0.22, 0.11, STEEL, 0.4, 40),
			s(0.79, 0.58, 0.22, 0.11, STEEL, 0.4, -40),
			s(0.11, 0.5, 0.1, 0.24, COLOR.Cream, 0.3),
		},
	},
	-- Bounces: a ball and the dots of its bounce off the ground.
	Bounces = {
		filled = {
			s(0.5, 0.9, 0.86, 0.08, COLOR.Cream, 0.5),
			circle(0.12, 0.3, 0.1, COLOR.Coin),
			circle(0.22, 0.54, 0.1, COLOR.Coin),
			circle(0.35, 0.74, 0.1, COLOR.Coin),
			circle(0.5, 0.6, 0.1, COLOR.Coin),
			circle(0.74, 0.32, 0.34, COLOR.Coin),
		},
		details = { circle(0.68, 0.26, 0.1, FLAME_CORE) },
	},
	-- Area: a puddle with a two-headed arrow over it (blast and puddle size).
	Area = {
		filled = {
			s(0.5, 0.68, 0.92, 0.44, COLOR.Build, 0.5),
			s(0.5, 0.22, 0.72, 0.08, COLOR.Cream, 0.5),
			s(0.2, 0.17, 0.18, 0.08, COLOR.Cream, 0.5, -40),
			s(0.2, 0.27, 0.18, 0.08, COLOR.Cream, 0.5, 40),
			s(0.8, 0.17, 0.18, 0.08, COLOR.Cream, 0.5, 40),
			s(0.8, 0.27, 0.18, 0.08, COLOR.Cream, 0.5, -40),
		},
		details = { s(0.5, 0.68, 0.58, 0.24, COLOR.Blue, 0.5) },
	},
	-- Chain: two steel links joined by a third seen edge on (hits passed on, lightning reach).
	Chain = {
		filled = {
			s(0.27, 0.73, 0.46, 0.28, STEEL, 0.5, -45),
			s(0.73, 0.27, 0.46, 0.28, STEEL, 0.5, -45),
			s(0.5, 0.5, 0.36, 0.1, STEEL, 0.5, -45),
		},
		details = {
			s(0.27, 0.73, 0.26, 0.08, COLOR.Ink, 0.5, -45),
			s(0.73, 0.27, 0.26, 0.08, COLOR.Ink, 0.5, -45),
		},
	},
	-- Stacks: three purple slabs piled up (status stacks per hit).
	Stacks = {
		filled = {
			s(0.5, 0.78, 0.84, 0.18, RUNE, 0.3),
			s(0.5, 0.53, 0.68, 0.18, RUNE, 0.3),
			s(0.5, 0.28, 0.52, 0.18, RUNE, 0.3),
		},
		details = {
			s(0.5, 0.74, 0.6, 0.05, COLOR.Cream, 0.5),
			s(0.5, 0.49, 0.44, 0.05, COLOR.Cream, 0.5),
			s(0.5, 0.24, 0.28, 0.05, COLOR.Cream, 0.5),
		},
	},
	-- Volley: three arrows flying side by side (arrows per volley).
	Volley = {
		filled = {
			s(0.33, 0.33, 0.07, 0.5, STEEL, 0.4, 45),
			s(0.5, 0.5, 0.07, 0.5, STEEL, 0.4, 45),
			s(0.67, 0.67, 0.07, 0.5, STEEL, 0.4, 45),
			s(0.5, 0.16, 0.15, 0.15, COLOR.Brass, 0.1, 45),
			s(0.67, 0.33, 0.15, 0.15, COLOR.Brass, 0.1, 45),
			s(0.84, 0.5, 0.15, 0.15, COLOR.Brass, 0.1, 45),
		},
	},
	-- Statuses. Frozen: a solid ice block (Chilled is a thin snowflake).
	Frozen = {
		filled = { s(0.5, 0.52, 0.76, 0.76, ICE, 0.14) },
		details = {
			s(0.5, 0.52, 0.52, 0.52, ICE_DEEP, 0.1),
			s(0.34, 0.36, 0.26, 0.08, WHITE, 0.5, -45),
			circle(0.64, 0.66, 0.1, WHITE),
		},
	},
	-- Electrocuted: a bolt on a water drop's blue disc, sparks flying (Shocked is the bare bolt).
	Electrocuted = {
		filled = { circle(0.5, 0.5, 0.8, WET), circle(0.12, 0.18, 0.12, SPARK), circle(0.88, 0.82, 0.12, SPARK) },
		details = bolt(0.5, 0.5, 0.85, SPARK),
	},
	Shocked = { filled = bolt(0.5, 0.5, 1, SPARK) },
	-- Rooted: green roots splaying from a stump, leaves on top.
	Rooted = {
		filled = {
			s(0.32, 0.72, 0.13, 0.42, VINE, 0.5, 40),
			s(0.68, 0.72, 0.13, 0.42, VINE, 0.5, -40),
			s(0.5, 0.76, 0.13, 0.4, VINE, 0.5),
			s(0.5, 0.42, 0.24, 0.46, VINE, 0.3),
			s(0.68, 0.2, 0.32, 0.16, LEAF, 0.5, -30),
			s(0.32, 0.22, 0.28, 0.15, LEAF, 0.5, 30),
		},
	},
	-- Staggered: a dizzy halo with stars round it.
	Staggered = {
		filled = {
			s(0.5, 0.62, 0.9, 0.36, DIZZY, 0.5),
			s(0.5, 0.62, 0.64, 0.16, COLOR.Ink, 0.5),
			s(0.22, 0.28, 0.24, 0.24, DIZZY, 0.05, 45),
			s(0.74, 0.2, 0.2, 0.2, DIZZY, 0.05, 45),
		},
	},
	-- Burning: three flames, the middle one tallest (the Elemental family is one flame).
	Burning = {
		filled = {
			s(0.24, 0.54, 0.22, 0.22, FIRE_DEEP, 0.15, 45),
			circle(0.24, 0.68, 0.3, FIRE_DEEP),
			s(0.76, 0.54, 0.22, 0.22, FIRE_DEEP, 0.15, 45),
			circle(0.76, 0.68, 0.3, FIRE_DEEP),
			s(0.5, 0.34, 0.36, 0.36, FIRE, 0.15, 45),
			circle(0.5, 0.6, 0.52, FIRE),
		},
		details = { s(0.5, 0.56, 0.16, 0.16, FLAME_CORE, 0.15, 45), circle(0.5, 0.68, 0.24, FLAME_CORE) },
	},
	-- Chilled: a snowflake.
	Chilled = {
		filled = {
			s(0.5, 0.5, 0.13, 0.9, FROST, 0.5),
			s(0.5, 0.5, 0.13, 0.9, FROST, 0.5, 60),
			s(0.5, 0.5, 0.13, 0.9, FROST, 0.5, 120),
		},
		details = { circle(0.5, 0.5, 0.14, ICE_DEEP) },
	},
	-- Slowed: a snail.
	Slowed = {
		filled = {
			s(0.54, 0.8, 0.84, 0.16, SNAIL_BODY, 0.5),
			s(0.85, 0.58, 0.07, 0.28, SNAIL_BODY, 0.5, 20),
			circle(0.89, 0.44, 0.12, SNAIL_BODY),
			circle(0.42, 0.52, 0.58, SNAIL),
		},
		details = { circle(0.42, 0.52, 0.36, SNAIL_DEEP), circle(0.44, 0.5, 0.16, SNAIL) },
	},
	-- Tarred: a dripping blob of tar.
	Tarred = {
		filled = {
			s(0.5, 0.4, 0.82, 0.5, TAR, 0.4),
			s(0.3, 0.68, 0.15, 0.36, TAR, 0.5),
			s(0.56, 0.74, 0.15, 0.46, TAR, 0.5),
			s(0.77, 0.64, 0.13, 0.26, TAR, 0.5),
		},
		details = { s(0.34, 0.32, 0.24, 0.08, Color3.fromRGB(160, 145, 120), 0.5) },
	},
	-- Rusted: a rusty nut.
	Rusted = {
		filled = { s(0.5, 0.5, 0.8, 0.8, RUST, 0.15), s(0.5, 0.5, 0.8, 0.8, RUST, 0.15, 45) },
		details = {
			circle(0.5, 0.5, 0.34, COLOR.Ink),
			circle(0.26, 0.36, 0.14, RUST_DEEP),
			circle(0.72, 0.72, 0.16, RUST_DEEP),
			circle(0.72, 0.26, 0.09, RUST_DEEP),
		},
	},
	-- Exposed: a cracked pink shield (it takes more damage).
	Exposed = {
		filled = shield(EXPOSED),
		details = { s(0.45, 0.34, 0.07, 0.34, COLOR.Ink, 0.5, -25), s(0.53, 0.62, 0.07, 0.34, COLOR.Ink, 0.5, 25) },
	},
	-- Weakened: a grey burst with a red arrow down (it deals less damage).
	Weakened = {
		filled = {
			s(0.42, 0.44, 0.58, 0.58, WEAK, 0.08),
			s(0.42, 0.44, 0.58, 0.58, WEAK, 0.08, 30),
			s(0.42, 0.44, 0.58, 0.58, WEAK, 0.08, 60),
			s(0.8, 0.6, 0.12, 0.46, COLOR.Low, 0.4),
			s(0.73, 0.82, 0.12, 0.24, COLOR.Low, 0.4, -40),
			s(0.87, 0.82, 0.12, 0.24, COLOR.Low, 0.4, 40),
		},
	},
	-- Hushed: an aura ring struck through (its aura is off).
	Hushed = {
		filled = {
			circle(0.5, 0.5, 0.84, HUSH),
			circle(0.5, 0.5, 0.52, COLOR.Ink),
			s(0.5, 0.5, 0.14, 0.98, COLOR.Low, 0.4, 45),
		},
	},
	-- Bruised: a purple blotch.
	Bruised = {
		filled = { circle(0.46, 0.52, 0.66, BRUISE), circle(0.66, 0.36, 0.38, BRUISE), circle(0.64, 0.7, 0.36, BRUISE) },
		details = { circle(0.5, 0.52, 0.36, BRUISE_DEEP), circle(0.34, 0.4, 0.12, Color3.fromRGB(175, 150, 235)) },
	},
	-- Wet: a water drop.
	Wet = {
		filled = { s(0.5, 0.34, 0.36, 0.36, WET, 0.05, 45), circle(0.5, 0.6, 0.6, WET) },
		details = { circle(0.4, 0.64, 0.14, Color3.fromRGB(200, 235, 255)) },
	},
	-- Scalded: steam puffs rising off heat.
	Scalded = {
		filled = {
			s(0.5, 0.9, 0.74, 0.1, FIRE, 0.5),
			circle(0.3, 0.64, 0.26, STEAM),
			circle(0.52, 0.7, 0.3, STEAM),
			circle(0.36, 0.38, 0.22, STEAM),
			circle(0.66, 0.44, 0.26, STEAM),
			circle(0.7, 0.18, 0.2, STEAM),
		},
	},
	-- Slippery: an enemy sliding on ice, speed lines behind.
	Slippery = {
		filled = {
			s(0.5, 0.84, 0.92, 0.16, SLIP, 0.5),
			s(0.2, 0.42, 0.22, 0.07, COLOR.Cream, 0.5),
			s(0.16, 0.58, 0.18, 0.07, COLOR.Cream, 0.5),
			circle(0.6, 0.5, 0.42, ENEMY),
		},
		details = { s(0.3, 0.82, 0.22, 0.05, WHITE, 0.5), circle(0.68, 0.46, 0.08, COLOR.Ink) },
	},
	-- Surfaces: a pool on the floor, each with its own mark. Puddle: blue, a drop falling into it.
	Puddle = {
		filled = join(pool(WET), { s(0.66, 0.22, 0.2, 0.2, WET, 0.05, 45), circle(0.66, 0.3, 0.26, WET) }),
		details = { s(0.36, 0.62, 0.3, 0.07, WET_LIGHT, 0.5), circle(0.62, 0.32, 0.08, WET_LIGHT) },
	},
	-- Lava: a glowing orange pool, bubbles and a flame on it.
	Lava = {
		filled = join(pool(FIRE_DEEP), { s(0.56, 0.32, 0.2, 0.2, FIRE, 0.15, 45), circle(0.56, 0.42, 0.28, FIRE) }),
		details = {
			s(0.5, 0.72, 0.6, 0.16, FIRE, 0.5),
			circle(0.24, 0.66, 0.1, FLAME_CORE),
			circle(0.78, 0.72, 0.08, FLAME_CORE),
			circle(0.56, 0.45, 0.12, FLAME_CORE),
		},
	},
	-- Goo: a green pool with bubbles rising.
	Goo = {
		filled = join(pool(GOO_DEEP), { circle(0.64, 0.36, 0.24, GOO), circle(0.4, 0.22, 0.16, GOO) }),
		details = { s(0.5, 0.72, 0.6, 0.16, GOO, 0.5), circle(0.6, 0.32, 0.08, WHITE), circle(0.24, 0.64, 0.1, GOO) },
	},
	-- IcePatch: a pale ice sheet with glints (Slippery's floor).
	IcePatch = {
		filled = pool(FROST, 0.62),
		details = {
			s(0.3, 0.58, 0.26, 0.06, WHITE, 0.5, -20),
			s(0.62, 0.66, 0.34, 0.06, WHITE, 0.5, -20),
			s(0.5, 0.62, 0.05, 0.22, ICE_DEEP, 0.5, 35),
		},
	},
	-- ChargedPuddle: a blue pool with a bolt standing in it.
	ChargedPuddle = {
		filled = join(pool(WET), bolt(0.5, 0.4, 0.75, SPARK)),
		details = {
			s(0.26, 0.72, 0.2, 0.06, WET_LIGHT, 0.5),
			circle(0.84, 0.62, 0.1, SPARK),
			circle(0.14, 0.6, 0.08, SPARK),
		},
	},
	-- Steam: a pale pool with puffs rising off it.
	Steam = {
		filled = join(pool(WET, 0.76), {
			circle(0.36, 0.46, 0.3, STEAM),
			circle(0.62, 0.38, 0.34, STEAM),
			circle(0.46, 0.18, 0.22, STEAM),
		}),
		details = { s(0.5, 0.78, 0.6, 0.12, WET_LIGHT, 0.5) },
	},
	-- Reactions. FlashFreeze: a water drop locked in an ice block.
	FlashFreeze = {
		filled = { s(0.5, 0.52, 0.8, 0.8, ICE, 0.14) },
		details = {
			s(0.5, 0.4, 0.24, 0.24, WET, 0.05, 45),
			circle(0.5, 0.56, 0.38, WET),
			s(0.24, 0.24, 0.2, 0.06, WHITE, 0.5, -45),
			circle(0.44, 0.58, 0.1, WET_LIGHT),
		},
	},
	-- Shatter: an ice block burst into shards, a white flash in the gap.
	Shatter = {
		filled = {
			s(0.26, 0.28, 0.32, 0.32, ICE, 0.1, 20),
			s(0.76, 0.26, 0.28, 0.28, ICE, 0.1, -15),
			s(0.24, 0.76, 0.28, 0.28, ICE, 0.1, -25),
			s(0.74, 0.74, 0.34, 0.34, ICE, 0.1, 10),
			s(0.5, 0.5, 0.26, 0.26, WHITE, 0.1, 45),
		},
		details = { s(0.24, 0.26, 0.14, 0.05, WHITE, 0.5, -30), s(0.76, 0.76, 0.16, 0.05, WHITE, 0.5, -30) },
	},
	-- ThawBurst: a flame under a melting ice block, drops flying.
	ThawBurst = {
		filled = {
			s(0.5, 0.34, 0.62, 0.5, ICE, 0.14),
			circle(0.12, 0.62, 0.14, WET),
			circle(0.88, 0.62, 0.14, WET),
			s(0.5, 0.6, 0.26, 0.26, FIRE, 0.15, 45),
			circle(0.5, 0.74, 0.4, FIRE),
		},
		details = { s(0.36, 0.22, 0.2, 0.06, WHITE, 0.5, -30), circle(0.5, 0.78, 0.18, FLAME_CORE) },
	},
	-- FrostCrack: an ice block split by a bolt.
	FrostCrack = {
		filled = { s(0.5, 0.52, 0.8, 0.8, ICE, 0.14) },
		details = join({ s(0.5, 0.52, 0.18, 0.86, COLOR.Ink, 0.3, 30) }, bolt(0.5, 0.52, 0.8, SPARK)),
	},
	-- SteamBurst: a white burst of steam round a flame.
	SteamBurst = {
		filled = burst(0.5, 0.5, 0.7, STEAM),
		details = {
			s(0.5, 0.44, 0.2, 0.2, FIRE, 0.15, 45),
			circle(0.5, 0.56, 0.3, FIRE),
			circle(0.5, 0.6, 0.14, FLAME_CORE),
		},
	},
	-- TarBlaze: a tar blob going up in flames.
	TarBlaze = {
		filled = {
			s(0.5, 0.74, 0.86, 0.36, TAR, 0.4),
			s(0.5, 0.34, 0.32, 0.32, FIRE, 0.15, 45),
			circle(0.5, 0.52, 0.46, FIRE),
			s(0.22, 0.5, 0.16, 0.16, FIRE_DEEP, 0.15, 45),
			s(0.78, 0.5, 0.16, 0.16, FIRE_DEEP, 0.15, 45),
		},
		details = { circle(0.5, 0.56, 0.22, FLAME_CORE), s(0.3, 0.78, 0.2, 0.06, Color3.fromRGB(160, 145, 120), 0.5) },
	},
	-- Heavy: a tilted sledgehammer, iron head on a wooden handle (heavy hits: Maul, Arbalest).
	Heavy = {
		filled = { s(0.42, 0.6, 0.14, 0.76, PLANK, 0.4, 45), s(0.64, 0.36, 0.7, 0.34, IRON, 0.12, 45) },
		details = { s(0.6, 0.32, 0.5, 0.07, STEEL_DARK, 0.5, 45), s(0.2, 0.82, 0.16, 0.16, POST, 0.4, 45) },
	},
	-- Conditions. LowHp: a grey heart with only its tip still red.
	LowHp = {
		filled = heart(COLOR.Grey),
		details = { s(0.5, 0.72, 0.24, 0.24, COLOR.Low, 0.08, 45) },
	},
	-- Big: a big enemy beside a small one.
	Big = {
		filled = {
			circle(0.18, 0.64, 0.2, ENEMY),
			s(0.18, 0.84, 0.24, 0.2, ENEMY, 0.4),
			circle(0.62, 0.3, 0.38, ENEMY),
			s(0.62, 0.7, 0.6, 0.5, ENEMY, 0.35),
		},
		details = { circle(0.55, 0.3, 0.08, COLOR.Ink), circle(0.69, 0.3, 0.08, COLOR.Ink) },
	},
	-- Airborne: an enemy flung up off the ground.
	Airborne = {
		filled = {
			s(0.5, 0.92, 0.8, 0.07, COLOR.Cream, 0.5),
			s(0.42, 0.7, 0.07, 0.26, COLOR.Cream, 0.5),
			s(0.62, 0.74, 0.07, 0.2, COLOR.Cream, 0.5),
			circle(0.52, 0.32, 0.46, ENEMY),
		},
		details = { circle(0.45, 0.28, 0.09, COLOR.Ink), circle(0.6, 0.28, 0.09, COLOR.Ink) },
	},
	-- Crit: a gold four-point sparkle.
	Crit = {
		filled = {
			s(0.5, 0.5, 0.2, 0.92, COLOR.Coin, 0.5),
			s(0.5, 0.5, 0.92, 0.2, COLOR.Coin, 0.5),
			s(0.5, 0.5, 0.4, 0.4, COLOR.Coin, 0.1, 45),
		},
		details = { circle(0.5, 0.5, 0.18, WHITE) },
	},
	-- Trap: a steel jaw trap with a brass plate.
	Trap = {
		filled = {
			s(0.5, 0.86, 0.92, 0.12, STEEL_DARK, 0.3),
			circle(0.5, 0.54, 0.76, STEEL),
			circle(0.5, 0.54, 0.48, COLOR.Ink),
			s(0.5, 0.32, 0.13, 0.13, STEEL, 0.1, 45),
			s(0.28, 0.5, 0.13, 0.13, STEEL, 0.1, 45),
			s(0.72, 0.5, 0.13, 0.13, STEEL, 0.1, 45),
			s(0.34, 0.72, 0.13, 0.13, STEEL, 0.1, 45),
			s(0.66, 0.72, 0.13, 0.13, STEEL, 0.1, 45),
			circle(0.5, 0.56, 0.16, COLOR.Brass),
		},
	},
	-- Speed: a double chevron.
	Speed = { filled = join(chevron(0.36, COLOR.Build), chevron(0.66, COLOR.Build)) },
	-- Shield: a steel kite shield with a blue cross (taking less damage).
	Shield = {
		filled = shield(STEEL),
		details = { s(0.5, 0.5, 0.1, 0.6, COLOR.Blue), s(0.5, 0.4, 0.5, 0.1, COLOR.Blue) },
	},
	-- Caster: a purple wizard's hat.
	Caster = {
		filled = {
			s(0.5, 0.82, 0.94, 0.14, RUNE, 0.5),
			s(0.5, 0.67, 0.54, 0.2, RUNE, 0.3),
			s(0.53, 0.49, 0.4, 0.2, RUNE, 0.3),
			s(0.57, 0.32, 0.26, 0.2, RUNE, 0.3),
			s(0.64, 0.16, 0.13, 0.15, RUNE, 0.5),
		},
		details = { s(0.5, 0.71, 0.52, 0.06, COLOR.Coin), s(0.52, 0.52, 0.13, 0.13, COLOR.Coin, 0.1, 45) },
	},
	-- Ranged: a bow with an arrow nocked.
	Ranged = {
		filled = {
			s(0.37, 0.3, 0.11, 0.5, PLANK, 0.5, 33),
			s(0.37, 0.7, 0.11, 0.5, PLANK, 0.5, -33),
			s(0.5, 0.5, 0.04, 0.8, COLOR.Cream),
			s(0.56, 0.5, 0.64, 0.07, STEEL, 0.4),
			s(0.82, 0.44, 0.18, 0.08, STEEL, 0.4, 40),
			s(0.82, 0.56, 0.18, 0.08, STEEL, 0.4, -40),
		},
	},
	-- Flying: a white feathered wing, its feathers fanned and edged in sky blue.
	Flying = {
		filled = {
			s(0.36, 0.3, 0.56, 0.2, COLOR.Cream, 0.5, -32),
			s(0.5, 0.48, 0.74, 0.17, COLOR.Cream, 0.5, -14),
			s(0.52, 0.64, 0.68, 0.16, COLOR.Cream, 0.5, 2),
			s(0.5, 0.79, 0.54, 0.15, COLOR.Cream, 0.5, 18),
		},
		details = {
			s(0.56, 0.5, 0.48, 0.04, ICE_DEEP, 0.5, -14),
			s(0.58, 0.65, 0.44, 0.04, ICE_DEEP, 0.5, 2),
			s(0.55, 0.8, 0.34, 0.04, ICE_DEEP, 0.5, 18),
		},
	},
	-- AimFirst: a steel crosshair with a red dot (shoots these first).
	AimFirst = {
		filled = {
			circle(0.5, 0.5, 0.7, STEEL),
			circle(0.5, 0.5, 0.48, COLOR.Ink),
			s(0.5, 0.12, 0.08, 0.26, STEEL, 0.3),
			s(0.5, 0.88, 0.08, 0.26, STEEL, 0.3),
			s(0.12, 0.5, 0.26, 0.08, STEEL, 0.3),
			s(0.88, 0.5, 0.26, 0.08, STEEL, 0.3),
		},
		details = { circle(0.5, 0.5, 0.18, COLOR.Low) },
	},
	-- Stop: a red stop sign (attacks and spells stopped).
	Stop = {
		filled = { s(0.5, 0.5, 0.84, 0.84, COLOR.Low, 0.12), s(0.5, 0.5, 0.84, 0.84, COLOR.Low, 0.12, 45) },
		details = { s(0.5, 0.5, 0.56, 0.16, COLOR.Cream, 0.2) },
	},
	-- Enemy traits. Elite: a gold crown with a red gem.
	Elite = {
		filled = {
			s(0.22, 0.54, 0.14, 0.36, COLOR.Coin, 0.2),
			s(0.5, 0.48, 0.14, 0.48, COLOR.Coin, 0.2),
			s(0.78, 0.54, 0.14, 0.36, COLOR.Coin, 0.2),
			circle(0.22, 0.34, 0.15, COLOR.Coin),
			circle(0.5, 0.22, 0.15, COLOR.Coin),
			circle(0.78, 0.34, 0.15, COLOR.Coin),
			s(0.5, 0.74, 0.76, 0.24, COLOR.Coin, 0.1),
		},
		details = { s(0.5, 0.74, 0.13, 0.13, COLOR.Low, 0.1, 45) },
	},
	-- Boss: a red horned helm with glowing eyes.
	Boss = {
		filled = {
			s(0.17, 0.3, 0.14, 0.44, COLOR.Cream, 0.5, -25),
			s(0.83, 0.3, 0.14, 0.44, COLOR.Cream, 0.5, 25),
			circle(0.5, 0.5, 0.68, COLOR.Bad),
			s(0.5, 0.72, 0.68, 0.32, COLOR.Bad, 0.15),
		},
		details = {
			s(0.37, 0.58, 0.17, 0.09, FLAME_CORE, 0.4, 15),
			s(0.63, 0.58, 0.17, 0.09, FLAME_CORE, 0.4, -15),
		},
	},
	-- Armor: a steel helmet with a visor slit.
	Armor = {
		filled = { circle(0.5, 0.46, 0.72, STEEL), s(0.5, 0.66, 0.72, 0.38, STEEL, 0.12) },
		details = {
			s(0.5, 0.56, 0.52, 0.08, COLOR.Ink, 0.5),
			s(0.5, 0.74, 0.07, 0.22, COLOR.Ink, 0.5),
			circle(0.24, 0.76, 0.07, STEEL_DARK),
			circle(0.76, 0.76, 0.07, STEEL_DARK),
		},
	},
	-- Aura: a glowing ring with sparkles (Hushed is this ring struck through).
	Aura = {
		filled = {
			circle(0.5, 0.5, 0.74, AURA),
			circle(0.5, 0.5, 0.46, COLOR.Ink),
			circle(0.5, 0.5, 0.2, ENEMY),
			s(0.14, 0.14, 0.14, 0.14, AURA, 0.05, 45),
			s(0.86, 0.14, 0.14, 0.14, AURA, 0.05, 45),
			s(0.14, 0.86, 0.14, 0.14, AURA, 0.05, 45),
			s(0.86, 0.86, 0.14, 0.14, AURA, 0.05, 45),
		},
	},
	-- Marked: a red and cream bullseye (towers shoot it first).
	Marked = {
		filled = { circle(0.5, 0.5, 0.88, MARK) },
		details = {
			circle(0.5, 0.5, 0.62, COLOR.Cream),
			circle(0.5, 0.5, 0.36, MARK),
			circle(0.5, 0.5, 0.12, COLOR.Cream),
		},
	},
	-- Bounty: a wanted poster with a coin on it.
	Bounty = {
		filled = { s(0.5, 0.5, 0.74, 0.88, COLOR.Cream, 0.08) },
		details = {
			circle(0.5, 0.44, 0.46, COLOR.Coin),
			circle(0.5, 0.44, 0.26, COLOR.BrassDark),
			s(0.5, 0.82, 0.44, 0.07, COLOR.Grey, 0.5),
		},
	},
	-- A calendar page with a ticked day (daily goals).
	Calendar = {
		filled = {
			s(0.5, 0.58, 0.8, 0.66, COLOR.Cream, 0.12),
			s(0.5, 0.31, 0.8, 0.2, COLOR.Bad, 0.2),
			s(0.32, 0.17, 0.09, 0.18, STEEL, 0.5),
			s(0.68, 0.17, 0.09, 0.18, STEEL, 0.5),
		},
		details = {
			s(0.3, 0.55, 0.12, 0.12, COLOR.Grey, 0.2),
			s(0.5, 0.55, 0.12, 0.12, COLOR.Grey, 0.2),
			s(0.7, 0.55, 0.12, 0.12, COLOR.Grey, 0.2),
			s(0.3, 0.75, 0.12, 0.12, COLOR.Grey, 0.2),
			s(0.5, 0.75, 0.12, 0.12, COLOR.Grey, 0.2),
			circle(0.7, 0.75, 0.2, COLOR.Good),
		},
	},
	-- A closed blue book, its cream pages showing at the side and foot, a gold diamond and band on the cover (the
	-- Codex).
	Codex = {
		filled = {
			s(0.55, 0.55, 0.64, 0.78, COLOR.Cream, 0.1),
			s(0.46, 0.48, 0.66, 0.8, COLOR.Blue, 0.12),
		},
		details = {
			s(0.18, 0.48, 0.07, 0.8, COLOR.Ink, 0.5),
			s(0.5, 0.4, 0.22, 0.22, COLOR.Coin, 0.12, 45),
			s(0.5, 0.7, 0.4, 0.06, COLOR.Coin, 0.5),
		},
	},
	-- A blue banner with a gold star on a steel pole (the Tumble Pass).
	Pass = {
		filled = {
			s(0.24, 0.53, 0.09, 0.86, STEEL, 0.5),
			circle(0.24, 0.1, 0.15, COLOR.Coin),
			s(0.56, 0.36, 0.58, 0.44, COLOR.Blue, 0.12),
		},
		details = {
			s(0.56, 0.36, 0.2, 0.2, COLOR.Coin, 0.1),
			s(0.56, 0.36, 0.2, 0.2, COLOR.Coin, 0.1, 45),
		},
	},
	-- A red flag on a steel pole topped with a gold ball, planted on a green hill (a map; user 2026-11-06).
	Map = {
		filled = {
			s(0.5, 0.8, 0.9, 0.34, COLOR.Good, 0.5),
			s(0.46, 0.44, 0.07, 0.62, STEEL, 0.5),
			s(0.62, 0.24, 0.3, 0.22, COLOR.Low, 0.1),
		},
		details = { circle(0.46, 0.13, 0.1, COLOR.Coin) },
	},
	-- Three brass carets stacked (a defense's tier).
	Tier = { filled = join(caret(0.5, 0.26, COLOR.Brass), caret(0.5, 0.5, COLOR.Brass), caret(0.5, 0.74, COLOR.Brass)) },
	-- A stone block split in two, the halves tipped apart.
	Broken = {
		filled = { s(0.3, 0.58, 0.34, 0.6, STONE, 0.1, -10), s(0.72, 0.54, 0.34, 0.6, STONE, 0.1, 12) },
		details = { s(0.3, 0.44, 0.2, 0.06, COLOR.Grey), s(0.72, 0.4, 0.2, 0.06, COLOR.Grey) },
	},
	-- A stone block with stars circling over it (a dazed defense; Staggered is a ring without the block).
	Dazed = {
		filled = {
			s(0.5, 0.74, 0.6, 0.4, STONE, 0.15),
			s(0.2, 0.32, 0.2, 0.2, DIZZY, 0.05, 45),
			s(0.5, 0.18, 0.2, 0.2, DIZZY, 0.05, 45),
			s(0.8, 0.32, 0.2, 0.2, DIZZY, 0.05, 45),
		},
	},
	-- A green orb with a cream plus (experience).
	Xp = {
		filled = { circle(0.5, 0.5, 0.84, XP) },
		details = {
			s(0.5, 0.5, 0.42, 0.13, COLOR.Cream, 0.4),
			s(0.5, 0.5, 0.13, 0.42, COLOR.Cream, 0.4),
			circle(0.3, 0.3, 0.12, WHITE),
		},
	},
	-- A blue disc with a cream caret over a bar (a level).
	Level = {
		filled = { circle(0.5, 0.5, 0.88, COLOR.Blue) },
		details = join(caret(0.5, 0.42, COLOR.Cream), { s(0.5, 0.7, 0.42, 0.1, COLOR.Cream, 0.5) }),
	},
	-- A gold five-armed star (mastery; Crit is a four-pointed spark).
	Star = { filled = star(COLOR.Coin), details = { circle(0.42, 0.47, 0.14, Color3.fromRGB(255, 240, 170)) } },
	-- An arrow down onto the ground.
	Slam = {
		filled = join(
			{ s(0.5, 0.88, 0.9, 0.1, COLOR.Brass, 0.5), s(0.5, 0.34, 0.18, 0.44, COLOR.Combat, 0.3) },
			caret(0.5, 0.58, COLOR.Combat, true)
		),
	},
	-- Three balls in an arc.
	Juggle = {
		filled = {
			circle(0.2, 0.64, 0.3, COLOR.Combat),
			circle(0.5, 0.26, 0.3, COLOR.Build),
			circle(0.8, 0.64, 0.3, COLOR.Health),
		},
	},
	-- An enemy over a dark hole with a stone rim.
	Pit = {
		filled = { s(0.5, 0.68, 0.92, 0.44, STONE, 0.5), circle(0.5, 0.3, 0.32, ENEMY) },
		details = { s(0.5, 0.7, 0.7, 0.28, COLOR.Ink, 0.5) },
	},
	-- Fire and water overlapping with a spark (two statuses setting each other off).
	Combo = {
		filled = {
			circle(0.34, 0.6, 0.54, FIRE),
			circle(0.66, 0.6, 0.54, WET),
			s(0.5, 0.24, 0.26, 0.26, SPARK, 0.1, 45),
		},
	},
	-- Three small status dots: fire, ice and a spark.
	Status = {
		filled = { circle(0.28, 0.68, 0.38, FIRE), circle(0.72, 0.68, 0.38, ICE), circle(0.5, 0.3, 0.38, SPARK) },
	},
	-- An enemy held in a ring of vines (crowd control).
	Control = {
		filled = { circle(0.5, 0.5, 0.88, VINE) },
		details = { circle(0.5, 0.5, 0.56, COLOR.Ink), circle(0.5, 0.5, 0.34, ENEMY) },
	},
	-- Two players, one behind the other.
	Assist = {
		filled = {
			circle(0.66, 0.28, 0.32, STEEL),
			s(0.66, 0.64, 0.5, 0.34, STEEL, 0.5),
			circle(0.38, 0.38, 0.34, COLOR.Cream),
			s(0.38, 0.78, 0.56, 0.36, COLOR.Cream, 0.5),
		},
	},
	-- A player lying down under a star.
	Down = {
		filled = {
			circle(0.2, 0.68, 0.3, COLOR.Cream),
			s(0.6, 0.72, 0.6, 0.26, COLOR.Cream, 0.5),
			s(0.6, 0.3, 0.2, 0.2, DIZZY, 0.05, 45),
		},
	},
	-- A cracked red heart (damage taken).
	Hurt = {
		filled = heart(COLOR.Low),
		details = { s(0.45, 0.4, 0.07, 0.3, COLOR.Ink, 0, -25), s(0.53, 0.64, 0.07, 0.28, COLOR.Ink, 0, 25) },
	},
	-- Three rising bars on a base line (stats).
	Chart = {
		filled = {
			s(0.26, 0.67, 0.18, 0.36, COLOR.Build, 0.15),
			s(0.5, 0.57, 0.18, 0.56, COLOR.Health, 0.15),
			s(0.74, 0.47, 0.18, 0.76, COLOR.Coin, 0.15),
			s(0.5, 0.87, 0.9, 0.08, COLOR.Cream, 0.5),
		},
	},
	-- A blue shield with a sword across it (the loadout).
	Loadout = {
		filled = {
			s(0.38, 0.44, 0.54, 0.46, COLOR.Blue, 0.2),
			s(0.38, 0.62, 0.4, 0.4, COLOR.Blue, 0.15, 45),
			s(0.66, 0.4, 0.13, 0.68, STEEL, 0.4, 30),
			s(0.49, 0.71, 0.32, 0.09, COLOR.Brass, 0.4, 30),
			s(0.44, 0.8, 0.09, 0.17, COLOR.Brass, 0.4, 30),
		},
		details = { s(0.36, 0.52, 0.08, 0.42, COLOR.Coin), s(0.36, 0.44, 0.28, 0.08, COLOR.Coin) },
	},
	-- An upright steel sword with a brass guard and pommel (weapons: the loadout's Weapons subtab).
	Weapon = {
		filled = {
			s(0.5, 0.38, 0.15, 0.64, STEEL, 0.5),
			s(0.5, 0.71, 0.5, 0.1, COLOR.Coin, 0.5),
			s(0.5, 0.83, 0.1, 0.16, PLANK, 0.3),
			circle(0.5, 0.93, 0.13, COLOR.BrassDark),
		},
		details = { s(0.5, 0.4, 0.04, 0.48, WHITE, 0.5) },
	},
	-- Shop goods (Config.GOODS). Potions: a corked bottle of a coloured brew with a mark on it.
	-- A round red flask with a cream cross (Healing Draught).
	Draught = {
		filled = join(bottleTop(), { circle(0.5, 0.62, 0.66, DRAUGHT) }),
		details = {
			s(0.5, 0.64, 0.3, 0.09, COLOR.Cream, 0.3),
			s(0.5, 0.64, 0.09, 0.3, COLOR.Cream, 0.3),
			circle(0.34, 0.5, 0.1, GLINT),
		},
	},
	-- A tall green vial with a cream chevron (Swiftness).
	Swiftness = {
		filled = join(bottleTop(), { s(0.5, 0.6, 0.42, 0.66, SWIFT, 0.35) }),
		details = {
			s(0.5, 0.56, 0.08, 0.2, COLOR.Cream, 0.4, -40),
			s(0.5, 0.68, 0.08, 0.2, COLOR.Cream, 0.4, 40),
			s(0.38, 0.5, 0.06, 0.24, GLINT, 0.5),
		},
	},
	-- A round orange flask with a cream bolt (Strength).
	Strength = {
		filled = join(bottleTop(), { circle(0.5, 0.62, 0.66, STRENGTH) }),
		details = join(bolt(0.52, 0.64, 0.6, COLOR.Cream), { circle(0.34, 0.5, 0.1, GLINT) }),
	},
	-- A square steel-blue bottle with a blue shield (Iron Skin).
	IronSkin = {
		filled = join(bottleTop(), { s(0.5, 0.62, 0.6, 0.58, STEEL, 0.18) }),
		details = {
			s(0.5, 0.6, 0.28, 0.2, COLOR.Blue, 0.2),
			s(0.5, 0.68, 0.2, 0.2, COLOR.Blue, 0.15, 45),
			s(0.32, 0.56, 0.06, 0.3, GLINT, 0.5),
		},
	},
	-- A red toolbox with a steel handle and a brass clasp (Repair Kit).
	RepairKit = {
		filled = {
			s(0.5, 0.3, 0.38, 0.1, STEEL_DARK, 0.3),
			s(0.34, 0.37, 0.08, 0.16, STEEL_DARK, 0.3),
			s(0.66, 0.37, 0.08, 0.16, STEEL_DARK, 0.3),
			s(0.5, 0.64, 0.86, 0.5, KIT_RED, 0.14),
		},
		details = {
			s(0.5, 0.52, 0.86, 0.05, COLOR.Ink),
			s(0.5, 0.54, 0.16, 0.12, COLOR.Coin, 0.2),
		},
	},
	-- A wooden crate braced with dark planks, a red and a green potion peeking out (a supply crate).
	SupplyCrate = {
		filled = {
			circle(0.34, 0.26, 0.24, DRAUGHT),
			s(0.62, 0.22, 0.16, 0.3, SWIFT, 0.35),
			s(0.5, 0.64, 0.86, 0.6, PLANK, 0.1),
		},
		details = {
			s(0.5, 0.37, 0.86, 0.07, POST),
			s(0.5, 0.91, 0.86, 0.07, POST),
			s(0.1, 0.64, 0.07, 0.6, POST),
			s(0.9, 0.64, 0.07, 0.6, POST),
			s(0.5, 0.64, 0.07, 0.86, POST, nil, 50),
			circle(0.28, 0.2, 0.07, GLINT),
		},
	},
	-- A brown leather satchel, flap shut with a brass buckle (the tray's toggle).
	Satchel = {
		filled = {
			s(0.5, 0.2, 0.46, 0.08, LEATHER_DARK, 0.5),
			s(0.29, 0.3, 0.08, 0.22, LEATHER_DARK, 0.5),
			s(0.71, 0.3, 0.08, 0.22, LEATHER_DARK, 0.5),
			s(0.5, 0.64, 0.84, 0.56, LEATHER, 0.25),
		},
		details = {
			s(0.5, 0.48, 0.84, 0.24, LEATHER_DARK, 0.3),
			s(0.5, 0.6, 0.16, 0.14, COLOR.Coin, 0.2),
			s(0.5, 0.6, 0.06, 0.06, COLOR.Ink),
		},
	},
	-- A steaming teacup on its saucer (a Casual run: anything goes).
	Casual = {
		filled = {
			s(0.38, 0.16, 0.07, 0.2, STEAM, 0.5, 12),
			s(0.58, 0.14, 0.07, 0.2, STEAM, 0.5, -12),
			s(0.78, 0.54, 0.2, 0.24, COLOR.Cream, 0.5),
			s(0.46, 0.55, 0.62, 0.42, COLOR.Cream, 0.3),
			s(0.48, 0.83, 0.86, 0.1, COLOR.Cream, 0.5),
		},
		details = {
			s(0.78, 0.54, 0.08, 0.1, COLOR.Ink, 0.5),
			s(0.46, 0.4, 0.5, 0.06, PLANK, 0.5),
			s(0.46, 0.58, 0.62, 0.07, COLOR.Blue),
		},
	},
	-- Two crossed steel swords with brass guards (a Competitive run: no Robux helpers, on the boards).
	Competitive = {
		filled = {
			s(0.5, 0.42, 0.13, 0.78, STEEL, 0.5, 45),
			s(0.5, 0.42, 0.13, 0.78, STEEL, 0.5, -45),
			s(0.29, 0.71, 0.3, 0.09, COLOR.Coin, 0.5, 45),
			s(0.71, 0.71, 0.3, 0.09, COLOR.Coin, 0.5, -45),
			circle(0.16, 0.84, 0.14, COLOR.BrassDark),
			circle(0.84, 0.84, 0.14, COLOR.BrassDark),
		},
		details = {
			s(0.5, 0.42, 0.04, 0.6, WHITE, 0.5, 45),
		},
	},
	-- Three planks tied with rope (Barricade Bundle).
	BarricadeBundle = {
		filled = {
			s(0.5, 0.32, 0.86, 0.17, PLANK, 0.25),
			s(0.5, 0.52, 0.86, 0.17, PLANK, 0.25),
			s(0.5, 0.72, 0.86, 0.17, PLANK, 0.25),
		},
		details = {
			s(0.3, 0.52, 0.08, 0.6, ROPE, 0.3),
			s(0.7, 0.52, 0.08, 0.6, ROPE, 0.3),
			s(0.62, 0.32, 0.12, 0.04, POST),
			s(0.4, 0.72, 0.12, 0.04, POST),
		},
	},
}

-- The stronger goods: their plain one with a gold cork and a gold "+" sparkle in the top right corner.
local GREATER: { [string]: string } = {
	GreaterDraught = "Draught",
	EnduringSwiftness = "Swiftness",
	EnduringStrength = "Strength",
	EnduringIronSkin = "IronSkin",
	TeamRepairKit = "RepairKit",
	BarricadeCrate = "BarricadeBundle",
}
-- Auto Repair: the Repair Kit with a blue cog in the top right corner (it repairs again and again).
do
	local kit = DRAWINGS["RepairKit" :: Kind]
	local cog = {
		s(0.8, 0.2, 0.36, 0.1, COLOR.Blue),
		s(0.8, 0.2, 0.1, 0.36, COLOR.Blue),
		s(0.8, 0.2, 0.36, 0.1, COLOR.Blue, nil, 45),
		s(0.8, 0.2, 0.1, 0.36, COLOR.Blue, nil, 45),
		circle(0.8, 0.2, 0.26, COLOR.Blue),
	}
	local filled = table.clone(kit.filled)
	local details = table.clone(kit.details or {})
	for _, shape in cog do
		table.insert(filled, shape)
		table.insert(details, shape)
	end
	table.insert(details, circle(0.8, 0.2, 0.1, COLOR.Ink))
	DRAWINGS["AutoRepair" :: Kind] = { filled = filled, details = details }
end

for kind, base in GREATER do
	local plain = DRAWINGS[base :: Kind]
	local filled = {}
	for _, shape in plain.filled do
		local copy = table.clone(shape)
		if copy.color == CORK then
			copy.color = COLOR.Coin
		end
		table.insert(filled, copy)
	end
	-- The sparkle: outlined with the rest, filled again over the details so nothing covers it.
	local sparkle = { s(0.85, 0.15, 0.08, 0.28, COLOR.Coin, 0.5), s(0.85, 0.15, 0.28, 0.08, COLOR.Coin, 0.5) }
	local details = table.clone(plain.details or {})
	for _, shape in sparkle do
		table.insert(filled, shape)
		table.insert(details, shape)
	end
	DRAWINGS[kind :: Kind] = { filled = filled, details = details }
end

local function draw(icon: Frame, shape: Shape, grow: number, color: Color3, order: number)
	local part = Instance.new("Frame")
	part.AnchorPoint = Vector2.new(0.5, 0.5)
	part.Position = UDim2.fromScale(shape.x, shape.y)
	part.Size = UDim2.fromScale(shape.w + grow, shape.h + grow)
	part.Rotation = shape.turn or 0
	part.BackgroundColor3 = color
	part.BorderSizePixel = 0
	part.ZIndex = icon.ZIndex + order
	if shape.round then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(shape.round, 0)
		corner.Parent = part
	end
	part.Parent = icon
end

-- True when `name` is a Kind with a drawing (a trap family may not have one).
function Icons.has(name: string): boolean
	return (DRAWINGS :: any)[name] ~= nil
end

-- Every kind with a drawing, sorted (tests: each has a meaning in IconInfo).
function Icons.kinds(): { Kind }
	local all: { Kind } = {}
	for kind in DRAWINGS do
		table.insert(all, kind)
	end
	table.sort(all)
	return all
end

-- Trap family `family`'s icon, or nil when it has none (show its name instead).
function Icons.family(family: string): Kind?
	return if Icons.has(family) then family :: any else nil
end

local function paintDrawing(icon: Frame, drawing: { filled: { Shape }, details: { Shape }? })
	for _, shape in drawing.filled do
		draw(icon, shape, 2 * OUTLINE, COLOR.Ink, 0)
	end
	for _, shape in drawing.filled do
		draw(icon, shape, 0, shape.color, 1)
	end
	local details: { Shape } = drawing.details or {}
	for _, shape in details do
		draw(icon, shape, 0, shape.color, 2)
	end
end

-- Draws `kind` into `icon`, clearing what it showed.
function Icons.paint(icon: Frame, kind: Kind)
	icon:ClearAllChildren()
	icon:SetAttribute("Icon", kind)
	paintDrawing(icon, DRAWINGS[kind])
end

-- Draws a map emblem (EmblemRules) into `icon`, clearing what it showed: level `tier` (the stage cleared, 0 for
-- nothing earned yet) and crown level `crown` (0 for none).
-- The metal emblem level `level` is drawn in (EmblemRules.metal; dull for 0), for things trimmed to match it.
function Icons.emblemColor(level: number): Color3
	return METALS[EmblemRules.metal(level)] or DULL
end

function Icons.paintEmblem(icon: Frame, tier: number, crown: number)
	icon:ClearAllChildren()
	icon:SetAttribute("Icon", `Emblem{tier}:{crown}`)
	paintDrawing(icon, emblem(tier, crown))
end

-- Icon `kind`, `size` pixels across, in `parent`; place it yourself (its AnchorPoint is its middle).
function Icons.make(parent: Instance, kind: Kind, size: number): Frame
	local icon = Instance.new("Frame")
	icon.Name = `{kind}Icon`
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Size = UDim2.fromOffset(size, size)
	icon.BackgroundTransparency = 1
	Icons.paint(icon, kind)
	icon.Parent = parent
	return icon
end

-- Icon `kind` on a dark glass disc `size` pixels across, ringed in `tint` (default the gold accent) with a soft
-- glow of it behind; place it yourself (its AnchorPoint is its middle). Let it spill past its card's edge. Gives
-- the badge and its icon (repaint that with `paint`).
function Icons.badge(parent: Instance, kind: Kind, size: number, tint: Color3?): (Frame, Frame)
	local color = tint or Ui.COLOR.Accent
	local badge = Instance.new("Frame")
	badge.Name = `{kind}Badge`
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.Size = UDim2.fromOffset(size, size)
	badge.BackgroundTransparency = 1
	for i, across in GLOW_SIZES do
		local ring = Instance.new("Frame")
		ring.Name = "Glow"
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromScale(across, across)
		ring.BackgroundColor3 = color
		ring.BackgroundTransparency = GLOW_GLASS[i]
		ring.BorderSizePixel = 0
		ring.ZIndex = 1
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = ring
		ring.Parent = badge
	end
	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.Size = UDim2.fromScale(1, 1)
	disc.BackgroundColor3 = DISC
	disc.BackgroundTransparency = DISC_GLASS
	disc.BorderSizePixel = 0
	disc.ZIndex = 2
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = disc
	local ring = Instance.new("UIStroke")
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Thickness = RING
	ring.Color = Color3.new(1, 1, 1)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.45), color)
	gradient.Parent = ring
	ring.Parent = disc
	disc.Parent = badge
	-- A little high in its disc: the drawings sit low in their squares.
	local icon = Icons.make(disc, kind, size * 0.98)
	icon.Position = UDim2.new(0.5, 0, 0.5, -size * 0.06)
	badge.Parent = parent
	return badge, icon
end

-- Puts icon `kind` on the left end of menu `menu`'s title pill (Ui.menu), spilling past it.
function Icons.menuIcon(menu: Frame, kind: Kind)
	local title = menu:FindFirstChild("Title") :: TextLabel
	local padding = title:FindFirstChildOfClass("UIPadding")
	if padding then
		padding.PaddingLeft = UDim.new(0, MENU_ICON_ROOM)
	end
	local badge = Icons.badge(title, kind, MENU_ICON)
	-- Back over the padding, centred on the pill's left end.
	badge.Position = UDim2.new(0, -MENU_ICON_ROOM + MENU_ICON_IN, 0.5, 0)
end

-- An icon and a label in role `role` side by side, as wide as they need; place `frame` yourself (it's one line
-- tall). Its label's colour and alignment are yours to change.
function Icons.tag(parent: Instance, name: string, role: Ui.TextRole?): Tag
	local textSize = (Ui.TEXT :: any)[role or "Body"] :: number
	local height = math.ceil(textSize * 1.3)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromOffset(0, height)
	frame.AutomaticSize = Enum.AutomaticSize.X
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, TAG_GAP)
	list.Parent = frame
	local iconSize = math.round(textSize * TAG_ICON)
	local icon = Instance.new("Frame")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromOffset(iconSize, iconSize)
	icon.LayoutOrder = 1
	icon.Visible = false
	icon.Parent = frame
	local label = Ui.label(frame, "Text", "", role)
	label.Size = UDim2.fromOffset(0, height)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.TextWrapped = false
	label.TextTruncate = Enum.TextTruncate.None
	label.LayoutOrder = 2
	frame.Parent = parent
	local shown: Kind? = nil
	local function set(kind: Kind?, text: string)
		if kind ~= shown then
			shown = kind
			if kind then
				Icons.paint(icon, kind)
			end
			icon.Visible = kind ~= nil
		end
		label.Text = text
	end
	return { frame = frame, label = label, set = set }
end

-- Tags stacked down, or side by side and wrapping (`across`), in role `role`; size `frame`'s width and place it
-- yourself (it grows as tall as its tags). `set` shows one tag per row, its text in `color` (Cream for nil).
function Icons.tagList(parent: Instance, name: string, role: Ui.TextRole?, across: boolean?): TagList
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.AutomaticSize = Enum.AutomaticSize.Y
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	if across then
		list.FillDirection = Enum.FillDirection.Horizontal
		list.Wraps = true
		list.Padding = UDim.new(0, TAG_LIST_GAP)
	else
		list.Padding = UDim.new(0, 1)
	end
	list.Parent = frame
	frame.Parent = parent
	local tags: { Tag } = {}
	local function set(rows: { TagRow })
		for index, row in rows do
			if not tags[index] then
				local made = Icons.tag(frame, `Row{index}`, role)
				made.frame.LayoutOrder = index
				tags[index] = made
			end
			local tag = tags[index]
			tag.set(row.icon, row.text)
			tag.label.TextColor3 = row.color or COLOR.Cream
			tag.frame.Visible = true
		end
		for index = #rows + 1, #tags do
			tags[index].frame.Visible = false
		end
	end
	return { frame = frame, set = set }
end

-- Tags side by side, centred inside bar `trough` (Ui.bar) over its fill, in place of its label.
function Icons.barTags(trough: Frame): TagList
	local tags = Icons.tagList(trough, "Tags", "Small", true)
	tags.frame.AnchorPoint = Vector2.new(0, 0.5)
	tags.frame.Position = UDim2.fromScale(0, 0.5)
	tags.frame.Size = UDim2.fromScale(1, 0)
	tags.frame.ZIndex = 2
	local list = tags.frame:FindFirstChildOfClass("UIListLayout") :: UIListLayout
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	local label = trough:FindFirstChild("Label")
	if label then
		label:Destroy()
	end
	return tags
end

return Icons
