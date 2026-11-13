--!strict
-- Each player's wallet for this match, shown to clients as the player's BuildRules.ATTR.Coins. Players start
-- with Config.START_COINS; every kill pays all players in the match an equal share (BuildRules.share).
-- Every coin in and out is an Analytics economy event. Kill and Juggle shares come too often to log one by
-- one, so they add up per player and go out on `flush` (each wave's end) or before that player's next spend.
-- Coins in and out also go to the match stats (StatsService); sell and repair refunds count as less spent.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Analytics = require(ServerScriptService.Common.Analytics)
local ArmorRules = require(ReplicatedStorage.Shared.ArmorRules)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Products = require(ReplicatedStorage.Shared.Products)
local StatsService = require(script.Parent.StatsService)

local ATTR = BuildRules.ATTR
local SOURCE = Enum.AnalyticsEconomyFlowType.Source
local SINK = Enum.AnalyticsEconomyFlowType.Sink
local GAMEPLAY = Enum.AnalyticsEconomyTransactionType.Gameplay

local EconomyService = {}

local wallets: { [Player]: number } = {}
-- Player -> sku -> shared coins not logged yet.
local pending: { [Player]: { [string]: number } } = {}
-- Refunds for players who had left (`refund`), by UserId and sku, paid when they rejoin.
local owedRefunds: { [number]: { [string]: number } } = {}
-- Players paid the VIP pass's run-start coins this run, by UserId.
local vipPaid: { [number]: true } = {}
-- Whether this match pays VIP start coins (`noVipCoins`).
local vipCoins = true

local function set(player: Player, coins: number)
	wallets[player] = coins
	player:SetAttribute(ATTR.Coins, coins)
end

local function flushPlayer(player: Player)
	local owed = pending[player]
	if not owed then
		return
	end
	pending[player] = nil
	for sku, coins in owed do
		Analytics.coins(player, SOURCE, coins, wallets[player] or 0, GAMEPLAY, sku)
	end
end

-- This match pays no VIP start coins (a Weekly Challenge run: the same for everyone). Call before players join.
function EconomyService.noVipCoins()
	vipCoins = false
end

-- Opens `player`'s wallet with Config.START_COINS, or with `coins` they had before (rejoining), plus any refunds
-- owed since they left. A VIP pass owner starting the run gets Config.VIP_COINS more, once a run, also when the pass
-- lookup lands or the pass is bought later (Products.passAttr, set by Marketplace); not after `noVipCoins`.
function EconomyService.add(player: Player, coins: number?)
	if coins then
		set(player, coins)
		local owed: { [string]: number } = owedRefunds[player.UserId] or {}
		owedRefunds[player.UserId] = nil
		for sku, amount in owed do
			EconomyService.give(player, amount, sku)
		end
		return
	end
	set(player, Config.START_COINS)
	Analytics.coins(player, SOURCE, Config.START_COINS, Config.START_COINS, GAMEPLAY, "StartCoins")
	if not vipCoins then
		return
	end
	local attr = Products.passAttr("Vip")
	local function payVip()
		if player:GetAttribute(attr) == true and not vipPaid[player.UserId] and wallets[player] then
			vipPaid[player.UserId] = true
			EconomyService.give(player, Config.VIP_COINS, "VipCoins")
		end
	end
	player:GetAttributeChangedSignal(attr):Connect(payVip)
	payVip()
end

function EconomyService.remove(player: Player)
	flushPlayer(player)
	wallets[player] = nil
	player:SetAttribute(ATTR.Coins, nil)
end

function EconomyService.get(player: Player): number
	return wallets[player] or 0
end

-- Gives `player` `coins` for `sku` (what paid them, e.g. "Sell"), a Gameplay transaction unless `transaction`
-- says otherwise (IAP for products). False when they have no wallet.
function EconomyService.give(
	player: Player,
	coins: number,
	sku: string,
	transaction: Enum.AnalyticsEconomyTransactionType?
): boolean
	if not wallets[player] then
		return false
	end
	if coins > 0 then
		set(player, wallets[player] + coins)
		local refund = string.find(sku, "^Sell:") or string.find(sku, "^RepairRefund:")
		if refund then
			StatsService.add(player, "coinsSpent", -coins)
		else
			StatsService.add(player, "coinsEarned", coins)
		end
		Analytics.coins(player, SOURCE, coins, wallets[player], transaction or GAMEPLAY, sku)
	end
	return true
end

-- Gives `player` back `coins` they paid for `sku` (a repair that didn't happen): now, or when they rejoin if they
-- left.
function EconomyService.refund(player: Player, coins: number, sku: string)
	-- A payer who left and came back is a new Player object.
	player = Players:GetPlayerByUserId(player.UserId) or player
	if coins > 0 and not EconomyService.give(player, coins, sku) then
		local owed = owedRefunds[player.UserId] or {}
		owed[sku] = (owed[sku] or 0) + coins
		owedRefunds[player.UserId] = owed
	end
end

-- Takes `coins` from the player's wallet for `sku` (what was bought, e.g. "Place:SpringPad"). False (and
-- nothing taken) when they can't afford it.
function EconomyService.spend(
	player: Player,
	coins: number,
	transaction: Enum.AnalyticsEconomyTransactionType,
	sku: string
): boolean
	local wallet = wallets[player]
	if not wallet or coins < 0 or wallet < coins then
		return false
	end
	flushPlayer(player)
	set(player, wallet - coins)
	StatsService.add(player, "coinsSpent", coins)
	Analytics.coins(player, SINK, coins, wallet - coins, transaction, sku)
	return true
end

-- Pays every player in `players` their share of `coins` for `sku` ("Kills", "Juggle"), logged on `flush`.
-- Returns the share.
function EconomyService.payShared(coins: number, players: { Player }, sku: string): number
	local share = BuildRules.share(coins, #players)
	if share <= 0 then
		return 0
	end
	for _, player in players do
		if wallets[player] then
			set(player, wallets[player] + share)
			StatsService.add(player, "coinsEarned", share)
			local owed = pending[player] or {}
			pending[player] = owed
			owed[sku] = (owed[sku] or 0) + share
		end
	end
	return share
end

-- Pays every player in `players` their share of a kill worth `reward` (its EnemyStats.reward) that spawned with
-- `armored` armor pieces, raised by its Combo Multiplier, on stage `stage` (MatchRules.killCoins). Returns the share.
function EconomyService.payKill(
	reward: number,
	armored: number,
	multiplier: number,
	stage: number,
	players: { Player }
): number
	local coins = MatchRules.killCoins(ArmorRules.reward(reward, armored) * multiplier, stage)
	return EconomyService.payShared(coins, players, "Kills")
end

-- Logs every player's shared coins not logged yet.
function EconomyService.flush()
	for player in pending do
		flushPlayer(player)
	end
end

return EconomyService
