--!strict
-- Cosmetics (Config.COSMETICS, DESIGN: Cosmetics): what a player owns and has equipped. Pure logic. A player owns
-- the ones saved in their profile (reward track, Shop products) plus every mastery skin their forms' stars have
-- earned, every Champion skin their forms' kills have, every achievement's they've earned, every cosmetic of a
-- pass they own and the free emotes (none of those saved, so they follow the stars, kills, achievements and passes).
-- Each equip slot holds one: "Confetti", "Core", "Title" (a title effect, drawn on whichever title is worn), or a
-- form's id for its skins. Emotes have no slot: every owned one is on the emote wheel. While the Shop's Cog Shelf is
-- on (Config.COG_SHELF.on, hidden since 0.10.19.0) some are sold for Cogs there (`cogs`, SHELF; Common.CogShelf). The server (Common.Cosmetics) mirrors them in the player attributes ATTR.Owned and ATTR.Equipped.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local CosmeticRules = {}

CosmeticRules.ATTR = table.freeze({
	-- "Id,Id": owned CosmeticIds, sorted.
	Owned = "Cosmetics",
	-- "Slot=Id,Slot=Id": the equipped one per slot, sorted.
	Equipped = "Equipped",
})

-- The equip slots that aren't forms.
CosmeticRules.CONFETTI = "Confetti"
CosmeticRules.CORE = "Core"
CosmeticRules.TITLE = "Title"

-- Where a cosmetic sits among its form's: track ones, mastery (by stars), Champion, then themes.
local function rank(cosmetic: Types.Cosmetic): number
	if cosmetic.stars then
		return cosmetic.stars
	elseif cosmetic.kills or cosmetic.achievement then
		return 6
	elseif cosmetic.theme then
		return 10 + Config.COSMETIC_THEMES[cosmetic.theme].order
	end
	return 0
end

-- Every CosmeticId in menu order: by kind, then form (by name), then rank, then name.
local ids: { string } = {}
for id in Config.COSMETICS do
	table.insert(ids, id)
end
table.sort(ids, function(a, b)
	local x, y = Config.COSMETICS[a], Config.COSMETICS[b]
	local kindX, kindY = Config.COSMETIC_KINDS[x.kind].order, Config.COSMETIC_KINDS[y.kind].order
	if kindX ~= kindY then
		return kindX < kindY
	end
	if x.form ~= y.form then
		local nameX = x.form and (Config.DEFENSES[x.form] or Config.WEAPONS[x.form] :: any).displayName or ""
		local nameY = y.form and (Config.DEFENSES[y.form] or Config.WEAPONS[y.form] :: any).displayName or ""
		return nameX < nameY
	end
	if rank(x) ~= rank(y) then
		return rank(x) < rank(y)
	end
	return x.name < y.name
end)
CosmeticRules.IDS = table.freeze(ids)

function CosmeticRules.get(id: unknown): Types.Cosmetic?
	return if type(id) == "string" then Config.COSMETICS[id] else nil
end

-- The slot `id` equips into (nil for an unknown id).
function CosmeticRules.slotOf(id: string): string?
	local cosmetic = Config.COSMETICS[id]
	if not cosmetic then
		return nil
	elseif cosmetic.kind == "Confetti" then
		return CosmeticRules.CONFETTI
	elseif cosmetic.kind == "CoreSkin" then
		return CosmeticRules.CORE
	elseif cosmetic.kind == "TitleLook" then
		return CosmeticRules.TITLE
	elseif cosmetic.kind == "Emote" then
		return nil
	end
	return cosmetic.form
end

-- Every valid slot: Confetti, Core and each form with a skin.
local slots: { string } = { CosmeticRules.CONFETTI, CosmeticRules.CORE, CosmeticRules.TITLE }
for _, id in ids do
	local slot = CosmeticRules.slotOf(id)
	if slot and not table.find(slots, slot) then
		table.insert(slots, slot)
	end
end
CosmeticRules.SLOTS = table.freeze(slots)

export type Source =
	"track"
	| "stars"
	| "kills"
	| "achievement"
	| "shop"
	| "pass"
	| "tumblePass"
	| "free"
	| "box"
	| "other"

-- What owns a cosmetic: "track" (the reward track level paying it), "stars" (a mastery skin), "kills" (a Champion
-- skin), "achievement", "shop" (a theme's, a sold emote or title effect, or a Cog Shelf one), "pass" (a pass's), "tumblePass" (the Tumble Pass's tracks), "free",
-- "box" (the daily box's pieces; `n` of them) or "other".
function CosmeticRules.source(id: string): (Source, number?)
	local cosmetic = Config.COSMETICS[id]
	if cosmetic and cosmetic.tumblePass then
		return "tumblePass", nil
	elseif cosmetic and cosmetic.free then
		return "free", nil
	elseif cosmetic and cosmetic.box then
		return "box", cosmetic.box
	elseif cosmetic and (cosmetic.product or cosmetic.cogs) then
		return "shop", nil
	elseif cosmetic and cosmetic.stars then
		return "stars", cosmetic.stars
	elseif cosmetic and cosmetic.kills then
		return "kills", cosmetic.kills
	elseif cosmetic and cosmetic.achievement then
		return "achievement", nil
	elseif cosmetic and cosmetic.theme then
		return "shop", nil
	elseif cosmetic and cosmetic.pass then
		return "pass", nil
	end
	for level, entry in Config.REWARD_TRACK do
		if entry.cosmetic == id then
			return "track", level
		end
	end
	return "other", nil
end

-- What counts toward a form's Champion skin in its lifetime `record`: its kills, plus its assists for a form that
-- never hurts enemies itself (Config.REACH_ASSIST).
function CosmeticRules.championCount(form: string, record: { kills: number, assists: number? }): number
	local helps = table.find(Config.REACH_ASSIST.forms, form) ~= nil
	return record.kills + (if helps then record.assists or 0 else 0)
end

-- What earns the unsaved cosmetics: each form's mastery stars and lifetime kills, the earned achievements and the
-- owned passes (Config.PASSES keys).
export type Earned = {
	stars: { [string]: number },
	kills: { [string]: number }?,
	achievements: { string }?,
	passes: { string }?,
}

-- What a player with `saved` cosmetics (the profile's, unknown ids skipped) and `earned` owns, in IDS order.
function CosmeticRules.owned(saved: { string }, earned: Earned): { string }
	local owned = {}
	local kills, achievements, passes = earned.kills or {}, earned.achievements or {}, earned.passes or {}
	for _, id in ids do
		local cosmetic = Config.COSMETICS[id]
		local form = cosmetic.form
		local starred = cosmetic.stars ~= nil and form ~= nil and (earned.stars[form] or 0) >= cosmetic.stars
		local champion = cosmetic.kills ~= nil and form ~= nil and (kills[form] or 0) >= cosmetic.kills
		local awarded = cosmetic.achievement ~= nil and table.find(achievements, cosmetic.achievement) ~= nil
		local passed = cosmetic.pass ~= nil and table.find(passes, cosmetic.pass) ~= nil
		if starred or champion or awarded or passed or cosmetic.free or table.find(saved, id) then
			table.insert(owned, id)
		end
	end
	return owned
end

-- True when a player owning `owned` may put `id` in `slot` ("" empties it).
function CosmeticRules.canEquip(owned: { string }, slot: string, id: string): boolean
	if not table.find(CosmeticRules.SLOTS, slot) then
		return false
	end
	return id == "" or (CosmeticRules.slotOf(id) == slot and table.find(owned, id) ~= nil)
end

-- `equipped` (slot -> id) with every slot whose cosmetic is unknown, in the wrong slot or not owned dropped.
function CosmeticRules.clean(equipped: { [string]: string }, owned: { string }): { [string]: string }
	local kept = {}
	for slot, id in equipped do
		if id ~= "" and CosmeticRules.canEquip(owned, slot, id) then
			kept[slot] = id
		end
	end
	return kept
end

function CosmeticRules.encodeOwned(owned: { string }): string
	local sorted = table.clone(owned)
	table.sort(sorted)
	return table.concat(sorted, ",")
end

-- The cosmetics in an ATTR.Owned value: known ids only, each once, in IDS order.
function CosmeticRules.decodeOwned(value: unknown): { string }
	local owned = {}
	if typeof(value) ~= "string" or value == "" then
		return owned
	end
	local listed = string.split(value, ",")
	for _, id in ids do
		if table.find(listed, id) then
			table.insert(owned, id)
		end
	end
	return owned
end

function CosmeticRules.encodeEquipped(equipped: { [string]: string }): string
	local parts = {}
	for slot, id in equipped do
		table.insert(parts, `{slot}={id}`)
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

-- The slots in an ATTR.Equipped value (unknown cosmetics and wrong slots skipped).
function CosmeticRules.decodeEquipped(value: unknown): { [string]: string }
	local equipped = {}
	if typeof(value) ~= "string" or value == "" then
		return equipped
	end
	for _, pair in string.split(value, ",") do
		local slot, id = string.match(pair, "^([^=]+)=(.+)$")
		if slot and id and CosmeticRules.slotOf(id) == slot then
			equipped[slot] = id
		end
	end
	return equipped
end

-- The equipped cosmetic in `slot` of an ATTR.Equipped value (nil for none).
function CosmeticRules.equippedIn(value: unknown, slot: string): string?
	return CosmeticRules.decodeEquipped(value)[slot]
end

-- The sold themes (Config.COSMETIC_THEMES keys, not the Tumble Pass's) in order, and every cosmetic product key (Config.PRODUCTS): the theme
-- products ("FrostBundle") by theme then Config.THEME_PRODUCTS order, then the sold emotes ("EmoteDance"), then the
-- Robux title effects ("TitleShimmer").
local themes: { string } = {}
for themeId, theme in Config.COSMETIC_THEMES do
	if not theme.tumblePass then
		table.insert(themes, themeId)
	end
end
table.sort(themes, function(a, b)
	return Config.COSMETIC_THEMES[a].order < Config.COSMETIC_THEMES[b].order
end)
CosmeticRules.THEMES = table.freeze(themes)

-- Whether theme `themeId` sells at launch: a sold theme (THEMES) not held back (Config.THEMES_HELD).
function CosmeticRules.onSale(themeId: string): boolean
	return table.find(themes, themeId) ~= nil and table.find(Config.THEMES_HELD, themeId) == nil
end
local products: { string } = {}
for _, themeId in themes do
	for _, part in Config.THEME_PRODUCTS do
		table.insert(products, themeId .. part.suffix)
	end
end
-- Every emote's CosmeticId ("EmoteWave") in wheel order (Config.EMOTES).
local emotes: { string } = {}
for _, emote in Config.EMOTES do
	local id = `Emote{emote.id}`
	table.insert(emotes, id)
	local product = Config.COSMETICS[id].product
	if product then
		table.insert(products, product)
	end
end
CosmeticRules.EMOTES = table.freeze(emotes)
-- Every title effect's CosmeticId ("TitleCrimson") in Config.TITLE_LOOKS order.
local looks: { string } = {}
for _, entry in Config.TITLE_LOOKS do
	local id = `Title{entry.id}`
	table.insert(looks, id)
	local product = Config.COSMETICS[id].product
	if product then
		table.insert(products, product)
	end
end
CosmeticRules.TITLE_LOOKS = table.freeze(looks)
CosmeticRules.PRODUCTS = table.freeze(products)

-- The Shop's shelf tab (Config.COG_SHELF), in its order: the title effects (Robux ones sold by their product, the
-- reward track's shown with their level), then while the Cog Shelf is on each sold theme's Confetti, then its Core.
local shelf: { string } = table.clone(looks)
if Config.COG_SHELF.on then
	for _, kind in { "Confetti", "Core" } do
		for _, themeId in themes do
			table.insert(shelf, themeId .. kind)
		end
	end
end
for _, id in shelf do
	local cosmetic = Config.COSMETICS[id]
	local earned = CosmeticRules.source(id) == "track"
	assert(cosmetic and (cosmetic.cogs or cosmetic.product or earned), `CosmeticRules: shelf item {id} has no price`)
end
CosmeticRules.SHELF = table.freeze(shelf)
-- The shelf's Cog-priced ones (RequestBuyShelf).
local cogItems: { string } = {}
for _, id in shelf do
	if Config.COSMETICS[id].cogs then
		table.insert(cogItems, id)
	end
end
CosmeticRules.COG_ITEMS = table.freeze(cogItems)

-- Why a player owning `owned` with `cogs` Cogs can't buy `id` for Cogs ("Owned", "Not for Cogs", "Not enough
-- Cogs"), or nil when they can.
function CosmeticRules.shelfProblem(id: string, owned: { string }, cogs: number): string?
	local cosmetic = Config.COSMETICS[id]
	if not cosmetic or not cosmetic.cogs then
		return "Not for Cogs"
	elseif table.find(owned, id) then
		return "Owned"
	elseif cogs < cosmetic.cogs then
		return "Not enough Cogs"
	end
	return nil
end

-- Theme product `key`'s theme and its Config.THEME_PRODUCTS entry (nils for any other key).
function CosmeticRules.productOf(
	key: string
): (string?, { suffix: string, name: string, kinds: { Types.CosmeticKind } }?)
	for _, themeId in themes do
		for _, part in Config.THEME_PRODUCTS do
			if key == themeId .. part.suffix then
				return themeId, part
			end
		end
	end
	return nil, nil
end

-- The cosmetics product `key` gives (a theme's, or the emote or title effect it sells), in IDS order (empty for an unknown key).
function CosmeticRules.productItems(key: string): { string }
	local themeId, part = CosmeticRules.productOf(key)
	local items = {}
	if not themeId or not part then
		for _, id in ids do
			if Config.COSMETICS[id].product == key then
				table.insert(items, id)
			end
		end
		return items
	end
	for _, id in ids do
		local cosmetic = Config.COSMETICS[id]
		if cosmetic.theme == themeId and table.find(part.kinds, cosmetic.kind) then
			table.insert(items, id)
		end
	end
	return items
end

-- How many of theme product `key`'s cosmetics a player owning `owned` has, and how many it gives.
function CosmeticRules.productCount(owned: { string }, key: string): (number, number)
	local items = CosmeticRules.productItems(key)
	local have = 0
	for _, id in items do
		if table.find(owned, id) then
			have += 1
		end
	end
	return have, #items
end

-- "1,000" for 1000.
function CosmeticRules.formatCount(n: number): string
	local text = tostring(math.floor(n))
	while true do
		local nextText, count = string.gsub(text, "^(-?%d+)(%d%d%d)", "%1,%2")
		text = nextText
		if count == 0 then
			return text
		end
	end
end

local function formName(form: string): string
	local stats = Config.DEFENSES[form] or Config.WEAPONS[form] :: any
	return stats.displayName
end

-- What owning `id` takes, in words ("Reward track level 3", "3 mastery stars on Arrow Tower").
function CosmeticRules.howToGet(id: string): string
	local source, n = CosmeticRules.source(id)
	local cosmetic = Config.COSMETICS[id]
	if source == "stars" and cosmetic and cosmetic.form then
		return `{n} mastery ★ on {formName(cosmetic.form)}`
	elseif source == "kills" and cosmetic and cosmetic.form and n then
		if table.find(Config.REACH_ASSIST.forms, cosmetic.form) then
			return `Help defeat {CosmeticRules.formatCount(n)} enemies near {formName(cosmetic.form)}`
		end
		return `Defeat {CosmeticRules.formatCount(n)} enemies with {formName(cosmetic.form)}`
	elseif source == "achievement" and cosmetic and cosmetic.achievement then
		for _, achievement in Config.ACHIEVEMENTS do
			if achievement.id == cosmetic.achievement then
				return `Award: {achievement.name} · {achievement.text}`
			end
		end
	elseif source == "track" then
		return `Reward track level {n}`
	elseif source == "tumblePass" then
		return CosmeticRules.passWhere(id) or Config.TUMBLE_PASS.name
	elseif source == "shop" and cosmetic and cosmetic.theme then
		local where = `{Config.COSMETIC_THEMES[cosmetic.theme].name} in the Shop`
		return if cosmetic.cogs then `{where} · or on the Cog Shelf` else where
	elseif source == "shop" and cosmetic and cosmetic.cogs then
		return "On the Shop's Cog Shelf"
	elseif source == "shop" then
		return "In the Shop"
	elseif source == "free" then
		return "Free"
	elseif source == "box" then
		return `{n} pieces from daily boxes`
	elseif source == "pass" and cosmetic and cosmetic.pass then
		return `The {Config.PASSES[cosmetic.pass].name} pass`
	end
	return "Coming soon"
end

-- Where Tumble Pass cosmetic `id` is on its tracks: "Tumble Pass, tier 12" or "Tumble Pass, free tier 10" (nil
-- when it's on neither).
function CosmeticRules.passWhere(id: string): string?
	local cosmetic = Config.COSMETICS[id]
	if not cosmetic or not cosmetic.tumblePass then
		return nil
	end
	local pass = Config.TUMBLE_PASS
	for _, track in { "paid", "free" } do
		for tier, entry in (pass :: any)[track] :: { Types.PassTier } do
			if table.find(entry.cosmetics, id) then
				return if track == "paid" then `{pass.name}, tier {tier}` else `{pass.name}, free tier {tier}`
			end
		end
	end
	return nil
end

-- "Confetti: Brass Confetti" for the reward track.
function CosmeticRules.describe(id: string): string
	local cosmetic = Config.COSMETICS[id]
	if not cosmetic then
		return id
	end
	return `{Config.COSMETIC_KINDS[cosmetic.kind].name}: {cosmetic.name}`
end

return CosmeticRules
