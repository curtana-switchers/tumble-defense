--!strict
-- Each player's weapon readout (the test range's RangeService, the lobby's TrainingService): per weapon, the damage
-- its hits dealt, how many and the DPS over its active time (RangeRules.activeTime), on the Player as
-- RangeRules.weaponAttr attributes, until `reset`.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local Types = require(ReplicatedStorage.Shared.Types)

type Entry = { damage: number, hits: number, active: number, lastAt: number }

local WeaponReadout = {}

local byPlayer: { [Player]: { [Types.WeaponId]: Entry } } = {}

-- Tenths, so attributes only change (and replicate) when the shown number does.
local function tenths(value: number): number
	return math.round(value * 10) / 10
end

-- Counts a hit of `dealt` for the weapon that dealt it (a status it left too, not the one held now); nothing for a
-- defense's or an uncredited hit.
function WeaponReadout.record(credit: Types.Credit?, dealt: number)
	local source = credit and credit.player
	local weapon = if credit and not credit.defense and Config.WEAPONS[credit.form] then credit.form else nil
	if not source or not weapon then
		return
	end
	local time = workspace:GetServerTimeNow()
	local weapons = byPlayer[source] or {}
	byPlayer[source] = weapons
	local interval = Config.WEAPONS[weapon].interval
	local entry = weapons[weapon]
	if entry then
		entry.active = RangeRules.activeTime(entry.active, time - entry.lastAt, interval)
	else
		entry = { damage = 0, hits = 0, active = interval, lastAt = time }
		weapons[weapon] = entry
	end
	entry.damage += dealt
	entry.hits += 1
	entry.lastAt = time
	source:SetAttribute(RangeRules.weaponAttr(weapon, "Damage"), math.round(entry.damage))
	source:SetAttribute(RangeRules.weaponAttr(weapon, "Hits"), entry.hits)
	source:SetAttribute(RangeRules.weaponAttr(weapon, "Dps"), tenths(RangeRules.dps(entry.damage, entry.active)))
end

-- Clears `player`'s readout.
function WeaponReadout.reset(player: Player)
	for weapon in byPlayer[player] or {} :: { [Types.WeaponId]: Entry } do
		for _, field in RangeRules.WEAPON_FIELDS do
			player:SetAttribute(RangeRules.weaponAttr(weapon, field), nil)
		end
	end
	byPlayer[player] = nil
end

Players.PlayerRemoving:Connect(function(player)
	byPlayer[player] = nil
end)

return WeaponReadout
