--!strict
-- Cosmetics (Config.COSMETICS, DESIGN: Cosmetics): what a player owns and has equipped. Pure logic. A player owns
-- the ones saved in their profile (reward track, later the shop) plus every mastery skin their forms' stars have
-- earned and every cosmetic of a pass they own (neither saved, so they follow the stars and passes). Each equip slot holds one: "Confetti", "Core", or a form's id for
-- its skins. The server (Common.Cosmetics) mirrors them in the player attributes ATTR.Owned and ATTR.Equipped.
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

-- Every CosmeticId in menu order: by kind, then form (by name), then stars, then name.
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
	if (x.stars or 0) ~= (y.stars or 0) then
		return (x.stars or 0) < (y.stars or 0)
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
	end
	return cosmetic.form
end

-- Every valid slot: Confetti, Core and each form with a skin.
local slots: { string } = { CosmeticRules.CONFETTI, CosmeticRules.CORE }
for _, id in ids do
	local slot = CosmeticRules.slotOf(id)
	if slot and not table.find(slots, slot) then
		table.insert(slots, slot)
	end
end
CosmeticRules.SLOTS = table.freeze(slots)

-- What owns a cosmetic: "track" (the reward track level paying it), "stars" (a mastery skin), "pass" (a pass's)
-- or "other".
function CosmeticRules.source(id: string): ("track" | "stars" | "pass" | "other", number?)
	local cosmetic = Config.COSMETICS[id]
	if cosmetic and cosmetic.stars then
		return "stars", cosmetic.stars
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

-- What a player with `saved` cosmetics (the profile's, unknown ids skipped), `stars` (form -> mastery stars) and
-- `passes` (Config.PASSES keys they own) owns, in IDS order.
function CosmeticRules.owned(saved: { string }, stars: { [string]: number }, passes: { string }?): { string }
	local owned = {}
	for _, id in ids do
		local cosmetic = Config.COSMETICS[id]
		local earned = cosmetic.stars ~= nil and cosmetic.form ~= nil and (stars[cosmetic.form] or 0) >= cosmetic.stars
		local passed = cosmetic.pass ~= nil and passes ~= nil and table.find(passes, cosmetic.pass) ~= nil
		if earned or passed or table.find(saved, id) then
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

-- What owning `id` takes, in words ("Reward track level 3", "3 mastery stars on Arrow Tower").
function CosmeticRules.howToGet(id: string): string
	local source, n = CosmeticRules.source(id)
	local cosmetic = Config.COSMETICS[id]
	if source == "stars" and cosmetic and cosmetic.form then
		local stats = Config.DEFENSES[cosmetic.form] or Config.WEAPONS[cosmetic.form] :: any
		return `{n} mastery ★ on {stats.displayName}`
	elseif source == "track" then
		return `Reward track level {n}`
	elseif source == "pass" and cosmetic and cosmetic.pass then
		return `The {Config.PASSES[cosmetic.pass].name} pass`
	end
	return "Coming to the shop"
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
