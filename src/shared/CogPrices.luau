--!strict
-- Live Cog prices (user 2026-11-14): every Cog price (form unlocks, maps, the stock's goods, the first-buy and deal
-- discounts) reads through here, so it can be retuned without a publish from the Creator Dashboard's experience
-- configs (ConfigService) over the Config defaults. One config, CONFIG_KEY, holds a JSON object of overrides;
-- Common.LivePrices reads it on each server and publishes the valid ones as ReplicatedStorage attribute ATTR (JSON);
-- both sides read that attribute, so the price a menu shows is the one the server charges. A key left out, unknown or
-- with a value outside its bounds keeps the file's value. Robux prices are Managed Pricing's job; the Robux unlock
-- tiers and the Starter Pack's pick keep the files' base prices. Its keys (numbers; UnlockScales an array or "2,2,3"),
-- for example {"MapPrice_Normal": 12000, "DealShare": 0.6}:
--   UnlockScales, UnlockRound            Config.UNLOCK_PRICE
--   MapPrice_Easy / _Normal / _Hard      Config.MAP_PRICE
--   FirstBuyShare                        Config.FIRST_BUY (share of the price paid, 0-1)
--   DealShare                            Config.DEAL.share (share of the price paid, 0-1)
--   FormPrice_<form id>                  a weapon's or defense's base `price`
--   StockPrice_<good id>                 a good's `cogs`
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

export type Values = { [string]: number | { number } }

local CogPrices = {}

-- ReplicatedStorage attribute: the live values (Values) as JSON.
CogPrices.ATTR = "CogPrices"
-- The experience config holding the overrides (a JSON object, or a string of one).
CogPrices.CONFIG_KEY = "CogPrices"

local MAX_PRICE = 1000000
local MAX_SCALES = 50

-- Each number key's bounds and whether it must be whole.
type Bound = { min: number, max: number, whole: boolean }
local PRICE: Bound = { min = 1, max = MAX_PRICE, whole = true }
local SHARE: Bound = { min = 0.01, max = 1, whole = false }
local bounds: { [string]: Bound } = {
	UnlockRound = { min = 1, max = 1000, whole = true },
	FirstBuyShare = SHARE,
	DealShare = SHARE,
}
for _, group in Config.MAP_GROUPS do
	bounds[`MapPrice_{group}`] = PRICE
end
for id in Config.WEAPONS do
	bounds[`FormPrice_{id}`] = PRICE
end
for id in Config.DEFENSES do
	bounds[`FormPrice_{id}`] = PRICE
end
for id, good in Config.GOODS do
	if good.cogs then
		bounds[`StockPrice_{id}`] = PRICE
	end
end
local SCALE: Bound = { min = 0.01, max = 100, whole = false }

-- Every key the configs may set, sorted.
local keys: { string } = { "UnlockScales" }
for key in bounds do
	table.insert(keys, key)
end
table.sort(keys)
CogPrices.KEYS = table.freeze(keys)

local function number(value: unknown, bound: Bound): number?
	local n = if type(value) == "string" then tonumber(value) else value
	if type(n) ~= "number" or n ~= n or n < bound.min or n > bound.max then
		return nil
	elseif bound.whole and n % 1 ~= 0 then
		return nil
	end
	return n
end

local function scales(value: unknown): { number }?
	local list: unknown = value
	if type(value) == "string" then
		local parts: { number } = {}
		for part in string.gmatch(value, "[^,%s%[%]]+") do
			local n = tonumber(part)
			if not n then
				return nil
			end
			table.insert(parts, n)
		end
		list = parts
	end
	if type(list) ~= "table" then
		return nil
	end
	local count = #(list :: { unknown })
	if count < 1 or count > MAX_SCALES then
		return nil
	end
	local result: { number } = {}
	for i = 1, count do
		local n = number((list :: { unknown })[i], SCALE)
		if not n then
			return nil
		end
		result[i] = n
	end
	return result
end

-- The valid live values in `raw` (key -> value), and its keys that aren't KEYS or hold a value out of bounds, sorted.
function CogPrices.clean(raw: { [unknown]: unknown }): (Values, { string })
	local values: Values, rejected: { string } = {}, {}
	for key, value in raw do
		local clean: (number | { number })? = nil
		if key == "UnlockScales" then
			clean = scales(value)
		elseif type(key) == "string" and bounds[key] then
			clean = number(value, bounds[key])
		end
		if clean ~= nil then
			values[key :: string] = clean
		else
			table.insert(rejected, tostring(key))
		end
	end
	table.sort(rejected)
	return values, rejected
end

local live: Values = {}

-- Sets the live values (`clean`ed again, so a bad attribute can't break a price).
function CogPrices.set(values: { [unknown]: unknown })
	live = (CogPrices.clean(values))
end

-- The live values in use.
function CogPrices.values(): Values
	return table.clone(live)
end

local function override(key: string): number?
	local value = live[key]
	return if type(value) == "number" then value else nil
end

-- Form `id`'s base Cog price (its `price`), which UnlockRules scales.
function CogPrices.base(id: string): number
	local stats: { price: number }? = Config.WEAPONS[id] or Config.DEFENSES[id]
	return override(`FormPrice_{id}`) or (if stats then stats.price else 0)
end

-- The unlock price scales (Config.UNLOCK_PRICE.scales).
function CogPrices.scales(): { number }
	local value = live.UnlockScales
	return if type(value) == "table" then value else Config.UNLOCK_PRICE.scales
end

-- What Cog prices round to (Config.UNLOCK_PRICE.round).
function CogPrices.round(): number
	return override("UnlockRound") or Config.UNLOCK_PRICE.round
end

-- Map group `group`'s price (Config.MAP_PRICE).
function CogPrices.map(group: Types.MapGroup): number
	return override(`MapPrice_{group}`) or Config.MAP_PRICE[group]
end

-- The share of the price a first buy pays (Config.FIRST_BUY).
function CogPrices.firstBuy(): number
	return override("FirstBuyShare") or Config.FIRST_BUY
end

-- The share of the price a daily deal pays (Config.DEAL.share).
function CogPrices.dealShare(): number
	return override("DealShare") or Config.DEAL.share
end

-- Good `id`'s Cog price for the stock (its `cogs`; nil: none).
function CogPrices.good(id: string): number?
	local good = Config.GOODS[id]
	return if good and good.cogs then override(`StockPrice_{id}`) or good.cogs else nil
end

-- `price` rounded to the nearest Cog price step.
function CogPrices.rounded(price: number): number
	local step = CogPrices.round()
	-- At least one step: a live config low enough to round a price to 0 mustn't give it away.
	return math.max(step, math.floor(price / step + 0.5) * step)
end

local function load()
	local raw = ReplicatedStorage:GetAttribute(CogPrices.ATTR)
	local ok, decoded = pcall(function()
		return if type(raw) == "string" then HttpService:JSONDecode(raw) else {}
	end)
	CogPrices.set(if ok and type(decoded) == "table" then decoded else {})
end
load()
ReplicatedStorage:GetAttributeChangedSignal(CogPrices.ATTR):Connect(load)

return CogPrices
