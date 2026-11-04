--!strict
-- Pure perk card rules plus the attribute names PerkService sets for clients. Testable through MCP.
-- A player's perks are a Types.PerkSet; cards are dealt from the perks that fit their weapon or placed traps and still have a
-- free slot (`fits`, `roll`), and taken with `take`. Weapon threads change an attack through `weaponLink`,
-- `strikeStatuses`, `infusion`, `hitBonus`, `arcs`, `pierce`, `killbox`, `momentum` and `spellbreak`; `effects`
-- lists a card's numbers before and after for the card itself, `rows` its icon rows;
-- Specializations change a trap's stats through `specialize` (a hunter's `prey`: `isPrey`, `preyDamage`); Dares change spawns through `dareSpawn` and `dareExtra` and pay through
-- `dareReward` and `dareWaveCoins`.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)
local UpgradeRules = require(script.Parent.UpgradeRules)
local WeaponRules = require(script.Parent.WeaponRules)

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
	assert(stats.extraStatus == nil or Config.STATUSES[stats.extraStatus], `{id}: unknown extraStatus`)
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
	check(stats.arcs and stats.arcs.needs and { stats.arcs.needs }, isStatus, "status")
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
-- knockback multiplied then raised, lift raised. Strike times stay. While `moving` (Finisher's Momentum is on),
-- its thread shortens the interval too.
function PerkRules.weaponLink(link: Types.WeaponLink, threads: { PerkStats }, moving: boolean?): Types.WeaponLink
	local result = table.clone(link)
	for _, thread in threads do
		result.damage *= thread.damage or 1
		result.interval *= thread.interval or 1
		if moving and thread.momentum then
			result.interval *= thread.momentum.interval
		end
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

-- What a thread's bonus checks on the enemy hit: its HP share, its statuses, whether a knock has it flying
-- or skidding and whether it is large (DefenseRules.isLarge).
export type HitTarget = { hpShare: number, has: (Types.StatusId) -> boolean, knocked: boolean, large: boolean }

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
		elseif bonus.against == "Large" then
			applies = target.large
		else
			local statuses: { Types.StatusId } = bonus.statuses or {}
			for _, status in statuses do
				applies = applies or target.has(status)
			end
		end
		multiplier *= if applies then bonus.value else bonus.otherwise or 1
	end
	return multiplier
end

-- A weapon hit's crit chance on `target` with `threads` (Config.CRIT, Precision), the damage multiplier a crit
-- deals and the one other hits deal.
function PerkRules.crit(threads: { PerkStats }, target: HitTarget): (number, number, number)
	local chance, damage, otherwise = Config.CRIT.chance, Config.CRIT.damage, 1
	local primed = target.knocked
	for _, status in Config.CRIT.primedStatuses do
		primed = primed or target.has(status)
	end
	if primed then
		chance += Config.CRIT.primedChance
	end
	for _, thread in threads do
		local crit = thread.crit
		if crit then
			chance += crit.chance
			damage = math.max(damage, crit.damage)
			otherwise *= crit.otherwise
		end
	end
	return math.min(chance, 1), damage, otherwise
end

-- Every arc `threads` have (Livewire, Ricochet).
function PerkRules.arcs(threads: { PerkStats }): { Types.PerkArc }
	local list = {}
	for _, thread in threads do
		if thread.arcs then
			table.insert(list, thread.arcs)
		end
	end
	return list
end

-- How many more enemies a Ray, Missile or Arrow weapon's shot goes through with `threads` (Penetration), and the damage share
-- each one takes of the one before.
function PerkRules.pierce(threads: { PerkStats }): (number, number)
	local count, falloff = 0, 1
	for _, thread in threads do
		if thread.pierce then
			count += thread.pierce
			falloff *= thread.pierceFalloff or 1
		end
	end
	return count, falloff
end

-- Extra bounces `threads` give a Thrown weapon.
function PerkRules.bounces(threads: { PerkStats }): number
	local count = 0
	for _, thread in threads do
		count += thread.bounces or 0
	end
	return count
end

-- The first Spellbreaker in `threads`, if any.
function PerkRules.spellbreak(threads: { PerkStats }): Types.PerkSpellbreak?
	for _, thread in threads do
		if thread.spellbreak then
			return thread.spellbreak
		end
	end
	return nil
end

-- The first Killbox Mark in `threads`, if any.
function PerkRules.killbox(threads: { PerkStats }): Types.PerkKillbox?
	for _, thread in threads do
		if thread.killbox then
			return thread.killbox
		end
	end
	return nil
end

-- The first Finisher's Momentum in `threads`, if any.
function PerkRules.momentum(threads: { PerkStats }): Types.PerkMomentum?
	for _, thread in threads do
		if thread.momentum then
			return thread.momentum
		end
	end
	return nil
end

-- A trap's stats after its Specializations `specs`: damage, cooldown, reach and HP multiplied, knockback and
-- lift multiplied, its status replaced, an extra status and stacks added, surface radius, chain reach and pierce
-- raised (never below 0). A copy.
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
		if result.boltDamage then
			result.boltDamage *= spec.damage or 1
		end
		result.cooldown *= spec.cooldown or 1
		result.knockback *= spec.knockback or 1
		result.lift *= spec.knockback or 1
		result.reach *= spec.reach or 1
		if result.hp and spec.hp then
			result.hp = math.max(1, math.floor(result.hp * spec.hp + 0.5))
		end
		result.status = spec.status or result.status
		result.extraStatus = spec.extraStatus or result.extraStatus
		if spec.stacks then
			result.stacks = (result.stacks or 0) + spec.stacks
		end
		if spec.pierce then
			result.pierce = (result.pierce or 0) + spec.pierce
		end
		if result.leavesRadius and spec.leavesRadius then
			result.leavesRadius = math.max(0, result.leavesRadius + spec.leavesRadius)
		end
		if result.chain and spec.chain then
			result.chain = math.max(0, result.chain + spec.chain)
		end
		if spec.prey then
			local prey = table.clone(result.prey or {})
			table.insert(prey, spec.prey)
			result.prey = prey
		end
	end
	return result
end

-- What a weapon attack line shows, for `effects`.
local WEAPON_SHOWN: { { stat: Types.StatId, unit: string, get: (link: Types.WeaponLink) -> number } } = {
	{
		stat = "Damage",
		unit = "",
		get = function(link)
			return link.damage
		end,
	},
	{
		stat = "Clock",
		unit = "s",
		get = function(link)
			return link.interval
		end,
	},
	{
		stat = "Swing",
		unit = "°",
		get = function(link)
			return link.arc
		end,
	},
	{
		stat = "Knockback",
		unit = "",
		get = function(link)
			return link.knockback
		end,
	},
	{
		stat = "Launch",
		unit = "",
		get = function(link)
			return link.lift
		end,
	},
}

-- The numbers `card` changes, before and after (UpgradeRules.value each): a thread on `weapon`'s first attack,
-- a Specialization on its trap form at `tier` with the player's `specs` for it already in. Boons, Dares and
-- conditional bonuses list none (`rows` adds theirs).
function PerkRules.effects(
	card: PerkCard,
	weapon: Types.WeaponId?,
	specs: { Types.PerkId }?,
	tier: number?
): { UpgradeRules.Change }
	local stats = Config.PERKS[card.perk]
	if stats.kind == "Specialization" and card.form then
		local base = UpgradeRules.stats(card.form, tier or 0)
		if not base then
			return {}
		end
		local had = specs or {}
		local with = table.clone(had)
		table.insert(with, card.perk)
		return UpgradeRules.diff(PerkRules.specialize(base, had), PerkRules.specialize(base, with))
	end
	local weaponStats = weapon and Config.WEAPONS[weapon]
	if not isThread(stats) or not weaponStats then
		return {}
	end
	local link = WeaponRules.link(weaponStats, 1)
	local after = PerkRules.weaponLink(link, { stats })
	local list = {}
	for _, shown in WEAPON_SHOWN do
		local from, to = shown.get(link), shown.get(after)
		if from ~= to then
			table.insert(list, { stat = shown.stat, from = from, to = to, unit = shown.unit })
		end
	end
	if stats.pierce then
		table.insert(list, { stat = "Pierce", from = 1, to = 1 + stats.pierce, unit = "" })
	end
	if stats.bounces then
		local bounces = weaponStats.bounces or 0
		table.insert(list, { stat = "Bounces", from = bounces, to = bounces + stats.bounces, unit = "" })
	end
	return list
end

-- One icon row of a perk card: a stat's icon, its change ("+40%", "20 → 26"), a few words of when (nil = always)
-- and whether it helps (green) or hurts (red: a tradeoff); nil = neither.
export type Row = { icon: Types.StatId, value: string, note: string?, good: boolean? }

local MINUS = "−"

-- A multiplier as a change: 0.85 = "−15%", 1.4 = "+40%".
local function percent(multiplier: number): string
	local change = math.floor((multiplier - 1) * 100 + 0.5)
	return if change < 0 then `{MINUS}{-change}%` else `+{change}%`
end

-- An amount added, signed, with `unit` after it: "+4 studs", "−1".
local function plus(amount: number, unit: string?): string
	return `{if amount < 0 then MINUS else "+"}{UpgradeRules.short(math.abs(amount))}{unit or ""}`
end

-- Words for the enemies a hunter picks out.
local TAG_WORDS: { [Types.EnemyTag]: string } =
	{ Caster = "casters", Ranged = "ranged", Elite = "Elites", Boss = "bosses" }

local function statusWords(statuses: { Types.StatusId }): string
	local words = {}
	for _, status in statuses do
		table.insert(words, string.lower(status))
	end
	return table.concat(words, " or ")
end

-- A perk's plain multipliers and additions as percentages and amounts, for when there's no weapon or trap to show
-- them on.
local function plainRows(stats: PerkStats): { Row }
	local rows: { Row } = {}
	local function multiplied(icon: Types.StatId, multiplier: number?, shorter: boolean?)
		if multiplier and multiplier ~= 1 then
			local good = if shorter then multiplier < 1 else multiplier > 1
			table.insert(rows, { icon = icon, value = percent(multiplier), good = good })
		end
	end
	local function added(icon: Types.StatId, amount: number?, unit: string?)
		if amount and amount ~= 0 then
			table.insert(rows, { icon = icon, value = plus(amount, unit), good = amount > 0 })
		end
	end
	multiplied("Damage", stats.damage)
	multiplied("Clock", stats.interval, true)
	multiplied("Clock", stats.cooldown, true)
	added("Swing", stats.arc, "°")
	multiplied("Knockback", stats.knockback)
	-- A Specialization's knockback multiplies its lift too.
	if stats.kind == "Specialization" then
		multiplied("Launch", stats.knockback)
	end
	added("Launch", stats.lift)
	multiplied("Range", stats.reach)
	multiplied("Heart", stats.hp)
	added("Area", stats.leavesRadius, if math.abs(stats.leavesRadius or 0) == 1 then " stud" else " studs")
	added("Chain", stats.chain, " studs")
	added("Stacks", stats.stacks)
	added("Pierce", stats.pierce)
	added("Bounces", stats.bounces)
	return rows
end

-- What a perk does only sometimes (bonuses, crits, hunters, arcs, marks), a Boon's coins and a Dare's cost and pay.
local function conditionalRows(stats: PerkStats): { Row }
	local rows: { Row } = {}
	local function add(icon: Types.StatId, value: string, note: string?, good: boolean?)
		table.insert(rows, { icon = icon, value = value, note = note, good = good })
	end
	local function seconds(value: number): string
		return `{UpgradeRules.short(value)}s`
	end
	local bonus = stats.bonus
	if bonus then
		local note = if bonus.against == "LowHp"
			then `under {math.floor((bonus.threshold or 0) * 100 + 0.5)}% HP`
			elseif bonus.against == "Large" then "big foes"
			elseif bonus.against == "Knocked" then "flying or sliding"
			else statusWords(bonus.statuses or {})
		add("Damage", percent(bonus.value), note, true)
		if bonus.otherwise and bonus.otherwise ~= 1 then
			add(
				"Damage",
				percent(bonus.otherwise),
				if bonus.against == "Large" then "smaller foes" else "others",
				false
			)
		end
	end
	local crit = stats.crit
	if crit then
		add(
			"Damage",
			`×{UpgradeRules.short(crit.damage)}`,
			`+{math.floor(crit.chance * 100 + 0.5)}% crit chance`,
			true
		)
		if crit.otherwise ~= 1 then
			add("Damage", percent(crit.otherwise), "other hits", false)
		end
	end
	if stats.pierceFalloff and stats.pierceFalloff ~= 1 then
		add("Damage", percent(stats.pierceFalloff), "per foe passed", false)
	end
	local arcs = stats.arcs
	if arcs then
		local note = if arcs.needs then `from {string.lower(arcs.needs)} foes` else "to a foe nearby"
		add("Chain", `{math.floor(arcs.share * 100 + 0.5)}%`, note, true)
		if arcs.cooldown > 0 then
			add("Clock", seconds(arcs.cooldown), "between zaps", false)
		end
	end
	if stats.spellbreak then
		add("Clock", seconds(stats.spellbreak.cooldown), "between stops", false)
	end
	local killbox = stats.killbox
	if killbox then
		add("Damage", percent(killbox.bonus), "next trap hit", true)
		add("Clock", seconds(killbox.seconds), "mark lasts")
	end
	local momentum = stats.momentum
	if momentum then
		add("Clock", percent(momentum.interval), `{seconds(momentum.seconds)} after the kill`, true)
		add("Range", `{UpgradeRules.short(momentum.radius)} studs`, "from the trap")
	end
	local prey = stats.prey
	if prey then
		local words = {}
		for _, tag: Types.EnemyTag in prey.tags do
			table.insert(words, TAG_WORDS[tag])
		end
		add("Damage", percent(prey.damage), table.concat(words, ", "), true)
		add("Damage", percent(prey.otherwise), "others", false)
	end
	if stats.kind == "Boon" and stats.coins then
		add("Coin", plus(stats.coins), "now", true)
	elseif stats.kind == "Dare" then
		if stats.hp then
			add("Heart", percent(stats.hp), "foes' HP", false)
		end
		local each = if stats.armor
			then "per armored kill"
			elseif stats.auras then "per aura kill"
			elseif stats.eliteChance then "per Elite kill"
			else "per kill"
		if stats.coins then
			add("Coin", plus(stats.coins), each, true)
		end
		if stats.score then
			add("Trophy", plus(stats.score), each, true)
		end
		if stats.waveCoins then
			add("Coin", plus(stats.waveCoins), "each, per wave", true)
		end
	end
	return rows
end

-- A card's icon rows: what it changes on `weapon` or its trap form (`effects`, before and after) when there's
-- one to show it on, else its plain changes as percentages and amounts; then what it does only sometimes, a
-- Boon's coins and a Dare's cost and pay.
function PerkRules.rows(card: PerkCard, weapon: Types.WeaponId?, specs: { Types.PerkId }?, tier: number?): { Row }
	local stats = Config.PERKS[card.perk]
	local rows: { Row } = {}
	local changes = PerkRules.effects(card, weapon, specs, tier)
	if #changes > 0 then
		for _, change in changes do
			table.insert(rows, {
				icon = change.stat,
				value = UpgradeRules.value(change),
				note = change.note,
				good = UpgradeRules.helps(change),
			})
		end
	elseif stats.kind ~= "Boon" and stats.kind ~= "Dare" then
		rows = plainRows(stats)
	end
	for _, row in conditionalRows(stats) do
		table.insert(rows, row)
	end
	return rows
end

-- True when an enemy with `tags` (EnemyRules.tags) is prey for any of a tower's `prey` (Mage Hunter, Boss Hunter).
function PerkRules.isPrey(prey: { Types.PerkPrey }?, tags: { [Types.EnemyTag]: true }): boolean
	for _, entry in prey or {} :: { Types.PerkPrey } do
		for _, tag: Types.EnemyTag in entry.tags do
			if tags[tag] then
				return true
			end
		end
	end
	return false
end

-- The damage multiplier a tower's `prey` gives a hit on an enemy with `tags`: each entry's `damage` if the
-- enemy has one of its tags, else its `otherwise`.
function PerkRules.preyDamage(prey: { Types.PerkPrey }?, tags: { [Types.EnemyTag]: true }): number
	local multiplier = 1
	for _, entry in prey or {} :: { Types.PerkPrey } do
		local found = false
		for _, tag: Types.EnemyTag in entry.tags do
			found = found or tags[tag] == true
		end
		multiplier *= if found then entry.damage else entry.otherwise
	end
	return multiplier
end

-- The armor, aura, Elite flag and boost a spawn gets under the team's `dares`: each Dare may add its armor to an
-- unarmored enemy, one of its auras to an enemy without one or make an Elite of one that isn't, and multiplies
-- its speed and HP.
function PerkRules.dareSpawn(
	dares: { Types.PerkId },
	armor: { Types.ArmorId }?,
	aura: Types.AuraId?,
	elite: boolean?,
	random: Random
): ({ Types.ArmorId }?, Types.AuraId?, boolean?, Types.DareBoost)
	local boost = { speed = 1, hp = 1 }
	for _, perk in dares do
		local dare = Config.PERKS[perk]
		boost.speed *= dare.speed or 1
		boost.hp *= dare.hp or 1
		if dare.armor and armor == nil and random:NextNumber() < (dare.armorChance or 0) then
			armor = table.clone(dare.armor)
		end
		local auras = dare.auras
		if auras and #auras > 0 and aura == nil and random:NextNumber() < (dare.auraChance or 0) then
			aura = auras[random:NextInteger(1, #auras)]
		end
		if dare.eliteChance and not elite and random:NextNumber() < dare.eliteChance then
			elite = true
		end
	end
	return armor, aura, elite, boost
end

-- How many more copies of a spawn the team's `dares` bring (Horde): one per Dare that rolls its `extraChance`.
function PerkRules.dareExtra(dares: { Types.PerkId }, random: Random): number
	local extra = 0
	for _, perk in dares do
		if random:NextNumber() < (Config.PERKS[perk].extraChance or 0) then
			extra += 1
		end
	end
	return extra
end

-- The coins the team's `dares` pay each player for a cleared wave.
function PerkRules.dareWaveCoins(dares: { Types.PerkId }): number
	local coins = 0
	for _, perk in dares do
		coins += Config.PERKS[perk].waveCoins or 0
	end
	return coins
end

-- The coins and score the team's `dares` pay for a kill of an enemy that spawned `armored`, `enchanted` and/or
-- `elite`. A Dare without `armor`, `auras` or `eliteChance` pays for every kill.
function PerkRules.dareReward(
	dares: { Types.PerkId },
	armored: boolean,
	enchanted: boolean,
	elite: boolean
): (number, number)
	local coins, score = 0, 0
	for _, perk in dares do
		local dare = Config.PERKS[perk]
		local every = dare.armor == nil and dare.auras == nil and dare.eliteChance == nil
		if every or (dare.armor and armored) or (dare.auras and enchanted) or (dare.eliteChance and elite) then
			coins += dare.coins or 0
			score += dare.score or 0
		end
	end
	return coins, score
end

return PerkRules
