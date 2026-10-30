--!strict
-- Tunable numbers. Clients can read this, so nothing server-only goes here.
local Types = require(script.Parent.Types)

local Config = {}

-- Remotes not listed in REMOTE_RATE_LIMITS use the default.
Config.REMOTE_RATE_LIMIT_DEFAULT = { perSecond = 5, burst = 10 } :: Types.RateLimit
Config.REMOTE_RATE_LIMITS = {} :: { [string]: Types.RateLimit }

-- Maps. Every GridSurface's X and Z size must be a multiple of the cell size.
Config.GRID_CELL_SIZE = 4
Config.SURVIVAL_MAP = "ToyWorkshop"
Config.ARENA_ORIGIN = CFrame.new(0, 0, 200)

return Config
