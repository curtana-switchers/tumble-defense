--!strict
-- The TTK math tables (TtkRules): every damaging defense and every weapon against every ordinary enemy kind and
-- armor set, in seconds. Paste into MCP execute_luau (Server, during a playtest: Edit mode can serve a
-- stale module). Returns markdown, the assumptions first.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage.Shared.Config)
local TtkRules = require(game:GetService("ServerScriptService").TtkRules)

local out = { "Assumptions:" }
for _, line in TtkRules.ASSUMPTIONS do
	table.insert(out, `- {line}`)
end
table.insert(out, "")
table.insert(out, "Defenses (seconds in reach):")
table.insert(
	out,
	TtkRules.table(TtkRules.DEFENSES, TtkRules.defense, function(id)
		return Config.DEFENSES[id].displayName
	end)
)
table.insert(out, "")
table.insert(out, "Weapons (seconds attacking back to back):")
table.insert(
	out,
	TtkRules.table(TtkRules.WEAPONS, TtkRules.weapon, function(id)
		return Config.WEAPONS[id].displayName
	end)
)
return table.concat(out, "\n")
