--!strict
-- Pure perk card rules plus the attribute names PerkService sets for clients. Testable through MCP.
-- A player's perks are a Types.PerkSet; cards are dealt from the perks that fit their loadout and still have a
-- free slot (`fits`, `roll`), and taken with `take`. Weapon threads change an attack through `weaponLink`,
-- `strikeStatuses`, `infusion` and `hitBonus`; Specializations change a trap's stats through `specialize`; Dares
-- change spawns through `dareSpawn` and pay through `dareReward`.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local PerkRules = {}

type PerkSet = Types.PerkSet
type PerkCard = Types.PerkCard
type PerkStats = Types.PerkStats

-- Player: Perks (`encodeSet`), PerkOffers (the dealt cards, `encodeCards`; nil = none), PerkPicked (true once
--   they took one this round), PerkRerolled / PerkExtra (true once they bought a PerkReroll / PerkCard this
--   round).
-- MatchState: Dares (the team's, comma-separated PerkIds), PerkPicks (players who picked this round).
-- Defense Model: Specs (its owner's Specializations for its form, comma-separated PerkIds).
PerkRules.ATTR = table.freeze({
	Perks = "Perks",
	PerkOffers = "PerkOffers",
	PerkPicked = "PerkPicked",
	PerkRerolled = "PerkRerolled",
	PerkExtra = "PerkExtra",
	Dares = "Dares",
	PerkPicks = "PerkPicks",
	Specs = "Specs",
})

-- Every perk id, in card order.
local ids: { Types.PerkId } = {}
for id, stats in Config.PERKS do
	table.insert(ids, id)
	assert(stats.status == nil or Config.STATUSES[stats.status], `{id}: unknown status`)
	assert(stats.families == nil or stats.kind == "Specialization", `{id}: families on a non-Specialization`)
	local function check(list: { string }?, known: (string) -> boolean, what: string)
		for _, name in list or {} :: { string } do
			assert(known(name), `{id}: unknown {what} {name}`)
		end
	end
	check(stats.forms, function(name)
		return Config.DEFENSES[name] ~= nil
	end, "form")
	check(stats.auras, function(name)
		return Config.AURAS[name] ~= nil
	end, "aura")
	check(stats.armor, function(name)
		return Config.ARMOR[name] ~= nil
	end, "armor")
	local function isStatus(name: string): boolean
		return Config.STATUSES[name] ~= nil
	end
	check(stats.bonus and stats.bonus.statuses, isStatus, "status")
	check(stats.arcs and { stats.arcs.needs }, isStatus, "status")
end
table.sort(ids, function(a, b)
	return Config.PERKS[a].order < Config.PERKS[b].order
end)
PerkRules.IDS = table.freeze(ids)

function PerkRules.newSet(): PerkSet
	return { threads = {}, specs = {}, boons = {} }
end

local function isThread(stats: PerkStats): boolean
	return stats.kind == "Technique" or stats.kind == "Infusion" or stats.kind == "Synergy"
end

-- The weapon slot a thread takes: Techniques have their own, Infusions and Synergies share one.
local function threadSlot(stats: PerkStats): string
	return if stats.kind == "Technique" then "Technique" else "Element"
end

-- True when a weapon thread works on `weapon`.
function PerkRules.fitsWeapon(perk: Types.PerkId, weapon: Types.WeaponId): boolean
	local stats, weaponStats = Config.PERKS[perk], Config.WEAPONS[weapon]
	if not stats or not weaponStats or not isThread(stats) then
		return false
	end
	return stats.frameworks == nil or table.find(stats.frameworks, weaponStats.framework) ~= nil
end

-- True when a Specialization fits trap form `form`.
function PerkRules.fitsForm(perk: Types.PerkId, form: Types.DefenseId): boolean
	local stats, defense = Config.PERKS[perk], Config.DEFENSES[form]
	if not stats or not defense or stats.kind ~= "Specialization" then
		return false
	end
	if stats.families and not table.find(stats.families, defense.family) then
		return false
	end
	return stats.forms == nil or table.find(stats.forms, form) ~= nil
end

-- True when `set` can take `card` now: it fits the `weapon` or a trap form in `traps`, its slot is free, and
-- nobody (for a Dare, the team in `dares`) has it already.
function PerkRules.fits(
	set: PerkSet,
	dares: { Types.PerkId },
	card: PerkCard,
	weapon: Types.WeaponId,
	traps: { Types.DefenseId }
): boolean
	local stats = Config.PERKS[card.perk]
	if not stats then
		return false
	elseif stats.kind == "Specialization" then
		local form = card.form
		if form == nil or not table.find(traps, form) or not PerkRules.fitsForm(card.perk, form) then
			return false
		end
		local specs = set.specs[form] or {}
		return #specs < Config.PERK_SPECS_PER_FORM and not table.find(specs, card.perk)
	elseif card.form ~= nil then
		return false
	elseif stats.kind == "Boon" then
		return not table.find(set.boons, card.perk)
	elseif stats.kind == "Dare" then
		return not table.find(dares, card.perk)
	end
	if not PerkRules.fitsWeapon(card.perk, weapon) then
		return false
	end
	-- Dormant threads (from another weapon) still hold their slot.
	for _, owned in set.threads do
		if threadSlot(Config.PERKS[owned]) == threadSlot(stats) then
			return false
		end
	end
	return true
end

-- Up to `count` (default Config.PERK_CARDS) cards for `set`, each a different perk that `fits`: perks are drawn
-- evenly, then a Specialization's trap form among the ones it fits. Perks in `skip` are left out (Dares already
-- dealt to a teammate this round, cards already in hand).
function PerkRules.roll(
	set: PerkSet,
	dares: { Types.PerkId },
	weapon: Types.WeaponId,
	traps: { Types.DefenseId },
	random: Random,
	skip: { Types.PerkId }?,
	count: number?
): { PerkCard }
	local options: { { PerkCard } } = {}
	for _, perk in ids do
		if skip and table.find(skip, perk) then
			continue
		end
		local cards: { PerkCard } = {}
		if Config.PERKS[perk].kind == "Specialization" then
			for _, form in traps do
				local card = { perk = perk, form = form }
				if PerkRules.fits(set, dares, card, weapon, traps) then
					table.insert(cards, card)
				end
			end
		elseif PerkRules.fits(set, dares, { perk = perk }, weapon, traps) then
			table.insert(cards, { perk = perk })
		end
		if #cards > 0 then
			table.insert(options, cards)
		end
	end
	local hand = {}
	while #hand < (count or Config.PERK_CARDS) and #options > 0 do
		local cards = table.remove(options, random:NextInteger(1, #options)) :: { PerkCard }
		table.insert(hand, cards[random:NextInteger(1, #cards)])
	end
	return hand
end

-- Adds `card` to `set` (call `fits` first). Dares go to the team, not the set.
function PerkRules.take(set: PerkSet, card: PerkCard)
	local stats = Config.PERKS[card.perk]
	if stats.kind == "Specialization" and card.form then
		local specs = set.specs[card.form] or {}
		set.specs[card.form] = specs
		table.insert(specs, card.perk)
	elseif stats.kind == "Boon" then
		table.insert(set.boons, card.perk)
	elseif isThread(stats) then
		table.insert(set.threads, card.perk)
	end
end

-- "Cleave" or "HairTrigger@SpringPad".
function PerkRules.encodeCard(card: PerkCard): string
	return if card.form then `{card.perk}@{card.form}` else card.perk
end

-- The card `text` names, or nil unless it is a known perk (with a known trap form for a Specialization only).
function PerkRules.decodeCard(text: string): PerkCard?
	local perk, form = string.match(text, "^([%w]+)@([%w]+)$")
	perk = perk or string.match(text, "^[%w]+$")
	local stats = perk and Config.PERKS[perk]
	if not perk or not stats then
		return nil
	elseif (stats.kind == "Specialization") ~= (form ~= nil) or (form and not Config.DEFENSES[form]) then
		return nil
	end
	return { perk = perk, form = form }
end

function PerkRules.encodeCards(cards: { PerkCard }): string
	local parts = {}
	for _, card in cards do
		table.insert(parts, PerkRules.encodeCard(card))
	end
	return table.concat(parts, ",")
end

-- Cards from an attribute (anything else = none); unknown ones are left out.
function PerkRules.decodeCards(value: unknown): { PerkCard }
	local cards = {}
	if typeof(value) == "string" then
		for _, text in string.split(value, ",") do
			local card = PerkRules.decodeCard(text)
			if card then
				table.insert(cards, card)
			end
		end
	end
	return cards
end

-- Every perk in `set` as cards, threads first, then Specializations by form, then Boons.
function PerkRules.cardsOf(set: PerkSet): { PerkCard }
	local cards = {}
	for _, perk in set.threads do
		table.insert(cards, { perk = perk })
	end
	local forms = {}
	for form in set.specs do
		table.insert(forms, form)
	end
	table.sort(forms)
	for _, form in forms do
		for _, perk in set.specs[form] do
			table.insert(cards, { perk = perk, form = form })
		end
	end
	for _, perk in set.boons do
		table.insert(cards, { perk = perk })
	end
	return cards
end

function PerkRules.encodeSet(set: PerkSet): string
	return PerkRules.encodeCards(PerkRules.cardsOf(set))
end

function PerkRules.decodeSet(value: unknown): PerkSet
	local set = PerkRules.newSet()
	for _, card in PerkRules.decodeCards(value) do
		PerkRules.take(set, card)
	end
	return set
end

-- Comma-separated perk ids from an attribute (Dares, Specs), known ones only.
function PerkRules.decodeIds(value: unknown): { Types.PerkId }
	local list = {}
	if typeof(value) == "string" then
		for _, perk in string.split(value, ",") do
			if Config.PERKS[perk] then
				table.insert(list, perk)
			end
		end
	end
	return list
end

-- The threads in `set` that work on `weapon` (the rest stay dormant).
function PerkRules.activeThreads(set: PerkSet, weapon: Types.WeaponId): { PerkStats }
	local active = {}
	for _, perk in set.threads do
		if PerkRules.fitsWeapon(perk, weapon) then
			table.insert(active, Config.PERKS[perk])
		end
	end
	return active
end

-- An attack's numbers after `threads`: damage and interval multiplied, Arc weapons (`arc` > 0) wider,
-- knockback multiplied then raised, lift raised. Strike times stay.
function PerkRules.weaponLink(link: Types.WeaponLink, threads: { PerkStats }): Types.WeaponLink
	local result = table.clone(link)
	for _, thread in threads do
		result.damage *= thread.damage or 1
		result.interval *= thread.interval or 1
		if result.arc > 0 then
			result.arc += thread.arc or 0
		end
		result.knockback = result.knockback * (thread.knockback or 1) + (thread.knockbackAdd or 0)
		result.lift += thread.lift or 0
	end
	return result
end

-- The statuses `threads` add with every strike.
function PerkRules.strikeStatuses(threads: { PerkStats }): { Types.StatusId }
	local list = {}
	for _, thread in threads do
		if thread.status then
			table.insert(list, thread.status)
		end
	end
	return list
end

-- The element an Infusion adds to an attack's last strike, if any.
function PerkRules.infusion(threads: { PerkStats }): Types.Element?
	for _, thread in threads do
		if thread.element then
			return thread.element
		end
	end
	return nil
end

-- What a thread's bonus checks on the enemy hit: its HP share, its statuses and whether a knock has it flying
-- or skidding.
export type HitTarget = { hpShare: number, has: (Types.StatusId) -> boolean, knocked: boolean }

-- The damage multiplier `threads` give a hit on `target`.
function PerkRules.hitBonus(threads: { PerkStats }, target: HitTarget): number
	local multiplier = 1
	for _, thread in threads do
		local bonus = thread.bonus
		if not bonus then
			continue
		end
		local applies = false
		if bonus.against == "LowHp" then
			applies = target.hpShare <= (bonus.threshold or 0)
		elseif bonus.against == "Knocked" then
			applies = target.knocked
		else
			local statuses: { Types.StatusId } = bonus.statuses or {}
			for _, status in statuses do
				applies = applies or target.has(status)
			end
		end
		if applies then
			multiplier *= bonus.value
		end
	end
	return multiplier
end

-- The first thread in `threads` that arcs (Livewire), if any.
function PerkRules.arcs(threads: { PerkStats }): Types.PerkArc?
	for _, thread in threads do
		if thread.arcs then
			return thread.arcs
		end
	end
	return nil
end

-- A trap's stats after its Specializations `specs`: damage and cooldown multiplied, knockback and lift
-- multiplied, its status replaced, surface radius and chain reach raised (never below 0). A copy.
function PerkRules.specialize(stats: Types.DefenseStats, specs: { Types.PerkId }): Types.DefenseStats
	if #specs == 0 then
		return stats
	end
	local result = table.clone(stats)
	for _, perk in specs do
		local spec = Config.PERKS[perk]
		if not spec then
			continue
		end
		result.damage *= spec.damage or 1
		result.cooldown *= spec.cooldown or 1
		result.knockback *= spec.knockback or 1
		result.lift *= spec.knockback or 1
		result.status = spec.status or result.status
		if result.leavesRadius and spec.leavesRadius then
			result.leavesRadius = math.max(0, result.leavesRadius + spec.leavesRadius)
		end
		if result.chain and spec.chain then
			result.chain = math.max(0, result.chain + spec.chain)
		end
	end
	return result
end

-- The armor and aura a spawn gets under the team's `dares`: each Dare may add its armor to an unarmored enemy
-- or one of its auras to an enemy without one.
function PerkRules.dareSpawn(
	dares: { Types.PerkId },
	armor: { Types.ArmorId }?,
	aura: Types.AuraId?,
	random: Random
): ({ Types.ArmorId }?, Types.AuraId?)
	for _, perk in dares do
		local dare = Config.PERKS[perk]
		if dare.armor and armor == nil and random:NextNumber() < (dare.armorChance or 0) then
			armor = table.clone(dare.armor)
		end
		local auras = dare.auras
		if auras and #auras > 0 and aura == nil and random:NextNumber() < (dare.auraChance or 0) then
			aura = auras[random:NextInteger(1, #auras)]
		end
	end
	return armor, aura
end

-- The coins and score the team's `dares` pay for a kill of an enemy that spawned `armored` and/or `enchanted`.
function PerkRules.dareReward(dares: { Types.PerkId }, armored: boolean, enchanted: boolean): (number, number)
	local coins, score = 0, 0
	for _, perk in dares do
		local dare = Config.PERKS[perk]
		if (dare.armor and armored) or (dare.auras and enchanted) then
			coins += dare.coins or 0
			score += dare.score or 0
		end
	end
	return coins, score
end

return PerkRules
