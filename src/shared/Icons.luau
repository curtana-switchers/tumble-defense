--!strict
-- Client only, used by both places: small icons drawn from Frames in the UI's look (no image assets). `make` gives
-- a clear square `size` pixels across for the caller to place; every shape inside is sized by scale, so a resized
-- icon keeps its look. Filled shapes get an Ink silhouette under them as their outline, so overlapping shapes
-- read as one. The perk kinds' icons are cream, for their coloured badges. `tag` puts an icon before a label,
-- for prices and counters.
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
	| "Technique"
	| "Infusion"
	| "Synergy"
	| "Specialization"
	| "Boon"
	| "Dare"
	| "Gift"
	| "Lock"
	| "Medal"
	| "Calendar"
	| "Chart"
	| "Loadout"
	| "Dice"
	-- Trap families (Types.DefenseFamily) and the shop's offer markers.
	| "Kinetic"
	| "Elemental"
	| "Rune"
	| "Sentry"
	| "Barricade"
	| "Mechanical"
	| "Place"
	| "Swap"
	| "Preview"

export type Tag = {
	frame: Frame,
	label: TextLabel,
	-- Shows `kind`'s icon (none for nil) before `text`.
	set: (kind: Kind?, text: string) -> (),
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

local COLOR = Ui.COLOR
-- Outline width, in icon widths.
local OUTLINE = 0.07
local STEEL = Color3.fromRGB(200, 206, 214)
-- An icon this many times its label's text size.
local TAG_ICON = 1.2
local TAG_GAP = 4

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

local function circle(x: number, y: number, d: number, color: Color3): Shape
	return s(x, y, d, d, color, 0.5)
end

-- Each kind: shapes with an outline, then details drawn over them without one.
local DRAWINGS: { [Kind]: { filled: { Shape }, details: { Shape }? } } = {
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
	Technique = {
		filled = {
			s(0.5, 0.5, 0.16, 0.86, COLOR.Cream, 0.3, 45),
			s(0.5, 0.5, 0.16, 0.86, COLOR.Cream, 0.3, -45),
			circle(0.2, 0.8, 0.2, COLOR.Brass),
			circle(0.8, 0.8, 0.2, COLOR.Brass),
		},
	},
	Infusion = {
		filled = { s(0.5, 0.42, 0.42, 0.42, COLOR.Cream, 0.08, 45), circle(0.5, 0.62, 0.58, COLOR.Cream) },
		details = { circle(0.42, 0.66, 0.16, COLOR.Combat) },
	},
	Synergy = {
		filled = { circle(0.34, 0.5, 0.56, COLOR.Cream), circle(0.66, 0.5, 0.56, COLOR.Cream) },
		details = { circle(0.34, 0.5, 0.26, COLOR.Ink), circle(0.66, 0.5, 0.26, COLOR.Ink) },
	},
	Specialization = {
		filled = {
			s(0.5, 0.5, 0.2, 0.9, COLOR.Cream, 0.15),
			s(0.5, 0.5, 0.2, 0.9, COLOR.Cream, 0.15, 45),
			s(0.5, 0.5, 0.2, 0.9, COLOR.Cream, 0.15, 90),
			s(0.5, 0.5, 0.2, 0.9, COLOR.Cream, 0.15, 135),
			circle(0.5, 0.5, 0.62, COLOR.Cream),
		},
		details = { circle(0.5, 0.5, 0.24, COLOR.Ink) },
	},
	Boon = {
		filled = { s(0.5, 0.5, 0.6, 0.6, COLOR.Cream, 0.1), s(0.5, 0.5, 0.6, 0.6, COLOR.Cream, 0.1, 45) },
		details = { circle(0.5, 0.5, 0.26, COLOR.Coin) },
	},
	Dare = {
		filled = { s(0.5, 0.36, 0.22, 0.54, COLOR.Cream, 0.4), circle(0.5, 0.83, 0.22, COLOR.Cream) },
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
	-- A brass padlock (unlocks).
	Lock = {
		filled = { circle(0.5, 0.36, 0.5, STEEL), s(0.5, 0.66, 0.72, 0.5, COLOR.Coin, 0.15) },
		details = {
			circle(0.5, 0.36, 0.26, COLOR.Ink),
			circle(0.5, 0.6, 0.16, COLOR.Ink),
			s(0.5, 0.72, 0.08, 0.18, COLOR.Ink, 0.3),
		},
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
}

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

-- Draws `kind` into `icon`, clearing what it showed.
function Icons.paint(icon: Frame, kind: Kind)
	icon:ClearAllChildren()
	icon:SetAttribute("Icon", kind)
	local drawing = DRAWINGS[kind]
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

return Icons
