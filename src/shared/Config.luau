--!strict
-- Tunable numbers. Clients can read this, so nothing server-only goes here.
local Types = require(script.Parent.Types)

local Config = {}

-- Remotes not listed in REMOTE_RATE_LIMITS use the default.
Config.REMOTE_RATE_LIMIT_DEFAULT = { perSecond = 5, burst = 10 } :: Types.RateLimit
Config.REMOTE_RATE_LIMITS = {
	RequestSetReady = { perSecond = 2, burst = 4 },
	RequestEquipWeapon = { perSecond = 2, burst = 4 },
	-- Above the fastest weapon's rate; the weapon cooldown is checked separately.
	RequestAttack = { perSecond = 15, burst = 15 },
	RequestSpecial = { perSecond = 2, burst = 4 },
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
-- The build phase waits for a ready player, then counts down this long (or ends once everyone is ready).
Config.BUILD_READY_COUNTDOWN = 10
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
		attackDamage = 5,
		attackReach = 2,
		attackCooldown = 1,
		color = Color3.fromRGB(90, 200, 240),
	},
	Bumbler = {
		maxHp = 100,
		speed = 10,
		coreDamage = 2,
		size = 4,
		knockback = 1,
		attackDamage = 10,
		attackReach = 2.5,
		attackCooldown = 1.5,
		color = Color3.fromRGB(240, 150, 60),
	},
	Brute = {
		maxHp = 300,
		speed = 6,
		coreDamage = 5,
		size = 7,
		knockback = 0.25,
		attackDamage = 30,
		attackReach = 3.5,
		attackCooldown = 2.5,
		color = Color3.fromRGB(150, 80, 200),
	},
} :: { [Types.EnemyKind]: Types.EnemyStats }

-- Players.
Config.PLAYER_MAX_HP = 100
-- Above the fastest enemy's speed, so melee players can catch Zippers.
Config.PLAYER_WALK_SPEED = 20
-- Seconds from a player going down to their respawn.
Config.PLAYER_RESPAWN_TIME = 5

-- Weapons. Each has a basic attack and a special (Types.WeaponSpecial).
Config.WEAPONS = {
	FoamBlaster = {
		displayName = "Foam Blaster",
		order = 1,
		kind = "Ranged",
		element = "Physical",
		damage = 10,
		cooldown = 0.15,
		range = 120,
		arc = 0,
		knockback = 0,
		lift = 0,
		automatic = true,
		color = Color3.fromRGB(255, 140, 40),
		recoil = 0.5,
		windup = 0,
		special = {
			displayName = "Foam Burst",
			kind = "Grenade",
			cooldown = 8,
			damage = 30,
			radius = 10,
			range = 60,
			speed = 70,
			knockback = 50,
			lift = 35,
			shake = 1.5,
			windup = 0.12,
		},
	},
	BonkHammer = {
		displayName = "Bonk Hammer",
		order = 2,
		kind = "Melee",
		element = "Heavy",
		damage = 45,
		cooldown = 0.8,
		range = 8,
		arc = 120,
		knockback = 35,
		lift = 30,
		automatic = true,
		color = Color3.fromRGB(230, 70, 90),
		recoil = 1.5,
		windup = 0.25,
		special = {
			displayName = "Ground Pound",
			kind = "Pound",
			cooldown = 10,
			damage = 25,
			radius = 14,
			range = 0,
			speed = 0,
			knockback = 30,
			lift = 70,
			shake = 4,
			windup = 0.3,
		},
	},
} :: { [string]: Types.WeaponStats }
Config.DEFAULT_WEAPON = "FoamBlaster"

-- Sound effects (Sounds.play). Our own, made by scripts/gen_sounds.py into assets/sounds/ and uploaded;
-- "" = silent. Frequent sounds sit quieter.
Config.SOUNDS = {
	BlasterShot = { id = "136608060616332", volume = 0.4, pitch = 1 },
	HammerSwing = { id = "115856850294499", volume = 0.5, pitch = 1 },
	HammerSlam = { id = "70986592231160", volume = 0.7, pitch = 1 },
	FoamBurst = { id = "132689871790288", volume = 0.8, pitch = 1 },
	GroundPound = { id = "73669412232106", volume = 1, pitch = 1 },
	EnemyHit = { id = "85807721571832", volume = 0.4, pitch = 1 },
	EnemyPop = { id = "109194899593753", volume = 0.6, pitch = 1 },
	CoreHit = { id = "100963425303025", volume = 0.8, pitch = 1 },
} :: { [string]: Types.SoundEffect }

-- Damage number colors.
Config.ELEMENT_COLORS = {
	Physical = Color3.fromRGB(255, 255, 255),
	Heavy = Color3.fromRGB(255, 170, 60),
	Water = Color3.fromRGB(80, 170, 255),
	Fire = Color3.fromRGB(255, 90, 40),
	Ice = Color3.fromRGB(170, 235, 255),
	Shock = Color3.fromRGB(255, 240, 80),
	Earth = Color3.fromRGB(170, 130, 80),
	Goo = Color3.fromRGB(130, 230, 90),
	Oil = Color3.fromRGB(110, 90, 140),
} :: { [Types.Element]: Color3 }

-- How far back the server rewinds enemies to match what a lagging player saw, at most.
Config.HIT_REWIND_MAX = 0.2
-- How early an attack may arrive and still count, for network jitter. It never raises the attack rate.
Config.ATTACK_SLACK = 0.05

-- Camera. Studs and degrees.
Config.CAMERA_SHOULDER = Vector3.new(2, 0.5, 0)
Config.CAMERA_AIM_SHOULDER = Vector3.new(2.5, 0.75, -4)
Config.CAMERA_FOV = 70
Config.CAMERA_AIM_FOV = 50
Config.CAMERA_MIN_ZOOM = 8
Config.CAMERA_MAX_ZOOM = 24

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
