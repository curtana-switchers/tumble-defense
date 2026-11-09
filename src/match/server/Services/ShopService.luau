--!strict
-- Each match player's shop (ShopRules): Config.SHOP_OFFERS one-time trap offers per build phase (`restock`, tiers
-- for the coming wave) and a tray of Config.SHOP_TRAY bought ones, set as player attributes (ShopRules.offerAttr,
-- ShopRules.trayAttr, ShopRules.ATTR.Rerolls). At a shop stall in the build phase a player buys an offer into the
-- tray (RequestBuyOffer), rerolls them (RequestRerollShop, ShopRules.rerollCost rising each time) or buys the
-- team's Core Patch (RequestCorePatch: once a build phase, ShopRules.patchCost rising each one this run; state folder
-- ShopRules.ATTR.Patches/PatchWave), paying coins (EconomyService). Anywhere in the build phase a player places a
-- tray trap (RequestPlaceTray, DefenseService.place with it `bought`); a Fresh one sold goes back to the tray
-- (DefenseService.setTrayReturn). No reroll is sold for Robux, and no weapons are sold. At a stall a player may also
-- buy a locked trap for good with Cogs (RequestBuyUnlock, Common.Unlocks: saved in the profile); it goes in their
-- loadout (LoadoutService.equipBought). Not in the range, training or the tutorial (ShopRules.ATTR.SellsUnlocks).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseService = require(script.Parent.DefenseService)
local EconomyService = require(script.Parent.EconomyService)
local LoadoutService = require(script.Parent.LoadoutService)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PlayerService = require(script.Parent.PlayerService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Unlocks = require(ServerScriptService.Common.Unlocks)
local Validate = require(ReplicatedStorage.Shared.Validate)

type Item = ShopRules.Item

export type Shop = {
	-- Offer index -> item; bought ones are nil.
	offers: { [number]: Item },
	rerolls: number,
	-- Tray spot -> item; empty ones are nil.
	tray: { [number]: Item },
}

-- What the shop needs from the match: the Core's HP and max HP, healing it, and the wave whose build phase it is.
export type Run = {
	coreHp: () -> number,
	coreMaxHp: () -> number,
	healCore: (amount: number) -> (),
	-- Whether a player may place a tray trap now (build or combat phase).
	canPlace: (player: Player) -> boolean,
	wave: () -> number,
}

local ShopService = {}

local shops: { [Player]: Shop } = {}
-- Player -> the offers rolled before their unlocks loaded (starter forms only), rolled again once they load.
local blind: { [Player]: { [number]: Item } } = {}
local random = Random.new()
-- Set offers instead of random ones (the tutorial match: TutorialService.offers), or nil.
local curated: ((Player) -> { [number]: Item })? = nil
-- Wave number of the current build phase (set by `start`).
local waveOf: () -> number = function()
	return 1
end

local function publish(player: Player, shop: Shop)
	for index = 1, Config.SHOP_OFFERS do
		local offer = shop.offers[index]
		player:SetAttribute(ShopRules.offerAttr(index), if offer then ShopRules.encode(offer) else nil)
	end
	for index = 1, Config.SHOP_TRAY do
		local item = shop.tray[index]
		player:SetAttribute(ShopRules.trayAttr(index), if item then ShopRules.encode(item) else nil)
	end
	player:SetAttribute(ShopRules.ATTR.Rerolls, shop.rerolls)
end

-- New offers, avoiding the forms in `avoid` where possible.
local function roll(player: Player, avoid: { string }): { [number]: Item }
	if curated then
		return curated(player)
	end
	local unlocks = UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks))
	local offers = ShopRules.roll(avoid, unlocks, Config.SHOP_OFFERS, waveOf(), random)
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
			-- Still the same offers (no reroll or new build phase since): roll the ones not bought yet again.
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

local function cloneItems(items: { [number]: Item }): { [number]: Item }
	local copy = {}
	for index, item in items do
		copy[index] = { id = item.id, tier = item.tier }
	end
	return copy
end

-- Whether this match sells permanent trap unlocks.
local function sellsUnlocks(): boolean
	local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
	return curated == nil and not (state and state:GetAttribute(MatchRules.ATTR.Range) == true)
end

-- A copy of `player`'s shop (to keep for a rejoin), or nil.
function ShopService.saved(player: Player): Shop?
	local shop = shops[player]
	return if shop
		then { offers = cloneItems(shop.offers), rerolls = shop.rerolls, tray = cloneItems(shop.tray) }
		else nil
end

-- Gives `player` an empty shop, or the tray of the `saved` one they had (and its offers and rerolls too when
-- `sameBuild`: back in the same build phase); stock it with `restock` otherwise. Call after LoadoutService.add.
function ShopService.add(player: Player, saved: Shop?, sameBuild: boolean?)
	if not shops[player] then
		local shop: Shop = {
			offers = if saved and sameBuild then cloneItems(saved.offers) else {},
			rerolls = if saved and sameBuild then saved.rerolls else 0,
			tray = if saved then cloneItems(saved.tray) else {},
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
		for index = 1, Config.SHOP_TRAY do
			player:SetAttribute(ShopRules.trayAttr(index), nil)
		end
		player:SetAttribute(ShopRules.ATTR.Rerolls, nil)
	end
end

-- Every shop offers `offers(player)` from now on instead of random ones (the tutorial match: nothing left to
-- chance). Call before players join.
function ShopService.curate(offers: (Player) -> { [number]: Item })
	curated = offers
end

-- Fresh offers and rerolls for a new build phase (the tray stays).
function ShopService.restock(player: Player)
	local shop = shops[player]
	if shop then
		shop.offers = roll(player, {})
		shop.rerolls = 0
		publish(player, shop)
	end
end

-- Puts `id` at `tier` in a free tray spot of `player`'s; true when there was one.
local function intoTray(player: Player, id: string, tier: number): boolean
	local shop = shops[player]
	local spot = shop and ShopRules.freeSpot(shop.tray)
	if not shop or not spot then
		return false
	end
	shop.tray[spot] = { id = id, tier = tier }
	publish(player, shop)
	return true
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
	waveOf = run.wave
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
	DefenseService.setTrayReturn(intoTray)

	RemoteService.listen("RequestBuyOffer", { Validate.integer(1, Config.SHOP_OFFERS) }, function(player, index)
		local shop = shops[player]
		if not shop or not atStall(player) then
			return
		end
		local offer = shop.offers[index :: number]
		if
			ShopRules.buyProblem(offer, shop.tray, EconomyService.get(player))
			or not offer
			or not EconomyService.spend(
				player,
				ShopRules.price(offer.id, offer.tier),
				Enum.AnalyticsEconomyTransactionType.Shop,
				`Shop:{offer.id}:{offer.tier}`
			)
		then
			return
		end
		shop.offers[index :: number] = nil
		intoTray(player, offer.id, offer.tier)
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
			table.insert(current, offer.id)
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

	RemoteService.listen("RequestPlaceTray", {
		Validate.integer(1, Config.SHOP_TRAY),
		Validate.integer(1, BuildRules.MAX_GRIDS),
		Validate.integer(0, BuildRules.MAX_CELLS),
		Validate.integer(0, BuildRules.MAX_CELLS),
		Validate.integer(0, 3),
	}, function(player, spot, gridIndex, x, z, rotation)
		local shop = shops[player]
		local item = shop and shop.tray[spot :: number]
		if not shop or not item or not run.canPlace(player) then
			return
		end
		local placed = DefenseService.place(
			player,
			item.id,
			gridIndex :: number,
			x :: number,
			z :: number,
			rotation :: number,
			nil,
			{ tier = item.tier, price = ShopRules.price(item.id, item.tier) }
		)
		if placed then
			shop.tray[spot :: number] = nil
			publish(player, shop)
		end
	end)
end

return ShopService
