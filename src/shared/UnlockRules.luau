--!strict
-- Unlocks (Config.UNLOCK_PRICE, DESIGN: Saved progression): every weapon and trap form that isn't `starter` (and not
-- always in the loadout) is locked until the player buys it with Cogs (the lobby's unlock viewer, or a trap at a
-- match's shop stall: ShopService) or takes it as a level pick (Config.LEVEL_PICKS); then it joins their starter pool (LoadoutRules.pool) for good. Prices scale with
-- the Cog unlocks only. A locked form still turns up in the shop, as a preview for that
-- run only. Pure logic, testable through MCP. The server (Common.Unlocks) mirrors a player's unlocks in the player
-- attributes ATTR.Unlocks and ATTR.Bought.
local BuildRules = require(script.Parent.BuildRules)
local Config = require(script.Parent.Config)
local WeaponRules = require(script.Parent.WeaponRules)

export type Problem = "NotLocked" | "Owned" | "TooPoor"

local UnlockRules = {}

UnlockRules.ATTR = table.freeze({
	-- "Form,Form": the player's unlocked forms, sorted.
	Unlocks = "Unlocks",
	-- How many of them were bought with Cogs (number).
	Bought = "UnlocksBought",
})

-- The locked forms, weapons first, each list in menu order.
local locked: { string } = {}
for _, id in WeaponRules.IDS do
	if not Config.WEAPONS[id].starter then
		table.insert(locked, id)
	end
end
for _, id in BuildRules.IDS do
	local stats = Config.DEFENSES[id]
	if not stats.starter and not stats.always then
		table.insert(locked, id)
	end
end
UnlockRules.LOCKED = table.freeze(locked)

-- True when `id` is a form the unlock viewer sells.
function UnlockRules.isLockable(id: string): boolean
	return table.find(locked, id) ~= nil
end

-- `id`'s price in Cogs for a player who already bought `bought` unlocks (0 for a form that isn't locked).
function UnlockRules.price(id: string, bought: number): number
	if not UnlockRules.isLockable(id) then
		return 0
	end
	local stats = Config.WEAPONS[id] or Config.DEFENSES[id]
	local scales, step = Config.UNLOCK_PRICE.scales, Config.UNLOCK_PRICE.round
	local scale = scales[math.clamp(bought + 1, 1, #scales)]
	return math.floor(stats.price * scale / step + 0.5) * step
end

-- True when the player with `unlocks` may take `id` as a starter pick (it's a starter form or unlocked).
function UnlockRules.has(unlocks: { string }, id: string): boolean
	return not UnlockRules.isLockable(id) or table.find(unlocks, id) ~= nil
end

-- Why the player with `unlocks` (`bought` of them with Cogs) and `cogs` can't unlock `id`, or nil when they can.
function UnlockRules.problem(id: string, unlocks: { string }, cogs: number, bought: number): Problem?
	if not UnlockRules.isLockable(id) then
		return "NotLocked"
	end
	if table.find(unlocks, id) then
		return "Owned"
	end
	if cogs < UnlockRules.price(id, bought) then
		return "TooPoor"
	end
	return nil
end

function UnlockRules.encode(unlocks: { string }): string
	local sorted = table.clone(unlocks)
	table.sort(sorted)
	return table.concat(sorted, ",")
end

-- The unlocks in an ATTR.Unlocks value: locked forms only, each once (anything else reads as none).
function UnlockRules.decode(value: unknown): { string }
	local unlocks = {}
	if typeof(value) ~= "string" then
		return unlocks
	end
	for _, id in string.split(value, ",") do
		if UnlockRules.isLockable(id) and not table.find(unlocks, id) then
			table.insert(unlocks, id)
		end
	end
	return unlocks
end

return UnlockRules
