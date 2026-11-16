--!strict
-- Each player's saved consumable stock (StockRules; profile `stock`), mirrored in player attribute
-- StockRules.ATTR.Stock. RequestBuyStock buys one good for its Cogs (AccountLevel.spendCogs) and RequestBuyCrate
-- prompts a supply crate (Config.SUPPLY_CRATES), whose receipt adds its goods, both where a place allows it
-- (`allow`: the lobby anywhere, a match's shop stall); `onBought` hears both (a match puts them in the tray). A match takes goods out with `consume` as they are used
-- from the tray (ShopService). Both places start this.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountLevel = require(script.Parent.AccountLevel)
local Marketplace = require(script.Parent.Marketplace)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local StockRules = require(ReplicatedStorage.Shared.StockRules)
local Validate = require(ReplicatedStorage.Shared.Validate)

local Stock = {}

type Allowed = (player: Player) -> boolean
local allowed: { Allowed } = {}
type Bought = (player: Player, goods: { string }) -> ()
local bought: { Bought } = {}

-- Lets `player` buy stock wherever `where` says so (any one place saying yes is enough).
function Stock.allow(where: Allowed)
	table.insert(allowed, where)
end

local function mayBuy(player: Player): boolean
	for _, where in allowed do
		if where(player) then
			return true
		end
	end
	return false
end

local function mirror(player: Player, data: ProfileSchema.Data)
	player:SetAttribute(StockRules.ATTR.Stock, StockRules.encode(data.stock))
end

-- Calls `listener` with each player who buys stock and the goods bought (one entry per good, in order).
function Stock.onBought(listener: Bought)
	table.insert(bought, listener)
end

local function tellBought(player: Player, goods: { string })
	for _, listener in bought do
		task.spawn(listener, player, goods)
	end
end

-- `player`'s stock (a copy), or nil while their profile isn't loaded.
function Stock.of(player: Player): StockRules.Stock?
	local data = Profiles.get(player)
	return if data then StockRules.clean(data.stock) else nil
end

-- Adds `count` of good `id` to `player`'s stock. False when it can't (not loaded, not stockable).
function Stock.add(player: Player, id: string, count: number): boolean
	local data = Profiles.get(player)
	if not data or not StockRules.isStockable(id) or count < 1 then
		return false
	end
	data.stock[id] = (data.stock[id] or 0) + math.floor(count)
	mirror(player, data)
	return true
end

-- Takes one of good `id` out of `player`'s stock (used from the tray). False when there is none.
function Stock.consume(player: Player, id: string): boolean
	local data = Profiles.get(player)
	if not data then
		return false
	end
	local count = data.stock[id] or 0
	if count < 1 then
		return false
	end
	if count > 1 then
		data.stock[id] = count - 1
	else
		data.stock[id] = nil
	end
	mirror(player, data)
	return true
end

-- Call once per place, after Profiles.start.
function Stock.start()
	Profiles.onLoaded(function(player, data)
		-- Only stockable goods with a count (a good taken out of the game drops away).
		data.stock = StockRules.clean(data.stock)
		mirror(player, data)
	end)
	for _, key in StockRules.CRATES do
		Marketplace.onPurchase(key, function(player)
			local data = Profiles.get(player)
			if not data then
				return false
			end
			local goods = StockRules.crate(key)
			local got = {}
			if goods then
				for id, count in goods do
					data.stock[id] = (data.stock[id] or 0) + count
					for _ = 1, count do
						table.insert(got, id)
					end
				end
			end
			mirror(player, data)
			tellBought(player, got)
			return true
		end)
	end
	RemoteService.listen("RequestBuyStock", { Validate.oneOf(StockRules.STOCKABLE) }, function(player, id)
		local data = Profiles.get(player)
		local good = id :: string
		if not data or not mayBuy(player) or StockRules.buyProblem(good, data.cogs) then
			return
		end
		if AccountLevel.spendCogs(player, StockRules.cogPrice(good) :: number, `Stock:{good}`) then
			Stock.add(player, good, 1)
			tellBought(player, { good })
		end
	end)
	RemoteService.listen("RequestBuyCrate", { Validate.oneOf(StockRules.CRATES) }, function(player, key)
		if Profiles.get(player) and mayBuy(player) and not Marketplace.pending(key :: string, player) then
			Marketplace.prompt(player, key :: string)
		end
	end)
end

return Stock
