--!strict
-- Each player's settings (SettingsRules) from their profile (Profiles, `settings`): mirrored to the client in the
-- player attribute SettingsRules.ATTR when the profile loads and after each change. RequestSetSetting changes one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local SettingsRules = require(ReplicatedStorage.Shared.SettingsRules)
local Validate = require(ReplicatedStorage.Shared.Validate)

local Settings = {}

local function mirror(player: Player, data: ProfileSchema.Data)
	-- Only valid choices off the default are kept.
	local resolved = SettingsRules.resolve(data.settings)
	local kept = {}
	for id, option in resolved do
		if option ~= (SettingsRules.get(id) :: SettingsRules.Setting).default then
			kept[id] = option
		end
	end
	data.settings = kept
	player:SetAttribute(SettingsRules.ATTR, SettingsRules.encode(resolved))
end

-- Sets `player`'s setting `id` to `option`. Returns true when it did.
function Settings.set(player: Player, id: string, option: string): boolean
	local data = Profiles.get(player)
	if not data or not SettingsRules.valid(id, option) then
		return false
	end
	data.settings[id] = option
	mirror(player, data)
	return true
end

-- Call once, after Profiles.start.
function Settings.start()
	Profiles.onLoaded(mirror)
	RemoteService.listen(
		"RequestSetSetting",
		{ Validate.oneOf(SettingsRules.IDS), Validate.oneOf(SettingsRules.OPTIONS) },
		function(player, id, option)
			Settings.set(player, id :: string, option :: string)
		end
	)
end

return Settings
