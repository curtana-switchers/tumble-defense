--!strict
-- Rewarded video ads. An ad pays out a Config.PRODUCTS product for free: Roblox sends its receipt through
-- the AdReward channel, so Marketplace's handler for that product grants it (source "Ad"). Only the client
-- can tell whether an ad is available (AdAvailability), so offers stay hidden there until one is; the
-- server still keeps one ad at a time per player and Config.AD_COOLDOWN between them. In Studio, players
-- with the AdTest attribute "watch" a faked ad.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RobloxAds = game:GetService("AdService")
local RunService = game:GetService("RunService")

local Analytics = require(script.Parent.Analytics)
local Config = require(ReplicatedStorage.Shared.Config)
local Marketplace = require(script.Parent.Marketplace)

local AdService = {}

-- Player -> when their last ad started; true while one is showing.
local lastAd: { [Player]: number | true } = {}

Players.PlayerRemoving:Connect(function(player)
	lastAd[player] = nil
end)

-- Whether `player` may start an ad now (none showing, cooldown over). Says nothing about Roblox having one.
function AdService.ready(player: Player): boolean
	local last = lastAd[player]
	return last == nil or (typeof(last) == "number" and os.clock() >= last + Config.AD_COOLDOWN)
end

-- Shows `player` a rewarded ad paying product `key`. Yields until the ad closes; true when it played to the
-- end (the grant follows through the product's Marketplace handler).
function AdService.show(player: Player, key: string): boolean
	local product = Config.PRODUCTS[key]
	assert(product, `Unknown product {key}`)
	if not AdService.ready(player) then
		return false
	end
	lastAd[player] = true
	Analytics.event(player, "AdStarted", 1, { key })
	local watched = false
	if RunService:IsStudio() then
		watched = player:GetAttribute("AdTest") == true
		if watched then
			print(`[AdService] Studio: faking an ad for {key} watched by {player.Name}`)
			Marketplace.fakeGrant(player, key, "Ad")
		end
	elseif product.id ~= 0 then
		local ok, result = pcall(function()
			local reward = RobloxAds:CreateAdRewardFromDevProductId(product.id)
			return RobloxAds:ShowRewardedVideoAdAsync(player, reward)
		end)
		watched = ok and result == Enum.ShowAdResult.ShowCompleted
		if not ok then
			warn(`[AdService] ad for {key} ({player.Name}) failed: {result}`)
		end
	end
	if player.Parent == Players then
		lastAd[player] = os.clock()
	end
	if watched then
		Analytics.event(player, "AdWatched", 1, { key })
	end
	return watched
end

return AdService
