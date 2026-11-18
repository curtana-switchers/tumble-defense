--!strict
-- The match's contextual offers (Offers). Clients report moments (RequestOfferMoment, OfferRules.MOMENTS) and
-- the server shows the offer when it fits: the Coin Pouch when a build-phase action was refused for coins,
-- Speed Boots when a player without them opens the shop (and at the first build phase, `onBuild`), Overclock in
-- the build phase before a boss wave (`onBuild`) and once per run when the Core gets low in combat (`onCoreHp`),
-- Auto Repair at a build phase's start to a player without it, with Config.AUTO_REPAIR.minDefenses of their own
-- defenses to fix and the coins for all of them (`onBuild`), the Regen Tonic the first time in a run a player's HP falls to
-- Config.REGEN_TONIC.low (PlayerService.onHurt).
-- No offer shows in combat (user 2026-11-07: they interrupt play): one that comes up then waits for the next build
-- phase (`held`, shown first there), and one still showing closes when combat starts.
-- An offer shows as a badge (OfferBadge: a dot on the shop preview and the shop's Robux tab, user 2026-11-14), not a
-- card. RequestBuyHelper prompts any helper (OfferRules.HELPERS) from the shop's Robux tab, wherever the match sells
-- them (the state folder's Helpers attribute); bought while its offer shows, that offer is taken (OfferTaken). Their
-- receipts grant (Marketplace):
-- CoinPouch coins for the buyer, TeamPouch the same for every player in the match (OfferRules.pouchCoins),
-- SpeedBoots a Speed buff (Config.SPEED_BOOTS) for the run and the player's SpeedBoots attribute (RegenTonic alike), Overclock
-- Config.OVERCLOCK.seconds more of the team's Overclock timer (an "Overclock" cooldown modifier on every defense,
-- DefenseService.modifyAll), which only ticks in combat (`onPhase`); the timer and its buyer are on the match
-- state folder (OfferRules.ATTR) for clients; RegenTonic a Regen buff (Config.REGEN_TONIC.regen) for the run;
-- AutoRepair turns the buyer's Auto Repair on for the run, fixing their defenses at once too, coins still paid
-- (ShopService.enableAutoRepair). The same Speed Boots, Regen Tonic and Overclock come free from the saved stock,
-- used from the tray (ShopService.helpers: `blocked`, `grant`).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BuffService = require(script.Parent.BuffService)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseService = require(script.Parent.DefenseService)
local EconomyService = require(script.Parent.EconomyService)
local Marketplace = require(ServerScriptService.Common.Marketplace)
local OfferRules = require(ReplicatedStorage.Shared.OfferRules)
local PlayerService = require(script.Parent.PlayerService)
local Offers = require(ServerScriptService.Common.Offers)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local ShopService = require(script.Parent.ShopService)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

local IAP = Enum.AnalyticsEconomyTransactionType.IAP
local BOOTS_SOURCE = "SpeedBoots"
local OVERCLOCK_SOURCE = "Overclock"
local TONIC_SOURCE = "RegenTonic"

-- What the offers need from the match: its players, phase and wave, and whether it is the test range (no offers).
export type Match = {
	range: boolean,
	players: () -> { Player },
	phase: () -> Types.MatchPhase,
	wave: () -> number,
}

local OfferService = {}

local match: Match
local state: Folder
local overclock = OfferRules.overclock()
-- True once the Core-low Overclock offer showed this run; the players offered the Regen Tonic this run, by UserId.
local coreLowOffered = false
local tonicOffered: { [number]: true } = {}
-- The offer that came up for a player in combat, shown at the next build phase.
local held: { [Player]: string } = {}
-- Bumped by every change to the running timer, so a stale end check does nothing.
local overclockRun = 0

-- In the match while it still runs: after the end, receipts aren't granted, so Roblox keeps them.
-- Whether `player` is in a match that sells Robux helpers: a purchase landing in one that doesn't (a Competitive
-- run's, from a receipt left over) waits for a run that does.
local function inMatch(player: Player): boolean
	return not match.range and match.phase() ~= "Ended" and table.find(match.players(), player) ~= nil
end

local function wearsBoots(player: Player): boolean
	return player:GetAttribute(OfferRules.ATTR.SpeedBoots) == true
end
OfferService.wearsBoots = wearsBoots

-- Whether offer `key` suits `player` right now.
local function suits(player: Player, key: string): boolean
	local phase = match.phase()
	if match.range or not inMatch(player) then
		return false
	elseif key == "Overclock" or key == "RegenTonic" then
		-- Also mid-combat. Not for anyone whose gear heals as fast already (other buffs stack with it).
		return (phase == "Build" or phase == "Combat")
			and (key ~= "RegenTonic" or BuffService.strongest(player, "Regen", "Gear") < Config.REGEN_TONIC.regen)
	elseif phase ~= "Build" then
		return false
	elseif key == "AutoRepair" then
		-- Not when short of the coins for every repair (user 2026-11-04), nor while it's on.
		local count, cost = DefenseService.repairAllCost(player)
		return player:GetAttribute(ShopRules.ATTR.AutoRepair) ~= true
			and count >= Config.AUTO_REPAIR.minDefenses
			and EconomyService.get(player) >= cost
	elseif key == "SpeedBoots" then
		-- Not for anyone already wearing them (other Speed buffs stack with them).
		return not wearsBoots(player) and BuffService.strongest(player, "Speed", "Gear") < Config.SPEED_BOOTS
	end
	return true
end

-- Shows offer `key` if it suits `player`, or holds it for the next build phase in combat (one at a time: false
-- while another is held, so its trigger can raise it again). True when shown or held.
local function showIfSuits(player: Player, key: string): boolean
	if not suits(player, key) then
		return false
	elseif match.phase() == "Combat" then
		held[player] = held[player] or key
		return held[player] == key
	end
	return Offers.show(player, key)
end

-- Publishes the Overclock timer and puts its modifier on the defenses while it runs; ends it when it runs out.
local function refreshOverclock()
	local now = workspace:GetServerTimeNow()
	local left = OfferRules.overclockLeft(overclock, now)
	local running = overclock.endsAt ~= nil and left > 0
	if overclock.endsAt and left <= 0 then
		OfferRules.pauseOverclock(overclock, now)
	end
	state:SetAttribute(OfferRules.ATTR.OverclockLeft, if left > 0 and not running then left else nil)
	state:SetAttribute(OfferRules.ATTR.OverclockEndsAt, if running then overclock.endsAt else nil)
	if left <= 0 then
		state:SetAttribute(OfferRules.ATTR.OverclockBy, nil)
	end
	DefenseService.modifyAll(OVERCLOCK_SOURCE, if running then { cooldown = Config.OVERCLOCK.cooldown } else nil)
	overclockRun += 1
	if running then
		local run = overclockRun
		task.delay(left, function()
			if run == overclockRun then
				refreshOverclock()
			end
		end)
	end
end

-- The match entered `phase`: the Overclock timer runs in combat only, and goes with the match's end.
function OfferService.onPhase(phase: Types.MatchPhase)
	if not match then
		return -- the match's first phase (Idle) comes before `start`
	end
	local now = workspace:GetServerTimeNow()
	if phase == "Combat" then
		OfferRules.resumeOverclock(overclock, now)
		for _, player in match.players() do
			local showing = player:GetAttribute(OfferRules.ATTR.Offer)
			if typeof(showing) == "string" then
				Offers.close(player, showing)
			end
		end
	elseif phase == "Ended" then
		overclock = OfferRules.overclock()
	else
		OfferRules.pauseOverclock(overclock, now)
	end
	refreshOverclock()
end

-- A new build phase: the first one offers Speed Boots, one before a boss wave (`boss`) Overclock.
function OfferService.onBuild(players: { Player }, wave: number, boss: boolean)
	for _, player in players do
		local waiting = held[player]
		held[player] = nil
		if waiting then
			showIfSuits(player, waiting)
		end
		if wave == 1 then
			showIfSuits(player, "SpeedBoots")
		elseif boss then
			showIfSuits(player, "Overclock")
		end
		showIfSuits(player, "AutoRepair")
	end
end

-- The Core's HP changed in combat: the first time this run it is low, everyone is offered Overclock.
function OfferService.onCoreHp(hp: number, maxHp: number)
	if coreLowOffered or match.phase() ~= "Combat" or not OfferRules.coreLow(hp, maxHp) then
		return
	end
	coreLowOffered = true
	for _, player in match.players() do
		showIfSuits(player, "Overclock")
	end
end

-- `player`'s HP fell to `hp` of `maxHp`: the first time this run it is low, the Regen Tonic is offered.
local function onHurt(player: Player, hp: number, maxHp: number)
	if tonicOffered[player.UserId] or hp > maxHp * Config.REGEN_TONIC.low then
		return
	end
	if showIfSuits(player, "RegenTonic") then
		tonicOffered[player.UserId] = true
	end
end

-- Whether helper `key` is on for `player` already, or as strong from their gear (no second one is used or sold).
local function blocked(player: Player, key: string): boolean
	return OfferRules.helperProblem(key, player:GetAttributes(), ShopRules.ATTR.AutoRepair) ~= nil
		or (key == "SpeedBoots" and BuffService.strongest(player, "Speed", "Gear") >= Config.SPEED_BOOTS)
		or (key == "RegenTonic" and BuffService.strongest(player, "Regen", "Gear") >= Config.REGEN_TONIC.regen)
end

-- Gives `player` helper `key`'s effect (Speed Boots, Regen Tonic, Overclock), bought or from the stock.
local function grant(player: Player, key: string)
	if key == "SpeedBoots" then
		BuffService.add(player, BOOTS_SOURCE, "Speed", Config.SPEED_BOOTS)
		player:SetAttribute(OfferRules.ATTR.SpeedBoots, true)
	elseif key == "RegenTonic" then
		BuffService.add(player, TONIC_SOURCE, "Regen", Config.REGEN_TONIC.regen)
		player:SetAttribute(OfferRules.ATTR.RegenTonic, true)
	elseif key == "Overclock" then
		OfferRules.extendOverclock(overclock, Config.OVERCLOCK.seconds, workspace:GetServerTimeNow())
		state:SetAttribute(OfferRules.ATTR.OverclockBy, player.DisplayName)
		refreshOverclock()
	end
end

-- Back in the match (rejoining) with Speed Boots bought before; their buff comes back
-- through BuffService. So does a Regen Tonic's (call after it): its attribute follows the buff, so the shop's
-- Robux tab shows it on rather than a Buy the server refuses.
function OfferService.add(player: Player, boots: boolean)
	player:SetAttribute(OfferRules.ATTR.SpeedBoots, if boots then true else nil)
	player:SetAttribute(OfferRules.ATTR.RegenTonic, if BuffService.buffsOf(player)[TONIC_SOURCE] then true else nil)
end

function OfferService.remove(player: Player)
	held[player] = nil
	player:SetAttribute(OfferRules.ATTR.SpeedBoots, nil)
	player:SetAttribute(OfferRules.ATTR.RegenTonic, nil)
end

-- Call once.
function OfferService.start(context: Match, stateFolder: Folder)
	match = context
	state = stateFolder
	state:SetAttribute(OfferRules.ATTR.Helpers, if match.range then nil else true)
	local moments: { string } = {}
	for moment in OfferRules.MOMENTS do
		table.insert(moments, moment :: string)
	end

	PlayerService.onHurt(onHurt)

	RemoteService.listen("RequestOfferMoment", { Validate.oneOf(moments) }, function(player, moment)
		showIfSuits(player, OfferRules.MOMENTS[moment :: string])
	end)

	RemoteService.listen("RequestBuyHelper", { Validate.oneOf(OfferRules.HELPERS) }, function(player, product)
		local key = product :: string
		if
			not inMatch(player)
			-- A prompt for it already open, or bought and its receipt on its way: no second charge.
			or Marketplace.pending(key, player)
			or Marketplace.awaitingReceipt(key, player)
			-- On already, or that fast or healing that well from gear (a rejoin's restored buff, say).
			or blocked(player, key)
		then
			return
		end
		local showing = player:GetAttribute(OfferRules.ATTR.Offer)
		if typeof(showing) == "string" and table.find(OfferRules.products(showing), key) then
			Offers.take(player, showing)
		end
		Marketplace.prompt(player, key)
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
		grant(player, "SpeedBoots")
		return true
	end)

	Marketplace.onPurchase("RegenTonic", function(player)
		if not inMatch(player) then
			return false
		end
		grant(player, "RegenTonic")
		return true
	end)

	Marketplace.onPurchase("AutoRepair", function(player)
		if not inMatch(player) then
			return false
		end
		-- On already (bought twice in a race, or taken from the stock meanwhile): the receipt waits for another run.
		return ShopService.enableAutoRepair(player)
	end)

	Marketplace.onPurchase("Overclock", function(player)
		if not inMatch(player) then
			return false
		end
		grant(player, "Overclock")
		return true
	end)

	-- A stocked one waits while one bought with Robux is on its way (its receipt would grant it a second time).
	ShopService.helpers({
		blocked = function(player, key)
			return blocked(player, key) or Marketplace.pending(key, player) or Marketplace.awaitingReceipt(key, player)
		end,
		grant = grant,
	})
end

return OfferService
