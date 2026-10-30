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
Config.ARENA_ORIGIN = CFrame.new(0, 0, 200)

-- Match flow. Times are in seconds.
Config.MATCH_TICK = 0.1
Config.SURVIVAL_MAX_PLAYERS = 6
Config.QUEUE_COUNTDOWN = 10
-- How far above the pad's top a player's root part still counts as on the pad.
Config.QUEUE_PAD_HEIGHT = 8
Config.BUILD_PHASE_DURATION = 45
-- Combat ends on a timer until waves (0.1.4/0.1.5) end it when the wave is cleared.
Config.COMBAT_PHASE_PLACEHOLDER = 15

return Config
