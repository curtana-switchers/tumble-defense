--!strict
-- Pure Enchanted rules: what the auras around a spot do to it, and which enemies attack defenses. Testable
-- through MCP. EnemyService lists the aura carriers every Config.AURA_TICK and asks these for each enemy (speed)
-- and DefenseService for each defense (cooldown).
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local AuraRules = {}

-- An Enchanted enemy right now: its aura and ground position.
export type Carrier = { aura: Types.AuraId, position: Vector3 }

-- The biggest multiplier `pick` gives among the auras of `carriers` that reach `position` (1 when none do).
local function strongest(carriers: { Carrier }, position: Vector3, pick: (Types.AuraStats) -> number?): number
	local best = 1
	for _, carrier in carriers do
		local stats = Config.AURAS[carrier.aura]
		local value = stats and pick(stats)
		local offset = position - carrier.position
		if value and value > best and Vector3.new(offset.X, 0, offset.Z).Magnitude <= stats.radius then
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

-- True when an enemy of `stats` carrying `aura` (if any) hits defenses as well as players.
function AuraRules.attacksDefenses(stats: Types.EnemyStats, aura: Types.AuraId?): boolean
	local auraStats = if aura then Config.AURAS[aura] else nil
	return stats.attacksDefenses == true or (auraStats ~= nil and auraStats.attacksDefenses == true)
end

return AuraRules
