--!strict
-- Pure modifier layers, testable through MCP. Every change to a player's speed, damage or resistance is a buff
-- (BuffService) and every change to a defense's cooldown or power is a defense modifier (DefenseService). Both
-- are kept per source (a string such as "Jamming" or "SpeedBoots"): the same source replaces its own entry.
-- Buffs come in groups by source (`groupOf`, user 2026-11-11): round-long shop potions, run-long (Enduring)
-- potions, gear (Speed Boots, Regen Tonic) and everything else (traps such as the War Banner, threads). Within a group buffs of the same kind don't stack (the
-- strongest wins); the groups' strongest stack with each other (multiplied; Resistance added, capped). Debuffs (a
-- value below neutral, such as Gloom) don't stack: the strongest debuff applies on top. Defense modifiers from
-- different sources multiply, and any one that switches the defense off (Dazed) does.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local ModifierRules = {}

type BuffKind = Types.BuffKind

-- One source's buff, active until server time `untilTime` (math.huge = until removed); a `round` one also ends
-- when the current wave's combat does (BuffService.endRound: shop potions).
export type Buff = { kind: BuffKind, value: number, untilTime: number, round: boolean? }

-- What the HUD's buff tooltip needs about one source: its strongest buff or debuff of a kind.
export type Lead = { source: string, value: number, untilTime: number, round: boolean }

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

export type BuffGroup = "Potion" | "Enduring" | "Gear" | "Other"
local GROUPS: { BuffGroup } = { "Potion", "Enduring", "Gear", "Other" }

-- Buff source `source`'s group: a shop good is a potion (Enduring when it lasts the run), a product (Speed Boots,
-- Regen Tonic) gear, the rest other.
function ModifierRules.groupOf(source: string): BuffGroup
	local good = Config.GOODS[source]
	if good then
		return if good.buff and good.buff.lasts == "Run" then "Enduring" else "Potion"
	elseif (Config.PRODUCTS :: any)[source] then
		return "Gear"
	end
	return "Other"
end

-- The strongest active `kind` buff among `buffs` at server time `time` in each group, debuffs left out.
local function groupBests(buffs: { [string]: Buff }, kind: BuffKind, time: number): { [string]: number }
	local base = neutral(kind)
	local bests: { [string]: number } = {}
	for source, buff in buffs do
		if buff.kind == kind and time < buff.untilTime and buff.value > base then
			local group = ModifierRules.groupOf(source)
			bests[group] = math.max(bests[group] or base, buff.value)
		end
	end
	return bests
end

-- The active `kind` among `buffs` at server time `time`: each group's strongest buff stacked, with the strongest
-- debuff (neutral when there are neither).
function ModifierRules.buff(buffs: { [string]: Buff }, kind: BuffKind, time: number): number
	local base = neutral(kind)
	local worst = base
	for _, buff in buffs do
		if buff.kind == kind and time < buff.untilTime then
			worst = math.min(worst, buff.value)
		end
	end
	local total = base
	for _, best in groupBests(buffs, kind, time) do
		total = if kind == "Resistance" then total + best else total * best
	end
	if kind == "Resistance" then
		return math.min(total, Config.BUFF_MAX_RESISTANCE) + worst
	end
	return total * worst
end

-- The strongest active `kind` buff among `buffs` at server time `time`, debuffs left out (neutral when none); only
-- group `group`'s when given.
function ModifierRules.strongest(buffs: { [string]: Buff }, kind: BuffKind, time: number, group: BuffGroup?): number
	local best = neutral(kind)
	for source, value in groupBests(buffs, kind, time) do
		if group == nil or source == group then
			best = math.max(best, value)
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

-- Player attribute with the sources behind kind `kind`'s value (encodeLeads), for the HUD's tooltip.
function ModifierRules.detailAttr(kind: BuffKind): string
	return `{ATTR[kind]}Detail`
end

-- Sources whose buffs last while the player stays in reach (refreshed every tick), by source prefix.
local NEARBY = { "WarBanner", "Gloom:" }

-- A buff source in words: a shop good's or perk's name, a product's, an aura's. Pure.
function ModifierRules.sourceName(source: string): string
	local good = Config.GOODS[source]
	if good then
		return good.displayName
	end
	local perk = string.match(source, "^Perk:(.+)$")
	local perkStats = if perk then (Config.PERKS :: any)[perk] else nil
	if perkStats then
		return perkStats.displayName
	end
	local product = (Config.PRODUCTS :: any)[source]
	if product then
		return product.name
	end
	if string.sub(source, 1, 9) == "WarBanner" then
		return "War Banner"
	end
	return (string.match(source, "^(%a+):") or source)
end

-- How long `lead` lasts, in words, at server time `time`.
function ModifierRules.lastsText(lead: Lead, time: number): string
	for _, prefix in NEARBY do
		if string.sub(lead.source, 1, #prefix) == prefix then
			return "While you're in its reach"
		end
	end
	if lead.round then
		return "Until this round's wave ends"
	elseif lead.untilTime == math.huge then
		return "For this run"
	end
	return `{math.max(math.ceil(lead.untilTime - time), 0)}s left`
end

-- The buffs of `kind` among `buffs` that count at `time`, by source: each group's strongest (potion, gear, other),
-- then the strongest debuff.
function ModifierRules.leads(buffs: { [string]: Buff }, kind: BuffKind, time: number): { Lead }
	local base = neutral(kind)
	local best: { [string]: Lead } = {}
	local worst: Lead? = nil
	for source, buff in buffs do
		if buff.kind ~= kind or time >= buff.untilTime then
			continue
		end
		local lead = { source = source, value = buff.value, untilTime = buff.untilTime, round = buff.round == true }
		local group = ModifierRules.groupOf(source)
		local current = best[group]
		if buff.value > base and (not current or buff.value > current.value) then
			best[group] = lead
		elseif buff.value < base and (not worst or buff.value < worst.value) then
			worst = lead
		end
	end
	local list: { Lead } = {}
	for _, group in GROUPS do
		local lead = best[group]
		if lead then
			table.insert(list, lead)
		end
	end
	if worst then
		table.insert(list, worst)
	end
	return list
end

-- `leads` as one attribute string ("" for none): "source,value,until,round" joined by ";" (until -1 for none).
function ModifierRules.encodeLeads(leads: { Lead }): string
	local parts = {}
	for _, lead in leads do
		local untilTime = if lead.untilTime == math.huge then -1 else math.floor(lead.untilTime * 10) / 10
		table.insert(parts, `{lead.source},{lead.value},{untilTime},{if lead.round then 1 else 0}`)
	end
	return table.concat(parts, ";")
end

-- The leads in an encodeLeads string (anything else gives none).
function ModifierRules.decodeLeads(raw: unknown): { Lead }
	local leads = {}
	if typeof(raw) ~= "string" then
		return leads
	end
	for _, part in string.split(raw, ";") do
		local source, value, untilTime, round = string.match(part, "^([^,]+),([^,]+),([^,]+),([01])$")
		local number, ends = tonumber(value), tonumber(untilTime)
		if source and number and ends then
			table.insert(leads, {
				source = source,
				value = number,
				untilTime = if ends < 0 then math.huge else ends,
				round = round == "1",
			})
		end
	end
	return leads
end

return ModifierRules
