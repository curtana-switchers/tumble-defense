--!strict
-- Loadout presets (the Loadout Presets pass, DESIGN: Monetization): Config.LOADOUT_PRESETS saved loadouts, each a
-- weapon and its traps in slot order. Pure logic. The profile keeps them by index as a string ("1".."5", empty ones
-- left out); the lobby server (LoadoutService) mirrors them in the player attribute ATTR, saves the current
-- loadout into one and loads one back (`apply`: what's no longer owned or open is dropped).
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

export type Preset = { weapon: string, traps: { string } }

local PresetRules = {}

-- "1=Weapon:Trap.Trap;3=Weapon:" (sorted by index).
PresetRules.ATTR = "LoadoutPresets"

-- The profile key of preset `index`.
function PresetRules.key(index: number): string
	return tostring(index)
end

function PresetRules.encode(presets: { [string]: Preset }): string
	local parts = {}
	for index = 1, Config.LOADOUT_PRESETS do
		local preset = presets[PresetRules.key(index)]
		if preset then
			table.insert(parts, `{index}={preset.weapon}:{table.concat(preset.traps, ".")}`)
		end
	end
	return table.concat(parts, ";")
end

-- The presets in an ATTR value, by index (unknown forms skipped).
function PresetRules.decode(value: unknown): { [number]: Preset }
	local presets = {}
	if typeof(value) ~= "string" or value == "" then
		return presets
	end
	for _, part in string.split(value, ";") do
		local index, weapon, traps = string.match(part, "^(%d+)=([^:]*):(.*)$")
		local n = tonumber(index)
		if n and weapon and traps and n >= 1 and n <= Config.LOADOUT_PRESETS then
			local kept = {}
			for _, id in string.split(traps, ".") do
				if Config.DEFENSES[id] then
					table.insert(kept, id)
				end
			end
			presets[n] = { weapon = if Config.WEAPONS[weapon] then weapon else "", traps = kept }
		end
	end
	return presets
end

-- The loadout `preset` gives a player who owns `hasForm` forms, with `open` trap slots: its weapon (nil when they
-- no longer own it: keep the current one) and its owned traps, each once, at most `open` of them.
function PresetRules.apply(
	preset: Preset,
	hasForm: (id: string) -> boolean,
	open: number
): (string?, { Types.DefenseId })
	local weapon = if Config.WEAPONS[preset.weapon] and hasForm(preset.weapon) then preset.weapon else nil
	local traps = {}
	for _, id in preset.traps do
		if #traps >= open then
			break
		end
		if Config.DEFENSES[id] and hasForm(id) and not table.find(traps, id) then
			table.insert(traps, id)
		end
	end
	return weapon, traps
end

-- True when `preset` is the loadout `weapon` with `traps` (in slot order, no gaps).
function PresetRules.matches(preset: Preset, weapon: string?, traps: { string }): boolean
	if preset.weapon ~= weapon or #preset.traps ~= #traps then
		return false
	end
	for index, id in traps do
		if preset.traps[index] ~= id then
			return false
		end
	end
	return true
end

return PresetRules
