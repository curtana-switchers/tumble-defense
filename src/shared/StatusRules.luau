--!strict
-- Pure status rules: stacks, durations, combos, crowd-control resistance and what statuses do to an enemy.
-- Testable through MCP. EnemyService keeps one Types.StatusState and one Types.CcState per enemy and mirrors each
-- status's stacks to the attribute `attr(status)` (nil = none) for clients.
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

-- How much an enemy resists `kind` at `now` (0 = not at all, 1 = fully).
function StatusRules.resistance(cc: Types.CcState, kind: Types.CcKind, now: number): number
	local entry = cc[kind]
	if not entry then
		return 0
	end
	return math.clamp(entry.level - (now - entry.at) * Config.CC[kind].decay, 0, 1)
end

-- `kind` lands on the enemy: returns the strength it lands at (1 - resistance, 0 = shrugged off), times
-- 1 - `base` (its lasting resistance, EnemyStats.ccResist), and, when it lands, raises the resistance by
-- Config.CC[kind].step.
function StatusRules.resist(cc: Types.CcState, kind: Types.CcKind, now: number, base: number?): number
	local resistance = StatusRules.resistance(cc, kind, now)
	if resistance >= 1 then
		return 0
	end
	cc[kind] = { level = math.min(1, resistance + Config.CC[kind].step), at = now }
	return (1 - resistance) * (1 - (base or 0))
end

-- True while the enemy fully resists `status` (crowd control only).
local function immune(cc: Types.CcState, status: Types.StatusId, now: number): boolean
	local kind = Config.STATUSES[status].cc
	return kind ~= nil and StatusRules.resistance(cc, kind :: Types.CcKind, now) >= 1
end

-- Adds `stacks` of `status` and restarts its duration. Returns true if it landed. A status that `becomes`
-- another turns into it once full (it waits at full while the enemy fully resists that one). If a `blockedBy`
-- status is there, those end instead. Crowd control lands shorter as the enemy builds resistance to it
-- (`resist`), and a stun does nothing while the enemy already has it. `ward` (Warding aura) cuts that share
-- off the duration, and `base` (EnemyStats.ccResist) cuts that share off every crowd control's. `length` scales
-- the duration (DefenseStats.statusLength: Snare's longer Root).
function StatusRules.apply(
	state: Types.StatusState,
	cc: Types.CcState,
	status: Types.StatusId,
	stacks: number,
	now: number,
	buildUp: number,
	ward: number?,
	base: number?,
	length: number?
): boolean
	local stats = Config.STATUSES[status]
	if not stats or (stats.stun and state[status]) or immune(cc, status, now) then
		return false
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
			return false
		end
	end
	local limit = cap(stats, buildUp)
	local entry = state[status]
	local total = math.min((if entry then entry.stacks else 0) + stacks, limit)
	if stats.becomes and total >= limit and not immune(cc, stats.becomes, now) then
		state[status] = nil
		return StatusRules.apply(state, cc, stats.becomes, 1, now, buildUp, ward, base, length)
	end
	local strength = if stats.cc then StatusRules.resist(cc, stats.cc, now, base) else 1
	if stats.removes then
		for _, other in stats.removes do
			state[other] = nil
		end
	end
	state[status] =
		{ stacks = total, cap = limit, expires = now + stats.duration * (length or 1) * strength * (1 - (ward or 0)) }
	return true
end

-- Ends the statuses that have run out. Returns true if any did.
function StatusRules.expire(state: Types.StatusState, now: number): boolean
	local changed = false
	for status, entry in state do
		if now >= entry.expires then
			state[status] = nil
			changed = true
		end
	end
	return changed
end

-- The share of the way to a full status's effect that its stacks reach.
local function fill(entry: { stacks: number, cap: number }): number
	return entry.stacks / entry.cap
end

-- Move speed multiplier: 0 while stunned or rooted.
function StatusRules.speed(state: Types.StatusState): number
	local speed = 1
	for status, entry in state do
		local stats = Config.STATUSES[status]
		if stats.stun or stats.root then
			return 0
		elseif stats.speed then
			speed *= 1 - (1 - stats.speed) * fill(entry)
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

-- Its aura is off.
function StatusRules.hushed(state: Types.StatusState): boolean
	for status in state do
		if Config.STATUSES[status].hushes then
			return true
		end
	end
	return false
end

-- Damage multiplier for a hit of `element`, at most Config.DAMAGE_TAKEN_MAX.
function StatusRules.damageTaken(state: Types.StatusState, element: Types.Element): number
	local multiplier = 1
	for status, entry in state do
		local stats = Config.STATUSES[status]
		local from = stats.damageTakenFrom
		if stats.damageTaken and (not from or table.find(from, element)) then
			multiplier *= 1 + (stats.damageTaken - 1) * fill(entry)
		end
	end
	return math.min(multiplier, Config.DAMAGE_TAKEN_MAX)
end

-- Multiplier on the damage its armor pieces take.
function StatusRules.armorDamage(state: Types.StatusState): number
	local multiplier = 1
	for status in state do
		multiplier *= Config.STATUSES[status].armorDamage or 1
	end
	return multiplier
end

-- How many different statuses it has at `now` (the Combo Multiplier counts them); expired ones not yet
-- removed by a status tick don't count.
function StatusRules.distinct(state: Types.StatusState, now: number): number
	local count = 0
	for _, entry in state do
		if now < entry.expires then
			count += 1
		end
	end
	return count
end

-- Multiplier on the damage its attacks deal.
function StatusRules.damageDealt(state: Types.StatusState): number
	local multiplier = 1
	for status in state do
		multiplier *= Config.STATUSES[status].damageDealt or 1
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

-- Damage per second from every damage-over-time status (`dot` per stack), by element.
function StatusRules.dot(state: Types.StatusState): { [Types.Element]: number }
	local total: { [Types.Element]: number } = {}
	for status, entry in state do
		local stats = Config.STATUSES[status]
		if stats.dot then
			local element: Types.Element = stats.dotElement or "Physical"
			total[element] = (total[element] or 0) + stats.dot * entry.stacks
		end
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
