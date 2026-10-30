--!strict
-- Tunable numbers. Clients can read this, so nothing server-only goes here.
local Types = require(script.Parent.Types)

local Config = {}

-- Remotes not listed in REMOTE_RATE_LIMITS use the default.
Config.REMOTE_RATE_LIMIT_DEFAULT = { perSecond = 5, burst = 10 } :: Types.RateLimit
Config.REMOTE_RATE_LIMITS = {
	RequestSetReady = { perSecond = 2, burst = 4 },
} :: { [string]: Types.RateLimit }

-- Maps. Every GridSurface's X and Z size must be a multiple of the cell size.
Config.GRID_CELL_SIZE = 4
Config.SURVIVAL_MAP = "ToyWorkshop"
Config.ARENA_ORIGIN = CFrame.new()

-- Match flow. Times are in seconds.
Config.MATCH_TICK = 0.1
Config.SURVIVAL_MAX_PLAYERS = 6
Config.QUEUE_COUNTDOWN = 10
-- How far above the pad's top a player's root part still counts as on the pad.
Config.QUEUE_PAD_HEIGHT = 8
Config.BUILD_PHASE_DURATION = 45
-- How long the end screen shows before players go back to the lobby.
Config.END_SCREEN_DURATION = 10

-- Core and enemies.
Config.CORE_MAX_HP = 20
Config.ENEMIES = {
	Zipper = {
		maxHp = 40,
		speed = 18,
		coreDamage = 1,
		size = 2.5,
		knockback = 1.6,
		color = Color3.fromRGB(90, 200, 240),
	},
	Bumbler = { maxHp = 100, speed = 10, coreDamage = 2, size = 4, knockback = 1, color = Color3.fromRGB(240, 150, 60) },
	Brute = { maxHp = 400, speed = 6, coreDamage = 5, size = 7, knockback = 0.25, color = Color3.fromRGB(150, 80, 200) },
} :: { [Types.EnemyKind]: Types.EnemyStats }

-- Fake physics (EnemyRules.plan). Studs and seconds.
Config.KNOCK_GRAVITY = 120
-- Share of horizontal speed an enemy keeps as a skid when it lands.
Config.KNOCK_SLIDE_KEEP = 0.5
-- How fast a skid slows down, in studs per second per second.
Config.KNOCK_FRICTION = 60
-- Launch speed cap, after knockback scaling.
Config.KNOCK_MAX_SPEED = 160

-- Survival waves per map. Clearing the last one wins.
Config.SURVIVAL_WAVES = {
	ToyWorkshop = {
		{ { kind = "Bumbler", count = 4, interval = 1.5 } },
		{
			{ kind = "Zipper", count = 6, interval = 0.8 },
			{ kind = "Bumbler", count = 4, interval = 1.5, delay = 3 },
		},
		{
			{ kind = "Bumbler", count = 6, interval = 1.2 },
			{ kind = "Zipper", count = 6, interval = 0.8, delay = 4 },
			{ kind = "Brute", count = 1, interval = 0, delay = 8 },
		},
		{
			{ kind = "Zipper", count = 10, interval = 0.6 },
			{ kind = "Bumbler", count = 8, interval = 1 },
			{ kind = "Brute", count = 2, interval = 5, delay = 6 },
		},
		{
			{ kind = "Brute", count = 3, interval = 4 },
			{ kind = "Bumbler", count = 10, interval = 0.8, delay = 2 },
			{ kind = "Zipper", count = 12, interval = 0.5, delay = 6 },
		},
	},
} :: { [string]: { Types.Wave } }

return Config
