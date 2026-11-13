--!strict
-- Pure Enchanted rules: what the auras around a spot do to it, and which enemies attack defenses. Testable
-- through MCP. EnemyService lists the aura carriers every Config.AURA_TICK and asks these for each enemy (speed,
-- heal, ward) and player (Gloom), and DefenseService for each defense (cooldown).
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local AuraRules = {}

-- An Enchanted enemy right now: its aura and ground position.
export type Carrier = { aura: Types.AuraId, position: Vector3 }

-- The strongest value `pick` gives among the auras of `carriers` that reach `position` (`neutral` when none
-- do): the biggest, or the smallest when `lower` (a debuff).
local function strongest(
	carriers: { Carrier },
	position: Vector3,
	pick: (Types.AuraStats) -> number?,
	neutral: number?,
	lower: boolean?
): number
	local best = neutral or 1
	for _, carrier in carriers do
		local stats = Config.AURAS[carrier.aura]
		local value = stats and pick(stats)
		local offset = position - carrier.position
		if
			value
			and (if lower then value < best else value > best)
			and Vector3.new(offset.X, 0, offset.Z).Magnitude <= stats.radius
		then
			best = value
		end
	end
	return best
end

-- Move speed multiplier for an enemy at `position`.
function AuraRules.speed(carriers: { Carrier }, position: Vector3): number
	return strongest(carriers, position, function(stats)
		return stats.speed
	end)
end

-- Cooldown multiplier for a defense at `position`.
function AuraRules.cooldown(carriers: { Carrier }, position: Vector3): number
	return strongest(carriers, position, function(stats)
		return stats.cooldown
	end)
end

-- Share of its max HP per second healed for an enemy at `position` (Mending; 0 when none).
function AuraRules.heal(carriers: { Carrier }, position: Vector3): number
	return strongest(carriers, position, function(stats)
		return stats.heal
	end, 0)
end

-- HP a second an enemy of `stats` heals at `share` of its max HP a second (AuraRules.heal): a boss or Mini heals
-- at (1 - its ccResist) of it, and never more than `cap` HP a second (EnemyService: Config.AURA_HEAL_CAP times
-- its spawn HP scale), so a Mending pack can't outheal the damage on a big enemy.
function AuraRules.healRate(share: number, stats: Types.EnemyStats, cap: number): number
	if share <= 0 then
		return 0
	end
	if stats.boss then
		share *= 1 - (stats.ccResist or 0)
	end
	return math.min(stats.maxHp * share, cap)
end

-- Share cut off the duration of statuses landing on an enemy at `position` (Warding; 0 when none).
function AuraRules.ward(carriers: { Carrier }, position: Vector3): number
	return strongest(carriers, position, function(stats)
		return stats.ward
	end, 0)
end

-- Move speed and damage multipliers for a player at `position` (Gloom; 1 when none).
function AuraRules.gloom(carriers: { Carrier }, position: Vector3): (number, number)
	local speed = strongest(carriers, position, function(stats)
		return stats.playerSpeed
	end, 1, true)
	local damage = strongest(carriers, position, function(stats)
		return stats.playerDamage
	end, 1, true)
	return speed, damage
end

-- True when an enemy of `stats` carrying `aura` (if any) hits defenses as well as players.
function AuraRules.attacksDefenses(stats: Types.EnemyStats, aura: Types.AuraId?): boolean
	local auraStats = if aura then Config.AURAS[aura] else nil
	return stats.attacksDefenses == true or (auraStats ~= nil and auraStats.attacksDefenses == true)
end

return AuraRules
