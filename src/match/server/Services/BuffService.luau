--!strict
-- Player buffs (ModifierRules): each match player's buffs by source, each kind's total (groups stacked) mirrored to the
-- player's ModifierRules.ATTR attributes for clients. PlayerService reads `get` for walk speed (and the movement
-- check), resistance and HP regen, WeaponService for damage. Buffs last until their time runs out or `remove`; a
-- `round` one (shop potions) also ends when a wave's combat does (`endRound`); `clear` drops a player's buffs when
-- they leave the match. Each kind's strongest buff and debuff sources go to ModifierRules.detailAttr for the HUD.
-- In Studio, ServerStorage.DebugBuffPlayer (BindableEvent: player, source, kind, value, seconds) adds one, for tests.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local ModifierRules = require(ReplicatedStorage.Shared.ModifierRules)
local Types = require(ReplicatedStorage.Shared.Types)

local BuffService = {}

local buffs: { [Player]: { [string]: ModifierRules.Buff } } = {}

-- Prunes `player`'s run-out buffs and mirrors the rest to their attributes.
local function refresh(player: Player)
	local time = workspace:GetServerTimeNow()
	local list = buffs[player]
	if list then
		ModifierRules.prune(list, time)
		if next(list) == nil then
			buffs[player] = nil
		end
	end
	local function mirror(kind: Types.BuffKind)
		local value = ModifierRules.buff(list or {}, kind, time)
		player:SetAttribute(
			ModifierRules.ATTR[kind],
			if value ~= ModifierRules.buff({}, kind, time) then value else nil
		)
		local detail = ModifierRules.encodeLeads(ModifierRules.leads(list or {}, kind, time))
		player:SetAttribute(ModifierRules.detailAttr(kind), if detail ~= "" then detail else nil)
	end
	mirror("Speed")
	mirror("Damage")
	mirror("Resistance")
	mirror("Regen")
end

-- Gives `player` a `kind` buff of `value` from `source` for `duration` seconds (nil = until removed), replacing
-- that source's previous buff; a `round` one also ends with the current or next wave's combat (`endRound`).
function BuffService.add(
	player: Player,
	source: string,
	kind: Types.BuffKind,
	value: number,
	duration: number?,
	round: boolean?
)
	local list = buffs[player] or {}
	buffs[player] = list
	list[source] = {
		kind = kind,
		value = value,
		untilTime = if duration then workspace:GetServerTimeNow() + duration else math.huge,
		round = if round then true else nil,
	}
	refresh(player)
	if duration then
		task.delay(duration, function()
			if player.Parent then
				refresh(player)
			end
		end)
	end
end

-- Removes `source`'s buff from `player`.
function BuffService.remove(player: Player, source: string)
	local list = buffs[player]
	if list and list[source] then
		list[source] = nil
		refresh(player)
	end
end

-- `player`'s strongest active `kind` right now (1 for Speed and Damage, 0 for Resistance when none).
function BuffService.get(player: Player, kind: Types.BuffKind): number
	return ModifierRules.buff(buffs[player] or {}, kind, workspace:GetServerTimeNow())
end

-- `player`'s strongest active `kind` buff, ignoring debuffs (ModifierRules.strongest); only group `group`'s when
-- given.
function BuffService.strongest(player: Player, kind: Types.BuffKind, group: ModifierRules.BuffGroup?): number
	return ModifierRules.strongest(buffs[player] or {}, kind, workspace:GetServerTimeNow(), group)
end

-- A copy of `player`'s buffs by source.
function BuffService.buffsOf(player: Player): { [string]: ModifierRules.Buff }
	return table.clone(buffs[player] or {})
end

-- Gives `player` back `list` (from `buffsOf`), each for the time it has left.
function BuffService.restore(player: Player, list: { [string]: ModifierRules.Buff })
	local time = workspace:GetServerTimeNow()
	for source, buff in list do
		if buff.untilTime > time then
			BuffService.add(
				player,
				source,
				buff.kind,
				buff.value,
				if buff.untilTime < math.huge then buff.untilTime - time else nil,
				buff.round
			)
		end
	end
end

-- A wave's combat ended: drops every `round` buff.
function BuffService.endRound()
	for player, list in buffs do
		local changed = false
		for source, buff in list do
			if buff.round then
				list[source] = nil
				changed = true
			end
		end
		if changed then
			refresh(player)
		end
	end
end

-- Drops every buff `player` has.
function BuffService.clear(player: Player)
	if buffs[player] then
		buffs[player] = nil
		refresh(player)
	end
end

if RunService:IsStudio() then
	local debugBuff = Instance.new("BindableEvent")
	debugBuff.Name = "DebugBuffPlayer"
	debugBuff.Event:Connect(function(player: unknown, source: unknown, kind: unknown, value: unknown, seconds: unknown)
		if
			typeof(player) == "Instance"
			and player:IsA("Player")
			and typeof(source) == "string"
			and typeof(kind) == "string"
			and (kind == "Speed" or kind == "Damage" or kind == "Resistance" or kind == "Regen")
			and typeof(value) == "number"
			and (seconds == nil or typeof(seconds) == "number")
		then
			BuffService.add(player, source, kind :: Types.BuffKind, value, seconds :: number?)
		end
	end)
	debugBuff.Parent = ServerStorage
end

return BuffService
