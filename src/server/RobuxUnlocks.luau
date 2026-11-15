--!strict
-- Robux unlocks (user 2026-11-14, DESIGN: Monetization, Plan): a locked form bought for good with Robux, through one
-- of 3 products by its base price (UnlockRules.robuxProduct, Config.ROBUX_UNLOCK). RequestRobuxUnlock saves the pick
-- in the profile (`keepIt`) just before the prompt, so the receipt unlocks that form wherever it lands (both places
-- register the handlers: Unlocks.grant) and lists it in `kept` (Robux-bought: a test wipe keeps it). It's taken
-- where a place allows it (`allow`: the lobby anywhere, a match stall that sells unlocks) and, in the match, as
-- Keep It: on the end screen a player may keep a locked form they used this run (BoostRules.keepable, the player
-- attribute BoostRules.ATTR.KeepIt that ProgressService sets) with Robux, or with Cogs (RequestKeepIt,
-- Unlocks.unlock at its usual price and discounts). Replaced Common.KeepIt and its one product (0.8.5.0).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BoostRules = require(ReplicatedStorage.Shared.BoostRules)
local Marketplace = require(script.Parent.Marketplace)
local Profiles = require(script.Parent.Profiles)
local RemoteService = require(script.Parent.RemoteService)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Unlocks = require(script.Parent.Unlocks)
local Validate = require(ReplicatedStorage.Shared.Validate)

local RobuxUnlocks = {}

type Allowed = (player: Player, id: string) -> boolean
local allowed: { Allowed } = {}
type Listener = (player: Player, id: string) -> ()
local listeners: { Listener } = {}

-- Calls `callback` when `player` newly owns form `id` through a Robux unlock (after Unlocks.onGranted's).
function RobuxUnlocks.onBought(callback: Listener)
	table.insert(listeners, callback)
end

-- Lets `player` buy a Robux unlock of `id` wherever `where` says so (any one place saying yes is enough).
function RobuxUnlocks.allow(where: Allowed)
	table.insert(allowed, where)
end

-- Whether a Robux unlock prompt of `player`'s is open, or one was bought and its receipt hasn't landed: their saved
-- pick mustn't change under it.
local function busy(player: Player): boolean
	for _, key in UnlockRules.ROBUX_PRODUCTS do
		if Marketplace.pending(key, player) or Marketplace.awaitingReceipt(key, player) then
			return true
		end
	end
	return false
end

-- Whether `player`'s run let them keep `id` (it's on their end screen).
local function keepable(player: Player, id: string): boolean
	return table.find(BoostRules.decode(player:GetAttribute(BoostRules.ATTR.KeepIt)), id) ~= nil
end

-- `ended` (match place): true once a player's run has ended, when Keep It is taken. Nil in the lobby. Call once,
-- after Profiles.start.
function RobuxUnlocks.start(ended: ((Player) -> boolean)?)
	for _, key in UnlockRules.ROBUX_PRODUCTS do
		Marketplace.onPurchase(key, function(player)
			local data = Profiles.get(player)
			if not data then
				return false
			end
			local id = data.keepIt
			data.keepIt = ""
			-- Only the product its pick sells as unlocks it: a cheaper tier prompted some other way (only the client
			-- can prompt a product without RequestRobuxUnlock) mustn't unlock a dearer form.
			if id ~= "" and UnlockRules.robuxProduct(id) ~= key then
				warn(
					`[RobuxUnlocks] {player.Name} bought {key} for "{id}", which sells as {UnlockRules.robuxProduct(id)}`
				)
				id = ""
			end
			if id ~= "" and Unlocks.grant(player, id, "RobuxUnlock") then
				table.insert(data.kept, id)
				for _, callback in listeners do
					task.spawn(callback, player, id)
				end
			else
				-- Nothing left to unlock (owned since): the receipt is still taken, so Roblox stops retrying it.
				warn(`[RobuxUnlocks] {player.Name}'s {key} had nothing to unlock ("{id}")`)
			end
			return true
		end)
	end
	if ended then
		RobuxUnlocks.allow(function(player, id)
			return ended(player) and keepable(player, id)
		end)
		RemoteService.listen("RequestKeepIt", { Validate.oneOf(UnlockRules.LOCKED) }, function(player, id)
			if ended(player) and keepable(player, id :: string) then
				Unlocks.unlock(player, id :: string)
			end
		end)
	end
	RemoteService.listen("RequestRobuxUnlock", { Validate.oneOf(UnlockRules.LOCKED) }, function(player, id)
		local data = Profiles.get(player)
		local key = UnlockRules.robuxProduct(id :: string)
		if not data or not key or table.find(data.unlocks, id :: string) or busy(player) then
			return
		end
		local ok = false
		for _, where in allowed do
			if where(player, id :: string) then
				ok = true
				break
			end
		end
		if not ok then
			return
		end
		data.keepIt = id :: string
		Marketplace.prompt(player, key)
	end)
end

return RobuxUnlocks
