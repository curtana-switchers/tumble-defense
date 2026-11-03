--!strict
-- Titles (Config.TITLES): a player owns some (reward track, achievements) and may equip one, shown over their head.
-- Pure logic. The server (Common.Titles) mirrors them in the player attributes ATTR.Owned and ATTR.Equipped.
local Config = require(script.Parent.Config)

local TitleRules = {}

TitleRules.ATTR = table.freeze({
	-- "Id,Id": owned TitleIds, sorted.
	Owned = "Titles",
	-- The equipped TitleId ("" for none).
	Equipped = "Title",
})

-- Every TitleId, sorted by its text (the menu's order).
local ids: { string } = {}
for id in Config.TITLES do
	table.insert(ids, id)
end
table.sort(ids, function(a, b)
	return Config.TITLES[a] < Config.TITLES[b]
end)
TitleRules.IDS = table.freeze(ids)

-- The text of `id`, or nil for none or an unknown id.
function TitleRules.text(id: unknown): string?
	return if type(id) == "string" then Config.TITLES[id] else nil
end

-- True when the player owning `owned` may equip `id` ("" takes the title off).
function TitleRules.canEquip(owned: { string }, id: string): boolean
	return id == "" or table.find(owned, id) ~= nil
end

function TitleRules.encode(owned: { string }): string
	local sorted = table.clone(owned)
	table.sort(sorted)
	return table.concat(sorted, ",")
end

-- The titles in an ATTR.Owned value: known ids only, each once, in IDS order.
function TitleRules.decode(value: unknown): { string }
	local owned = {}
	if typeof(value) ~= "string" then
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

return TitleRules
