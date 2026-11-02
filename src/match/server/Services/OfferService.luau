--!strict
-- The match's contextual offers (Offers). Clients report moments (RequestOfferMoment, OfferRules.MOMENTS) and
-- the server shows the offer when it fits: the Coin Pouch when a build-phase action was refused for coins,
-- Speed Boots when a player without them opens the shop (and at the first build phase, `onBuild`).
-- RequestTakeOffer prompts one of the showing offer's products (Marketplace); their receipts grant:
-- CoinPouch coins for the buyer, TeamPouch the same for every player in the match (OfferRules.pouchCoins),
-- SpeedBoots a Speed buff (Config.SPEED_BOOTS) for the run and the player's SpeedBoots attribute.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BuffService = require(script.Parent.BuffService)
local Config = require(ReplicatedStorage.Shared.Config)
local EconomyService = require(script.Parent.EconomyService)
local Marketplace = require(ServerScriptService.Common.Marketplace)
local OfferRules = require(ReplicatedStorage.Shared.OfferRules)
local Offers = require(ServerScriptService.Common.Offers)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

local IAP = Enum.AnalyticsEconomyTransactionType.IAP
local BOOTS_SOURCE = "SpeedBoots"

-- What the offers need from the match: its players, phase and wave.
export type Match = {
	players: () -> { Player },
	phase: () -> Types.MatchPhase,
	wave: () -> number,
}

local OfferService = {}

local match: Match

-- In the match while it still runs: after the end, receipts aren't granted, so Roblox keeps them.
local function inMatch(player: Player): boolean
	return match.phase() ~= "Ended" and table.find(match.players(), player) ~= nil
end

local function wearsBoots(player: Player): boolean
	return player:GetAttribute(OfferRules.ATTR.SpeedBoots) == true
end
OfferService.wearsBoots = wearsBoots

-- Whether offer `key` suits `player` right now.
local function suits(player: Player, key: string): boolean
	if not inMatch(player) or match.phase() ~= "Build" then
		return false
	elseif key == "SpeedBoots" then
		-- Not for anyone already as fast (boots on, or a stronger Speed buff).
		return not wearsBoots(player) and BuffService.get(player, "Speed") < Config.SPEED_BOOTS
	end
	return true
end

local function showIfSuits(player: Player, key: string)
	if suits(player, key) then
		Offers.show(player, key)
	end
end

-- A new build phase: the first one offers Speed Boots.
function OfferService.onBuild(players: { Player }, wave: number)
	if wave == 1 then
		for _, player in players do
			showIfSuits(player, "SpeedBoots")
		end
	end
end

-- Back in the match (rejoining) with Speed Boots bought before; their buff comes back through BuffService.
function OfferService.add(player: Player, boots: boolean)
	player:SetAttribute(OfferRules.ATTR.SpeedBoots, if boots then true else nil)
end

function OfferService.remove(player: Player)
	player:SetAttribute(OfferRules.ATTR.SpeedBoots, nil)
end

-- Call once.
function OfferService.start(context: Match)
	match = context
	local moments: { string } = {}
	for moment in OfferRules.MOMENTS do
		table.insert(moments, moment :: string)
	end
	local products: { string } = {}
	for key in Config.PRODUCTS do
		table.insert(products, key)
	end

	RemoteService.listen("RequestOfferMoment", { Validate.oneOf(moments) }, function(player, moment)
		showIfSuits(player, OfferRules.MOMENTS[moment :: string])
	end)

	RemoteService.listen("RequestTakeOffer", { Validate.oneOf(products) }, function(player, product)
		local key = player:GetAttribute(OfferRules.ATTR.Offer)
		if
			typeof(key) ~= "string"
			or not table.find(OfferRules.products(key), product :: string)
			or (product == "SpeedBoots" and wearsBoots(player))
			or not inMatch(player)
			or not Offers.take(player, key)
		then
			return
		end
		Marketplace.prompt(player, product :: string)
	end)

	Marketplace.onPurchase("CoinPouch", function(player)
		return inMatch(player) and EconomyService.give(player, OfferRules.pouchCoins(match.wave()), "CoinPouch", IAP)
	end)

	Marketplace.onPurchase("TeamPouch", function(player)
		if not inMatch(player) then
			return false
		end
		local coins = OfferRules.pouchCoins(match.wave())
		for _, teammate in match.players() do
			EconomyService.give(teammate, coins, "TeamPouch", IAP)
		end
		return true
	end)

	Marketplace.onPurchase("SpeedBoots", function(player)
		if not inMatch(player) then
			return false
		end
		BuffService.add(player, BOOTS_SOURCE, "Speed", Config.SPEED_BOOTS)
		player:SetAttribute(OfferRules.ATTR.SpeedBoots, true)
		return true
	end)
end

return OfferService
