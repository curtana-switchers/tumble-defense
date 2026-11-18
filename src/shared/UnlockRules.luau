--!strict
-- Unlocks (Config.UNLOCK_PRICE, live through CogPrices; DESIGN: Saved progression): every weapon and trap form that isn't `starter` (and not
-- always in the loadout) is locked until the player buys it with Cogs (the lobby's unlock viewer, or a trap at a
-- match's shop stall: ShopService); then it joins their starter pool (LoadoutRules.pool) for good. Prices scale with
-- the Cog unlocks only. A locked form still turns up in the shop, as a preview for that
-- run only. Daily deals (Config.DEAL, `deals`): each UTC day Config.DEAL.count forms a player doesn't own sell cheaper. Pure logic,
-- testable through MCP. The server (Common.Unlocks) mirrors a player's unlocks in the player attributes ATTR.Unlocks,
-- ATTR.Bought and ATTR.Deals.
local BuildRules = require(script.Parent.BuildRules)
local CogPrices = require(script.Parent.CogPrices)
local Config = require(script.Parent.Config)
local Products = require(script.Parent.Products)
local WeaponRules = require(script.Parent.WeaponRules)

export type Problem = "NotLocked" | "Owned" | "TooPoor"

local UnlockRules = {}

UnlockRules.ATTR = table.freeze({
	-- "Form,Form": the player's unlocked forms, sorted.
	Unlocks = "Unlocks",
	-- How many of them were bought with Cogs (number).
	Bought = "UnlocksBought",
	-- "Form,Form": the ones not bought with Cogs (Robux unlocks, the Starter Pack's; profile `kept`).
	Kept = "UnlocksKept",
	-- "day:Form,Form": the deal forms bought on that UTC day (UnlockRules.day), so the day's roll stays put.
	Deals = "DealsTaken",
})

local DAY = 86400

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

-- The first-buy discount's tag on a tile, pad or button ("-50%", CogPrices.firstBuy).
function UnlockRules.firstBuyTag(): string
	return `-{math.round((1 - CogPrices.firstBuy()) * 100)}%`
end
-- A daily deal's tag ("-15%", CogPrices.dealShare).
function UnlockRules.dealTag(): string
	return `-{math.round((1 - CogPrices.dealShare()) * 100)}%`
end

-- The UTC day number of time `now` (os.time()): the deals' day.
function UnlockRules.day(now: number): number
	return now // DAY
end

-- Seconds from `now` until the next day's deals.
function UnlockRules.dealSecondsLeft(now: number): number
	return DAY - now % DAY
end

-- The locked forms of a kind (weapons or traps), in LOCKED order.
local function lockedOf(weapons: boolean): { string }
	local list = {}
	for _, id in locked do
		if (Config.WEAPONS[id] ~= nil) == weapons then
			table.insert(list, id)
		end
	end
	return list
end
local LOCKED_WEAPONS = lockedOf(true)
local LOCKED_TRAPS = lockedOf(false)
-- The locked weapons and the locked traps, each in LOCKED order (the shortcut packs' forms: PackRules).
UnlockRules.LOCKED_WEAPONS = table.freeze(table.clone(LOCKED_WEAPONS))
UnlockRules.LOCKED_TRAPS = table.freeze(table.clone(LOCKED_TRAPS))

-- `list` shuffled by `rng` (a copy).
local function shuffled(list: { string }, rng: Random): { string }
	local copy = table.clone(list)
	for i = #copy, 2, -1 do
		local j = rng:NextInteger(1, i)
		copy[i], copy[j] = copy[j], copy[i]
	end
	return copy
end

-- Day `day`'s deal forms for the player `userId` who owns `unlocks`, `taken` of which they bought on that day's deals
-- (they still count as not owned, so buying one never rolls a new one), at most `count` (Config.DEAL.count): 1
-- weapon, then traps, then more weapons while traps run short (so late on the day still fills from whatever is left;
-- with fewer forms left than deals, every one is on a deal). Both lists are shuffled from the day and the user id, in
-- order, so the same in every server and unchanged by buying other forms. Weapon first. A `vip` (VIP pass owner) gets
-- Config.DEAL.vip more after those, of any kind, from a third list shuffled after the first two (so those stay the
-- same): the first forms not owned and not already dealt.
function UnlockRules.deals(
	userId: number,
	day: number,
	unlocks: { string },
	taken: { string },
	count: number?,
	vip: boolean?
): { string }
	local rng = Random.new(userId * 100003 + day)
	local function free(list: { string }): { string }
		local out = {}
		for _, id in shuffled(list, rng) do
			if not table.find(unlocks, id) or table.find(taken, id) then
				table.insert(out, id)
			end
		end
		return out
	end
	local weapons, traps = free(LOCKED_WEAPONS), free(LOCKED_TRAPS)
	local wanted = count or Config.DEAL.count
	local out = {}
	if #weapons > 0 and wanted > 0 then
		table.insert(out, weapons[1])
	end
	for i = 1, math.min(wanted - #out, #traps) do
		table.insert(out, traps[i])
	end
	for i = 2, math.min(wanted - #out + 1, #weapons) do
		table.insert(out, weapons[i])
	end
	if vip then
		local extra = Config.DEAL.vip
		for _, id in free(locked) do
			if extra <= 0 then
				break
			end
			if not table.find(out, id) then
				table.insert(out, id)
				extra -= 1
			end
		end
	end
	return out
end

function UnlockRules.encodeTaken(day: number, taken: { string }): string
	local sorted = table.clone(taken)
	table.sort(sorted)
	return `{day}:{table.concat(sorted, ",")}`
end

-- The forms in an ATTR.Deals value bought on day `day` (none when it was another day).
function UnlockRules.decodeTaken(value: unknown, day: number): { string }
	if typeof(value) ~= "string" then
		return {}
	end
	local at = string.find(value, ":", 1, true)
	if not at or tonumber(string.sub(value, 1, at - 1)) ~= day then
		return {}
	end
	return UnlockRules.decode(string.sub(value, at + 1))
end

-- The unlocks of player attributes `attributes` not bought with Cogs (ATTR.Kept).
function UnlockRules.keptOf(attributes: { [string]: any }): { string }
	return UnlockRules.decode(attributes[UnlockRules.ATTR.Kept])
end

-- The day's deal forms for the player with `userId` and player attributes `attributes` at time `now` (VIP from the
-- pass attribute Marketplace sets).
function UnlockRules.dealsOf(userId: number, attributes: { [string]: any }, now: number): { string }
	local day = UnlockRules.day(now)
	return UnlockRules.deals(
		userId,
		day,
		UnlockRules.decode(attributes[UnlockRules.ATTR.Unlocks]),
		UnlockRules.decodeTaken(attributes[UnlockRules.ATTR.Deals], day),
		nil,
		attributes[Products.passAttr("Vip")] == true
	)
end

-- Whether locked form `id` is the first of its kind (weapon or trap) for a player with `unlocks` (`kept` of them not
-- bought with Cogs): they bought no locked form of that kind with Cogs, so it sells at the first-buy discount
-- (CogPrices.firstBuy; user 2026-11-14). Forms from Robux or the Starter Pack don't count (user 2026-11-15).
function UnlockRules.isFirstBuy(id: string, unlocks: { string }, kept: { string }?): boolean
	if not UnlockRules.isLockable(id) then
		return false
	end
	local weapon = Config.WEAPONS[id] ~= nil
	for _, other in unlocks do
		if
			UnlockRules.isLockable(other)
			and (Config.WEAPONS[other] ~= nil) == weapon
			and not (kept and table.find(kept, other))
		then
			return false
		end
	end
	return true
end

-- The share of its price locked form `id` sells at for a player with `unlocks` and today's `deals` (UnlockRules.deals;
-- nil: none), `kept` of its unlocks not bought with Cogs, its tag (nil: full price) and which discount it is: the best
-- of the first-buy discount and a deal, never both.
function UnlockRules.discount(
	id: string,
	unlocks: { string },
	deals: { string }?,
	kept: { string }?
): (number, string?, ("First" | "Deal")?)
	local share, tag = 1, nil
	local kind: ("First" | "Deal")? = nil
	local dealShare, firstShare = CogPrices.dealShare(), CogPrices.firstBuy()
	if deals and table.find(deals, id) and dealShare < share then
		share, tag, kind = dealShare, UnlockRules.dealTag(), "Deal"
	end
	if UnlockRules.isFirstBuy(id, unlocks, kept) and firstShare < share then
		share, tag, kind = firstShare, UnlockRules.firstBuyTag(), "First"
	end
	return share, tag, kind
end

-- What a confirm says after the price about locked form `id`'s discount (UnlockRules.discount): " (-50% first buy)",
-- " (-15% today's deal)" or "".
function UnlockRules.discountNote(id: string, unlocks: { string }, deals: { string }?, kept: { string }?): string
	local _, tag, kind = UnlockRules.discount(id, unlocks, deals, kept)
	if kind == "First" then
		return ` ({tag} first buy)`
	elseif kind == "Deal" then
		return ` ({tag} today's deal)`
	end
	return ""
end

-- `id`'s price in Cogs for a player who already bought `bought` unlocks and owns `unlocks`, with today's `deals` (0
-- for a form that isn't locked; `kept` of them not bought with Cogs): its base times the scale, at its best discount
-- (UnlockRules.discount).
function UnlockRules.price(
	id: string,
	bought: number,
	unlocks: { string },
	deals: { string }?,
	kept: { string }?
): number
	if not UnlockRules.isLockable(id) then
		return 0
	end
	local scales = CogPrices.scales()
	local scale = scales[math.clamp(bought + 1, 1, #scales)]
	local share = UnlockRules.discount(id, unlocks, deals, kept)
	return CogPrices.rounded(CogPrices.base(id) * scale * share)
end

-- The Robux unlock product (Config.ROBUX_UNLOCK) that sells locked form `id`, by its base price; nil when not locked.
function UnlockRules.robuxProduct(id: string): string?
	if not UnlockRules.isLockable(id) then
		return nil
	end
	local stats = Config.WEAPONS[id] or Config.DEFENSES[id]
	for _, tier in Config.ROBUX_UNLOCK do
		if stats.price <= tier.max then
			return tier.key
		end
	end
	return nil
end

-- The Robux unlock products' keys, smallest first.
UnlockRules.ROBUX_PRODUCTS = table.freeze((function()
	local keys = {}
	for _, tier in Config.ROBUX_UNLOCK do
		table.insert(keys, tier.key)
	end
	return keys
end)())

-- True when the player with `unlocks` may take `id` as a starter pick (it's a starter form or unlocked).
function UnlockRules.has(unlocks: { string }, id: string): boolean
	return not UnlockRules.isLockable(id) or table.find(unlocks, id) ~= nil
end

-- Why the player with `unlocks` (`bought` of them with Cogs, `kept` not), `cogs` and today's `deals` can't unlock `id`,
-- or nil when they can.
function UnlockRules.problem(
	id: string,
	unlocks: { string },
	cogs: number,
	bought: number,
	deals: { string }?,
	kept: { string }?
): Problem?
	if not UnlockRules.isLockable(id) then
		return "NotLocked"
	end
	if table.find(unlocks, id) then
		return "Owned"
	end
	if cogs < UnlockRules.price(id, bought, unlocks, deals, kept) then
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

-- A Robux unlock's pick waiting for its receipt (profile `robuxPicks`: by product key, oldest first): form `id`,
-- picked at `at` (os.time()). One list per product, so a receipt retried on a later server (Roblox retries until it's
-- granted) finds its own pick rather than the one made since (user 2026-11-15).
export type RobuxPick = { id: string, at: number }
export type RobuxPicks = { [string]: { RobuxPick } }
-- Picks kept a product at most, and how many days a pick waits before it's dropped (a prompt left open by a
-- disconnect never says it closed unbought).
UnlockRules.PICKS_MAX = 5
UnlockRules.PICK_DAYS = 7

-- Saved picks `raw` cleaned at `now`: Robux unlock products only, each pick a locked form of that product, picked in
-- the last PICK_DAYS, each form once and at most PICKS_MAX (the newest) a product.
function UnlockRules.cleanPicks(raw: unknown, now: number): RobuxPicks
	local picks: RobuxPicks = {}
	if type(raw) ~= "table" then
		return picks
	end
	for _, key in UnlockRules.ROBUX_PRODUCTS do
		local list = (raw :: any)[key]
		if type(list) ~= "table" then
			continue
		end
		local kept: { RobuxPick } = {}
		for _, pick in list do
			if
				type(pick) == "table"
				and type(pick.id) == "string"
				and type(pick.at) == "number"
				and UnlockRules.robuxProduct(pick.id) == key
				and now - pick.at < UnlockRules.PICK_DAYS * DAY
			then
				local seen = false
				for _, other in kept do
					seen = seen or other.id == pick.id
				end
				if not seen then
					table.insert(kept, { id = pick.id, at = pick.at })
				end
			end
		end
		while #kept > UnlockRules.PICKS_MAX do
			table.remove(kept, 1)
		end
		if #kept > 0 then
			picks[key] = kept
		end
	end
	return picks
end

-- Adds form `id` (sold as product `key`) to `picks` at `now`, last; already waiting, it keeps its place. The oldest
-- go past PICKS_MAX.
function UnlockRules.addPick(picks: RobuxPicks, key: string, id: string, now: number)
	local list: { RobuxPick } = picks[key] or {}
	picks[key] = list
	for _, pick in list do
		if pick.id == id then
			pick.at = now
			return
		end
	end
	table.insert(list, { id = id, at = now })
	while #list > UnlockRules.PICKS_MAX do
		table.remove(list, 1)
	end
end

-- Removes form `id` from product `key`'s picks.
function UnlockRules.dropPick(picks: RobuxPicks, key: string, id: string)
	local list = picks[key]
	if not list then
		return
	end
	for at = #list, 1, -1 do
		if list[at].id == id then
			table.remove(list, at)
		end
	end
	if #list == 0 then
		picks[key] = nil
	end
end

-- Takes product `key`'s oldest pick that `unlocks` doesn't hold (owned ones go too), or nil when none waits.
function UnlockRules.takePick(picks: RobuxPicks, key: string, unlocks: { string }): string?
	local list = picks[key]
	while list and #list > 0 do
		local pick = table.remove(list, 1) :: RobuxPick
		if not table.find(unlocks, pick.id) then
			if #list == 0 then
				picks[key] = nil
			end
			return pick.id
		end
	end
	picks[key] = nil
	return nil
end

return UnlockRules
