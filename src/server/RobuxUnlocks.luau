--!strict
-- Robux unlocks (user 2026-11-14, DESIGN: Monetization, Plan): a locked form bought for good with Robux, through one
-- of 3 products by its base price (UnlockRules.robuxProduct, Config.ROBUX_UNLOCK). RequestRobuxUnlock adds the pick
-- to its product's list in the profile (`robuxPicks`, UnlockRules.addPick) just before the prompt, and a prompt closed
-- unbought takes it off again; each receipt unlocks its product's oldest waiting pick wherever it lands (both places
-- register the handlers: Unlocks.grant), so a receipt retried on a later server still finds its own, and lists it in
-- `kept` (Robux-bought: a test wipe keeps it). It's taken
-- where a place allows it (`allow`: the lobby anywhere, a match stall that sells unlocks) and, in the match, as
-- Keep It: on the end screen a player may keep a locked form they used this run (BoostRules.keepable, the player
-- attribute BoostRules.ATTR.KeepIt that ProgressService sets) with Robux, or with Cogs (RequestKeepIt,
-- Unlocks.unlock at its usual price and discounts). Replaced Common.KeepIt and its one product (0.8.5.0).
local Players = game:GetService("Players")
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
-- Player -> product key -> the pick their open prompt of it is for (this server only).
local asked: { [Player]: { [string]: string } } = {}

-- Calls `callback` when `player` newly owns form `id` through a Robux unlock (after Unlocks.onGranted's).
function RobuxUnlocks.onBought(callback: Listener)
	table.insert(listeners, callback)
end

-- Lets `player` buy a Robux unlock of `id` wherever `where` says so (any one place saying yes is enough).
function RobuxUnlocks.allow(where: Allowed)
	table.insert(allowed, where)
end

-- Whether a Robux unlock prompt of `player`'s is open, or one was bought and its receipt hasn't landed: one at a time
-- here, so each prompt's close is matched to its pick.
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
			-- The product's own oldest pick (each list holds only forms that product sells: a cheaper tier prompted
			-- some other way, which only the client can, never unlocks a dearer form).
			data.robuxPicks = UnlockRules.cleanPicks(data.robuxPicks, os.time())
			local id = UnlockRules.takePick(data.robuxPicks, key, data.unlocks) or ""
			if id ~= "" and Unlocks.grant(player, id, "RobuxUnlock") then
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
		if not data or not key or table.find(Unlocks.of(player) or {}, id :: string) or busy(player) then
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
		data.robuxPicks = UnlockRules.cleanPicks(data.robuxPicks, os.time())
		UnlockRules.addPick(data.robuxPicks, key, id :: string, os.time())
		if Marketplace.prompt(player, key) then
			asked[player] = asked[player] or {}
			asked[player][key] = id :: string
		else
			UnlockRules.dropPick(data.robuxPicks, key, id :: string)
		end
	end)
	-- Closed unbought: that pick no longer waits. (Bought, the receipt takes it; left open by a disconnect, it waits
	-- until UnlockRules.PICK_DAYS.)
	Marketplace.onProductClosed(function(player, key, purchased)
		local id = asked[player] and asked[player][key]
		if not id then
			return
		end
		asked[player][key] = nil
		local data = Profiles.get(player)
		if data and not purchased then
			UnlockRules.dropPick(data.robuxPicks, key, id)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		asked[player] = nil
	end)
end

return RobuxUnlocks
