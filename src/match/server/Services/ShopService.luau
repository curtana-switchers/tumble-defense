--!strict
-- Each match player's shop (ShopRules): Config.SHOP_OFFERS random offers per build phase (`restock`), set as
-- player attributes (ShopRules.offerAttr, ShopRules.ATTR.Rerolls). At a shop stall in the build phase a player
-- buys an offer (RequestBuyOffer: a trap into a loadout slot through LoadoutService, a weapon through
-- WeaponService) or rerolls them (RequestRerollShop), paying coins (EconomyService). After the gold reroll a
-- player whose policy allows paid random items (ShopRules.ATTR.PaidRandom) may ask for a Robux one
-- (RequestRobuxReroll): the server prompts Config.PRODUCTS.ShopReroll through Marketplace and the receipt rerolls.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local EconomyService = require(script.Parent.EconomyService)
local LoadoutService = require(script.Parent.LoadoutService)
local Marketplace = require(ServerScriptService.Common.Marketplace)
local PlayerService = require(script.Parent.PlayerService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WeaponService = require(script.Parent.WeaponService)

export type Shop = {
	-- Offer index -> id; bought ones are nil.
	offers: { [number]: string },
	rerolls: number,
}

local ShopService = {}

local shops: { [Player]: Shop } = {}
local random = Random.new()

local function publish(player: Player, shop: Shop)
	for index = 1, Config.SHOP_OFFERS do
		player:SetAttribute(ShopRules.offerAttr(index), shop.offers[index])
	end
	player:SetAttribute(ShopRules.ATTR.Rerolls, shop.rerolls)
end

-- New offers from what `player` doesn't own, avoiding `avoid` where possible.
local function roll(player: Player, avoid: { string }): { [number]: string }
	local owned = ShopRules.owned(LoadoutService.slotsOf(player) or {}, WeaponService.weaponOf(player))
	local unlocks = UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks))
	return ShopRules.roll(owned, avoid, unlocks, Config.SHOP_OFFERS, random)
end

-- New offers instead of the current ones.
local function reroll(player: Player, shop: Shop)
	local current = {}
	for _, id in shop.offers do
		table.insert(current, id)
	end
	shop.offers = roll(player, current)
	shop.rerolls += 1
	publish(player, shop)
end

-- A copy of `player`'s shop (to keep for a rejoin), or nil.
function ShopService.saved(player: Player): Shop?
	local shop = shops[player]
	return if shop then { offers = table.clone(shop.offers), rerolls = shop.rerolls } else nil
end

-- Gives `player` an empty shop, or the `saved` one they had; stock it with `restock`. Call after
-- LoadoutService.add.
function ShopService.add(player: Player, saved: Shop?)
	if not shops[player] then
		local shop = if saved
			then { offers = table.clone(saved.offers), rerolls = saved.rerolls }
			else { offers = {}, rerolls = 0 }
		shops[player] = shop
		publish(player, shop)
		task.spawn(function()
			local allowed = Marketplace.paidRandomAllowed(player)
			if shops[player] == shop then
				player:SetAttribute(ShopRules.ATTR.PaidRandom, allowed)
			end
		end)
	end
end

function ShopService.remove(player: Player)
	if shops[player] then
		shops[player] = nil
		for index = 1, Config.SHOP_OFFERS do
			player:SetAttribute(ShopRules.offerAttr(index), nil)
		end
		player:SetAttribute(ShopRules.ATTR.Rerolls, nil)
		player:SetAttribute(ShopRules.ATTR.PaidRandom, nil)
	end
end

-- Fresh offers and rerolls for a new build phase.
function ShopService.restock(player: Player)
	local shop = shops[player]
	if shop then
		shop.offers = roll(player, {})
		shop.rerolls = 0
		publish(player, shop)
	end
end

-- True when `player` may use a stall now: shopping is open and they are near one (false before `start`).
local atStall: (player: Player) -> boolean = function()
	return false
end
function ShopService.atStall(player: Player): boolean
	return atStall(player)
end

-- `canShop(player)` says whether a player may shop right now (build phase, in the match); `stalls` are the shop
-- stalls' middles (MapService.getShops). Call once.
function ShopService.start(canShop: (player: Player) -> boolean, stalls: { Vector3 })
	atStall = function(player: Player): boolean
		local position = PlayerService.position(player)
		if not position or not canShop(player) then
			return false
		end
		for _, stall in stalls do
			if (stall - position).Magnitude <= Config.SHOP_RANGE then
				return true
			end
		end
		return false
	end

	RemoteService.listen(
		"RequestBuyOffer",
		{ Validate.integer(1, Config.SHOP_OFFERS), Validate.integer(1, Config.LOADOUT_SLOTS) },
		function(player, offer, slot)
			local shop = shops[player]
			local slots = LoadoutService.slotsOf(player)
			if not shop or not slots or not atStall(player) then
				return
			end
			local id = shop.offers[offer :: number]
			local problem = ShopRules.buyProblem(
				id,
				slots,
				WeaponService.weaponOf(player),
				slot :: number,
				EconomyService.get(player)
			)
			if
				problem
				or not id
				or not EconomyService.spend(
					player,
					ShopRules.price(id),
					Enum.AnalyticsEconomyTransactionType.Shop,
					`Shop:{id}`
				)
			then
				return
			end
			shop.offers[offer :: number] = nil
			if ShopRules.isWeapon(id) then
				WeaponService.equip(player, id)
			else
				LoadoutService.setTrap(player, slot :: number, id)
			end
			publish(player, shop)
		end
	)

	RemoteService.listen("RequestRerollShop", {}, function(player)
		local shop = shops[player]
		local cost = shop and ShopRules.rerollCost(shop.rerolls)
		if
			not shop
			or not cost
			or not atStall(player)
			or not EconomyService.spend(player, cost, Enum.AnalyticsEconomyTransactionType.Shop, "ShopReroll")
		then
			return
		end
		reroll(player, shop)
	end)

	RemoteService.listen("RequestRobuxReroll", {}, function(player)
		local shop = shops[player]
		if
			not shop
			or not ShopRules.robuxRerollNext(shop.rerolls)
			or not atStall(player)
			or not Marketplace.paidRandomAllowed(player)
		then
			return
		end
		Marketplace.prompt(player, "ShopReroll")
	end)

	-- The purchase may land after the stall check; it rerolls whatever offers the player has then.
	Marketplace.onPurchase("ShopReroll", function(player)
		local shop = shops[player]
		if not shop then
			return false
		end
		reroll(player, shop)
		return true
	end)
end

return ShopService
