--!strict
-- Each player's unlocked forms (UnlockRules) from their profile (Profiles, `unlocks`): mirrored to clients in the
-- player attribute UnlockRules.ATTR.Unlocks when the profile loads. In the lobby (`start(true)`) RequestUnlockForm
-- buys one with Cogs (AccountLevel.spendCogs) at its best discount (UnlockRules.price: first buy or today's deals);
-- it joins the player's starter pool (LoadoutRules.pool) for good, and counts toward achievements
-- (Achievements.check). A form that is one of today's deals when it becomes owned is saved as taken (profile
-- `deals`, mirrored in UnlockRules.ATTR.Deals), so the day's deals stay put. `grant` adds one without Cogs (a Robux unlock,
-- Common.RobuxUnlocks). A new trap goes into a free slot of the saved loadout (Common.SavedLoadout) and `onGranted`
-- listeners (each place's LoadoutService) put it in the live one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountLevel = require(script.Parent.AccountLevel)
local Achievements = require(script.Parent.Achievements)
local Analytics = require(script.Parent.Analytics)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local Products = require(ReplicatedStorage.Shared.Products)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local SavedLoadout = require(script.Parent.SavedLoadout)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Validate = require(ReplicatedStorage.Shared.Validate)

local Unlocks = {}

type Listener = (player: Player, id: string, open: number) -> ()
local listeners: { Listener } = {}

-- Calls `callback` whenever `player` newly owns form `id` (bought or given), with their open slots.
function Unlocks.onGranted(callback: Listener)
	table.insert(listeners, callback)
end

-- The forms `data` bought on today's deals (none from another day).
local function takenToday(data: ProfileSchema.Data, day: number): { string }
	return if data.deals.day == day then data.deals.taken else {}
end

-- Today's deal forms for `player` (a VIP's extra one from the pass attribute Marketplace sets).
local function dealsOf(player: Player, data: ProfileSchema.Data): { string }
	local day = UnlockRules.day(os.time())
	local vip = player:GetAttribute(Products.passAttr("Vip")) == true
	return UnlockRules.deals(player.UserId, day, data.unlocks, takenToday(data, day), nil, vip)
end

-- Records `id` as owned in `data` (taken, when it's one of today's deals) and tells everyone.
local function own(player: Player, data: ProfileSchema.Data, id: string)
	local day = UnlockRules.day(os.time())
	if table.find(dealsOf(player, data), id) then
		local taken = table.clone(takenToday(data, day))
		table.insert(taken, id)
		data.deals = { day = day, taken = taken }
	end
	table.insert(data.unlocks, id)
	SavedLoadout.equipNew(data, id)
	local open = LoadoutRules.openSlots(player:GetAttributes())
	for _, callback in listeners do
		task.spawn(callback, player, id, open)
	end
end

local function mirror(player: Player, data: ProfileSchema.Data)
	-- Kept first: menus repaint on Unlocks and price with it.
	player:SetAttribute(UnlockRules.ATTR.Kept, UnlockRules.encode(data.kept))
	player:SetAttribute(UnlockRules.ATTR.Unlocks, UnlockRules.encode(data.unlocks))
	player:SetAttribute(UnlockRules.ATTR.Bought, data.bought)
	player:SetAttribute(UnlockRules.ATTR.Deals, UnlockRules.encodeTaken(data.deals.day, data.deals.taken))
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
	local deals = data and dealsOf(player, data)
	if not data or UnlockRules.problem(id, data.unlocks, data.cogs, data.bought, deals, data.kept) then
		return false
	end
	local price = UnlockRules.price(id, data.bought, data.unlocks, deals, data.kept)
	if not AccountLevel.spendCogs(player, price, `Unlock:{id}`) then
		return false
	end
	own(player, data, id)
	data.bought += 1
	mirror(player, data)
	Analytics.event(player, "Unlock", data.bought, { id })
	Achievements.check(player)
	return true
end

-- Gives `player` locked form `id` without Cogs (`reason`, e.g. "RobuxUnlock": bought with Robux), noted in `kept`
-- (a test wipe keeps it; it doesn't use up a first-buy discount). Returns true when it did (false when owned or not
-- locked).
function Unlocks.grant(player: Player, id: string, reason: string?): boolean
	local data = Profiles.get(player)
	if not data or not UnlockRules.isLockable(id) or table.find(data.unlocks, id) then
		return false
	end
	own(player, data, id)
	table.insert(data.kept, id)
	mirror(player, data)
	Analytics.event(player, reason or "Granted", #data.unlocks, { id })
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
