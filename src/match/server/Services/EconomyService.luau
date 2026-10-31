--!strict
-- Each player's wallet for this match, shown to clients as the player's BuildRules.ATTR.Coins. Players start
-- with Config.START_COINS; every kill pays all players in the match an equal share (BuildRules.share).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ArmorRules = require(ReplicatedStorage.Shared.ArmorRules)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = BuildRules.ATTR

local EconomyService = {}

local wallets: { [Player]: number } = {}

local function set(player: Player, coins: number)
	wallets[player] = coins
	player:SetAttribute(ATTR.Coins, coins)
end

function EconomyService.add(player: Player)
	set(player, Config.START_COINS)
end

function EconomyService.remove(player: Player)
	wallets[player] = nil
	player:SetAttribute(ATTR.Coins, nil)
end

function EconomyService.get(player: Player): number
	return wallets[player] or 0
end

function EconomyService.give(player: Player, coins: number)
	if wallets[player] and coins > 0 then
		set(player, wallets[player] + coins)
	end
end

-- Takes `coins` from the player's wallet. False (and nothing taken) when they can't afford it.
function EconomyService.spend(player: Player, coins: number): boolean
	local wallet = wallets[player]
	if not wallet or coins < 0 or wallet < coins then
		return false
	end
	set(player, wallet - coins)
	return true
end

-- Pays every player in `players` their share of `coins`.
function EconomyService.payShared(coins: number, players: { Player })
	local share = BuildRules.share(coins, #players)
	for _, player in players do
		EconomyService.give(player, share)
	end
end

-- Pays every player in `players` their share of a `kind` kill that spawned with `armored` armor pieces.
function EconomyService.payKill(kind: Types.EnemyKind, armored: number, players: { Player })
	EconomyService.payShared(ArmorRules.reward(Config.ENEMIES[kind].reward, armored), players)
end

return EconomyService
