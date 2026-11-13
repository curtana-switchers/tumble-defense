--!strict
-- Codex discovery (DESIGN: Codex): three of the Codex's tabs start as "???" and fill in by playing. Enemies are found
-- by meeting them in a run (any kind that spawns while you're there; a boss by any of its phases), statuses by
-- causing them, forms (traps and weapons) by using them (placing a trap, or any hit or status a form lands).
-- Each find pays Config.CODEX.cogs once, and a whole tab its title. Entries are saved by key ("Enemy:Goblin",
-- "Status:Burning", "Form:SpringPad") in the profile's `codex`, never renamed. Pure logic, testable through MCP.
-- The server (Common.Codex) mirrors a player's finds in ATTR.Found.
local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local IconInfo = require(script.Parent.IconInfo)
local WeaponRules = require(script.Parent.WeaponRules)

export type Tab = "Enemies" | "Statuses" | "Forms"
-- A group of entries under one title, by raw id (an enemy's bestiary id, a StatusId, a form id).
export type Group = { title: string, tab: Tab, ids: { string } }

local CodexRules = {}

CodexRules.ATTR = table.freeze({
	-- "Key,Key": the player's finds, sorted.
	Found = "CodexFound",
})

CodexRules.TABS = table.freeze({ "Enemies", "Statuses", "Forms" } :: { Tab })

local PREFIX: { [string]: string } = { Enemies = "Enemy", Statuses = "Status", Forms = "Form" }

-- Bestiary entries: an ordinary enemy by its kind, a boss by its Config.BOSSES id (any phase finds it). Their
-- names and lines.
CodexRules.ENEMIES = table.freeze({
	Goblin = { name = "Goblin", text = "Small and quick, in swarms. Easy to knock into pits" },
	Orc = { name = "Orc", text = "Slower and sturdier, and hits defenses harder" },
	Ogre = { name = "Ogre", text = "Big and tough, barely knocked. Dazes defenses it hits" },
	GoblinArcher = { name = "Goblin Archer", text = "Shoots players and defenses from afar" },
	GliderGoblin = { name = "Glider Goblin", text = "Flies over Barricades and floor traps. Hit it to ground it" },
	OrcShaman = { name = "Orc Shaman", text = "Casts hexes, wards and curses. Ignores Decoys" },
	SiegeTroll = { name = "Siege Troll", text = "Boss. Smashes walls, rolls logs and throws boulders" },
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

-- Every key, the tab each is in, and each tab's keys in order.
local tabOf: { [string]: Tab } = {}
local byTab: { [Tab]: { string } } = { Enemies = {}, Statuses = {}, Forms = {} }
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
	end
	local stats = (Config.WEAPONS :: any)[id] or (Config.DEFENSES :: any)[id]
	return if stats then stats.displayName else id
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
