--!strict
-- A trap or weapon form in words, for holding its tile (IconTips): what it is, its numbers at tier 0 (as the
-- defense card and perk rows name them: IconInfo.word), the statuses it adds and what else it does. Pure logic.
local Config = require(script.Parent.Config)
local IconInfo = require(script.Parent.IconInfo)
local Types = require(script.Parent.Types)
local UpgradeRules = require(script.Parent.UpgradeRules)
local WeaponRules = require(script.Parent.WeaponRules)

-- An icon to head it (a trap's family; nil for weapons), its name and its lines.
export type Words = { icon: string?, title: string, lines: { string } }

local short = UpgradeRules.short

local FormWords = {}

-- "Adds Burning, Bruised" for `statuses` (empty when none).
local function adds(statuses: { Types.StatusId }): string?
	if #statuses == 0 then
		return nil
	end
	local names = {}
	for _, status in statuses do
		table.insert(names, IconInfo.word(status))
	end
	return `Adds {table.concat(names, ", ")}`
end

-- `list` with `status` added once.
local function addOnce(list: { Types.StatusId }, status: Types.StatusId?)
	if status and not table.find(list, status) then
		table.insert(list, status)
	end
end

local function defenseWords(id: Types.DefenseId): Words?
	local stats = UpgradeRules.stats(id, 0)
	if not stats then
		return nil
	end
	local lines = {}
	local surfaces = {}
	for _, surface in stats.surfaces do
		table.insert(surfaces, string.lower(surface))
	end
	table.insert(lines, `{stats.family} {string.lower(stats.kind)} · {table.concat(surfaces, " or ")}`)
	if stats.setup then
		table.insert(lines, `{IconInfo.name("Setup")}: {string.lower((IconInfo.get("Setup") :: IconInfo.Info).text)}`)
	end
	if stats.crunch then
		table.insert(lines, "Enemies it pulls together bump for extra damage")
	end
	for _, entry in UpgradeRules.listed(stats) do
		local note = if entry.note then ` ({entry.note})` else ""
		table.insert(lines, `{IconInfo.word(entry.stat)} {entry.text}{note}`)
	end
	local statuses = {}
	addOnce(statuses, stats.status)
	if stats.statusCycle then
		for _, status in stats.statusCycle do
			addOnce(statuses, status)
		end
	end
	addOnce(statuses, stats.extraStatus)
	addOnce(statuses, Config.ELEMENT_STATUS[stats.element])
	local added = adds(statuses)
	if added then
		table.insert(lines, added)
	end
	if stats.largeStatuses then
		local names = {}
		for _, status in stats.largeStatuses do
			table.insert(names, IconInfo.word(status))
		end
		table.insert(lines, `Big enemies get {table.concat(names, ", ")} instead`)
	end
	if stats.targets then
		local most = if stats.targets == 1 then "1 enemy at a time" else `up to {stats.targets} enemies`
		table.insert(lines, `Hits {most}{if stats.prefersLarge then ", big ones first" else ""}`)
	end
	if stats.contact then
		table.insert(lines, "Hits each enemy on it every cooldown")
	end
	if stats.heat and stats.heatMax then
		local step = math.floor(stats.heat * 100 + 0.5)
		table.insert(lines, `Each hit in a row on an enemy deals +{step}% more, up to ×{stats.heatMax}`)
	end
	if stats.wildfire then
		table.insert(lines, `At full heat, sets enemies within {stats.wildfire} studs of its target Burning`)
	end
	if stats.leaves and stats.leavesFor then
		table.insert(lines, `Its {Config.SURFACES[stats.leaves].displayName} lasts {stats.leavesFor} s`)
	end
	if stats.statusCycle then
		table.insert(lines, "One of these per enemy hit, in turn; a Hex thread fixes it to one")
	end
	if stats.returns then
		table.insert(lines, "Hits on the way out and again on the way back")
	end
	if stats.heal then
		table.insert(lines, "Heals players near it, and damaged defenses a little; the best one counts")
	end
	if stats.speedBuff then
		table.insert(lines, "Players in its area move faster and take less damage")
		table.insert(lines, "Doesn't stack: only the best one in reach counts, so spread them out")
	end
	if stats.bounties then
		table.insert(lines, "Puts Bounties on the first enemies near it each wave; killing one pays coins, elites more")
	end
	if stats.cooldownCut then
		table.insert(lines, "Traps and towers near it recharge faster; more Crystals add less")
	end
	if stats.contracts then
		table.insert(lines, "Sends out gnomes that last a while; pick their Contract when you place it")
	end
	if stats.decoy then
		table.insert(lines, "Enemies stop to attack it and archers aim at it; bosses only stop briefly")
	end
	if stats.push == "Inward" then
		table.insert(lines, "Pulls enemies toward its middle, harder the closer they are")
	end
	if stats.grip then
		local held = if stats.dragsLarge then "bosses" else "big enemies and bosses"
		table.insert(lines, `Drags the enemy it grabs to its wall; {held} are held still for {stats.grip}s instead`)
	end
	if stats.skipsFlyers then
		table.insert(lines, "Can't grab flyers")
	end
	if stats.smallDamage then
		table.insert(lines, `Small enemies take {math.floor(stats.smallDamage * 100 + 0.5)}% damage`)
	end
	if stats.bounceFalloff then
		table.insert(lines, `Each bounce does {math.floor(stats.bounceFalloff * 100 + 0.5)}% of the last`)
	end
	if stats.piercesArmor then
		table.insert(lines, "Goes through armor")
	end
	if stats.blocks then
		table.insert(lines, if stats.smashable then "Blocks the way; enemies smash it" else "Blocks the way")
	end
	if stats.line then
		table.insert(lines, "Drag to place a line of them")
	end
	if stats.cost > 0 then
		table.insert(lines, `Costs {stats.cost} coins to place`)
	end
	return { icon = stats.family :: string, title = stats.displayName, lines = lines }
end

local function weaponWords(id: Types.WeaponId): Words
	local stats = Config.WEAPONS[id]
	local framework = WeaponRules.framework(stats)
	local link = WeaponRules.link(stats, 1)
	local lines = { `{framework.displayName} weapon` }
	local function number(stat: string, value: number?, unit: string)
		if value and value > 0 then
			table.insert(lines, `{IconInfo.word(stat)} {short(value)}{unit}`)
		end
	end
	number("Damage", link.damage, "")
	number("Clock", link.interval, "s")
	number("Range", link.range, " studs")
	if framework.hit == "Arc" then
		number("Swing", link.arc, "°")
	end
	number("Knockback", link.knockback, "")
	number("Launch", link.lift, "")
	number("Bounces", stats.bounces, "")
	if stats.bomb then
		number("Area", stats.bomb.radius, " studs")
		table.insert(lines, "Bursts where it lands, throwing every enemy away from the blast")
	end
	if stats.burst then
		number("Area", stats.burst.radius, " studs")
		table.insert(
			lines,
			`Explodes on impact: up to {stats.burst.max} more enemies take {math.round(stats.burst.share * 100)}% damage`
		)
	end
	if stats.thrust then
		table.insert(lines, "Hits every enemy in a line")
	end
	if stats.single then
		table.insert(lines, "Hits only the nearest enemy")
	end
	if stats.fan then
		table.insert(lines, `Looses a fan of {stats.fan.count} arrows`)
	end
	if stats.pierce then
		table.insert(lines, `Each shot goes through {stats.pierce} more enemies`)
	end
	if stats.debuffBonus then
		table.insert(
			lines,
			`+{math.round(stats.debuffBonus.per * 100)}% damage per status on the enemy, up to +{math.round(
				stats.debuffBonus.cap * 100
			)}%`
		)
	end
	if stats.statusBonus then
		table.insert(
			lines,
			`Direct hits on {IconInfo.word(stats.statusBonus.status)} enemies deal ×{stats.statusBonus.multiplier}`
		)
	end
	if stats.pullSlam then
		table.insert(
			lines,
			`Pulled into a wall or another enemy: a slam for {math.round(stats.pullSlam * 100)}% damage, {IconInfo.word(
				"Staggered"
			)}`
		)
	end
	if stats.knocksSmallOnly then
		table.insert(
			lines,
			if stats.knockback < 0 then "Only pulls small enemies in" else "Only pushes small enemies back"
		)
	end
	if stats.largePullReload then
		table.insert(lines, `Pulling a large enemy adds {stats.largePullReload}s to the reload`)
	end
	if #link.strikes > 1 then
		table.insert(lines, `{#link.strikes} hits each attack`)
	end
	if stats.chain then
		table.insert(lines, `Attacks in a combo of {#stats.chain}`)
		for i, step in stats.chain do
			if step.knockback and step.knockback < 0 and stats.knockback >= 0 then
				table.insert(lines, `Hit {i} of the combo pulls enemies in to your feet`)
			end
		end
	end
	if stats.streak then
		table.insert(
			lines,
			`Momentum: each hit in a row +{math.round(stats.streak.per * 100)}% damage, up to +{math.round(
				stats.streak.per * stats.streak.max * 100
			)}%; a miss starts over`
		)
	end
	local statuses = {}
	addOnce(statuses, Config.ELEMENT_STATUS[stats.element])
	local chain: { Types.WeaponChainStep } = stats.chain or {}
	for _, step in chain do
		if step.element then
			addOnce(statuses, Config.ELEMENT_STATUS[step.element])
		end
	end
	for _, strike in link.strikes do
		addOnce(statuses, strike.status)
	end
	for _, step in chain do
		local strikes: { Types.WeaponStrike } = step.strikes or {}
		for _, strike in strikes do
			addOnce(statuses, strike.status)
		end
	end
	local added = adds(statuses)
	if added then
		table.insert(lines, added)
	end
	if stats.marks then
		table.insert(lines, `Marks enemies for {short(stats.marks)}s (towers shoot them first)`)
	end
	return { title = stats.displayName, lines = lines }
end

-- A shop good in words: what it does, then how it's used.
local function goodWords(good: Types.Good): Words
	local how = if good.kind == "Patch"
		then "Used on buying"
		else "Goes in your tray: use it any time this run, also in a wave"
	return { icon = good.icon, title = good.displayName, lines = { good.text, how } }
end

-- Form `id` (a DefenseId, WeaponId or shop good) in words, or nil when it's none of them.
function FormWords.of(id: string): Words?
	if Config.GOODS[id] then
		return goodWords(Config.GOODS[id])
	elseif (Config.DEFENSES :: any)[id] then
		return defenseWords(id :: any)
	elseif (Config.WEAPONS :: any)[id] then
		return weaponWords(id :: any)
	end
	return nil
end

return FormWords
