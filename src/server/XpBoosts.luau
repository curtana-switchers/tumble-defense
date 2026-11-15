--!strict
-- Bought and earned XP boosts, saved in the profile (`xpBoostUntil`, `adXpRun`) and mirrored to clients as the
-- player attributes BoostRules.ATTR XpBoostUntil and AdXpRun. Products (Marketplace, both places): XpBoost adds
-- Config.XP_BOOST.seconds to the buyer's XP Boost, PartyXpBoost to every player's in the server whose profile is
-- loaded, AdXpRun (a rewarded ad's reward, AdService) marks the next run doubled. In the lobby (`start(true)`)
-- RequestAdXpRun shows that ad. ProgressService reads them when banking (`untilOf`, `takeAdRun`) and hears of new
-- boosts (`onGranted`) to top up a run that just ended.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local AdService = require(script.Parent.AdService)
local BoostRules = require(ReplicatedStorage.Shared.BoostRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Marketplace = require(script.Parent.Marketplace)
local ProfileSchema = require(script.Parent.ProfileSchema)
local Profiles = require(script.Parent.Profiles)
local RemoteService = require(script.Parent.RemoteService)

local ATTR = BoostRules.ATTR

local XpBoosts = {}

local grantedCallbacks: { (Player) -> () } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function mirror(player: Player, data: ProfileSchema.Data)
	player:SetAttribute(ATTR.XpBoostUntil, if data.xpBoostUntil > now() then data.xpBoostUntil else nil)
	player:SetAttribute(ATTR.AdXpRun, if data.adXpRun then true else nil)
end

-- Adds `seconds` (default: an XP Boost's time) to `player`'s XP Boost. False while their profile isn't loaded.
local function boost(player: Player, seconds: number?): boolean
	local data = Profiles.get(player)
	if not data then
		return false
	end
	data.xpBoostUntil = BoostRules.extend(data.xpBoostUntil, now(), seconds or Config.XP_BOOST.seconds)
	mirror(player, data)
	for _, callback in grantedCallbacks do
		task.spawn(callback, player)
	end
	return true
end

-- Adds `seconds` to `player`'s XP Boost (an earned one: the daily box). False while their profile isn't loaded.
function XpBoosts.add(player: Player, seconds: number): boolean
	return boost(player, seconds)
end

-- When `player`'s XP Boost ends (0 for none, or while their profile isn't loaded).
function XpBoosts.untilOf(player: Player): number
	local data = Profiles.get(player)
	return if data then data.xpBoostUntil else 0
end

-- Takes `player`'s doubled next run (a watched ad), if they have one: true once, then it's spent.
function XpBoosts.takeAdRun(player: Player): boolean
	local data = Profiles.get(player)
	if not data or not data.adXpRun then
		return false
	end
	data.adXpRun = false
	mirror(player, data)
	return true
end

-- Calls `callback` whenever a player's XP Boost is extended on this server.
function XpBoosts.onGranted(callback: (Player) -> ())
	table.insert(grantedCallbacks, callback)
end

-- `lobby`: listen for RequestAdXpRun. Call once, after Profiles.start.
function XpBoosts.start(lobby: boolean)
	Profiles.onLoaded(mirror)
	Marketplace.onPurchase("XpBoost", function(player)
		return boost(player)
	end)
	Marketplace.onPurchase("PartyXpBoost", function(player)
		-- The team is boosted only where it was bought: a receipt Roblox retries elsewhere (its save didn't land
		-- here) boosts the buyer alone, not a second team.
		local boughtHere = Marketplace.pending("PartyXpBoost", player)
			or Marketplace.awaitingReceipt("PartyXpBoost", player)
		if not boost(player) then
			return false
		elseif not boughtHere then
			return true
		end
		for _, other in Players:GetPlayers() do
			if other ~= player then
				boost(other)
			end
		end
		return true
	end)
	Marketplace.onPurchase("AdXpRun", function(player, source)
		local data = Profiles.get(player)
		if not data then
			return false
		end
		-- Only an ad earns it (a client can prompt any product).
		if source ~= "Ad" then
			warn(`[XpBoosts] {player.Name}'s AdXpRun from {source} gives nothing`)
			return true
		end
		data.adXpRun = true
		mirror(player, data)
		return true
	end)
	if lobby then
		RemoteService.listen("RequestAdXpRun", {}, function(player)
			local data = Profiles.get(player)
			if data and not data.adXpRun then
				AdService.show(player, "AdXpRun")
			end
		end)
	end
end

return XpBoosts
