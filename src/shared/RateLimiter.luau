--!strict
-- Per-key token bucket. Pure: the caller passes the time, so it can be tested through MCP.
local Types = require(script.Parent.Types)

export type RateLimiter = {
	-- Spends a token for `key` at time `now` (seconds). False when none are left.
	allow: (key: unknown, now: number) -> boolean,
	-- Drops a key's bucket, such as when a player leaves.
	forget: (key: unknown) -> (),
}

type Bucket = { tokens: number, updated: number }

local RateLimiter = {}

function RateLimiter.new(limit: Types.RateLimit): RateLimiter
	local buckets: { [unknown]: Bucket } = {}

	local function allow(key: unknown, now: number): boolean
		local bucket = buckets[key]
		if not bucket then
			bucket = { tokens = limit.burst, updated = now }
			buckets[key] = bucket
		end
		local elapsed = math.max(now - bucket.updated, 0)
		bucket.tokens = math.min(limit.burst, bucket.tokens + elapsed * limit.perSecond)
		bucket.updated = now
		if bucket.tokens < 1 then
			return false
		end
		bucket.tokens -= 1
		return true
	end

	local function forget(key: unknown)
		buckets[key] = nil
	end

	return { allow = allow, forget = forget }
end

return RateLimiter
