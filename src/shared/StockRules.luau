--!strict
-- The saved consumable stock (user 2026-11-14; Common.Stock): goods (Config.GOODS with a `cogs` price) a player owns
-- across runs, bought with Cogs (one at a time, `cogPrice`) or Robux supply crates (Config.SUPPLY_CRATES), counted
-- by good in the profile (`stock`) and mirrored in player attribute ATTR.Stock. In a match a player takes them into
-- the tray at a shop stall (the shop's Stock tab, no limit a run; none in the tutorial): a stocked good in the tray
-- is marked (ShopRules.trayStockAttr) and leaves the stock only when used, so one unused by the run's end, or put
-- back, is still there. Pure logic, testable through MCP.
local CogPrices = require(script.Parent.CogPrices)
local Config = require(script.Parent.Config)

export type Stock = { [string]: number }
export type BuyProblem = "NotStockable" | "TooPoor"
export type WithdrawProblem = "NotStockable" | "DefeatOnly" | "NoneLeft" | "TrayFull"

local StockRules = {}

StockRules.ATTR = table.freeze({
	-- Player: the stock, encoded (`encode`).
	Stock = "Stock",
})

-- Every stockable good, in menu order.
local stockable: { string } = {}
for id, good in Config.GOODS do
	if good.cogs and good.kind ~= "Patch" then
		table.insert(stockable, id)
	end
end
table.sort(stockable, function(a, b)
	return Config.GOODS[a].order < Config.GOODS[b].order
end)
StockRules.STOCKABLE = table.freeze(stockable)

-- Every supply crate's product key, in Config.SUPPLY_CRATES order.
local crates: { string } = {}
for _, crate in Config.SUPPLY_CRATES do
	table.insert(crates, crate.key)
	for id in crate.goods do
		assert(table.find(stockable, id), `StockRules: crate {crate.key} holds {id}, which can't be stocked`)
	end
end
StockRules.CRATES = table.freeze(crates)

function StockRules.isStockable(id: string): boolean
	return table.find(stockable, id) ~= nil
end

-- Cogs one of good `id` costs for the stock (CogPrices.good; nil: not stockable).
function StockRules.cogPrice(id: string): number?
	return if table.find(stockable, id) then CogPrices.good(id) else nil
end

-- Supply crate `key`'s goods (good id -> count), or nil.
function StockRules.crate(key: string): { [string]: number }?
	for _, crate in Config.SUPPLY_CRATES do
		if crate.key == key then
			return crate.goods
		end
	end
	return nil
end

-- How many goods supply crate `key` holds in all.
function StockRules.crateSize(key: string): number
	local total = 0
	local goods = StockRules.crate(key)
	if goods then
		for _, count in goods do
			total += count
		end
	end
	return total
end

-- A clean copy of a saved stock: stockable goods with a whole count above 0.
function StockRules.clean(value: unknown): Stock
	local stock: Stock = {}
	if type(value) ~= "table" then
		return stock
	end
	for id, count in value :: { [unknown]: unknown } do
		if type(id) == "string" and table.find(stockable, id) and type(count) == "number" and count >= 1 then
			stock[id] = math.floor(count)
		end
	end
	return stock
end

-- The stock as an attribute string ("HealingDraught:3,RepairKit:1"), in menu order.
function StockRules.encode(stock: Stock): string
	local parts = {}
	for _, id in stockable do
		local count = stock[id]
		if count and count > 0 then
			table.insert(parts, `{id}:{count}`)
		end
	end
	return table.concat(parts, ",")
end

-- The stock from its attribute string (empty for anything else).
function StockRules.decode(value: unknown): Stock
	local stock: Stock = {}
	if type(value) ~= "string" then
		return stock
	end
	for id, count in string.gmatch(value, "([%w_]+):(%d+)") do
		if table.find(stockable, id) then
			stock[id] = tonumber(count) :: number
		end
	end
	return stock
end

-- How many of good `id` are stocked, less the ones already taken into the tray (`taken`: tray slot -> good, the
-- stocked slots only).
function StockRules.left(stock: Stock, id: string, taken: { [number]: string }): number
	local count = stock[id] or 0
	for _, good in taken do
		if good == id then
			count -= 1
		end
	end
	return math.max(0, count)
end

-- Why one of good `id` can't be bought into the stock with `cogs`, or nil when it can.
function StockRules.buyProblem(id: string, cogs: number): BuyProblem?
	local price = StockRules.cogPrice(id)
	if not price then
		return "NotStockable" :: BuyProblem
	elseif cogs < price then
		return "TooPoor" :: BuyProblem
	end
	return nil
end

-- Why one of good `id` can't be taken from `stock` into `tray` (slot -> good; `taken`: its stocked slots), or nil
-- when it can. Second Chance never goes in the tray: the defeat screen uses it straight from the stock.
function StockRules.withdrawProblem(
	id: string,
	stock: Stock,
	tray: { [number]: string },
	taken: { [number]: string }
): WithdrawProblem?
	if not table.find(stockable, id) then
		return "NotStockable" :: WithdrawProblem
	elseif Config.GOODS[id].secondChance then
		return "DefeatOnly" :: WithdrawProblem
	elseif StockRules.left(stock, id, taken) <= 0 then
		return "NoneLeft" :: WithdrawProblem
	end
	for slot = 1, Config.TRAY_SLOTS do
		if not tray[slot] then
			return nil
		end
	end
	return "TrayFull" :: WithdrawProblem
end

return StockRules
