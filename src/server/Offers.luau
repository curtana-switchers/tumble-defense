--!strict
-- Contextual offers of Config.PRODUCTS (OfferRules): a feature calls `show` at its moment (e.g. "not enough
-- coins"); the offer reaches the player as their Offers.ATTR attributes, which a small badge (OfferBadge)
-- reads. When the player picks it, the feature's remote handler calls `take` before prompting. One offer at
-- a time per player, each with its own cooldown; a newer offer never replaces one showing. Logs
-- OfferShown and OfferTaken.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Analytics = require(script.Parent.Analytics)
local Config = require(ReplicatedStorage.Shared.Config)
local OfferRules = require(ReplicatedStorage.Shared.OfferRules)
local Types = require(ReplicatedStorage.Shared.Types)

local Offers = {}

-- Offer = the product key showing, OfferEndsAt = its server time (workspace:GetServerTimeNow()) to hide.
Offers.ATTR = OfferRules.ATTR

local states: { [Player]: Types.OfferState } = {}

local function now(): number
	return workspace:GetServerTimeNow()
end

local function publish(player: Player, state: Types.OfferState)
	player:SetAttribute(Offers.ATTR.Offer, state.current)
	player:SetAttribute(Offers.ATTR.OfferEndsAt, if state.current then state.endsAt else nil)
end

Players.PlayerRemoving:Connect(function(player)
	states[player] = nil
end)

-- Shows offer `key` to `player` if nothing else is showing and its cooldown is over. True when shown.
function Offers.show(player: Player, key: string): boolean
	assert(Config.PRODUCTS[key], `Unknown product {key}`)
	if player.Parent ~= Players then
		return false
	end
	local state = states[player] or OfferRules.new()
	states[player] = state
	local at = now()
	if not OfferRules.show(state, key, at) then
		return false
	end
	publish(player, state)
	Analytics.event(player, "OfferShown", 1, { key })
	local endsAt = state.endsAt
	task.delay(endsAt - at, function()
		if states[player] == state and state.current == key and state.endsAt == endsAt then
			state.current = nil
			publish(player, state)
		end
	end)
	return true
end

-- The player picked offer `key`: true (and the offer closes) when it is the one showing them.
function Offers.take(player: Player, key: string): boolean
	local state = states[player]
	if not state or not OfferRules.close(state, key, now()) then
		return false
	end
	publish(player, state)
	Analytics.event(player, "OfferTaken", 1, { key })
	return true
end

-- Hides offer `key` (dismissed, or its moment passed). Its cooldown still runs.
function Offers.close(player: Player, key: string)
	local state = states[player]
	if state and OfferRules.close(state, key, now()) then
		publish(player, state)
	end
end

return Offers
