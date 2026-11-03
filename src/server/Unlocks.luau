--!strict
-- Each player's unlocked forms (UnlockRules) from their profile (Profiles, `unlocks`): mirrored to clients in the
-- player attribute UnlockRules.ATTR.Unlocks when the profile loads. In the lobby (`start(true)`) RequestUnlockForm
-- buys one with Cogs (AccountLevel.spendCogs); it joins the player's starter pool (LoadoutRules.pool) for good, and
-- counts toward achievements (Achievements.check).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountLevel = require(script.Parent.AccountLevel)
local Achievements = require(script.Parent.Achievements)
local Analytics = require(script.Parent.Analytics)
local Profiles = require(script.Parent.Profiles)
local RemoteService = require(script.Parent.RemoteService)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Validate = require(ReplicatedStorage.Shared.Validate)

local Unlocks = {}

local function mirror(player: Player, unlocks: { string })
	player:SetAttribute(UnlockRules.ATTR.Unlocks, UnlockRules.encode(unlocks))
end

-- `player`'s unlocked forms (a copy), or nil while their profile isn't loaded.
function Unlocks.of(player: Player): { string }?
	local data = Profiles.get(player)
	return data and table.clone(data.unlocks)
end

-- Calls `callback` with `player`'s unlocks once their profile is loaded (now, if it is). Never called when it
-- doesn't load (they're kicked).
function Unlocks.whenLoaded(player: Player, callback: (unlocks: { string }) -> ())
	local unlocks = Unlocks.of(player)
	if unlocks then
		task.spawn(callback, unlocks)
		return
	end
	task.spawn(function()
		while player.Parent do
			unlocks = Unlocks.of(player)
			if unlocks then
				callback(unlocks)
				return
			end
			task.wait(0.5)
		end
	end)
end

-- Unlocks `id` for `player`, paying its Cog price. Returns true when it did.
function Unlocks.unlock(player: Player, id: string): boolean
	local data = Profiles.get(player)
	if not data or UnlockRules.problem(id, data.unlocks, data.cogs) then
		return false
	end
	if not AccountLevel.spendCogs(player, UnlockRules.price(id, #data.unlocks), `Unlock:{id}`) then
		return false
	end
	table.insert(data.unlocks, id)
	mirror(player, data.unlocks)
	Analytics.event(player, "Unlock", #data.unlocks, { id })
	Achievements.check(player)
	return true
end

-- `lobby`: listen for RequestUnlockForm (the unlock viewer is only in the lobby). Call once, after Profiles.start.
function Unlocks.start(lobby: boolean)
	Profiles.onLoaded(function(player, data)
		mirror(player, data.unlocks)
	end)
	if lobby then
		RemoteService.listen("RequestUnlockForm", { Validate.oneOf(UnlockRules.LOCKED) }, function(player, id)
			Unlocks.unlock(player, id :: string)
		end)
	end
end

return Unlocks
