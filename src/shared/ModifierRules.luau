--!strict
-- Pure modifier layers, testable through MCP. Every change to a player's speed, damage or resistance is a buff
-- (BuffService) and every change to a defense's cooldown or power is a defense modifier (DefenseService). Both
-- are kept per source (a string such as "Jamming" or "SpeedBoots"): the same source replaces its own entry.
-- Buffs of the same kind don't stack: the strongest wins. Debuffs (a value below neutral, such as Gloom) don't
-- stack either: the strongest buff and the strongest debuff of a kind both apply. Defense modifiers from different sources multiply,
-- and any one that switches the defense off (Dazed) does.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local ModifierRules = {}

type BuffKind = Types.BuffKind

-- One source's buff, active until server time `untilTime` (math.huge = until removed).
export type Buff = { kind: BuffKind, value: number, untilTime: number }

-- One source's change to a defense, active until server time `untilTime` (nil = until removed). `cooldown`
-- and `power` multiply its cooldown and damage; `off` stops it firing.
export type DefenseModifier = { cooldown: number?, power: number?, off: boolean?, untilTime: number? }

-- Player attributes mirroring each kind's strongest buff (nil = none), for clients.
local ATTR: { [BuffKind]: string } = {
	Speed = "BuffSpeed",
	Damage = "BuffDamage",
	Resistance = "BuffResistance",
	Regen = "BuffRegen",
}
ModifierRules.ATTR = table.freeze(ATTR)

-- The value of `kind` with no buff.
local function neutral(kind: BuffKind): number
	return if kind == "Resistance" then 0 else 1
end

-- The active `kind` among `buffs` at server time `time`: the strongest buff with the strongest debuff (neutral
-- when there are neither).
function ModifierRules.buff(buffs: { [string]: Buff }, kind: BuffKind, time: number): number
	local base = neutral(kind)
	local best, worst = base, base
	for _, buff in buffs do
		if buff.kind == kind and time < buff.untilTime then
			best = math.max(best, buff.value)
			worst = math.min(worst, buff.value)
		end
	end
	if kind == "Resistance" then
		return math.min(best, Config.BUFF_MAX_RESISTANCE) + worst
	end
	return best * worst
end

-- The strongest active `kind` buff among `buffs` at server time `time`, debuffs left out (neutral when none).
function ModifierRules.strongest(buffs: { [string]: Buff }, kind: BuffKind, time: number): number
	local best = neutral(kind)
	for _, buff in buffs do
		if buff.kind == kind and time < buff.untilTime then
			best = math.max(best, buff.value)
		end
	end
	return best
end

-- Removes the buffs that have run out by `time`. True when any did.
function ModifierRules.prune(buffs: { [string]: Buff }, time: number): boolean
	local changed = false
	for source, buff in buffs do
		if time >= buff.untilTime then
			buffs[source] = nil
			changed = true
		end
	end
	return changed
end

-- The cooldown multiplier of the Mana Crystals' `cuts` over one defense: the biggest in full, each next one
-- Config.SUPPORT.crystalFalloff of the one before.
function ModifierRules.crystal(cuts: { number }): number
	local sorted = table.clone(cuts)
	table.sort(sorted, function(a, b)
		return a > b
	end)
	local total, share = 0, 1
	for _, cut in sorted do
		total += cut * share
		share *= Config.SUPPORT.crystalFalloff
	end
	return 1 - total
end

-- The cooldown and power multipliers `modifiers` put on a defense at `time`, and whether one switches it off.
function ModifierRules.defense(modifiers: { [string]: DefenseModifier }, time: number): (number, number, boolean)
	local cooldown, power, off = 1, 1, false
	for _, modifier in modifiers do
		if modifier.untilTime == nil or time < modifier.untilTime then
			cooldown *= modifier.cooldown or 1
			power *= modifier.power or 1
			off = off or modifier.off == true
		end
	end
	return cooldown, power, off
end

return ModifierRules
