--!strict
-- Client only, used by both places: the local player's settings (SettingsRules), read from the player attribute
-- the server mirrors (Common.Settings), defaults until the profile loads. `set` takes effect at once and is sent
-- to the server a moment later (taps in a row send only the last choice of each). `on` runs a function now and on
-- every change. Applies the settings Ui owns (UI Scale, Menu blur, Key hints) itself.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Shared.Remotes)
local SettingsRules = require(ReplicatedStorage.Shared.SettingsRules)
local Ui = require(ReplicatedStorage.Shared.Ui)

-- Seconds a change waits before it's sent, so taps in a row stay under the remote's rate limit.
local SEND_DELAY = 0.4
-- Seconds a sent choice overrides the attribute while waiting for the server's mirror.
local KEEP_PENDING = 5

local PlayerSettings = {}

local player = Players.LocalPlayer
local current = SettingsRules.decode(player:GetAttribute(SettingsRules.ATTR))
-- Choices made here and not yet seen back from the server.
local pending: { [string]: string } = {}
local scheduled: { [string]: boolean } = {}
local listeners: { [string]: { (option: string) -> () } } = {}

local function changed(id: string, option: string)
	local list = listeners[id]
	if not list then
		return
	end
	for _, listener in list do
		task.spawn(listener, option)
	end
end

local function apply(next: { [string]: string })
	for id, option in pending do
		next[id] = option
	end
	for id, option in next do
		if current[id] ~= option then
			current[id] = option
			changed(id, option)
		end
	end
end

-- Setting `id`'s chosen option.
function PlayerSettings.get(id: string): string
	return current[id] or (SettingsRules.get(id) :: SettingsRules.Setting).default
end

-- Calls `listener` with setting `id`'s option now and whenever it changes.
function PlayerSettings.on(id: string, listener: (option: string) -> ())
	local list = listeners[id] or {}
	listeners[id] = list
	table.insert(list, listener)
	task.spawn(listener, PlayerSettings.get(id))
end

-- Chooses `option` for setting `id`.
function PlayerSettings.set(id: string, option: string)
	if not SettingsRules.valid(id, option) then
		return
	end
	pending[id] = option
	if current[id] ~= option then
		current[id] = option
		changed(id, option)
	end
	if scheduled[id] then
		return
	end
	scheduled[id] = true
	task.delay(SEND_DELAY, function()
		scheduled[id] = nil
		local chosen = pending[id]
		if not chosen then
			return
		end
		Remotes.get("RequestSetSetting"):FireServer(id, chosen)
		-- Kept until the attribute shows it (or a while), so an older mirror doesn't flick it back.
		task.delay(KEEP_PENDING, function()
			if pending[id] == chosen then
				pending[id] = nil
			end
		end)
	end)
end

player:GetAttributeChangedSignal(SettingsRules.ATTR):Connect(function()
	local next = SettingsRules.decode(player:GetAttribute(SettingsRules.ATTR))
	for id, option in table.clone(pending) do
		if next[id] == option then
			pending[id] = nil
		end
	end
	apply(next)
end)

PlayerSettings.on("UiScale", function(option)
	Ui.setUserScale(SettingsRules.UI_SCALE[option] or 1)
end)
PlayerSettings.on("Blur", function(option)
	Ui.setBlur(option == "On")
end)
PlayerSettings.on("KeyHints", function(option)
	Ui.setKeyHints(option == "On")
end)

return PlayerSettings
