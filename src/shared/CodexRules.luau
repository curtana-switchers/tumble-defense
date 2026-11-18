--!strict
-- Codex discovery (DESIGN: Codex): five of the Codex's tabs start as "???" and fill in by playing. Enemies are found
-- by meeting them in a run (any kind that spawns while you're there; a boss by any of its phases), statuses by
-- causing them, forms (traps and weapons) by using them (placing a trap, or any hit or status a form lands), combos
-- by making them (a surface your forms put down, a reaction or surface combo they set off), threads (user
-- 2026-11-18: every Common, Boon and Rare, not Dares or Coin Purse) by being dealt them on a perk card.
-- Each find pays its Cogs once (`cogs`), and a whole tab its title. Entries are saved by key ("Enemy:Goblin",
-- "Status:Burning", "Form:SpringPad", "Combo:Steam", "Combo:ThawBurst", "Combo:Puddle+Ice", "Thread:Sharpened") in
-- the profile's `codex`, never renamed. Pure logic, testable through MCP.
-- The server (Common.Codex) mirrors a player's finds in ATTR.Found.
local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local IconInfo = require(script.Parent.IconInfo)
local Types = require(script.Parent.Types)
local WeaponRules = require(script.Parent.WeaponRules)

export type Tab = "Enemies" | "Statuses" | "Forms" | "Combos" | "Threads"
-- A group of entries under one title, by raw id (an enemy's bestiary id, a StatusId, a form id, a combo id).
export type Group = { title: string, tab: Tab, ids: { string } }

local CodexRules = {}

CodexRules.ATTR = table.freeze({
	-- "Key,Key": the player's finds, sorted.
	Found = "CodexFound",
})

CodexRules.TABS = table.freeze({ "Enemies", "Statuses", "Forms", "Combos", "Threads" } :: { Tab })

local PREFIX: { [string]: string } =
	{ Enemies = "Enemy", Statuses = "Status", Forms = "Form", Combos = "Combo", Threads = "Thread" }

-- A Combos entry's recipe row (Icons kinds): `icon` is the entry's own, `inputs` what makes it (a reaction's status
-- and hit, a surface combo's surface and hit or surface) and `gives` the statuses a surface gives. A not yet found
-- entry still shows `inputs` and `gives`, so the tab teaches what to try.
export type Recipe = { icon: string, inputs: { string }, gives: { string } }

-- The icon standing for a hit of each element in a recipe (its status's, or Heavy's own).
local ELEMENT_ICON: { [string]: string } = {
	Water = "Wet",
	Fire = "Burning",
	Ice = "Chilled",
	Shock = "Shocked",
	Goo = "Tarred",
	Rust = "Rusted",
	Heavy = "Heavy",
}

-- Surfaces in the Codex's order, and each one's line (what leaves it and what it does).
local SURFACE_ORDER = { "Puddle", "Lava", "Goo", "IcePatch", "ChargedPuddle", "Steam" }
CodexRules.SURFACES = table.freeze({
	Puddle = "Left by Rain Cloud. Soaks enemies standing in it",
	Lava = "Left by Lava Cauldron. Burns enemies standing in it",
	Goo = "Left by Tar Pit. Tars enemies standing in it",
	IcePatch = "Ice on a Puddle. Chills enemies; knocks send them further",
	ChargedPuddle = "Shock on a Puddle. Shocks enemies standing in it",
	Steam = "Lava and a Puddle meet. Scalds and soaks enemies in it",
} :: { [string]: string })

-- Each reaction's line, by its id (CodexRules.reactionId).
CodexRules.REACTIONS = table.freeze({
	Electrocuted = "Stuns it, and spreads to wet enemies near it",
	FlashFreeze = "Ice on the soaked freezes it solid",
	Shatter = "A heavy hit breaks the ice: big damage, knocks off armor",
	ThawBurst = "Fire melts the ice: big damage, and leaves it Wet",
	FrostCrack = "Shock cracks the ice: big damage, ends Frozen",
	SteamBurst = "Fire on the soaked: steam that Scalds",
	TarBlaze = "Fire on the tarred: the tar goes up, full Burning",
} :: { [string]: string })

-- Each surface combo's line, by its id (CodexRules.surfaceComboId).
CodexRules.SURFACE_COMBOS = table.freeze({
	["Puddle+Ice"] = "Ice hits freeze a Puddle into an Ice Patch",
	["Puddle+Shock"] = "Shock hits charge a Puddle",
	["Puddle+Lava"] = "Lava on a Puddle boils it to Steam",
	["Lava+Puddle"] = "A Puddle on Lava turns it to Steam",
	["IcePatch+Fire"] = "Fire hits melt an Ice Patch back to a Puddle",
	["IcePatch+Lava"] = "Lava on an Ice Patch melts it to a Puddle",
} :: { [string]: string })

-- A status combo's (Config.STATUS_COMBOS) id: its name without spaces ("ThawBurst").
function CodexRules.reactionId(combo: Types.StatusCombo): string
	return (string.gsub(combo.displayName, " ", ""))
end

-- A surface combo's (Config.SURFACE_COMBOS) id: its surface and what hit or covered it ("Puddle+Ice").
function CodexRules.surfaceComboId(combo: Types.SurfaceCombo): string
	return `{combo.surface}+{combo.element or combo.placed}`
end

-- Combos entries by id: their name and recipe.
local combos: { [string]: { name: string, recipe: Recipe } } = {}
local REACTION_ORDER: { string }, SURFACE_COMBO_ORDER: { string } = {}, {}
for _, kind in SURFACE_ORDER do
	local stats = Config.SURFACES[kind]
	assert(stats and CodexRules.SURFACES[kind], `Codex surface {kind} unknown`)
	combos[kind] = {
		name = stats.displayName,
		recipe = { icon = kind, inputs = {}, gives = table.clone(stats.statuses) :: { string } },
	}
end
for _, combo in Config.STATUS_COMBOS do
	local id = CodexRules.reactionId(combo)
	assert(CodexRules.REACTIONS[id] and ELEMENT_ICON[combo.element], `Codex reaction {id} unknown`)
	combos[id] = {
		name = combo.displayName,
		recipe = { icon = id, inputs = { combo.status, ELEMENT_ICON[combo.element] }, gives = {} },
	}
	table.insert(REACTION_ORDER, id)
end
for _, combo in Config.SURFACE_COMBOS do
	local id = CodexRules.surfaceComboId(combo)
	local hit = if combo.element then ELEMENT_ICON[combo.element] else combo.placed
	assert(CodexRules.SURFACE_COMBOS[id] and combo.displayName and hit, `Codex surface combo {id} unknown`)
	combos[id] = {
		name = combo.displayName :: string,
		recipe = { icon = combo.becomes, inputs = { combo.surface, hit :: string }, gives = {} },
	}
	table.insert(SURFACE_COMBO_ORDER, id)
end

-- Bestiary entries: an ordinary enemy by its kind, a boss by its Config.BOSSES id (any phase finds it). Their
-- names and lines.
CodexRules.ENEMIES = table.freeze({
	Goblin = { name = "Goblin", text = "Small and quick, in swarms. Easy to knock into pits" },
	Orc = { name = "Orc", text = "Slower and sturdier, and hits defenses harder" },
	Ogre = { name = "Ogre", text = "Big and tough, barely knocked. Dazes defenses it hits" },
	GoblinArcher = { name = "Goblin Archer", text = "Shoots players and defenses from afar" },
	GliderGoblin = { name = "Glider Goblin", text = "Flies over Barricades and floor traps. Hit it to ground it" },
	OrcShaman = { name = "Orc Shaman", text = "Casts hexes, wards and curses. Ignores Decoys" },
	SiegeTroll = { name = "Siege Troll", text = "Boss. Slams the ground, rolls logs and throws boulders" },
	GoblinWarchief = { name = "Goblin Warchief", text = "Boss. Charges in on a war boar, then fights on foot" },
	OgreSiegeEngine = { name = "Ogre Siege Engine", text = "Boss. A ram with a mortar on top, pushed by Ogres" },
} :: { [string]: { name: string, text: string } })

-- Each bestiary entry's enemy kind for its picture.
CodexRules.ENEMY_KINDS = table.freeze({
	Goblin = "Goblin",
	Orc = "Orc",
	Ogre = "Ogre",
	GoblinArcher = "GoblinArcher",
	GliderGoblin = "GliderGoblin",
	OrcShaman = "OrcShaman",
	SiegeTroll = "SiegeTroll",
	GoblinWarchief = "WarBoar",
	OgreSiegeEngine = "SiegeEngine",
} :: { [string]: string })

local ENEMY_ORDER = {
	"Goblin",
	"Orc",
	"Ogre",
	"GoblinArcher",
	"GliderGoblin",
	"OrcShaman",
	"SiegeTroll",
	"GoblinWarchief",
	"OgreSiegeEngine",
}

local STATUS_GROUPS = {
	{ title = "HELD", ids = { "Frozen", "Electrocuted", "Shocked", "Rooted", "Staggered" } },
	{ title = "HURT OVER TIME", ids = { "Burning", "Bruised", "Scalded" } },
	{ title = "SLOWED", ids = { "Chilled", "Slowed", "Tarred" } },
	{ title = "WEAKENED", ids = { "Rusted", "Exposed", "Weakened", "Hushed", "Wet", "Slippery" } },
}

-- Trap families in the Codex's order.
local FAMILIES =
	{ "Kinetic", "Elemental", "Rune", "Sentry", "Ricochet", "Mechanical", "Barricade", "Support", "Summoning" }

local groups: { Group } = {}
table.insert(groups, { title = "BESTIARY", tab = "Enemies", ids = ENEMY_ORDER })
for _, group in STATUS_GROUPS do
	table.insert(groups, { title = group.title, tab = "Statuses", ids = group.ids })
end
table.insert(groups, { title = "WEAPONS", tab = "Forms", ids = table.clone(WeaponRules.IDS) :: { string } })
for _, family in FAMILIES do
	local ids = {}
	for _, id in BuildRules.IDS do
		if Config.DEFENSES[id].family == family then
			table.insert(ids, id)
		end
	end
	if #ids > 0 then
		table.insert(groups, { title = `{string.upper(IconInfo.name(family))} TRAPS`, tab = "Forms", ids = ids })
	end
end
table.insert(groups, { title = "SURFACES", tab = "Combos", ids = SURFACE_ORDER })
table.insert(groups, { title = "REACTIONS", tab = "Combos", ids = REACTION_ORDER })
table.insert(groups, { title = "SURFACE COMBOS", tab = "Combos", ids = SURFACE_COMBO_ORDER })
-- Threads (the Codex's binder sections): Commons, Boons, weapon Rares by name, then trap Rares by the family of the
-- first form each names (FAMILIES' order) and name.
local commons, boons, weaponRares, trapRares = {}, {}, {}, {}
local familyOf: { [string]: number } = {}
for id, stats in Config.PERKS :: { [string]: Types.PerkStats } do
	if stats.kind == "Common" and stats.applies == "You" then
		if not stats.repeats then
			table.insert(boons, id)
		end
	elseif stats.kind == "Common" then
		table.insert(commons, id)
	elseif stats.kind == "Rare" and stats.weapons then
		table.insert(weaponRares, id)
	elseif stats.kind == "Rare" then
		local form = assert(stats.forms and stats.forms[1], `Rare thread {id} names no weapon or form`)
		familyOf[id] = assert(table.find(FAMILIES, Config.DEFENSES[form].family), `Rare thread {id}: family unknown`)
		table.insert(trapRares, id)
	end
end
local function byName(list: { string }): { string }
	table.sort(list, function(one, two)
		local a, b = familyOf[one] or 0, familyOf[two] or 0
		if a ~= b then
			return a < b
		end
		return (Config.PERKS :: any)[one].displayName < (Config.PERKS :: any)[two].displayName
	end)
	return list
end
table.insert(groups, { title = "COMMONS", tab = "Threads", ids = byName(commons) })
table.insert(groups, { title = "BOONS", tab = "Threads", ids = byName(boons) })
table.insert(groups, { title = "WEAPON RARES", tab = "Threads", ids = byName(weaponRares) })
table.insert(groups, { title = "TRAP RARES", tab = "Threads", ids = byName(trapRares) })

-- Every key, the tab each is in, and each tab's keys in order.
local tabOf: { [string]: Tab } = {}
local byTab: { [Tab]: { string } } = { Enemies = {}, Statuses = {}, Forms = {}, Combos = {}, Threads = {} }
for _, group in groups do
	for _, id in group.ids do
		local key = `{PREFIX[group.tab]}:{id}`
		assert(not tabOf[key], `Codex entry {key} listed twice`)
		tabOf[key] = group.tab
		table.insert(byTab[group.tab], key)
	end
end
for _, id in ENEMY_ORDER do
	assert(CodexRules.ENEMIES[id] and (Config.ENEMIES :: any)[CodexRules.ENEMY_KINDS[id]], `Codex enemy {id} unknown`)
end
for _, group in STATUS_GROUPS do
	for _, id in group.ids do
		assert(Config.STATUSES[id], `Codex status {id} unknown`)
	end
end
for _, family in FAMILIES do
	assert(IconInfo.get(family), `Codex family {family} has no icon`)
end
for _, tab in CodexRules.TABS do
	assert(Config.TITLES[Config.CODEX.titles[tab]], `Codex {tab} title unknown`)
	assert(Config.BADGES[tab], `Codex {tab} has no Config.BADGES entry`)
end

-- The Codex's groups that are found by playing, in order.
CodexRules.GROUPS = table.freeze(groups)

-- The key of `id` in `tab`.
function CodexRules.key(tab: string, id: string): string
	return `{PREFIX[tab]}:{id}`
end

-- The tab of entry `key`, or nil when it is no entry.
function CodexRules.tabOf(key: string): Tab?
	return tabOf[key]
end

-- The raw id in `key` ("Goblin" for "Enemy:Goblin").
function CodexRules.idOf(key: string): string
	return string.match(key, ":(.*)$") or key
end

-- The bestiary key for an enemy of `kind` that spawned (a boss phase finds its boss), or nil when it has none.
function CodexRules.enemyKey(kind: string): string?
	local stats = (Config.ENEMIES :: any)[kind]
	if not stats then
		return nil
	end
	local id = stats.boss or kind
	local key = CodexRules.key("Enemies", id)
	return if tabOf[key] then key else nil
end

-- Entry `key`'s name.
function CodexRules.name(key: string): string
	local tab, id = tabOf[key], CodexRules.idOf(key)
	if tab == "Enemies" then
		return CodexRules.ENEMIES[id].name
	elseif tab == "Statuses" then
		return IconInfo.name(id)
	elseif tab == "Combos" then
		return combos[id].name
	elseif tab == "Threads" then
		return (Config.PERKS :: any)[id].displayName
	end
	local stats = (Config.WEAPONS :: any)[id] or (Config.DEFENSES :: any)[id]
	return if stats then stats.displayName else id
end

-- The thread key for perk `perk`, or nil when it is no entry (a Dare, Coin Purse).
function CodexRules.threadKey(perk: string): string?
	local key = CodexRules.key("Threads", perk)
	return if tabOf[key] then key else nil
end

-- The Cogs entry `key` pays when found (Config.CODEX: a thread pays less, there are many).
function CodexRules.cogs(key: string): number
	return if tabOf[key] == "Threads" then Config.CODEX.threadCogs else Config.CODEX.cogs
end

-- A Combos entry's line, by its id.
function CodexRules.comboText(id: string): string
	return CodexRules.SURFACES[id] or CodexRules.REACTIONS[id] or CodexRules.SURFACE_COMBOS[id] or ""
end

-- A Combos entry's recipe, by its id.
function CodexRules.recipe(id: string): Recipe
	return combos[id].recipe
end

-- How many of `tab`'s entries `found` holds, and how many it has.
function CodexRules.count(found: { string }, tab: string): (number, number)
	local keys: { string } = (byTab :: any)[tab] or {}
	local have = 0
	for _, key in keys do
		have += if table.find(found, key) then 1 else 0
	end
	return have, #keys
end

-- True when `found` holds every entry of `tab`.
function CodexRules.complete(found: { string }, tab: string): boolean
	local have, total = CodexRules.count(found, tab)
	return have == total
end

-- An ATTR.Found value for `found` (entries only, sorted).
function CodexRules.encode(found: { string }): string
	local keys = {}
	for _, key in found do
		if tabOf[key] then
			table.insert(keys, key)
		end
	end
	table.sort(keys)
	return table.concat(keys, ",")
end

-- The entries in an ATTR.Found value.
function CodexRules.decode(value: unknown): { string }
	local keys = {}
	if type(value) == "string" then
		for key in string.gmatch(value, "[^,]+") do
			if tabOf[key] then
				table.insert(keys, key)
			end
		end
	end
	return keys
end

return CodexRules
