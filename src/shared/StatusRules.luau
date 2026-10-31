--!strict
-- Pure status rules: stacks, durations, combos and what statuses do to an enemy. Testable through MCP.
-- EnemyService keeps one Types.StatusState per enemy and mirrors each status's stacks to the attribute
-- `attr(status)` (nil = none) for clients.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local StatusRules = {}

function StatusRules.attr(status: Types.StatusId): string
	return `Status{status}`
end

-- Stacks that fill `stats` on an enemy with `buildUp`.
local function cap(stats: Types.StatusStats, buildUp: number): number
	return if stats.becomes then math.max(1, math.round(stats.stacks * buildUp)) else stats.stacks
end

-- True while `status` is a stun and the enemy shrugs stuns off (Config.STUN_IMMUNITY after its last stun ended).
local function immune(state: Types.StatusState, status: Types.StatusId): boolean
	return Config.STATUSES[status].stun == true and state[Config.STUN_IMMUNITY] ~= nil
end

-- Adds `stacks` of `status` and restarts its duration. A status that `becomes` another turns into it once full
-- (it waits at full while that would be a stun the enemy is immune to). If a `blockedBy` status is there, those
-- end instead. Stuns do nothing during stun immunity or while the enemy already has that stun, and a run of
-- overlapping stuns ends Config.STUN_CHAIN_MAX after it began (then immunity starts).
function StatusRules.apply(
	state: Types.StatusState,
	status: Types.StatusId,
	stacks: number,
	now: number,
	buildUp: number
)
	local stats = Config.STATUSES[status]
	if not stats or immune(state, status) or (stats.stun and state[status]) then
		return
	end
	local since: number? = nil
	if stats.stun then
		local start = now
		for other, entry in state do
			local began = entry.since
			if Config.STATUSES[other].stun and began then
				start = math.min(start, began)
			end
		end
		if now >= start + Config.STUN_CHAIN_MAX then
			return
		end
		since = start
	end
	if stats.blockedBy then
		local blocked = false
		for _, other in stats.blockedBy do
			if state[other] then
				state[other] = nil
				blocked = true
			end
		end
		if blocked then
			return
		end
	end
	if stats.removes then
		for _, other in stats.removes do
			state[other] = nil
		end
	end
	local limit = cap(stats, buildUp)
	local entry = state[status]
	local total = math.min((if entry then entry.stacks else 0) + stacks, limit)
	if stats.becomes and total >= limit and not immune(state, stats.becomes) then
		state[status] = nil
		StatusRules.apply(state, stats.becomes, 1, now, buildUp)
		return
	end
	local expires = if since
		then math.min(now + stats.duration, since + Config.STUN_CHAIN_MAX)
		else now + stats.duration
	state[status] = { stacks = total, cap = limit, expires = expires, since = since }
end

-- Ends the statuses that have run out; when the last stun ends, stun immunity starts. Returns true if any did.
function StatusRules.expire(state: Types.StatusState, now: number): boolean
	local changed = false
	local stunEnded = false
	for status, entry in state do
		if now >= entry.expires then
			state[status] = nil
			changed = true
			stunEnded = stunEnded or Config.STATUSES[status].stun == true
		end
	end
	if stunEnded and not StatusRules.stunned(state) then
		StatusRules.apply(state, Config.STUN_IMMUNITY, 1, now, 1)
	end
	return changed
end

-- Ends `status` early (a combo used it up). Ending the last stun starts stun immunity, as in `expire`.
function StatusRules.remove(state: Types.StatusState, status: Types.StatusId, now: number)
	if not state[status] then
		return
	end
	state[status] = nil
	if Config.STATUSES[status].stun and not StatusRules.stunned(state) then
		StatusRules.apply(state, Config.STUN_IMMUNITY, 1, now, 1)
	end
end

-- Move speed multiplier: 0 while stunned.
function StatusRules.speed(state: Types.StatusState): number
	local speed = 1
	for status, entry in state do
		local stats = Config.STATUSES[status]
		if stats.stun then
			return 0
		elseif stats.speed then
			speed *= 1 - (1 - stats.speed) * entry.stacks / entry.cap
		end
	end
	return speed
end

-- Can't move or attack.
function StatusRules.stunned(state: Types.StatusState): boolean
	for status in state do
		if Config.STATUSES[status].stun then
			return true
		end
	end
	return false
end

-- Damage multiplier for a hit of `element`.
function StatusRules.damageTaken(state: Types.StatusState, element: Types.Element): number
	local multiplier = 1
	for status in state do
		local stats = Config.STATUSES[status]
		if stats.damageTaken and stats.damageTakenExcept ~= element then
			multiplier *= stats.damageTaken
		end
	end
	return multiplier
end

function StatusRules.knockback(state: Types.StatusState): number
	local multiplier = 1
	for status in state do
		multiplier *= Config.STATUSES[status].knockback or 1
	end
	return multiplier
end

-- Fire damage per second from every burn.
function StatusRules.burn(state: Types.StatusState): number
	local total = 0
	for status in state do
		total += Config.STATUSES[status].burn or 0
	end
	return total
end

-- The combo a hit of `element` sets off, if any (the first match in Config.STATUS_COMBOS).
function StatusRules.combo(state: Types.StatusState, element: Types.Element): Types.StatusCombo?
	for _, combo in Config.STATUS_COMBOS do
		if combo.element == element and state[combo.status] then
			return combo
		end
	end
	return nil
end

return StatusRules
