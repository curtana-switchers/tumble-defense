--!strict
-- Each match player's shop (ShopRules): Config.SHOP_OFFERS random offers per build phase (`restock`), set as
-- player attributes (ShopRules.offerAttr, ShopRules.ATTR.Rerolls). At a shop stall in the build phase a player
-- buys an offer (RequestBuyOffer: a trap into a loadout slot through LoadoutService, a weapon through
-- WeaponService) or rerolls them (RequestRerollShop), paying coins (EconomyService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local EconomyService = require(script.Parent.EconomyService)
local LoadoutService = require(script.Parent.LoadoutService)
local PlayerService = require(script.Parent.PlayerService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WeaponService = require(script.Parent.WeaponService)

type Shop = {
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
	return ShopRules.roll(owned, avoid, Config.SHOP_OFFERS, random)
end

-- Gives `player` an empty shop; stock it with `restock`. Call after LoadoutService.add.
function ShopService.add(player: Player)
	if not shops[player] then
		shops[player] = { offers = {}, rerolls = 0 }
		publish(player, shops[player])
	end
end

function ShopService.remove(player: Player)
	if shops[player] then
		shops[player] = nil
		for index = 1, Config.SHOP_OFFERS do
			player:SetAttribute(ShopRules.offerAttr(index), nil)
		end
		player:SetAttribute(ShopRules.ATTR.Rerolls, nil)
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

-- `canShop(player)` says whether a player may shop right now (build phase, in the match); `stalls` are the shop
-- stalls' middles (MapService.getShops). Call once.
function ShopService.start(canShop: (player: Player) -> boolean, stalls: { Vector3 })
	-- True when the player may use a stall now: shopping is open and they are near one.
	local function atStall(player: Player): boolean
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
			if problem or not id or not EconomyService.spend(player, ShopRules.price(id)) then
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
		if not shop or not cost or not atStall(player) or not EconomyService.spend(player, cost) then
			return
		end
		local current = {}
		for _, id in shop.offers do
			table.insert(current, id)
		end
		shop.offers = roll(player, current)
		shop.rerolls += 1
		publish(player, shop)
	end)
end

return ShopService
