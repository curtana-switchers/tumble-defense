--!strict
-- Each player's account level (AccountRules) from the XP saved in their profile (Profiles, `accountXp`): mirrored
-- to clients in the player attributes AccountRules.ATTR.Xp and ATTR.Cogs when the profile loads, and raised by
-- `bank`, which also pays the reward track for every level reached (Cogs, titles, cosmetics). `trackPaid` in the
-- profile is the last level paid, so a level is never paid twice, and a level reached but not paid (e.g. a track
-- entry added later) is paid at the next bank. `bank` also adds the run's Cogs; `grantCogs` adds others
-- (achievements); `spendCogs` takes them (unlocks). A title the track pays is mirrored through Titles, a cosmetic
-- through Cosmetics. `onBanked` listeners hear the XP each bank was given (before the early levels' rounding), for
-- the season pass.
-- Studio: ServerStorage.DebugAccountXp (player, xp, cogs?) banks XP and Cogs as a finished run's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local Analytics = require(script.Parent.Analytics)
local Cosmetics = require(script.Parent.Cosmetics)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local Titles = require(script.Parent.Titles)

local AccountLevel = {}

local banked: { (Player, number) -> () } = {}

local function mirror(player: Player, data: ProfileSchema.Data)
	player:SetAttribute(AccountRules.ATTR.Xp, data.accountXp)
	player:SetAttribute(AccountRules.ATTR.Cogs, data.cogs)
end

local function own(list: { string }, id: string?)
	if id and not table.find(list, id) then
		table.insert(list, id)
	end
end

-- Pays every track level of `data` past `trackPaid` up to its level. Returns what was paid.
local function pay(player: Player, data: ProfileSchema.Data): { AccountRules.Reward }
	local level = AccountRules.level(data.accountXp)
	local rewards = AccountRules.rewards(data.trackPaid, level)
	for _, reward in rewards do
		data.cogs += reward.cogs
		own(data.titles, reward.title)
		own(data.cosmetics, reward.cosmetic)
		Analytics.cogs(
			player,
			Enum.AnalyticsEconomyFlowType.Source,
			reward.cogs,
			data.cogs,
			Enum.AnalyticsEconomyTransactionType.Gameplay,
			`Level:{reward.level}`
		)
		Analytics.event(player, "AccountLevel", reward.level)
	end
	data.trackPaid = math.max(data.trackPaid, level)
	return rewards
end

-- Adds `gained` account XP and `cogs` run Cogs to `player`'s profile and pays the levels it reaches. `run`: the XP
-- is a finished run's, which below the early levels is one whole level (AccountRules.gain). Returns the Gain (nil
-- when their profile isn't loaded or nothing was gained).
function AccountLevel.bank(player: Player, gained: number, cogs: number, run: boolean?): AccountRules.Gain?
	local data = Profiles.get(player)
	cogs = math.max(0, cogs)
	if not data then
		return nil
	end
	if gained > 0 then
		for _, listener in banked do
			task.spawn(listener, player, gained)
		end
	end
	gained = AccountRules.gain(data.accountXp, gained, run == true)
	if gained + cogs <= 0 then
		return nil
	end
	data.accountXp += gained
	if cogs > 0 then
		data.cogs += cogs
		Analytics.cogs(
			player,
			Enum.AnalyticsEconomyFlowType.Source,
			cogs,
			data.cogs,
			Enum.AnalyticsEconomyTransactionType.Gameplay,
			"Run"
		)
	end
	local rewards = pay(player, data)
	mirror(player, data)
	for _, reward in rewards do
		if reward.title then
			Titles.mirror(player, data)
			break
		end
	end
	for _, reward in rewards do
		if reward.cosmetic then
			Cosmetics.mirror(player, data)
			break
		end
	end
	return { xp = data.accountXp, gained = gained, cogs = cogs, rewards = rewards }
end

-- Raises `player`'s saved XP to the start of level `level` (none taken away) and pays every level it reaches, as
-- `bank` does. Test tools: skips the tutorial levels. Returns the Gain (nil when their profile isn't loaded or they
-- are already there).
function AccountLevel.reach(player: Player, level: number): AccountRules.Gain?
	local data = Profiles.get(player)
	if not data then
		return nil
	end
	local xp = 0
	for next = 2, level do
		xp += AccountRules.cost(next)
	end
	local gained = xp - data.accountXp
	if gained <= 0 then
		return nil
	end
	data.accountXp = xp
	local rewards = pay(player, data)
	mirror(player, data)
	Titles.mirror(player, data)
	Cosmetics.mirror(player, data)
	return { xp = data.accountXp, gained = gained, cogs = 0, rewards = rewards }
end

-- Calls `listener` with the player and the XP whenever `bank` is given account XP.
function AccountLevel.onBanked(listener: (Player, number) -> ())
	table.insert(banked, listener)
end

-- Gives `player` `amount` Cogs for `sku` (e.g. "Achievement:FirstWin"). False when their profile isn't loaded.
function AccountLevel.grantCogs(player: Player, amount: number, sku: string): boolean
	local data = Profiles.get(player)
	if not data or amount <= 0 then
		return false
	end
	data.cogs += amount
	Analytics.cogs(
		player,
		Enum.AnalyticsEconomyFlowType.Source,
		amount,
		data.cogs,
		Enum.AnalyticsEconomyTransactionType.Gameplay,
		sku
	)
	mirror(player, data)
	return true
end

-- Takes `amount` Cogs from `player`'s profile for `sku` (e.g. "Unlock:Ballista"). False, taking none, when their
-- profile isn't loaded or they have too few.
function AccountLevel.spendCogs(player: Player, amount: number, sku: string): boolean
	local data = Profiles.get(player)
	if not data or amount < 0 or data.cogs < amount then
		return false
	end
	data.cogs -= amount
	Analytics.cogs(
		player,
		Enum.AnalyticsEconomyFlowType.Sink,
		amount,
		data.cogs,
		Enum.AnalyticsEconomyTransactionType.Shop,
		sku
	)
	mirror(player, data)
	return true
end

-- Call once, after Profiles.start.
function AccountLevel.start()
	Profiles.onLoaded(function(player, data)
		pay(player, data)
		mirror(player, data)
	end)
	if RunService:IsStudio() then
		local debugXp = Instance.new("BindableEvent")
		debugXp.Name = "DebugAccountXp"
		debugXp.Event:Connect(function(player: unknown, xp: unknown, cogs: unknown)
			if typeof(player) == "Instance" and player:IsA("Player") and typeof(xp) == "number" then
				AccountLevel.bank(player, xp, if typeof(cogs) == "number" then cogs else 0, true)
			end
		end)
		debugXp.Parent = ServerStorage
	end
end

return AccountLevel
