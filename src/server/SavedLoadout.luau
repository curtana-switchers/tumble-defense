--!strict
-- Each player's saved loadout (profile `loadout`, user 2026-11-07): the lobby starts from it and saves every change;
-- a match saves its swaps (not the sandbox's or the tutorial's). A newly owned trap goes into the first empty open
-- slot of the saved loadout (`equipNew`, called by Common.Unlocks), never replacing one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local Config = require(ReplicatedStorage.Shared.Config)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local Types = require(ReplicatedStorage.Shared.Types)

local SavedLoadout = {}

-- How many slots `data`'s account level opens (LoadoutRules.openSlots, read from the profile: the Xp attribute may
-- not be set yet while it loads).
function SavedLoadout.openSlots(data: ProfileSchema.Data): number
	return math.clamp(AccountRules.level(data.accountXp), 1, Config.LOADOUT_SLOTS)
end

-- `player`'s saved loadout (a copy), or nil while their profile isn't loaded.
function SavedLoadout.get(player: Player): { weapon: string, traps: { string } }?
	local data = Profiles.get(player)
	return data and { weapon = data.loadout.weapon, traps = table.clone(data.loadout.traps) }
end

-- Saves `weapon` and `slots` (slot index -> trap) as `player`'s loadout, in slot order without gaps.
function SavedLoadout.save(player: Player, weapon: string, slots: { [number]: Types.DefenseId })
	local data = Profiles.get(player)
	if not data then
		return
	end
	local traps = {}
	for index = 1, Config.LOADOUT_SLOTS do
		local id = slots[index]
		if id and not table.find(traps, id) then
			table.insert(traps, id)
		end
	end
	data.loadout = { weapon = weapon, traps = traps }
end

-- Puts newly owned trap `id` into `data`'s saved loadout's first empty open slot, if there is one.
function SavedLoadout.equipNew(data: ProfileSchema.Data, id: string)
	local new =
		LoadoutRules.equipNew(data.loadout.traps :: { any }, id :: Types.DefenseId, SavedLoadout.openSlots(data))
	if new then
		data.loadout.traps = new :: { any }
	end
end

return SavedLoadout
