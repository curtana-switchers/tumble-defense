--!strict
-- Player settings (the Settings menu): each one a fixed list of options, saved in the profile (Common.Settings)
-- and mirrored to the client in the player attribute ATTR as "Id=Option,Id=Option". Pure logic.
local SettingsRules = {}

SettingsRules.ATTR = "Settings"

export type Setting = {
	id: string,
	text: string,
	options: { string },
	default: string,
	-- Only matters with a keyboard (hidden on touch-only screens).
	keyboard: boolean?,
	-- Test builds only (Config.TEST_BUILD; hidden in a release build).
	test: boolean?,
}

local ON_OFF = { "On", "Off" }

-- In the menu's order.
SettingsRules.LIST = table.freeze({
	{ id = "UiScale", text = "UI Scale", options = { "Small", "Default", "Large", "Huge" }, default = "Default" },
	{ id = "Sound", text = "Sound effects", options = { "Off", "25%", "50%", "75%", "100%" }, default = "100%" },
	{ id = "Music", text = "Music", options = { "Off", "25%", "50%", "75%", "100%" }, default = "100%" },
	{ id = "Shake", text = "Camera shake", options = ON_OFF, default = "On" },
	{ id = "DamageNumbers", text = "Damage numbers", options = ON_OFF, default = "On" },
	{ id = "RouteGhosts", text = "Route ghosts", options = ON_OFF, default = "On" },
	{ id = "Detail", text = "Detail", options = { "Auto", "Low", "High" }, default = "Auto" },
	-- LowMotion (user 2026-11-18): Off keeps every decorative part still (cogs, idle life, spinners, scenery).
	{ id = "Motion", text = "Moving parts", options = ON_OFF, default = "On" },
	{ id = "Titles", text = "Head tags", options = ON_OFF, default = "On" },
	{ id = "Blur", text = "Menu blur", options = ON_OFF, default = "On" },
	{ id = "KeyHints", text = "Key hints", options = ON_OFF, default = "On", keyboard = true },
	-- TipRules.SETTING.
	{ id = "Tips", text = "Game tips", options = ON_OFF, default = "On" },
	-- FpsReadout (user 2026-11-16: testers report phone performance with it).
	{ id = "Fps", text = "FPS readout", options = { "Off", "On" }, default = "Off", test = true },
} :: { Setting })

-- Each UI Scale option's multiplier.
SettingsRules.UI_SCALE = table.freeze({ Small = 0.85, Default = 1, Large = 1.15, Huge = 1.3 } :: { [string]: number })
-- Each Sound effects (and Music) option's volume multiplier.
SettingsRules.SOUND = table.freeze({ Off = 0, ["25%"] = 0.25, ["50%"] = 0.5, ["75%"] = 0.75, ["100%"] = 1 } :: {
	[string]: number,
})

local byId: { [string]: Setting } = {}
local ids: { string } = {}
for _, setting in SettingsRules.LIST do
	byId[setting.id] = setting
	table.insert(ids, setting.id)
end
SettingsRules.IDS = table.freeze(ids)

-- The setting `id`, or nil.
function SettingsRules.get(id: unknown): Setting?
	return if type(id) == "string" then byId[id] else nil
end

-- True when `option` is one of setting `id`'s options.
function SettingsRules.valid(id: unknown, option: unknown): boolean
	local setting = SettingsRules.get(id)
	return setting ~= nil and type(option) == "string" and table.find(setting.options, option) ~= nil
end

-- `saved` with every setting filled in: its valid choices, the defaults for the rest.
function SettingsRules.resolve(saved: { [string]: unknown }?): { [string]: string }
	local resolved = {}
	for _, setting in SettingsRules.LIST do
		local option = if saved then saved[setting.id] else nil
		resolved[setting.id] = if SettingsRules.valid(setting.id, option) then option :: string else setting.default
	end
	return resolved
end

-- Only the choices that differ from the defaults, sorted, as "Id=Option,...".
function SettingsRules.encode(chosen: { [string]: string }): string
	local parts = {}
	for _, setting in SettingsRules.LIST do
		local option = chosen[setting.id]
		if option and option ~= setting.default and SettingsRules.valid(setting.id, option) then
			table.insert(parts, `{setting.id}={option}`)
		end
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

-- Every setting from an encoded string (junk left out, defaults for the rest).
function SettingsRules.decode(text: unknown): { [string]: string }
	local saved: { [string]: unknown } = {}
	if type(text) == "string" then
		for _, part in string.split(text, ",") do
			local id, option = string.match(part, "^(%w+)=(.+)$")
			if id and option then
				saved[id] = option
			end
		end
	end
	return SettingsRules.resolve(saved)
end

-- Every option string any setting has (for the remote's checker).
local options: { string } = {}
for _, setting in SettingsRules.LIST do
	for _, option in setting.options do
		if not table.find(options, option) then
			table.insert(options, option)
		end
	end
end
SettingsRules.OPTIONS = table.freeze(options)

return SettingsRules
