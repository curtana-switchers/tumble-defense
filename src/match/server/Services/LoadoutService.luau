--!strict
-- Each match player's loadout: a weapon (held by WeaponService) and Config.LOADOUT_SLOTS trap slots, set as player
-- attributes (LoadoutRules.slotAttr) for the build menu. Only traps in a player's slots can be placed
-- (DefenseService.place); defenses already placed stay put when a slot changes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local Types = require(ReplicatedStorage.Shared.Types)
local WeaponService = require(script.Parent.WeaponService)

local LoadoutService = {}

local slots: { [Player]: { [number]: Types.DefenseId } } = {}

-- Gives `player` `weapon` and `traps` in their first slots, the rest empty.
function LoadoutService.add(player: Player, weapon: Types.WeaponId, traps: { Types.DefenseId })
	if slots[player] then
		return
	end
	local own = {}
	for index = 1, Config.LOADOUT_SLOTS do
		own[index] = traps[index]
		player:SetAttribute(LoadoutRules.slotAttr(index), traps[index])
	end
	slots[player] = own
	WeaponService.add(player, weapon)
end

function LoadoutService.remove(player: Player)
	slots[player] = nil
	WeaponService.remove(player)
end

-- True when `id` is in one of `player`'s slots.
function LoadoutService.hasTrap(player: Player, id: Types.DefenseId): boolean
	local own = slots[player]
	return own ~= nil and LoadoutRules.slotOf(own, id) ~= nil
end

return LoadoutService
