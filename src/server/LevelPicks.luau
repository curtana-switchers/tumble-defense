--!strict
-- Each player's level picks (PickRules) from their profile (Profiles, `picked`): whenever their level rises (the
-- player attribute AccountRules.ATTR.Xp), their unlocks change or their profile loads, the picks owed are settled in level order. A pick
-- with one form left is given at once (Unlocks.grant) and one with none is passed; the first with two waits in the
-- attribute PickRules.ATTR.Pick. In the lobby (`start(true)`) RequestLevelPick takes one of its two.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local Analytics = require(script.Parent.Analytics)
local PickRules = require(ReplicatedStorage.Shared.PickRules)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Unlocks = require(script.Parent.Unlocks)
local Validate = require(ReplicatedStorage.Shared.Validate)

local LevelPicks = {}

-- Settles `player`'s owed picks up to the first that needs a choice, and mirrors it.
local function settle(player: Player, data: ProfileSchema.Data)
	local level = AccountRules.level(data.accountXp)
	while true do
		local next = PickRules.nextLevel(level, data.picked)
		if not next then
			break
		end
		local free = PickRules.free(next, data.unlocks)
		if #free >= 2 then
			player:SetAttribute(PickRules.ATTR.Pick, PickRules.encode(next, free))
			return
		end
		-- Recorded before the grant: its Unlocks change settles again.
		data.picked = next
		if free[1] then
			Unlocks.grant(player, free[1])
		end
	end
	player:SetAttribute(PickRules.ATTR.Pick, nil)
end

-- Gives `player` form `id` from the pick waiting for them. Returns true when it did.
function LevelPicks.take(player: Player, id: string): boolean
	local data = Profiles.get(player)
	local next = data and PickRules.nextLevel(AccountRules.level(data.accountXp), data.picked)
	if not data or not next then
		return false
	end
	local free = PickRules.free(next, data.unlocks)
	if #free < 2 or not table.find(free, id) then
		return false
	end
	-- Recorded before the grant: its Unlocks change settles again.
	data.picked = next
	if not Unlocks.grant(player, id) then
		data.picked = next - 1
		return false
	end
	Analytics.event(player, "LevelPickTaken", next, { id })
	settle(player, data)
	return true
end

-- `lobby`: listen for RequestLevelPick (the pick menu is only in the lobby). Call once, after Unlocks.start and
-- AccountLevel.start.
function LevelPicks.start(lobby: boolean)
	Profiles.onLoaded(function(player, data)
		settle(player, data)
		-- A level up, or a form bought with Cogs (which may settle a waiting pick).
		for _, attribute in { AccountRules.ATTR.Xp, UnlockRules.ATTR.Unlocks } do
			player:GetAttributeChangedSignal(attribute):Connect(function()
				local current = Profiles.get(player)
				if current then
					settle(player, current)
				end
			end)
		end
	end)
	if lobby then
		RemoteService.listen("RequestLevelPick", { Validate.oneOf(PickRules.FORMS) }, function(player, id)
			LevelPicks.take(player, id :: string)
		end)
	end
end

return LevelPicks
