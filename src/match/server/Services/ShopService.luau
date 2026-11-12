--!strict
-- Each match player's shop (ShopRules): Config.SHOP_OFFERS trap rentals per build phase (`restock`), set as player
-- attributes (ShopRules.offerAttr, ShopRules.ATTR.Rerolls). At a shop stall in the build phase a player rents an
-- offer into a loadout slot of theirs for the rest of the run (RequestRentOffer, LoadoutService.rent), rerolls the
-- offers (RequestRerollShop, ShopRules.rerollCost rising each time) or buys the team's Core Patch (RequestCorePatch:
-- once a build phase, ShopRules.patchCost rising each one this run; state folder ShopRules.ATTR.Patches/PatchWave),
-- paying coins (EconomyService). No reroll is sold for Robux, and no weapons are sold. At a stall a player may also
-- buy a locked trap for good with Cogs (RequestBuyUnlock, Common.Unlocks: saved in the profile); it goes in their
-- loadout (LoadoutService.equipBought). Not in the range, training or the tutorial (ShopRules.ATTR.SellsUnlocks).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local EconomyService = require(script.Parent.EconomyService)
local LoadoutService = require(script.Parent.LoadoutService)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PlayerService = require(script.Parent.PlayerService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local Types = require(ReplicatedStorage.Shared.Types)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Unlocks = require(ServerScriptService.Common.Unlocks)
local Validate = require(ReplicatedStorage.Shared.Validate)

type Offers = { [number]: Types.DefenseId }

export type Shop = {
	-- Offer index -> trap form; rented ones are nil.
	offers: Offers,
	rerolls: number,
}

-- What the shop needs from the match: the Core's HP and max HP, healing it, and the wave whose build phase it is.
export type Run = {
	coreHp: () -> number,
	coreMaxHp: () -> number,
	healCore: (amount: number) -> (),
	wave: () -> number,
}

local ShopService = {}

local shops: { [Player]: Shop } = {}
-- Player -> the offers rolled before their unlocks loaded (starter forms only), rolled again once they load.
local blind: { [Player]: Offers } = {}
local random = Random.new()
-- Set offers instead of random ones (the tutorial match: TutorialService.offers), or nil.
local curated: ((Player) -> Offers)? = nil

local function publish(player: Player, shop: Shop)
	for index = 1, Config.SHOP_OFFERS do
		local offer = shop.offers[index]
		player:SetAttribute(ShopRules.offerAttr(index), offer)
	end
	player:SetAttribute(ShopRules.ATTR.Rerolls, shop.rerolls)
end

-- New offers, avoiding the forms in `avoid` where possible.
local function roll(player: Player, avoid: { string }): Offers
	if curated then
		return curated(player)
	end
	local unlocks = UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks))
	local offers = ShopRules.roll(avoid, unlocks, LoadoutService.slotsOf(player) or {}, Config.SHOP_OFFERS, random)
	if Unlocks.of(player) == nil then
		local waiting = blind[player] ~= nil
		blind[player] = offers
		if waiting then
			return offers
		end
		Unlocks.whenLoaded(player, function()
			local shop = shops[player]
			local before = blind[player]
			blind[player] = nil
			-- Still the same offers (no reroll or new build phase since): roll the ones not rented yet again.
			if shop and before == shop.offers then
				local fresh = roll(player, {})
				for index in fresh do
					if not shop.offers[index] then
						fresh[index] = nil
					end
				end
				shop.offers = fresh
				publish(player, shop)
			end
		end)
	end
	return offers
end

-- Whether this match sells permanent trap unlocks.
local function sellsUnlocks(): boolean
	local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
	return curated == nil and not (state and state:GetAttribute(MatchRules.ATTR.Range) == true)
end

-- A copy of `player`'s shop (to keep for a rejoin), or nil.
function ShopService.saved(player: Player): Shop?
	local shop = shops[player]
	return if shop then { offers = table.clone(shop.offers), rerolls = shop.rerolls } else nil
end

-- Gives `player` an empty shop, or the offers and rerolls of the `saved` one they had when `sameBuild` (back in
-- the same build phase); stock it with `restock` otherwise. Call after LoadoutService.add.
function ShopService.add(player: Player, saved: Shop?, sameBuild: boolean?)
	if not shops[player] then
		local shop: Shop = {
			offers = if saved and sameBuild then table.clone(saved.offers) else {},
			rerolls = if saved and sameBuild then saved.rerolls else 0,
		}
		shops[player] = shop
		publish(player, shop)
		player:SetAttribute(ShopRules.ATTR.SellsUnlocks, sellsUnlocks())
	end
end

function ShopService.remove(player: Player)
	blind[player] = nil
	if shops[player] then
		shops[player] = nil
		for index = 1, Config.SHOP_OFFERS do
			player:SetAttribute(ShopRules.offerAttr(index), nil)
		end
		player:SetAttribute(ShopRules.ATTR.Rerolls, nil)
	end
end

-- Every shop offers `offers(player)` from now on instead of random ones (the tutorial match: nothing left to
-- chance). Call before players join.
function ShopService.curate(offers: (Player) -> Offers)
	curated = offers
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
-- stalls' middles (MapService.getShops); `state` the match state folder; `run` the Core and wave. Call once.
function ShopService.start(canShop: (player: Player) -> boolean, stalls: { Vector3 }, state: Instance, run: Run)
	local patches = 0
	state:SetAttribute(ShopRules.ATTR.Patches, patches)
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
	RemoteService.listen("RequestRentOffer", {
		Validate.integer(1, Config.SHOP_OFFERS),
		Validate.integer(1, Config.LOADOUT_SLOTS),
	}, function(player, index, slot)
		local shop = shops[player]
		local own = LoadoutService.slotsOf(player)
		if not shop or not own or not atStall(player) then
			return
		end
		local offer = shop.offers[index :: number]
		if
			ShopRules.rentProblem(
				offer,
				own,
				slot :: number,
				LoadoutService.openSlots(player),
				EconomyService.get(player)
			)
			or not offer
			or not EconomyService.spend(
				player,
				Config.SHOP_RENT_COST,
				Enum.AnalyticsEconomyTransactionType.Shop,
				`Rent:{offer}`
			)
		then
			return
		end
		shop.offers[index :: number] = nil
		publish(player, shop)
		LoadoutService.rent(player, slot :: number, offer)
	end)

	RemoteService.listen("RequestBuyUnlock", { Validate.oneOf(ShopRules.UNLOCKABLE) }, function(player, id)
		if shops[player] and sellsUnlocks() and atStall(player) and Unlocks.unlock(player, id :: string) then
			LoadoutService.equipBought(player, id :: string)
		end
	end)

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
		local current = {}
		for _, offer in shop.offers do
			table.insert(current, offer)
		end
		shop.offers = roll(player, current)
		shop.rerolls += 1
		publish(player, shop)
	end)

	RemoteService.listen("RequestCorePatch", {}, function(player)
		if not shops[player] or not atStall(player) then
			return
		end
		local wave = run.wave()
		local cost = ShopRules.patchCost(patches)
		if
			ShopRules.patchProblem(
				wave,
				state:GetAttribute(ShopRules.ATTR.PatchWave) :: number?,
				run.coreHp(),
				run.coreMaxHp(),
				EconomyService.get(player),
				patches
			) or not EconomyService.spend(player, cost, Enum.AnalyticsEconomyTransactionType.Shop, "CorePatch")
		then
			return
		end
		patches += 1
		state:SetAttribute(ShopRules.ATTR.Patches, patches)
		state:SetAttribute(ShopRules.ATTR.PatchWave, wave)
		run.healCore(Config.CORE_PATCH.hp)
	end)
end

return ShopService
