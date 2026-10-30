--!strict
-- Tunable numbers. Clients can read this, so nothing server-only goes here.
local Types = require(script.Parent.Types)

local Config = {}

-- Remotes not listed in REMOTE_RATE_LIMITS use the default.
Config.REMOTE_RATE_LIMIT_DEFAULT = { perSecond = 5, burst = 10 } :: Types.RateLimit
Config.REMOTE_RATE_LIMITS = {} :: { [string]: Types.RateLimit }

return Config
