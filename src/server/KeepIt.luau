--!strict
-- Keep It: on the end screen, a player may buy one of the Preview forms they placed this run (BoostRules.keepable,
-- the player attribute BoostRules.ATTR.KeepIt that ProgressService sets) for good. RequestKeepIt (match only, after
-- the match ended) saves the pick in the profile (`keepIt`) and prompts the product, so its receipt unlocks that
-- form wherever it lands (both places register the handler: Unlocks.grant).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BoostRules = require(ReplicatedStorage.Shared.BoostRules)
local Marketplace = require(script.Parent.Marketplace)
local Profiles = require(script.Parent.Profiles)
local RemoteService = require(script.Parent.RemoteService)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Unlocks = require(script.Parent.Unlocks)
local Validate = require(ReplicatedStorage.Shared.Validate)

local KeepIt = {}

-- `ended` (match place): true once a player's run has ended, when their RequestKeepIt is taken. Nil in the lobby
-- (no requests). Call once, after Profiles.start.
function KeepIt.start(ended: ((Player) -> boolean)?)
	Marketplace.onPurchase("KeepIt", function(player)
		local data = Profiles.get(player)
		if not data then
			return false
		end
		local id = data.keepIt
		data.keepIt = ""
		if id ~= "" and Unlocks.grant(player, id, "KeepIt") then
			table.insert(data.kept, id)
		else
			-- Nothing left to unlock (owned since): the receipt is still taken, so Roblox stops retrying it.
			warn(`[KeepIt] {player.Name}'s Keep It had nothing to unlock ("{id}")`)
		end
		return true
	end)
	if not ended then
		return
	end
	RemoteService.listen("RequestKeepIt", { Validate.oneOf(UnlockRules.LOCKED) }, function(player, id)
		local data = Profiles.get(player)
		if
			not data
			or not ended(player)
			or not table.find(BoostRules.decode(player:GetAttribute(BoostRules.ATTR.KeepIt)), id :: string)
			or table.find(data.unlocks, id :: string)
			or Marketplace.pending("KeepIt", player)
			-- A bought Keep It whose receipt is late still unlocks `keepIt`: don't swap the pick under it.
			or Marketplace.awaitingReceipt("KeepIt", player)
		then
			return
		end
		data.keepIt = id :: string
		Marketplace.prompt(player, "KeepIt")
	end)
end

return KeepIt
