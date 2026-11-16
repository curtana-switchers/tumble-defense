--!strict
-- Pure perk card rules plus the attribute names PerkService sets for clients. Testable through MCP.
-- A player's perks are a Types.PerkSet. Threads are Common or Rare: `roll` deals them from what `fits` the player's weapon
-- or placed traps (Commons on any item they can change, Rares on the one item they name) with a Dare on each card's back
-- (`rollDares`; a Dare stacks up to Config.DARE_STACKS times, `stacks`), `hand` fills a short hand, and `take` adds them. Weapon threads change an attack through `weaponLink`, `strikeStatuses`,
-- `infusion`, `hitBonus`, `arcs`, `pierce`, `killbox`, `momentum`, `spellbreak`, `blasts`, `killBlast`, `echo`,
-- `nthDamage`, `trails` and `killHeal`; `specialize` puts trap threads into a form's stats (`bonusFor`, a hunter's
-- `prey`: `isPrey`, `preyDamage`); `effects` lists a card's numbers before and after for the card itself, `rows` its
-- rows. Thread tiers: a `steps` thread is held once per step in its list (`collapse`, `stepIn`) and read at its step
-- (`stepped`), taken again into the same slot (`fits`, `take`); `bigFor` and `numeral` show a step. Dares change spawns through `dareSpawn`, `dareExtra` and `dareBrings` and pay through `dareReward` and `dareWaveCoins`.
local Config = require(script.Parent.Config)
local IconInfo = require(script.Parent.IconInfo)
local Types = require(script.Parent.Types)
local UpgradeRules = require(script.Parent.UpgradeRules)
local WeaponRules = require(script.Parent.WeaponRules)

local PerkRules = {}

type PerkSet = Types.PerkSet
type PerkCard = Types.PerkCard
type PerkStats = Types.PerkStats

-- Player: Perks (`encodeSet`), PerkOffers (the dealt threads, `encodeCards`; nil = none), PerkBacks (the Dare on the
--   back of each, `encodeBacks`), PerkPicked (true once they took one this round), PerkChoice (the card picked so far,
--   negative for its back; MatchService's autoPick sets it too).
-- MatchState: Dares (the team's, comma-separated PerkIds), StageDares (the stage's, always on; nil = none), PerkPicks (players who picked this round), PerkLockAt
--   (set once everyone has picked: when the picks are taken, Config.PERK_LOCK_TIME on).
-- Defense Model: Specs (its owner's threads for its form, comma-separated PerkIds).
PerkRules.ATTR = table.freeze({
	Perks = "Perks",
	PerkOffers = "PerkOffers",
	PerkBacks = "PerkBacks",
	PerkPicked = "PerkPicked",
	PerkChoice = "PerkChoice",
	Dares = "Dares",
	StageDares = "StageDares",
	PerkPicks = "PerkPicks",
	PerkLockAt = "PerkLockAt",
	Specs = "Specs",
})

-- Every perk id: Commons, Rares, then Dares, each by name.
local RANK: { [Types.PerkKind]: number } = { Common = 1, Rare = 2, Dare = 3 }
local ids: { Types.PerkId } = {}
for id, stats in Config.PERKS do
	table.insert(ids, id)
	assert(stats.line ~= "", `{id}: no line`)
	assert(stats.kind == "Dare" or stats.big ~= nil, `{id}: no big`)
	assert(stats.kind ~= "Common" or stats.applies ~= nil, `{id}: a Common needs applies`)
	assert(stats.kind ~= "Rare" or stats.forms ~= nil or stats.weapons ~= nil, `{id}: a Rare needs forms or weapons`)
	assert(stats.status == nil or Config.STATUSES[stats.status], `{id}: unknown status`)
	assert(stats.extraStatus == nil or Config.STATUSES[stats.extraStatus], `{id}: unknown extraStatus`)
	assert(stats.gnomeStatus == nil or Config.STATUSES[stats.gnomeStatus], `{id}: unknown gnomeStatus`)
	assert(stats.leaves == nil or Config.SURFACES[stats.leaves], `{id}: unknown surface`)
	assert(stats.trail == nil or Config.SURFACES[stats.trail.surface], `{id}: unknown surface`)
	assert(stats.element == nil or Config.ELEMENT_COLORS[stats.element], `{id}: unknown element`)
	local function check(list: { string }?, known: (string) -> boolean, what: string)
		for _, name in list or {} :: { string } do
			assert(known(name), `{id}: unknown {what} {name}`)
		end
	end
	check(stats.forms, function(name)
		return Config.DEFENSES[name] ~= nil
	end, "form")
	check(stats.weapons, function(name)
		return Config.WEAPONS[name] ~= nil
	end, "weapon")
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
	local one, two = Config.PERKS[a], Config.PERKS[b]
	if one.kind ~= two.kind then
		return RANK[one.kind] < RANK[two.kind]
	end
	return one.displayName < two.displayName
end)
PerkRules.IDS = table.freeze(ids)

-- Thread tiers: the fields a step scales (anything else would need its own step rule, so a `steps` thread has none).
local STEP_FIELDS: { [string]: true } = {}
for _, field in
	{
		"displayName",
		"kind",
		"line",
		"big",
		"steps",
		"applies",
		"weapons",
		"frameworks",
		"families",
		"forms",
		"damage",
		"cooldown",
		"reach",
		"knockback",
		"hp",
		"arc",
		"headroom",
		"lifesteal",
		"bonus",
		"prey",
		"killbox",
		"crit",
		"buff",
	}
do
	STEP_FIELDS[field] = true
end
for id, stats in Config.PERKS do
	if stats.steps then
		assert(stats.kind == "Common" and not stats.repeats, `{id}: only a Common steps`)
		for field in stats :: any do
			assert(STEP_FIELDS[field], `{id}: {field} can't step`)
		end
	end
end
-- What a buff of each kind is worth at nothing (Speed and Damage multiply, Resistance and Regen add).
local BUFF_NONE: { [Types.BuffKind]: number } = { Speed = 1, Damage = 1, Resistance = 0, Regen = 0 }
local NUMERALS = { "I", "II", "III", "IV", "V" }

-- How many steps `perk` is taken in: #Config.THREAD_STEPS for a `steps` thread, else 1 (whole).
function PerkRules.maxStep(perk: Types.PerkId): number
	local stats = Config.PERKS[perk]
	return if stats and stats.steps then #Config.THREAD_STEPS else 1
end

-- "I", "II", "III".
function PerkRules.numeral(step: number): string
	return NUMERALS[step] or tostring(step)
end

-- How many times `list` holds `perk` (its step there, 0 = not held), at most its `maxStep`.
function PerkRules.stepIn(list: { Types.PerkId }?, perk: Types.PerkId): number
	local count = 0
	for _, owned in list or {} :: { Types.PerkId } do
		if owned == perk then
			count += 1
		end
	end
	return math.min(count, PerkRules.maxStep(perk))
end

-- `list`'s threads once each, in order of first place, with their steps.
function PerkRules.collapse(list: { Types.PerkId }): { { perk: Types.PerkId, step: number } }
	local result: { { perk: Types.PerkId, step: number } } = {}
	local seen: { [Types.PerkId]: { perk: Types.PerkId, step: number } } = {}
	for _, perk in list do
		local entry = seen[perk]
		if entry then
			entry.step = math.min(entry.step + 1, PerkRules.maxStep(perk))
		else
			local first = { perk = perk, step = 1 }
			seen[perk] = first
			table.insert(result, first)
		end
	end
	return result
end

local function toward(full: number, none: number, share: number): number
	return none + (full - none) * share
end

local steppedCache: { [string]: PerkStats } = {}

-- `perk`'s stats at `step` (Config.THREAD_STEPS): each number it changes moved that share of the way from nothing to
-- its full value. A whole thread, or the last step, is its Config entry.
function PerkRules.stepped(perk: Types.PerkId, step: number): PerkStats
	local stats = Config.PERKS[perk]
	local top = PerkRules.maxStep(perk)
	if top <= 1 or step >= top then
		return stats
	end
	local key = `{perk}#{step}`
	local cached = steppedCache[key]
	if cached then
		return cached
	end
	local share = Config.THREAD_STEPS[math.max(1, step)]
	local result = table.clone(stats)
	local function scaled(value: number?, none: number): number?
		return if value then toward(value, none, share) else nil
	end
	result.damage = scaled(stats.damage, 1)
	result.cooldown = scaled(stats.cooldown, 1)
	result.reach = scaled(stats.reach, 1)
	result.knockback = scaled(stats.knockback, 1)
	result.hp = scaled(stats.hp, 1)
	result.arc = scaled(stats.arc, 0)
	result.headroom = scaled(stats.headroom, 0)
	result.lifesteal = scaled(stats.lifesteal, 0)
	if stats.bonus then
		local bonus = table.clone(stats.bonus)
		bonus.value = toward(bonus.value, 1, share)
		result.bonus = bonus
	end
	if stats.prey then
		local prey = table.clone(stats.prey)
		prey.damage = toward(prey.damage, 1, share)
		result.prey = prey
	end
	if stats.killbox then
		local killbox = table.clone(stats.killbox)
		killbox.bonus = toward(killbox.bonus, 1, share)
		result.killbox = killbox
	end
	if stats.crit then
		local crit = table.clone(stats.crit)
		crit.chance = toward(crit.chance, 0, share)
		if crit.damage > 0 then
			crit.damage = toward(crit.damage, Config.CRIT.damage, share)
		end
		result.crit = crit
	end
	if stats.buff then
		result.buff = { kind = stats.buff.kind, value = toward(stats.buff.value, BUFF_NONE[stats.buff.kind], share) }
	end
	table.freeze(result)
	steppedCache[key] = result
	return result
end

-- A number for a card's big text: at most two decimals, no trailing zeros.
local function short(value: number): string
	local text = string.gsub(string.format("%.2f", value), "0+$", "")
	return (string.gsub(text, "%.$", ""))
end

-- `perk`'s big number for taking it to `step`: what that step adds (its full `big` scaled by the step's share
-- of it; a "×" multiplier as the percent of a hit it adds, Deadly's from a crit's Config.CRIT.damage). A whole
-- thread's is its `big`.
function PerkRules.bigFor(perk: Types.PerkId, step: number): string
	local stats = Config.PERKS[perk]
	local big = stats.big or ""
	if PerkRules.maxStep(perk) <= 1 then
		return big
	end
	local steps = Config.THREAD_STEPS
	local at = math.clamp(step, 1, #steps)
	local times = string.match(big, "^×([%d%.]+)$")
	if times then
		local none = if stats.crit then Config.CRIT.damage else 1
		local full = if stats.crit then stats.crit.damage else tonumber(times) or 1
		local gain = (full - none) * (steps[at] - (steps[at - 1] or 0)) * 100
		return `+{short(gain)}%`
	end
	local sign, number, rest = string.match(big, "^([%+%-]?)([%d%.]+)(.*)$")
	if not number then
		return big
	end
	local gain = (tonumber(number) or 0) * (steps[at] - (steps[at - 1] or 0))
	return `{if sign ~= "" then sign else "+"}{short(gain)}{rest}`
end

-- The step `card` holds in `set` (0 = not held).
function PerkRules.heldStep(set: PerkSet, card: PerkCard): number
	local stats = Config.PERKS[card.perk]
	if not stats or stats.kind == "Dare" then
		return 0
	elseif card.form then
		return PerkRules.stepIn(set.specs[card.form], card.perk)
	end
	return PerkRules.stepIn(if stats.applies == "You" then set.boons else set.threads, card.perk)
end

-- The step taking `card` would bring it to in `set` (its last step when already there).
function PerkRules.nextStep(set: PerkSet, card: PerkCard): number
	return math.min(PerkRules.heldStep(set, card) + 1, PerkRules.maxStep(card.perk))
end

function PerkRules.newSet(): PerkSet
	return { threads = {}, specs = {}, boons = {} }
end

-- True for a thread that goes on a weapon: a Common for weapons, or a Rare that names any.
local function onWeapon(stats: PerkStats): boolean
	return if stats.kind == "Common"
		then stats.applies == "Weapon" or stats.applies == "Both"
		else stats.kind == "Rare" and stats.weapons ~= nil
end

-- True for a thread that goes on a trap.
local function onTrap(stats: PerkStats): boolean
	return if stats.kind == "Common"
		then stats.applies == "Trap" or stats.applies == "Both"
		else stats.kind == "Rare" and stats.forms ~= nil
end

-- True when a weapon thread works on `weapon`: a Rare names it, a Common fits any weapon it would change.
function PerkRules.fitsWeapon(perk: Types.PerkId, weapon: Types.WeaponId): boolean
	local stats, weaponStats = Config.PERKS[perk], Config.WEAPONS[weapon]
	if not stats or not weaponStats or not onWeapon(stats) then
		return false
	elseif stats.kind == "Rare" then
		return table.find(stats.weapons or {}, weapon) ~= nil
	end
	-- Only a swing has an arc to widen; a thrust is a line and a single-target blow picks one enemy.
	if stats.arc and (WeaponRules.framework(weaponStats).hit ~= "Arc" or weaponStats.thrust or weaponStats.single) then
		return false
	end
	-- A bomb bursts where it lands, so there is nothing to bounce.
	if stats.bounces and weaponStats.bomb then
		return false
	end
	-- Nothing to multiply on a weapon that doesn't push (Concussive adds its own, so it still fits).
	-- A pull (Hook Crossbow) isn't a knock: pushing harder would weaken it.
	local knockback = WeaponRules.link(weaponStats, 1).knockback
	if stats.knockback and (knockback < 0 or (knockback == 0 and not stats.knockbackAdd)) then
		return false
	end
	return stats.frameworks == nil or table.find(stats.frameworks, weaponStats.framework) ~= nil
end

-- True when a thread fits trap form `form`: a Rare names it, a Common fits any form it would change.
function PerkRules.fitsForm(perk: Types.PerkId, form: Types.DefenseId): boolean
	local stats, defense = Config.PERKS[perk], Config.DEFENSES[form]
	if not stats or not defense or not onTrap(stats) then
		return false
	elseif stats.kind == "Rare" then
		return table.find(stats.forms or {}, form) ~= nil
	end
	local tower = defense.kind == "Tower"
	local striker = defense.damage > 0
	local summon = defense.kind == "Summon"
	if
		(stats.damage and not striker)
		or (stats.bonus and (not striker or summon))
		or (stats.cooldown and (defense.cooldown <= 0 or defense.kind == "Aura" or defense.decoy))
		or (stats.reach and (defense.reach <= 0 or defense.kind == "Block" or defense.decoy))
		or (stats.knockback and defense.knockback <= 0)
		or (stats.hp and not defense.smashable)
		or (stats.leavesRadius and not defense.leaves)
		or ((stats.pierce or stats.prey or stats.headroom) and not tower)
		-- A Ricochet ball already goes through every enemy in its way.
		or (stats.pierce and defense.bounces)
	then
		return false
	end
	if stats.stacks then
		local gives = defense.status ~= nil
			or defense.statusCycle ~= nil
			or Config.ELEMENT_STATUS[defense.element] ~= nil
		return gives and striker
	end
	return true
end

-- How many of `set`'s weapon threads work on `weapon` (a thread's steps share its slot). Others go dormant and free
-- their slot until swapped back.
local function weaponCount(set: PerkSet, weapon: Types.WeaponId): number
	local count = 0
	for _, entry in PerkRules.collapse(set.threads) do
		if PerkRules.fitsWeapon(entry.perk, weapon) then
			count += 1
		end
	end
	return count
end

-- The slots `specs` fill (a thread's steps share its slot).
function PerkRules.slotsUsed(specs: { Types.PerkId }?): number
	return #PerkRules.collapse(specs or {})
end

-- Puts one more step of `perk` into `list`, beside the steps it has.
local function addStep(list: { Types.PerkId }, perk: Types.PerkId)
	for at = #list, 1, -1 do
		if list[at] == perk then
			table.insert(list, at + 1, perk)
			return
		end
	end
	table.insert(list, perk)
end

-- Takes every step of `perk` out of `list`; false when it had none.
local function removeAll(list: { Types.PerkId }, perk: Types.PerkId): boolean
	local found = false
	for at = #list, 1, -1 do
		if list[at] == perk then
			table.remove(list, at)
			found = true
		end
	end
	return found
end

-- How many times the team's `dares` hold `perk`.
function PerkRules.stacks(dares: { Types.PerkId }, perk: Types.PerkId): number
	local count = 0
	for _, owned in dares do
		if owned == perk then
			count += 1
		end
	end
	return count
end

-- True when `set` can take `card` now: it fits the `weapon` or a trap form in `traps`, and its item has a free slot
-- and doesn't hold it yet, or holds it below its last step (`maxStep`: the next step goes in the same slot; a Dare:
-- the team in `dares` holds it fewer than Config.DARE_STACKS times; a `repeats` card always fits).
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
	elseif stats.kind == "Dare" then
		return card.form == nil and PerkRules.stacks(dares, card.perk) < Config.DARE_STACKS
	end
	local top = PerkRules.maxStep(card.perk)
	if stats.applies == "You" then
		return card.form == nil and (stats.repeats == true or PerkRules.stepIn(set.boons, card.perk) < top)
	end
	local form = card.form
	if form then
		if not table.find(traps, form) or not PerkRules.fitsForm(card.perk, form) then
			return false
		end
		local specs = set.specs[form] or {}
		local held = PerkRules.stepIn(specs, card.perk)
		return if held > 0 then held < top else PerkRules.slotsUsed(specs) < Config.THREAD_SLOTS
	end
	if not PerkRules.fitsWeapon(card.perk, weapon) then
		return false
	end
	local held = PerkRules.stepIn(set.threads, card.perk)
	return if held > 0 then held < top else weaponCount(set, weapon) < Config.THREAD_SLOTS
end

-- Up to `count` (default Config.PERK_CARDS) thread cards for `set`, each a different thread that `fits`: each card is
-- Rare with chance Config.THREAD_RARE_CHANCE (a Common when no Rare fits, and the other way round), then a thread is
-- drawn evenly and a place for it among the items it fits. Perks in `skip` and `repeats` cards are left out, and one
-- with a `dealChance` is in the draw only that share of the time.
function PerkRules.roll(
	set: PerkSet,
	dares: { Types.PerkId },
	weapon: Types.WeaponId,
	traps: { Types.DefenseId },
	random: Random,
	skip: { Types.PerkId }?,
	count: number?
): { PerkCard }
	local commons: { { PerkCard } } = {}
	local rares: { { PerkCard } } = {}
	for _, perk in ids do
		local stats = Config.PERKS[perk]
		if stats.kind == "Dare" or stats.repeats or (skip and table.find(skip, perk)) then
			continue
		end
		local cards: { PerkCard } = {}
		for _, form in traps do
			local card = { perk = perk, form = form }
			if PerkRules.fits(set, dares, card, weapon, traps) then
				table.insert(cards, card)
			end
		end
		if PerkRules.fits(set, dares, { perk = perk }, weapon, traps) then
			table.insert(cards, { perk = perk })
		end
		if #cards > 0 and (not stats.dealChance or random:NextNumber() < stats.dealChance) then
			table.insert(if stats.kind == "Rare" then rares else commons, cards)
		end
	end
	local hand: { PerkCard } = {}
	while #hand < (count or Config.PERK_CARDS) and (#commons > 0 or #rares > 0) do
		local wantRare = random:NextNumber() < Config.THREAD_RARE_CHANCE
		local from = if (wantRare and #rares > 0) or #commons == 0 then rares else commons
		local cards = table.remove(from, random:NextInteger(1, #from)) :: { PerkCard }
		table.insert(hand, cards[random:NextInteger(1, #cards)])
	end
	return hand
end

-- Config.PERK_CARDS cards for `set` (fewer only when nothing at all fits): `roll` for the `weapon` and `placed` trap
-- forms; if that's short, threads for the loadout-bar forms in `bar` not placed yet; then `repeats` cards (Coin Purse,
-- the same one again if need be). Perks in `skip` are left out.
function PerkRules.hand(
	set: PerkSet,
	dares: { Types.PerkId },
	weapon: Types.WeaponId,
	placed: { Types.DefenseId },
	bar: { Types.DefenseId },
	random: Random,
	skip: { Types.PerkId }?
): { PerkCard }
	local hand = PerkRules.roll(set, dares, weapon, placed, random, skip)
	local want = Config.PERK_CARDS
	if #hand < want then
		-- Every thread for the placed forms is dealt already, so the rest only fit the forms not placed yet.
		local all, without = table.clone(placed), table.clone(skip or {})
		for _, form in bar do
			if not table.find(all, form) then
				table.insert(all, form)
			end
		end
		for _, card in hand do
			table.insert(without, card.perk)
		end
		for _, card in PerkRules.roll(set, dares, weapon, all, random, without, want - #hand) do
			table.insert(hand, card)
		end
	end
	local fillers: { Types.PerkId } = {}
	for _, perk in ids do
		local listed = skip ~= nil and table.find(skip, perk) ~= nil
		if
			Config.PERKS[perk].repeats
			and not listed
			and PerkRules.fits(set, dares, { perk = perk }, weapon, placed)
		then
			table.insert(fillers, perk)
		end
	end
	while #hand < want and #fillers > 0 do
		table.insert(hand, { perk = fillers[(#hand % #fillers) + 1] })
	end
	return hand
end

-- Up to `count` different Dares for the backs of a hand: those the team holds fewer than Config.DARE_STACKS times,
-- not in `skip`, drawn evenly.
function PerkRules.rollDares(
	dares: { Types.PerkId },
	random: Random,
	skip: { Types.PerkId }?,
	count: number
): { PerkCard }
	local free: { Types.PerkId } = {}
	for _, perk in ids do
		local listed = skip ~= nil and table.find(skip, perk) ~= nil
		if Config.PERKS[perk].kind == "Dare" and PerkRules.stacks(dares, perk) < Config.DARE_STACKS and not listed then
			table.insert(free, perk)
		end
	end
	local backs: { PerkCard } = {}
	while #backs < count and #free > 0 do
		table.insert(backs, { perk = table.remove(free, random:NextInteger(1, #free)) :: Types.PerkId })
	end
	return backs
end

-- Adds `card` to `set` (call `fits` first): a held thread with `steps` goes up a step. Dares go to the team, not the
-- set.
function PerkRules.take(set: PerkSet, card: PerkCard)
	local stats = Config.PERKS[card.perk]
	local top = PerkRules.maxStep(card.perk)
	if stats.kind == "Dare" then
		return
	elseif stats.applies == "You" then
		if PerkRules.stepIn(set.boons, card.perk) < top then
			addStep(set.boons, card.perk)
		end
	elseif card.form then
		local specs = set.specs[card.form] or {}
		set.specs[card.form] = specs
		if PerkRules.stepIn(specs, card.perk) < top then
			addStep(specs, card.perk)
		end
	elseif PerkRules.stepIn(set.threads, card.perk) < top then
		addStep(set.threads, card.perk)
	end
end

-- A Boon the Threads tab can add or remove (`toggle`): one of your own Commons with a buff (not Coin Purse).
function PerkRules.isBoon(perk: Types.PerkId): boolean
	local stats = Config.PERKS[perk]
	return stats ~= nil and stats.applies == "You" and stats.buff ~= nil and not stats.repeats
end

-- The Threads tab (cheat mode, the Testing Range): a tap on `card` adds it, making room on its item (the oldest
-- thread there goes, every step of it), raises it a step while it has steps to go, and at its last step removes it.
-- A Boon (`isBoon`) goes in `set.boons`. False when it doesn't fit `weapon` or its form.
function PerkRules.toggle(set: PerkSet, card: PerkCard, weapon: Types.WeaponId): boolean
	local form = card.form
	local perk = card.perk
	local top = PerkRules.maxStep(perk)
	-- Steps `list` up, or takes it out at its last step; false when `list` doesn't hold it.
	local function cycle(list: { Types.PerkId }): boolean
		local held = PerkRules.stepIn(list, perk)
		if held == 0 then
			return false
		elseif held < top then
			addStep(list, perk)
		else
			removeAll(list, perk)
		end
		return true
	end
	if form == nil and PerkRules.isBoon(perk) then
		if not cycle(set.boons) then
			addStep(set.boons, perk)
		end
		return true
	elseif form and PerkRules.fitsForm(perk, form) then
		local specs = set.specs[form] or {}
		set.specs[form] = specs
		if cycle(specs) then
			return true
		end
		if PerkRules.slotsUsed(specs) >= Config.THREAD_SLOTS then
			removeAll(specs, specs[1])
		end
		addStep(specs, perk)
		return true
	elseif form == nil and PerkRules.fitsWeapon(perk, weapon) then
		if cycle(set.threads) then
			return true
		end
		if weaponCount(set, weapon) >= Config.THREAD_SLOTS then
			for _, owned in set.threads do
				if PerkRules.fitsWeapon(owned, weapon) then
					removeAll(set.threads, owned)
					break
				end
			end
		end
		addStep(set.threads, perk)
		return true
	end
	return false
end

-- "Sharpened" or "Sharpened@SpringPad".
function PerkRules.encodeCard(card: PerkCard): string
	return if card.form then `{card.perk}@{card.form}` else card.perk
end

-- The card `text` names, or nil unless it is a known perk (with a known trap form only for a thread that goes on one).
function PerkRules.decodeCard(text: string): PerkCard?
	local perk, form = string.match(text, "^([%w]+)@([%w]+)$")
	perk = perk or string.match(text, "^[%w]+$")
	local stats = perk and Config.PERKS[perk]
	if not perk or not stats then
		return nil
	elseif form then
		return if Config.DEFENSES[form] and onTrap(stats) then { perk = perk, form = form } else nil
	end
	local plain = stats.kind == "Dare" or stats.applies == "You" or onWeapon(stats)
	return if plain then { perk = perk } else nil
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

-- The backs of `count` cards from an attribute, by card (nil where a card has no Dare on its back).
function PerkRules.decodeBacks(value: unknown, count: number): { [number]: PerkCard }
	local parts = if typeof(value) == "string" then string.split(value, ",") else {}
	local backs: { [number]: PerkCard } = {}
	for index = 1, count do
		local card = parts[index] and PerkRules.decodeCard(parts[index])
		if card and Config.PERKS[card.perk].kind == "Dare" then
			backs[index] = card
		end
	end
	return backs
end

-- Backs for an attribute (a blank where a card has none, so places line up).
function PerkRules.encodeBacks(backs: { PerkCard }, count: number): string
	local parts = {}
	for index = 1, count do
		parts[index] = if backs[index] then PerkRules.encodeCard(backs[index]) else ""
	end
	return table.concat(parts, ",")
end

-- Every perk in `set` as cards, each once with the `step` it holds: threads first, then trap threads by form, then
-- the player's own Commons.
function PerkRules.cardsOf(set: PerkSet): { PerkCard }
	local cards = {}
	for _, entry in PerkRules.collapse(set.threads) do
		table.insert(cards, { perk = entry.perk, step = entry.step })
	end
	local forms = {}
	for form in set.specs do
		table.insert(forms, form)
	end
	table.sort(forms)
	for _, form in forms do
		for _, entry in PerkRules.collapse(set.specs[form]) do
			table.insert(cards, { perk = entry.perk, form = form, step = entry.step })
		end
	end
	for _, entry in PerkRules.collapse(set.boons) do
		table.insert(cards, { perk = entry.perk, step = entry.step })
	end
	return cards
end

-- A thread held at step N is in the text N times (`decodeSet` takes each).
function PerkRules.encodeSet(set: PerkSet): string
	local cards = {}
	for _, card in PerkRules.cardsOf(set) do
		for _ = 1, card.step or 1 do
			table.insert(cards, { perk = card.perk, form = card.form })
		end
	end
	return PerkRules.encodeCards(cards)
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

-- The threads in `set` that work on `weapon` (the rest stay dormant), at most Config.THREAD_SLOTS of them, each at
-- its step (`stepped`).
function PerkRules.activeThreads(set: PerkSet, weapon: Types.WeaponId): { PerkStats }
	local active = {}
	for _, entry in PerkRules.collapse(set.threads) do
		if PerkRules.fitsWeapon(entry.perk, weapon) and #active < Config.THREAD_SLOTS then
			table.insert(active, PerkRules.stepped(entry.perk, entry.step))
		end
	end
	return active
end

-- An attack's numbers after `threads`: damage, interval (by `interval` and `cooldown`) and range multiplied, Arc weapons (`arc` > 0) wider,
-- knockback multiplied then raised, lift raised. Strike times stay. While `moving` (Finisher's Momentum is on),
-- its thread shortens the interval too.
function PerkRules.weaponLink(link: Types.WeaponLink, threads: { PerkStats }, moving: boolean?): Types.WeaponLink
	local result = table.clone(link)
	for _, thread in threads do
		result.damage *= thread.damage or 1
		result.interval *= (thread.interval or 1) * (thread.cooldown or 1)
		result.range *= thread.reach or 1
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

-- The element thread's element, added to an attack's last strike, if any.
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

local function bonusApplies(bonus: Types.PerkBonus, target: HitTarget): boolean
	if bonus.against == "LowHp" then
		return target.hpShare <= (bonus.threshold or 0)
	elseif bonus.against == "Knocked" then
		return target.knocked
	elseif bonus.against == "Large" then
		return target.large
	end
	for _, status in bonus.statuses or {} :: { Types.StatusId } do
		if target.has(status) then
			return true
		end
	end
	return false
end

-- The damage multiplier `bonuses` give a hit on `target` (a trap's `bonuses`; `hitBonus` for a weapon's).
function PerkRules.bonusFor(bonuses: { Types.PerkBonus }?, target: HitTarget): number
	local multiplier = 1
	for _, bonus in bonuses or {} :: { Types.PerkBonus } do
		multiplier *= if bonusApplies(bonus, target) then bonus.value else bonus.otherwise or 1
	end
	return multiplier
end

-- The damage multiplier `threads` give a hit on `target`.
function PerkRules.hitBonus(threads: { PerkStats }, target: HitTarget): number
	local bonuses = {}
	for _, thread in threads do
		if thread.bonus then
			table.insert(bonuses, thread.bonus)
		end
	end
	return PerkRules.bonusFor(bonuses, target)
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

-- Every hit blast `threads` have.
function PerkRules.blasts(threads: { PerkStats }): { Types.PerkBlast }
	local list = {}
	for _, thread in threads do
		if thread.blast then
			table.insert(list, thread.blast)
		end
	end
	return list
end

-- The first kill blast in `threads`, if any.
function PerkRules.killBlast(threads: { PerkStats }): Types.PerkBlast?
	for _, thread in threads do
		if thread.killBlast then
			return thread.killBlast
		end
	end
	return nil
end

-- The first echo in `threads`, if any.
function PerkRules.echo(threads: { PerkStats }): Types.PerkEcho?
	for _, thread in threads do
		if thread.echo then
			return thread.echo
		end
	end
	return nil
end

-- The damage multiplier of attack number `count` (from 1) under `threads`' every-nth bonuses.
function PerkRules.nthDamage(threads: { PerkStats }, count: number): number
	local multiplier = 1
	for _, thread in threads do
		local nth = thread.everyNth
		if nth and count % nth.count == 0 then
			multiplier *= nth.damage
		end
	end
	return multiplier
end

-- The first Shrapnel in `threads`, if any.
function PerkRules.shrapnel(threads: { PerkStats }): Types.PerkShrapnel?
	for _, thread in threads do
		if thread.shrapnel then
			return thread.shrapnel
		end
	end
	return nil
end

-- The first Full Swing in `threads`, if any.
function PerkRules.fullSwing(threads: { PerkStats }): Types.PerkWave?
	for _, thread in threads do
		if thread.fullSwing then
			return thread.fullSwing
		end
	end
	return nil
end

-- The first Bowling Blow in `threads`, if any.
function PerkRules.bowl(threads: { PerkStats }): Types.PerkBowl?
	for _, thread in threads do
		if thread.bowl then
			return thread.bowl
		end
	end
	return nil
end

-- The damage multiplier `threads` give the next hit after an enemy hurt the player (Riposte); 1 when none.
function PerkRules.riposte(threads: { PerkStats }): number
	local multiplier = 1
	for _, thread in threads do
		multiplier = math.max(multiplier, thread.riposte or 1)
	end
	return multiplier
end

-- Every surface trail `threads` have.
function PerkRules.trails(threads: { PerkStats }): { Types.PerkTrail }
	local list = {}
	for _, thread in threads do
		if thread.trail then
			table.insert(list, thread.trail)
		end
	end
	return list
end

-- The HP `threads` heal the player per kill.
-- Share of each hit's damage the player heals (Bloodthirst).
function PerkRules.lifesteal(threads: { PerkStats }): number
	local share = 0
	for _, thread in threads do
		share += thread.lifesteal or 0
	end
	return share
end

function PerkRules.killHeal(threads: { PerkStats }): number
	local heal = 0
	for _, thread in threads do
		heal += thread.killHeal or 0
	end
	return heal
end

-- A trap's stats after its threads `specs`: damage, cooldown, reach and HP multiplied, knockback and lift
-- multiplied, its status replaced or added to, stacks, surface, chains, shots and the thread behaviours (Types.PerkStats
-- says each) added, each thread at its step (`collapse`, `stepped`). A copy.
function PerkRules.specialize(stats: Types.DefenseStats, specs: { Types.PerkId }): Types.DefenseStats
	if #specs == 0 then
		return stats
	end
	local result = table.clone(stats)
	for _, entry in PerkRules.collapse(specs) do
		if not Config.PERKS[entry.perk] then
			continue
		end
		local spec = PerkRules.stepped(entry.perk, entry.step)
		result.damage *= spec.damage or 1
		if result.boltDamage then
			result.boltDamage *= (spec.damage or 1) * (spec.boltDamage or 1)
		end
		result.cooldown *= spec.cooldown or 1
		result.knockback *= spec.knockback or 1
		result.lift *= spec.knockback or 1
		result.reach *= spec.reach or 1
		if result.hp and spec.hp then
			result.hp = math.max(1, math.floor(result.hp * spec.hp + 0.5))
		end
		result.status = spec.status or result.status
		if spec.status then
			result.statusCycle = nil
		end
		result.extraStatus = spec.extraStatus or result.extraStatus
		if spec.stacks then
			result.stacks = (result.stacks or 0) + spec.stacks
		end
		if spec.pierce then
			result.pierce = (result.pierce or 0) + spec.pierce
		end
		if result.bounces and spec.bounces then
			result.bounces = math.max(0, result.bounces + spec.bounces)
		end
		if spec.magnet then
			result.magnet = (result.magnet or 0) + spec.magnet
		end
		if spec.split then
			result.split = (result.split or 0) + spec.split
		end
		if spec.ballHop and result.ballHop then
			result.ballHop *= spec.ballHop
		end
		if spec.hopLength and result.hopLength then
			result.hopLength *= spec.hopLength
		end
		if spec.leaves then
			result.leaves = spec.leaves
			result.leavesRadius = math.max(result.leavesRadius or 0, spec.leavesRadius or 4)
		elseif result.leavesRadius and spec.leavesRadius then
			result.leavesRadius = math.max(0, result.leavesRadius + spec.leavesRadius)
		end
		if spec.chain then
			result.chain = math.max(0, (result.chain or 0) + spec.chain)
		end
		if spec.chainAny then
			result.chainNeeds = nil
		end
		if spec.element then
			result.element = spec.element
		end
		if spec.volley then
			result.volley = (result.volley or 1) + spec.volley
		end
		if spec.splash then
			result.splash = (result.splash or 0) + spec.splash
		end
		if result.targets and spec.targets then
			result.targets += spec.targets
		end
		if spec.returns then
			result.returns = true
		end
		if result.boltEvery and spec.boltEvery then
			result.boltEvery = math.max(1, result.boltEvery + spec.boltEvery)
		end
		if spec.fullSmall then
			result.smallDamage = nil
		end
		if spec.grabsFlyers then
			result.skipsFlyers = nil
		end
		if spec.dragsLarge then
			result.dragsLarge = true
		end
		if spec.wildfire then
			result.wildfire = math.max(result.wildfire or 0, spec.wildfire)
		end
		result.wallSlam = spec.wallSlam or result.wallSlam
		result.crash = spec.crash or result.crash
		result.pin = spec.pin or result.pin
		result.snapback = spec.snapback or result.snapback
		result.hover = spec.hover or result.hover
		result.hotFeet = spec.hotFeet or result.hotFeet
		result.shardBurst = spec.shardBurst or result.shardBurst
		if spec.rootsLarge then
			result.rootsLarge = true
		end
		if spec.bonus then
			local bonuses = table.clone(result.bonuses or {})
			table.insert(bonuses, spec.bonus)
			result.bonuses = bonuses
		end
		result.killBlast = spec.killBlast or result.killBlast
		if result.heal and spec.heal then
			result.heal *= spec.heal
		end
		if result.bounties and spec.bounties then
			result.bounties += spec.bounties
		end
		if result.bountyCoins and spec.bountyCoins then
			result.bountyCoins *= spec.bountyCoins
		end
		if spec.resistBuff then
			result.resistBuff = (result.resistBuff or 0) + spec.resistBuff
		end
		if result.cooldownCut and spec.cooldownCut then
			result.cooldownCut += spec.cooldownCut
		end
		result.damageBuff = spec.damageBuff or result.damageBuff
		result.crystalPower = spec.crystalPower or result.crystalPower
		if result.gnomeLife and spec.gnomeLife then
			result.gnomeLife += spec.gnomeLife
		end
		result.gnomeArmor = spec.gnomeArmor or result.gnomeArmor
		result.gnomeExtra = (result.gnomeExtra or 0) + (spec.gnomeExtra or 0)
		result.gnomeAura = spec.gnomeAura or result.gnomeAura
		result.gnomeStatus = spec.gnomeStatus or result.gnomeStatus
		result.gnomeBlast = spec.gnomeBlast or result.gnomeBlast
		result.gnomeCharm = spec.gnomeCharm or result.gnomeCharm
		result.gnomeScatter = spec.gnomeScatter or result.gnomeScatter
		result.gnomeCrit = spec.gnomeCrit or result.gnomeCrit
		if spec.decoyPulse then
			local pulses = table.clone(result.decoyPulses or {})
			table.insert(pulses, spec.decoyPulse)
			result.decoyPulses = pulses
		end
		result.decoyBlast = spec.decoyBlast or result.decoyBlast
		if spec.headroom then
			result.headroom = (result.headroom or 0) + spec.headroom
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
		stat = "Range",
		unit = "",
		get = function(link)
			return link.range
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
-- or on its trap form at `tier` with the player's other `specs` for it already in; a stepped thread from the step
-- below `card.step` to it. Your own Commons, Dares and conditional bonuses list none (`rows` adds theirs).
function PerkRules.effects(
	card: PerkCard,
	weapon: Types.WeaponId?,
	specs: { Types.PerkId }?,
	tier: number?
): { UpgradeRules.Change }
	local step = math.clamp(card.step or 1, 1, PerkRules.maxStep(card.perk))
	local stats = PerkRules.stepped(card.perk, step)
	if card.form then
		local base = UpgradeRules.stats(card.form, tier or 0)
		if not base then
			return {}
		end
		-- Before: the other threads and this one's steps below `step`; after: one more step.
		local had = table.clone(specs or {})
		removeAll(had, card.perk)
		for _ = 1, step - 1 do
			table.insert(had, card.perk)
		end
		local with = table.clone(had)
		table.insert(with, card.perk)
		return UpgradeRules.diff(PerkRules.specialize(base, had), PerkRules.specialize(base, with))
	end
	local weaponStats = weapon and Config.WEAPONS[weapon]
	if not onWeapon(stats) or not weaponStats then
		return {}
	end
	local first = WeaponRules.link(weaponStats, 1)
	local link = if step > 1 then PerkRules.weaponLink(first, { PerkRules.stepped(card.perk, step - 1) }) else first
	local after = PerkRules.weaponLink(first, { stats })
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

-- A perk card's rows, one layout for every card (PerkMenu, PerksView): each row is icons with their amounts
-- (`parts`; text "" = the icon alone), then ▸ and the icons of when it applies (`when`) and a unit or a word or two
-- (`after`: "35%", "3s", "others", "last hit"). Gains (green) come first, then costs (red), then info (cream), then
-- what it pairs with (`pairs`: trap and weapon ids, shown as thumbnails); a Dare's costs come first. A row that needs
-- its own sentence (when, how far, to whom) gives it as `words`, which `pieces` returns as they are.
export type RowPart = { icon: Types.RowIcon?, text: string }
export type RowTone = "Gain" | "Cost" | "Info"
-- One piece of a row in words: its text, after an icon (`icon`) or a trap or weapon's thumbnail (`form`).
export type Piece = { icon: Types.RowIcon?, form: string?, text: string }
export type Row = {
	parts: { RowPart },
	when: { Types.RowIcon }?,
	after: string?,
	tone: RowTone,
	pairs: { string }?,
	words: { Piece }?,
}

local MINUS = "−"
-- At most this many thumbnails on a Pairs row.
local MAX_PAIRS = 5
-- A trap launching at least this high pairs with Pinball.
local PAIR_LIFT = 15
-- A momentum radius at least this big counts kills anywhere (Killing Spree).
local MOMENTUM_ANYWHERE = 1000

-- A multiplier as a change: 0.85 = "−15%", 1.4 = "+40%".
local function percent(multiplier: number): string
	local change = math.floor((multiplier - 1) * 100 + 0.5)
	return if change < 0 then `{MINUS}{-change}%` else `+{change}%`
end

-- A share as a percentage: 0.35 = "35%".
local function share(value: number): string
	return `{math.floor(value * 100 + 0.5)}%`
end

-- An amount added, signed, with `unit` after it: "+4 studs", "−1".
local function plus(amount: number, unit: string?): string
	return `{if amount < 0 then MINUS else "+"}{UpgradeRules.short(math.abs(amount))}{unit or ""}`
end

local function seconds(value: number): string
	return `{UpgradeRules.short(value)}s`
end

-- "4 studs", "1 stud".
local function plural(value: number, unit: string): string
	return `{UpgradeRules.short(value)} {unit}{if value == 1 then "" else "s"}`
end

local function row(icon: Types.RowIcon, text: string, tone: RowTone, when: { Types.RowIcon }?, after: string?): Row
	return { parts = { { icon = icon, text = text } }, when = when, after = after, tone = tone }
end

-- A row with its own sentence: `words` as pieces (each { icon?, text }).
local function worded(tone: RowTone, words: { Piece }): Row
	return { parts = { { icon = words[1].icon, text = "" } }, tone = tone, words = words }
end

local function wordPiece(icon: Types.RowIcon?, text: string): Piece
	return { icon = icon, text = text }
end

-- A perk's plain multipliers and additions as percentages and amounts, for when there's no weapon or trap to show
-- them on.
local function plainRows(stats: PerkStats): { Row }
	local rows: { Row } = {}
	local function multiplied(icon: Types.StatId, multiplier: number?, shorter: boolean?)
		if multiplier and multiplier ~= 1 then
			local good = if shorter then multiplier < 1 else multiplier > 1
			table.insert(rows, row(icon, percent(multiplier), if good then "Gain" else "Cost"))
		end
	end
	local function added(icon: Types.StatId, amount: number?, unit: string?)
		if amount and amount ~= 0 then
			table.insert(rows, row(icon, plus(amount, unit), if amount > 0 then "Gain" else "Cost"))
		end
	end
	multiplied("Damage", stats.damage)
	multiplied("Clock", stats.interval, true)
	multiplied("Clock", stats.cooldown, true)
	multiplied("Range", stats.reach)
	added("Swing", stats.arc, "°")
	multiplied("Knockback", stats.knockback)
	-- A trap thread's knockback multiplies its lift too.
	if stats.applies == "Trap" or stats.forms then
		multiplied("Launch", stats.knockback)
	end
	added("Knockback", stats.knockbackAdd)
	added("Launch", stats.lift)
	multiplied("Heart", stats.hp)
	added("Area", stats.leavesRadius, if math.abs(stats.leavesRadius or 0) == 1 then " stud" else " studs")
	added("Chain", stats.chain, " studs")
	added("Stacks", stats.stacks)
	added("Pierce", stats.pierce)
	added("Bounces", stats.bounces)
	added("Range", stats.headroom, " studs up")
	return rows
end

-- The statuses a perk adds (every strike or hit, or an element thread's last hit) and what they lead to: a status that
-- becomes another at full stacks (Chilled to Frozen) and the combos its element sets off.
local function statusRows(stats: PerkStats): { Row }
	local rows: { Row } = {}
	for _, status in { stats.status, stats.extraStatus } :: { Types.StatusId? } do
		if status then
			table.insert(rows, row(status, "", "Gain"))
		end
	end
	if stats.pin then
		table.insert(rows, row("Rooted", "", "Gain", nil, seconds(stats.pin)))
	end
	if stats.rootsLarge then
		table.insert(rows, row("Rooted", "", "Gain", nil, "big enemies too"))
	end
	if stats.crash then
		table.insert(rows, row("Staggered", "", "Gain", nil, "where it lands"))
	end
	if stats.bowl then
		table.insert(rows, row("Staggered", "", "Gain", nil, "behind the target"))
	end
	if stats.shardBurst then
		table.insert(
			rows,
			worded("Gain", {
				wordPiece(nil, "When one turns"),
				wordPiece("Frozen", "Frozen,"),
				wordPiece("Chilled", `Chilled +{stats.shardBurst.stacks}`),
				wordPiece(nil, `to enemies within {plural(stats.shardBurst.radius, "stud")}`),
			})
		)
	end
	local element = stats.element
	local status = if element then Config.ELEMENT_STATUS[element :: Types.Element] else nil
	if element and status then
		table.insert(rows, row(status, "", "Gain", nil, "final strike"))
		local statusStats = Config.STATUSES[status]
		if statusStats.becomes then
			table.insert(rows, row(statusStats.becomes, "", "Info", { status }, `×{statusStats.stacks}`))
		end
		-- What its hit sets off on an enemy that already has a status.
		for _, combo in Config.STATUS_COMBOS do
			if combo.element == element and combo.apply then
				table.insert(
					rows,
					worded("Info", {
						wordPiece(nil, "Hit on"),
						wordPiece(combo.status, IconInfo.word(combo.status)),
						wordPiece(nil, "adds"),
						wordPiece(combo.apply, IconInfo.word(combo.apply)),
					})
				)
			end
		end
	end
	return rows
end

-- What a Dare's `coins` a kill pay on a stage whose kills pay `killPay` times theirs (user 2026-11-13: a hard stage's
-- own Dares make most kills armored or Elite, so a picked Dare paid twice as much there as on stage 1).
function PerkRules.dareCoins(coins: number, killPay: number?): number
	return math.round(coins * (killPay or 1))
end

-- What a perk does only sometimes (bonuses, crits, hunters, arcs, marks), your own Commons' buff and coins and a Dare's
-- cost and pay (its kill coins times `killPay`, `dareCoins`).
local function conditionalRows(stats: PerkStats, killPay: number?): { Row }
	local rows: { Row } = {}
	local function add(icon: Types.RowIcon, text: string, tone: RowTone, when: { Types.RowIcon }?, after: string?)
		table.insert(rows, row(icon, text, tone, when, after))
	end
	local bonus = stats.bonus
	if bonus then
		if bonus.against == "LowHp" then
			add("Damage", percent(bonus.value), "Gain", { "LowHp" }, `under {share(bonus.threshold or 0)}`)
		else
			local when: { Types.RowIcon } = if bonus.against == "Large"
				then { "Big" }
				elseif bonus.against == "Knocked" then { "Airborne" }
				else table.clone(bonus.statuses or {})
			add("Damage", percent(bonus.value), "Gain", when)
		end
		if bonus.otherwise and bonus.otherwise ~= 1 then
			add("Damage", percent(bonus.otherwise), "Cost", nil, "others")
		end
	end
	local function sentence(tone: RowTone, words: { Piece })
		table.insert(rows, worded(tone, words))
	end
	local crit = stats.crit
	if crit then
		if crit.damage > 0 then
			add("Damage", `×{UpgradeRules.short(crit.damage)}`, "Gain", { "Crit" })
		end
		if crit.chance > 0 then
			sentence("Gain", { wordPiece("Crit", `Crit chance +{share(crit.chance)}`) })
		end
		if crit.otherwise ~= 1 then
			add("Damage", percent(crit.otherwise), "Cost", nil, "others")
		end
	end
	if stats.lifesteal and stats.lifesteal > 0 then
		sentence(
			"Gain",
			{ wordPiece("Heart", `Heal {share(stats.lifesteal)}`), wordPiece(nil, "of the damage you deal") }
		)
	end
	if stats.pierceFalloff and stats.pierceFalloff ~= 1 then
		add("Damage", percent(stats.pierceFalloff), "Cost", { "Pierce" })
	end
	local arcs = stats.arcs
	if arcs then
		-- "Jumps to the nearest enemy within 10 studs for 60% damage"; Livewire: "From a Wet enemy, jumps to …, once
		-- every 1s".
		local count = arcs.count or 1
		local words: { Piece } = {}
		if arcs.needs then
			table.insert(words, wordPiece(nil, "From a"))
			table.insert(words, wordPiece(arcs.needs, `{IconInfo.word(arcs.needs)} enemy,`))
		end
		local verb = if arcs.needs then "jumps" else "Jumps"
		local whom = if count > 1 then `{count} other enemies` else "the nearest enemy"
		local comma = if arcs.cooldown > 0 then "," else ""
		table.insert(words, wordPiece("Chain", `{verb} to {whom} within {plural(arcs.radius, "stud")}`))
		table.insert(
			words,
			wordPiece("Damage", `for {share(arcs.share)} damage{if count > 1 then " each" else ""}{comma}`)
		)
		if arcs.cooldown > 0 then
			table.insert(words, wordPiece("Clock", `once every {seconds(arcs.cooldown)}`))
		end
		sentence("Gain", words)
	end
	if stats.magnet then
		add("Knockback", "", "Gain", { "Bounces" }, "pulls enemies in")
	end
	if stats.split then
		add("Damage", share(Config.RICOCHET.splitDamage), "Gain", { "Bounces" }, `{stats.split} fragments`)
	end
	if stats.ballHop then
		add("Launch", percent(stats.ballHop), "Info", { "Bounces" }, "hop height")
	end
	if stats.hopLength then
		add("Range", percent(stats.hopLength), "Info", { "Bounces" }, "hop length")
	end
	local spellbreak = stats.spellbreak
	if spellbreak then
		sentence("Gain", {
			wordPiece("Stop", "Stops"),
			wordPiece("Caster", "Caster spells"),
			wordPiece(nil, "and"),
			wordPiece("Ranged", "Ranged shots"),
			wordPiece(nil, "as they wind up,"),
			wordPiece("Clock", `once every {seconds(spellbreak.cooldown)}`),
		})
	end
	local killbox = stats.killbox
	if killbox then
		sentence(
			"Gain",
			{ wordPiece(nil, "Adds"), wordPiece("Marked", "Marked"), wordPiece(nil, `({seconds(killbox.seconds)})`) }
		)
		sentence("Gain", {
			wordPiece("Damage", `Damage {percent(killbox.bonus)}`),
			wordPiece(nil, "on the next"),
			wordPiece("Trap", "trap"),
			wordPiece(nil, "hit on a"),
			wordPiece("Marked", "Marked"),
			wordPiece(nil, "enemy"),
		})
	end
	local momentum = stats.momentum
	if momentum then
		-- A radius past any map (Killing Spree) counts kills anywhere.
		local words = {
			wordPiece("Clock", `Cooldown {percent(momentum.interval)}`),
			wordPiece(nil, `for {seconds(momentum.seconds)} after a`),
			wordPiece("Skull", "kill"),
		}
		if momentum.radius < MOMENTUM_ANYWHERE then
			table.insert(words, wordPiece(nil, `within {plural(momentum.radius, "stud")} of your`))
			table.insert(words, wordPiece("Trap", "trap"))
		end
		sentence("Gain", words)
	end
	local prey = stats.prey
	if prey then
		local tags: { Types.RowIcon } = {}
		for _, tag in prey.tags do
			table.insert(tags, tag)
		end
		add("Damage", percent(prey.damage), "Gain", tags)
		add("AimFirst", "", "Gain", tags)
	end
	local buff = stats.buff
	if buff and buff.kind == "Speed" then
		add("Speed", percent(buff.value), "Gain")
	elseif buff and buff.kind == "Resistance" then
		add("Shield", `+{share(buff.value)}`, "Gain")
	elseif buff and buff.kind == "Damage" then
		add("Damage", percent(buff.value), "Gain")
	elseif buff and buff.kind == "Regen" then
		add("Heart", `+{UpgradeRules.short(buff.value)}/s`, "Gain")
	end
	if stats.applies == "You" and stats.coins then
		add("Coin", plus(stats.coins), "Gain")
	elseif stats.kind == "Dare" then
		-- What the enemies get, a Skull before each.
		local function enemies(icon: Types.RowIcon?, text: string)
			local parts: { RowPart } = { { icon = "Skull", text = if icon then "" else text } }
			if icon then
				table.insert(parts, { icon = icon, text = text })
			end
			table.insert(rows, { parts = parts, tone = "Cost" })
		end
		if stats.armor then
			enemies("Armor", share(stats.armorChance or 0))
		end
		if stats.auras then
			enemies("Aura", share(stats.auraChance or 0))
		end
		if stats.eliteChance then
			enemies("Elite", share(stats.eliteChance))
		end
		if stats.extraChance then
			enemies(nil, `+{share(stats.extraChance)}`)
		end
		if stats.brings then
			enemies(stats.brings.icon, `+{share(stats.brings.chance)}`)
		end
		if stats.speed then
			enemies("Speed", percent(stats.speed))
		end
		if stats.hp then
			enemies("Heart", percent(stats.hp))
		end
		-- The pay per kill: coins and score on one row.
		local pay: { RowPart } = {}
		local coins = PerkRules.dareCoins(stats.coins or 0, killPay)
		if coins > 0 then
			table.insert(pay, { icon = "Coin", text = plus(coins) })
		end
		if stats.score then
			table.insert(pay, { icon = "Trophy", text = plus(stats.score) })
		end
		if #pay > 0 then
			local each: Types.RowIcon = if stats.armor
				then "Armor"
				elseif stats.auras then "Aura"
				elseif stats.eliteChance then "Elite"
				elseif stats.brings then stats.brings.icon
				else "Skull"
			table.insert(rows, { parts = pay, when = { each }, tone = "Gain" })
		end
		if stats.waveCoins then
			add("Coin", plus(stats.waveCoins), "Gain", { "Wave" })
		end
	end
	return rows
end

-- The statuses trap form, weapon or thread `stats` gives: its own, its extra one, its element's, (weapons) its
-- strikes', the surface it leaves and (a Gnome Hut) every contract's, or only those of `contracts` when given. A
-- thread's bonus lists what it needs, not gives.
local function givesStatuses(stats: any, contracts: { Types.ContractId }?): { [Types.StatusId]: true }
	local found: { [Types.StatusId]: true } = {}
	local function walk(value: any)
		if typeof(value) ~= "table" then
			return
		end
		for key, inner in value do
			if (key == "status" or key == "extraStatus") and typeof(inner) == "string" then
				found[inner] = true
			elseif (key == "statusCycle" or key == "statuses") and typeof(inner) == "table" then
				for _, status in inner do
					found[status] = true
				end
			elseif key == "element" and Config.ELEMENT_STATUS[inner] then
				found[Config.ELEMENT_STATUS[inner]] = true
			elseif key == "pin" or key == "rootsLarge" then
				found.Rooted = true
			elseif key == "crash" or key == "bowl" then
				found.Staggered = true
			elseif key == "shardBurst" then
				found.Chilled = true
			elseif key == "hotFeet" then
				walk(Config.SURFACES.Lava)
			elseif key == "leaves" and Config.SURFACES[inner] then
				walk(Config.SURFACES[inner])
			elseif key == "contracts" and inner == true then
				for id, contract in Config.CONTRACTS do
					if not contracts or table.find(contracts, id :: Types.ContractId) then
						walk(contract)
					end
				end
			elseif key ~= "bonus" then
				walk(inner)
			end
		end
	end
	walk(stats)
	return found
end

-- True when weapon, trap form or thread `stats` throws enemies: a knock, lift or pull, on itself or a chain step.
local function throws(stats: any): boolean
	if (stats.knockback or 0) ~= 0 or (stats.lift or 0) > 0 or stats.grip then
		return true
	end
	-- A weapon's chain steps; a tower's `chain` is a jump reach (a number).
	for _, step in if type(stats.chain) == "table" then stats.chain else {} do
		if typeof(step) == "table" and throws(step) then
			return true
		end
	end
	return false
end

-- The statuses a team can put on enemies (R3): what its `weapons`, placed trap `forms` and taken `perks` give
-- (givesStatuses; a Gnome Hut only what the team's Huts' `contracts` give), plus Staggered when any of them knocks (a
-- wall slam Staggers; Brawlers bonk); and whether any of them knocks.
function PerkRules.teamStatuses(
	weapons: { Types.WeaponId },
	forms: { Types.DefenseId },
	perks: { Types.PerkId },
	contracts: { Types.ContractId }
): ({ [Types.StatusId]: true }, boolean)
	local found: { [Types.StatusId]: true } = {}
	local knocker = false
	local function add(stats: any)
		if not stats then
			return
		end
		for status in givesStatuses(stats, contracts) do
			found[status] = true
		end
		if throws(stats) then
			found.Staggered = true
			knocker = true
		end
	end
	for _, weapon in weapons do
		add(Config.WEAPONS[weapon])
	end
	for _, form in forms do
		add(Config.DEFENSES[form])
	end
	for _, perk in perks do
		add(Config.PERKS[perk])
	end
	for _, contract in contracts do
		if Config.CONTRACTS[contract].bonk then
			found.Staggered = true
			knocker = true
		end
	end
	return found, knocker
end

-- The threads that only work with something nobody has yet, so they would do nothing: not dealt. A "vs status"
-- thread none of whose statuses are in the team's `sources` (teamStatuses), Livewire with no Wet source, Pinball
-- when nothing on the team `knocks`, and a contract Rare when none of the player's Huts is on its contract
-- (`contracts`).
function PerkRules.unmet(
	sources: { [Types.StatusId]: true },
	knocks: boolean,
	contracts: { Types.ContractId }
): { Types.PerkId }
	local list = {}
	for _, perk in ids do
		local stats = Config.PERKS[perk]
		local bonus, needs = stats.bonus, stats.arcs and stats.arcs.needs
		local met = true
		if bonus and bonus.statuses then
			met = false
			for _, status in bonus.statuses do
				met = met or sources[status] == true
			end
		elseif bonus and bonus.against == "Knocked" then
			met = knocks
		end
		if needs and not sources[needs] then
			met = false
		end
		if stats.contract and not table.find(contracts, stats.contract) then
			met = false
		end
		if not met then
			table.insert(list, perk)
		end
	end
	return list
end

-- The ids in `list` whose entry `keep`s, by display name.
local function sortedIds(list: { [string]: any }, keep: (any) -> boolean): { string }
	local found = {}
	for id, entry in list do
		if keep(entry) then
			table.insert(found, id)
		end
	end
	table.sort(found, function(a, b)
		return list[a].displayName < list[b].displayName
	end)
	return found
end

-- The traps and weapons a perk works best with (ones giving a status it needs, or traps that launch high), traps
-- first, at most MAX_PAIRS.
function PerkRules.pairsWith(stats: PerkStats): { string }
	local needs: { Types.StatusId } = {}
	if stats.bonus and stats.bonus.statuses then
		needs = stats.bonus.statuses
	elseif stats.arcs and stats.arcs.needs then
		needs = { stats.arcs.needs }
	end
	local launches = stats.bonus ~= nil and stats.bonus.against == "Knocked"
	if #needs == 0 and not launches then
		return {}
	end
	local function matches(form: any): boolean
		local gives = givesStatuses(form)
		for _, status in needs do
			if gives[status] then
				return true
			end
		end
		return false
	end
	local found = sortedIds(Config.DEFENSES, function(defense)
		return if launches then defense.lift >= PAIR_LIFT else matches(defense)
	end)
	if not launches then
		local weapons = sortedIds(Config.WEAPONS, matches)
		table.move(weapons, 1, #weapons, #found + 1, found)
	end
	return table.move(found, 1, math.min(#found, MAX_PAIRS), 1, {})
end

local TONE_ORDER: { [RowTone]: number } = { Gain = 1, Cost = 2, Info = 3 }

-- The numbers a thread card changes on its item, before and after, as rows (empty when it has none to show).
function PerkRules.changeRows(card: PerkCard, weapon: Types.WeaponId?, specs: { Types.PerkId }?, tier: number?): { Row }
	local rows: { Row } = {}
	for _, change in PerkRules.effects(card, weapon, specs, tier) do
		table.insert(rows, row(change.stat, UpgradeRules.value(change), "Gain", nil, change.note))
	end
	return rows
end

-- A card's rows: what it changes on `weapon` or its trap form (`effects`, before and after) when there's one to
-- show it on, else its plain changes as percentages and amounts; the statuses it adds; what it does only
-- sometimes; your own Commons' buff and coins and a Dare's cost and pay; sorted gains, costs (a Dare's first), info, then
-- Pairs. `killPay`: the stage's kill pay (MatchRules.stage), which a Dare's kill coins follow; 0 for a stage's own
-- Dare, which pays none. A stepped thread's numbers are at `card.step` (1 when nil).
function PerkRules.rows(
	card: PerkCard,
	weapon: Types.WeaponId?,
	specs: { Types.PerkId }?,
	tier: number?,
	killPay: number?
): { Row }
	local stats = PerkRules.stepped(card.perk, card.step or 1)
	local rows: { Row } = {}
	local changes = PerkRules.effects(card, weapon, specs, tier)
	if #changes > 0 then
		for _, change in changes do
			local tone: RowTone = if UpgradeRules.helps(change) then "Gain" else "Cost"
			table.insert(rows, row(change.stat, UpgradeRules.value(change), tone, nil, change.note))
		end
	elseif stats.kind ~= "Dare" and stats.applies ~= "You" then
		rows = plainRows(stats)
	end
	for _, list in { statusRows(stats), conditionalRows(stats, killPay) } do
		table.move(list, 1, #list, #rows + 1, rows)
	end
	-- Each row's place: its tone's rank, then where it was (rows keep their order within a tone).
	local place: { [Row]: number } = {}
	for index, entry in rows do
		local rank = TONE_ORDER[entry.tone]
		if stats.kind == "Dare" and entry.tone ~= "Info" then
			rank = if entry.tone == "Cost" then 1 else 2
		end
		place[entry] = rank * 1000 + index
	end
	table.sort(rows, function(a, b)
		return place[a] < place[b]
	end)
	local paired = PerkRules.pairsWith(stats)
	if #paired > 0 then
		table.insert(rows, { parts = { { icon = "Synergy", text = "" } }, tone = "Info", pairs = paired })
	end
	return rows
end

local word = IconInfo.word

-- Row `entry` in words, as pieces (PerkRows draws each named thing's icon before its word, so players learn the
-- icons over enemies): its own `words` when it has them, else its icons' names with their amounts, "when" and its
-- when icons' names, the words after in brackets; a status (or Marked) alone is "Adds Burning", or what one becomes
-- ("Chilled ×5 becomes Frozen"); pay is "per kill", "per wave" or "per Elite kill"; a Dare's enemy rows start
-- "Enemies:"; a Pairs row names the traps and weapons.
function PerkRules.pieces(entry: Row): { Piece }
	if entry.words then
		return entry.words
	end
	local pieces: { Piece } = {}
	local function add(icon: Types.RowIcon?, text: string)
		table.insert(pieces, { icon = icon, text = text })
	end
	-- `icons` named in a list, each after its icon, commas between.
	local function names(icons: { Types.RowIcon })
		for index, icon in icons do
			add(icon, word(icon) .. if index < #icons then "," else "")
		end
	end
	if entry.pairs then
		add(nil, "Pairs with")
		for index, id in entry.pairs do
			local form = (Config.DEFENSES :: any)[id] or (Config.WEAPONS :: any)[id]
			local name = if form then form.displayName else id
			table.insert(pieces, { form = id, text = name .. if index < #entry.pairs then "," else "" })
		end
		return pieces
	end
	local when: { Types.RowIcon } = entry.when or {}
	local first = entry.parts[1]
	local added = first.icon == "Marked" or (Config.STATUSES :: any)[first.icon] ~= nil
	if #entry.parts == 1 and first.icon and first.text == "" and added then
		if entry.tone == "Info" and #when > 0 then
			names(when)
			if entry.after then
				add(nil, entry.after)
			end
			add(nil, "becomes")
			add(first.icon, word(first.icon))
		else
			add(nil, "Adds")
			add(first.icon, word(first.icon))
			if entry.after then
				add(nil, `({entry.after})`)
			end
		end
		return pieces
	end
	local parts = entry.parts
	local from = 1
	if first.icon == "Skull" and first.text == "" and #parts > 1 then
		add("Skull", `{word("Skull")}:`)
		from = 2
	end
	for index = from, #parts do
		local part = parts[index]
		local name = if part.icon then word(part.icon) else nil
		local text = if name and part.text ~= "" then `{name} {part.text}` else name or part.text
		add(part.icon, text .. if index < #parts then "," else "")
	end
	local pay = first.icon == "Coin" or first.icon == "Trophy"
	if pay and when[1] == "Wave" then
		add(nil, "per")
		add("Wave", "wave")
	elseif pay and when[1] == "Skull" then
		add(nil, "per")
		add("Skull", "kill")
	elseif pay and #when > 0 then
		add(nil, "per")
		names(when)
		add(nil, "kill")
	elseif #when > 0 then
		add(nil, "when")
		names(when)
	end
	if entry.after then
		add(nil, `({entry.after})`)
	end
	return pieces
end

-- Row `entry` in words, plain (a held card's tip): its pieces' text.
function PerkRules.sentence(entry: Row): string
	local texts = {}
	for _, piece in PerkRules.pieces(entry) do
		table.insert(texts, piece.text)
	end
	return table.concat(texts, " ")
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

-- The kinds the team's `dares` bring along with one spawn (Sky Raid, Hexed): one per Dare that rolls its
-- `brings.chance`.
function PerkRules.dareBrings(dares: { Types.PerkId }, random: Random): { Types.EnemyKind }
	local kinds: { Types.EnemyKind } = {}
	for _, perk in dares do
		local brings = Config.PERKS[perk].brings
		if brings and random:NextNumber() < brings.chance then
			table.insert(kinds, brings.kind)
		end
	end
	return kinds
end

-- The coins the team's `dares` pay each player for a cleared wave.
function PerkRules.dareWaveCoins(dares: { Types.PerkId }): number
	local coins = 0
	for _, perk in dares do
		coins += Config.PERKS[perk].waveCoins or 0
	end
	return coins
end

-- The coins and score the team's `dares` pay for a kill of a `kind` enemy that spawned `armored`, `enchanted`
-- and/or `elite`, the coins by the stage's `killPay` (`dareCoins`). A Dare without `armor`, `auras`, `eliteChance`
-- or `brings` pays for every kill.
function PerkRules.dareReward(
	dares: { Types.PerkId },
	armored: boolean,
	enchanted: boolean,
	elite: boolean,
	kind: Types.EnemyKind,
	killPay: number?
): (number, number)
	local coins, score = 0, 0
	for _, perk in dares do
		local dare = Config.PERKS[perk]
		local brings = dare.brings
		local every = dare.armor == nil and dare.auras == nil and dare.eliteChance == nil and brings == nil
		if
			every
			or (dare.armor and armored)
			or (dare.auras and enchanted)
			or (dare.eliteChance and elite)
			or (brings and brings.kind == kind)
		then
			coins += PerkRules.dareCoins(dare.coins or 0, killPay)
			score += dare.score or 0
		end
	end
	return coins, score
end

return PerkRules
