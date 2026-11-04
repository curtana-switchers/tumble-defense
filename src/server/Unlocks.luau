--!strict
-- Each player's unlocked forms (UnlockRules) from their profile (Profiles, `unlocks`): mirrored to clients in the
-- player attribute UnlockRules.ATTR.Unlocks when the profile loads. In the lobby (`start(true)`) RequestUnlockForm
-- buys one with Cogs (AccountLevel.spendCogs); it joins the player's starter pool (LoadoutRules.pool) for good, and
-- counts toward achievements (Achievements.check). `grant` adds one without Cogs (level picks, Common.LevelPicks;
-- Keep It, Common.KeepIt).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountLevel = require(script.Parent.AccountLevel)
local Achievements = require(script.Parent.Achievements)
local Analytics = require(script.Parent.Analytics)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Validate = require(ReplicatedStorage.Shared.Validate)

local Unlocks = {}

local function mirror(player: Player, data: ProfileSchema.Data)
	player:SetAttribute(UnlockRules.ATTR.Unlocks, UnlockRules.encode(data.unlocks))
	player:SetAttribute(UnlockRules.ATTR.Bought, data.bought)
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
	if not data or UnlockRules.problem(id, data.unlocks, data.cogs, data.bought) then
		return false
	end
	if not AccountLevel.spendCogs(player, UnlockRules.price(id, data.bought), `Unlock:{id}`) then
		return false
	end
	table.insert(data.unlocks, id)
	data.bought += 1
	mirror(player, data)
	Analytics.event(player, "Unlock", data.bought, { id })
	Achievements.check(player)
	return true
end

-- Gives `player` locked form `id` without Cogs (a level pick, or `reason` "KeepIt": bought on the end screen). Returns
-- true when it did (false when owned or not locked).
function Unlocks.grant(player: Player, id: string, reason: string?): boolean
	local data = Profiles.get(player)
	if not data or not UnlockRules.isLockable(id) or table.find(data.unlocks, id) then
		return false
	end
	table.insert(data.unlocks, id)
	mirror(player, data)
	Analytics.event(player, reason or "LevelPick", #data.unlocks, { id })
	if reason then
		Achievements.check(player)
	end
	return true
end

-- `lobby`: listen for RequestUnlockForm (the unlock viewer is only in the lobby). Call once, after Profiles.start.
function Unlocks.start(lobby: boolean)
	Profiles.onLoaded(mirror)
	if lobby then
		RemoteService.listen("RequestUnlockForm", { Validate.oneOf(UnlockRules.LOCKED) }, function(player, id)
			Unlocks.unlock(player, id :: string)
		end)
	end
end

return Unlocks
