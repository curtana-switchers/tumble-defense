--!strict
-- Each match player's shop (ShopRules): Config.SHOP_OFFERS offers per build phase (`restock`), each a trap rental or
-- a good, set as player attributes (ShopRules.offerAttr, ShopRules.ATTR.Rerolls). At a shop stall, any time in the
-- run but a buy-in or the end (combat too), a player rents a trap offer into a loadout slot of theirs for the rest of the run (RequestRentOffer,
-- LoadoutService.rent), buys a good offer (RequestBuyGood: a potion or kit into their tray, ShopRules.trayAttr; the
-- Core Patch heals the team's Core at once, once a round (a build phase and its wave), ShopRules.patchCost rising each one this run; state
-- folder ShopRules.ATTR.Patches/PatchWave) or rerolls the offers (RequestRerollShop, ShopRules.rerollCost rising
-- each time), paying coins (EconomyService). Any time they fight or build (Run.canUse), alive, they use a good from
-- their tray (RequestUseGood, ShopRules.useProblem): a potion heals or buffs (BuffService: until the current
-- wave's combat ends, or the next one's in a build phase; Greater ones for the run), a Repair Kit repairs their
-- (or the team's) defenses for nothing (DefenseService.repairAll), the Barricade Bundle makes their next Barricades free
-- (DefenseService.giveFreeBarricades), Auto Repair turns `autoRepair` on for the run (repairing at once, then as each
-- build phase starts, `newRound`; coins still paid), a helper good (Speed Boots, Regen Tonic, Overclock) gives its
-- Robux helper's effect (`helpers`, set by OfferService). At a stall (not in the tutorial) a player takes goods from their
-- saved stock into a free tray slot (RequestWithdrawStock, StockRules.withdrawProblem; Common.Stock), marked as
-- stocked, or puts one back (RequestDepositStock); a stocked good leaves the stock only when it's used, so one unused
-- at the run's end stays stocked. Stock bought with Cogs or crates sells at a stall too (Stock.allow), and goes
-- straight into free tray slots (Stock.onBought). The tray is
-- kept through a rejoin. No reroll is sold for Robux, and no
-- weapons are sold. At a stall a player may also buy a locked trap or weapon for good with Cogs (RequestBuyUnlock,
-- Common.Unlocks: saved in the profile) or Robux (Common.RobuxUnlocks); it goes in their loadout (LoadoutService.equipBought; a
-- shop offer into the slot they picked). Not in the range,
-- the tutorial or a Challenge (ShopRules.ATTR.SellsUnlocks), whose shop sells goods only. A Competitive run
-- (MatchRules.kindOf, the Challenges among them) has no Robux in it: no stock, Robux unlocks or Starter Pack at a stall.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BuffService = require(script.Parent.BuffService)
local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseService = require(script.Parent.DefenseService)
local EconomyService = require(script.Parent.EconomyService)
local LoadoutService = require(script.Parent.LoadoutService)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local ModifierRules = require(ReplicatedStorage.Shared.ModifierRules)
local PlayerService = require(script.Parent.PlayerService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local RobuxUnlocks = require(ServerScriptService.Common.RobuxUnlocks)
local StarterPack = require(ServerScriptService.Common.StarterPack)
local Stock = require(ServerScriptService.Common.Stock)
local StockRules = require(ReplicatedStorage.Shared.StockRules)
local ShopFunnel = require(ServerScriptService.Common.ShopFunnel)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Unlocks = require(ServerScriptService.Common.Unlocks)
local Validate = require(ReplicatedStorage.Shared.Validate)

type Offers = { [number]: string }

export type Shop = {
	-- Offer index -> trap form or good; bought ones are nil.
	offers: Offers,
	rerolls: number,
	-- Tray slot -> good; empty ones are nil.
	tray: { [number]: string },
	-- Tray slots holding a good taken from the saved stock.
	stocked: { [number]: boolean },
	-- Auto Repair on for the run.
	autoRepair: boolean,
	-- Run-long goods bought this run: never offered to this player again.
	once: { string },
}

-- What the shop needs from the match: the Core's HP and max HP, healing it, the wave whose build phase it is, and
-- whether a player may use a good now (fighting or building, in the match).
export type Run = {
	coreHp: () -> number,
	coreMaxHp: () -> number,
	healCore: (amount: number) -> (),
	wave: () -> number,
	canUse: (player: Player) -> boolean,
}

local ShopService = {}

local shops: { [Player]: Shop } = {}
-- Player -> the offers rolled before their unlocks loaded (starter forms only), rolled again once they load.
local blind: { [Player]: Offers } = {}
local random = Random.new()
-- Set offers instead of random ones (the tutorial match: TutorialService.offers), or nil.
local curated: ((Player) -> Offers)? = nil
-- The test range's shop: goods only, free, never sold out (ShopRules.ATTR.Free; set by `start`).
local free = false
-- Whether the Core is hurt now (set by `start`), so the Core Patch may be offered.
local coreHurt: () -> boolean = function()
	return false
end

local function publish(player: Player, shop: Shop)
	for index = 1, Config.SHOP_OFFERS do
		local offer = shop.offers[index]
		player:SetAttribute(ShopRules.offerAttr(index), offer)
	end
	player:SetAttribute(ShopRules.ATTR.Rerolls, shop.rerolls)
	for slot = 1, Config.TRAY_SLOTS do
		player:SetAttribute(ShopRules.trayAttr(slot), shop.tray[slot])
		player:SetAttribute(ShopRules.trayStockAttr(slot), if shop.stocked[slot] then true else nil)
	end
	player:SetAttribute(ShopRules.ATTR.AutoRepair, if shop.autoRepair then true else nil)
end

-- The goods in `shop`'s stocked tray slots.
local function taken(shop: Shop): { [number]: string }
	local goods = {}
	for slot, good in shop.tray do
		if shop.stocked[slot] then
			goods[slot] = good
		end
	end
	return goods
end

-- Empties tray slot `slot` of `shop`.
local function emptySlot(shop: Shop, slot: number)
	shop.tray[slot] = nil
	shop.stocked[slot] = nil
end

-- Whether this is a Challenge run: everyone plays its loadout, so goods only and no unlocks.
local function challenge(): boolean
	local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
	return state ~= nil and state:GetAttribute(ChallengeRules.ATTR) ~= nil
end

-- Whether this is a Competitive run (MatchRules.ATTR.RunKind): no stock, Robux unlocks or Starter Pack.
local function competitive(): boolean
	local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
	return state ~= nil and state:GetAttribute(MatchRules.ATTR.RunKind) == "Competitive"
end

-- New offers, avoiding the ones in `avoid` where possible.
local function roll(player: Player, avoid: { string }): Offers
	if curated then
		return curated(player)
	end
	if free then
		local own = shops[player]
		return ShopRules.freeOffers(if own then own.rerolls else 0, Config.SHOP_OFFERS)
	end
	local unlocks = UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks))
	local own = shops[player]
	local offers = ShopRules.roll(
		avoid,
		unlocks,
		LoadoutService.slotsOf(player) or {},
		Config.SHOP_OFFERS,
		random,
		coreHurt(),
		if own then own.once else {},
		challenge()
	)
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

-- The tutorial's staged unlocks (TutorialActions.buyStaged): true when it handled the buy.
local stagedBuy: ((player: Player, id: string) -> boolean)? = nil
function ShopService.onStaged(handler: (player: Player, id: string) -> boolean)
	stagedBuy = handler
end

-- Whether this match sells permanent trap unlocks.
local function sellsUnlocks(): boolean
	local state = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
	return curated == nil and not challenge() and not (state and state:GetAttribute(MatchRules.ATTR.Range) == true)
end

-- A copy of `player`'s shop (to keep for a rejoin), or nil.
function ShopService.saved(player: Player): Shop?
	local shop = shops[player]
	return if shop
		then {
			offers = table.clone(shop.offers),
			rerolls = shop.rerolls,
			tray = table.clone(shop.tray),
			stocked = table.clone(shop.stocked),
			autoRepair = shop.autoRepair,
			once = table.clone(shop.once),
		}
		else nil
end

-- Gives `player` an empty shop, or the offers and rerolls of the `saved` one they had when `sameBuild` (back in
-- the same round, build time or combat; its tray in any case); stock it with `restock` otherwise. Call after LoadoutService.add.
function ShopService.add(player: Player, saved: Shop?, sameBuild: boolean?)
	if not shops[player] then
		local shop: Shop = {
			offers = if saved and sameBuild then table.clone(saved.offers) else {},
			rerolls = if saved and sameBuild then saved.rerolls else 0,
			tray = if saved then table.clone(saved.tray) else {},
			stocked = if saved then table.clone(saved.stocked) else {},
			autoRepair = if saved then saved.autoRepair else false,
			once = if saved then table.clone(saved.once) else {},
		}
		shops[player] = shop
		publish(player, shop)
		player:SetAttribute(ShopRules.ATTR.SellsUnlocks, sellsUnlocks())
		DefenseService.showFree(player)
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
		for slot = 1, Config.TRAY_SLOTS do
			player:SetAttribute(ShopRules.trayAttr(slot), nil)
			player:SetAttribute(ShopRules.trayStockAttr(slot), nil)
		end
		player:SetAttribute(ShopRules.ATTR.AutoRepair, nil)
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

-- How a helper good (Config.GOODS `helper`) is used: `blocked` says it is on already for the player (or as strong
-- from gear), `grant` gives the Robux helper's effect. Set by OfferService, which owns the helpers.
export type HelperHooks = {
	blocked: (player: Player, key: string) -> boolean,
	grant: (player: Player, key: string) -> (),
}
local helperHooks: HelperHooks? = nil
function ShopService.helpers(hooks: HelperHooks)
	helperHooks = hooks
end

-- Turns `player`'s Auto Repair on for the run and repairs their defenses now (coins still paid). False when it was
-- on already or they have no shop.
function ShopService.enableAutoRepair(player: Player): boolean
	local shop = shops[player]
	if not shop or shop.autoRepair then
		return false
	end
	shop.autoRepair = true
	publish(player, shop)
	DefenseService.repairAll(player)
	return true
end

-- A new round's build time starts: each player with Auto Repair on gets their defenses repaired (coins still paid,
-- cheapest first while they last).
function ShopService.newRound()
	for player, shop in shops do
		if shop.autoRepair then
			DefenseService.repairAll(player)
		end
	end
end

-- True when `player` may use a stall now: shopping is open and they are near one (false before `start`).
local atStall: (player: Player) -> boolean = function()
	return false
end
-- True when `player` may shop now anywhere: the Loadout tab's unlocks, which C opens away from a stall too
-- (user 2026-11-16). False before `start`.
local shopTime: (player: Player) -> boolean = function(_player: Player)
	return false
end

-- `canShop(player)` says whether a player may shop right now (build time or combat, in the match); `stalls` are the shop
-- stalls' middles (MapService.getShops); `state` the match state folder; `run` the Core and wave. Call once.
function ShopService.start(canShop: (player: Player) -> boolean, stalls: { Vector3 }, state: Instance, run: Run)
	local patches = 0
	state:SetAttribute(ShopRules.ATTR.Patches, patches)
	free = state:GetAttribute(MatchRules.ATTR.Range) == true
	state:SetAttribute(ShopRules.ATTR.Free, free)
	coreHurt = function()
		return run.coreHp() < run.coreMaxHp()
	end
	shopTime = canShop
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
				ShopRules.rentCost(offer :: string),
				Enum.AnalyticsEconomyTransactionType.Shop,
				`Rent:{offer}`
			)
		then
			return
		end
		ShopFunnel.bought(player, "Coins")
		shop.offers[index :: number] = nil
		publish(player, shop)
		LoadoutService.rent(player, slot :: number, offer)
	end)
	RemoteService.listen("RequestDiscardRental", { Validate.integer(1, Config.LOADOUT_SLOTS) }, function(player, slot)
		if shops[player] and atStall(player) then
			LoadoutService.discard(player, slot :: number)
		end
	end)

	-- The tutorial's shop lesson sells its staged forms too (starter forms, so not in UNLOCKABLE).
	local buyable = table.clone(ShopRules.UNLOCKABLE)
	for _, id in Config.TUTORIAL_MATCH.shop.forms do
		if not table.find(buyable, id) then
			table.insert(buyable, id)
		end
	end
	RemoteService.listen(
		"RequestBuyUnlock",
		{ Validate.oneOf(buyable), Validate.optional(Validate.integer(1, Config.LOADOUT_SLOTS)) },
		function(player, id, slot)
			if shops[player] and atStall(player) and stagedBuy and stagedBuy(player, id :: string) then
				return
			end
			if shops[player] and sellsUnlocks() and shopTime(player) and Unlocks.unlock(player, id :: string) then
				LoadoutService.equipBought(player, id :: string, slot :: number?)
			end
		end
	)
	-- Robux unlocks sell where Cog ones do (the shop's Loadout tab, where the match sells unlocks).
	RobuxUnlocks.allow(function(player, id)
		return shops[player] ~= nil
			and sellsUnlocks()
			and not competitive()
			and shopTime(player)
			and table.find(ShopRules.UNLOCKABLE, id) ~= nil
	end)
	-- Bought there, it goes in the loadout as a Cog unlock does.
	RobuxUnlocks.onBought(function(player, id)
		if shops[player] and sellsUnlocks() and not competitive() then
			LoadoutService.equipBought(player, id)
		end
	end)

	-- Stock sells at any stall but the tutorial's, a Competitive run's or the test range's (its goods are free, so a
	-- stocked one would be spent for nothing).
	Stock.allow(function(player)
		return shops[player] ~= nil and curated == nil and not competitive() and not free and atStall(player)
	end)
	-- Puts one of good `id` from `player`'s saved stock into a free tray slot (marked stocked); false when it can't.
	local function withdraw(player: Player, id: string): boolean
		local shop = shops[player]
		local stock = Stock.of(player)
		if
			not shop
			or not stock
			or curated
			or competitive()
			or free
			or StockRules.withdrawProblem(id, stock, shop.tray, taken(shop))
		then
			return false
		end
		local slot = ShopRules.freeTraySlot(shop.tray) :: number
		shop.tray[slot] = id
		shop.stocked[slot] = true
		publish(player, shop)
		return true
	end
	RemoteService.listen("RequestWithdrawStock", { Validate.oneOf(StockRules.STOCKABLE) }, function(player, id)
		if atStall(player) then
			withdraw(player, id :: string)
		end
	end)
	-- Stock bought mid-run goes straight into the tray while there's room (user 2026-11-15); Second Chance stays in
	-- the stock for the defeat screen.
	Stock.onBought(function(player, goods)
		for _, id in goods do
			if Config.GOODS[id].secondChance then
				continue
			elseif not withdraw(player, id) then
				return
			end
		end
	end)
	RemoteService.listen("RequestDepositStock", { Validate.integer(1, Config.TRAY_SLOTS) }, function(player, slot)
		local shop = shops[player]
		if not shop or not atStall(player) or not shop.stocked[slot :: number] then
			return
		end
		emptySlot(shop, slot :: number)
		publish(player, shop)
	end)

	-- The Starter Pack sells there too, its forms into the loadout the same way.
	StarterPack.allow(function(player)
		return shops[player] ~= nil and sellsUnlocks() and not competitive() and shopTime(player)
	end)
	StarterPack.onBought(function(player, forms)
		if shops[player] and sellsUnlocks() and not competitive() then
			for _, id in forms do
				if table.find(ShopRules.UNLOCKABLE, id) then
					LoadoutService.equipBought(player, id)
				end
			end
		end
	end)

	RemoteService.listen("RequestRerollShop", {}, function(player)
		local shop = shops[player]
		local cost = shop and ShopRules.rerollCost(shop.rerolls, free)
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
		-- Counted first: a free shop's next offers go by it.
		shop.rerolls += 1
		shop.offers = roll(player, current)
		publish(player, shop)
	end)

	RemoteService.listen("RequestBuyGood", { Validate.integer(1, Config.SHOP_OFFERS) }, function(player, index)
		local shop = shops[player]
		if not shop or not atStall(player) then
			return
		end
		local offer = shop.offers[index :: number]
		local wave = run.wave()
		if
			not offer
			or ShopRules.goodProblem(
				offer,
				shop.tray,
				if free then math.huge else EconomyService.get(player),
				wave,
				state:GetAttribute(ShopRules.ATTR.PatchWave) :: number?,
				run.coreHp(),
				run.coreMaxHp(),
				patches
			)
			or not EconomyService.spend(
				player,
				ShopRules.price(offer, patches, free),
				Enum.AnalyticsEconomyTransactionType.Shop,
				`Good:{offer}`
			)
		then
			return
		end
		ShopFunnel.bought(player, "Coins")
		if not free then
			shop.offers[index :: number] = nil
		end
		if offer == "CorePatch" then
			patches += 1
			state:SetAttribute(ShopRules.ATTR.Patches, patches)
			state:SetAttribute(ShopRules.ATTR.PatchWave, wave)
			run.healCore(Config.CORE_PATCH.hp)
		else
			shop.tray[ShopRules.freeTraySlot(shop.tray) :: number] = offer
			local buff = Config.GOODS[offer].buff
			if buff and buff.lasts == "Run" then
				table.insert(shop.once, offer)
			end
		end
		publish(player, shop)
	end)

	RemoteService.listen("RequestUseGood", { Validate.integer(1, Config.TRAY_SLOTS) }, function(player, slot)
		local shop = shops[player]
		local humanoid = PlayerService.getAlive(player)
		if not shop or not humanoid or not run.canUse(player) then
			return
		end
		local good = shop.tray[slot :: number]
		local stats = if good then Config.GOODS[good] else nil
		if not good or not stats then
			return
		end
		-- Whose defenses its repair fixes: the player's, or the whole team's (a departed player's too).
		local team = stats.repair == "Team"
		local repairable = if stats.repair then (DefenseService.repairAllCost(player, team)) else 0
		local buff = stats.buff
		local strongest = if buff then BuffService.strongest(player, buff.kind, ModifierRules.groupOf(good)) else 0
		local helper = stats.helper
		local helperOn = helper ~= nil and (helperHooks == nil or helperHooks.blocked(player, helper))
		if
			ShopRules.useProblem(
				good,
				humanoid.Health,
				humanoid.MaxHealth,
				repairable,
				strongest,
				shop.autoRepair,
				helperOn
			)
			-- A stocked good leaves the saved stock now.
			or (shop.stocked[slot :: number] and not Stock.consume(player, good))
		then
			return
		end
		emptySlot(shop, slot :: number)
		publish(player, shop)
		if stats.autoRepair then
			ShopService.enableAutoRepair(player)
		end
		if helper and helperHooks then
			helperHooks.grant(player, helper)
		end
		if stats.heal then
			humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + stats.heal)
		end
		if buff then
			BuffService.add(player, good, buff.kind, buff.value, nil, buff.lasts == "Round")
		end
		if stats.repair then
			DefenseService.repairAll(player, true, team)
		end
		if stats.barricades then
			DefenseService.giveFreeBarricades(player, stats.barricades)
		end
	end)
end

return ShopService
