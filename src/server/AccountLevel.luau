--!strict
-- Each player's account level (AccountRules) from the XP saved in their profile (Profiles, `accountXp`): mirrored
-- to clients in the player attributes AccountRules.ATTR.Xp and ATTR.Cogs (and the level in `leaderstats` for Roblox's
-- player list) when the profile loads, and raised by
-- `bank`, which also puts the reward track's payout for every level reached (Cogs, titles, cosmetics) in the rewards
-- inbox to claim (RewardInbox.hold; user chose 2026-11-07). `trackPaid` in the profile is the last level held, so a
-- level is never held twice, and a level reached but not held (e.g. a track entry added later) is held when the
-- profile loads or at the next bank. `bank` holds the run's Cogs the same way; the lobby's rewards panel claims them
-- (RequestClaimRewards: one claim's id, or none for all), which pays them (`claim`). `grantCogs` adds other Cogs
-- at once (achievements, goals); `spendCogs` takes them (unlocks). A title a claim pays is mirrored through Titles, a cosmetic
-- through Cosmetics. `onBanked` listeners hear the XP each bank was given (before the early levels' rounding), for
-- the Tumble Pass.
-- Studio: ServerStorage.DebugAccountXp (player, xp, cogs?) banks XP and Cogs as a finished run's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local Validate = require(ReplicatedStorage.Shared.Validate)
local Analytics = require(script.Parent.Analytics)
local ShopFunnel = require(script.Parent.ShopFunnel)
local Cosmetics = require(script.Parent.Cosmetics)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local RewardInbox = require(script.Parent.RewardInbox)
local Titles = require(script.Parent.Titles)

local AccountLevel = {}

local banked: { (Player, number) -> () } = {}

local function mirror(player: Player, data: ProfileSchema.Data)
	player:SetAttribute(AccountRules.ATTR.Xp, data.accountXp)
	player:SetAttribute(AccountRules.ATTR.Cogs, data.cogs)
	local stats = player:FindFirstChild("leaderstats")
	if not stats then
		local made = Instance.new("Folder")
		made.Name = "leaderstats"
		made.Parent = player
		stats = made
	end
	local level = (stats :: Instance):FindFirstChild("Level") :: IntValue?
	if not level then
		local made = Instance.new("IntValue")
		made.Name = "Level"
		made.Parent = stats
		level = made
	end
	(level :: IntValue).Value = (AccountRules.level(data.accountXp))
end

local function own(list: { string }, id: string?)
	if id and not table.find(list, id) then
		table.insert(list, id)
	end
end

-- Holds every track level of `data` past `trackPaid` up to its level in the inbox to claim. Returns them.
local function hold(player: Player, data: ProfileSchema.Data): { AccountRules.Reward }
	local level = AccountRules.level(data.accountXp)
	local rewards = AccountRules.rewards(data.trackPaid, level)
	for _, reward in rewards do
		RewardInbox.hold(player, reward.cogs, reward.level, reward.title, reward.cosmetic)
		Analytics.event(player, "AccountLevel", reward.level)
	end
	data.trackPaid = math.max(data.trackPaid, level)
	return rewards
end

-- Adds `gained` account XP to `player`'s profile and holds `cogs` run Cogs and the levels it reaches to claim. `run`: the XP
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
		RewardInbox.hold(player, cogs)
	end
	local rewards = hold(player, data)
	mirror(player, data)
	return { xp = data.accountXp, gained = gained, cogs = cogs, rewards = rewards }
end

-- Raises `player`'s saved XP to the start of level `level` (none taken away) and holds every level it reaches, as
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
	local rewards = hold(player, data)
	mirror(player, data)
	return { xp = data.accountXp, gained = gained, cogs = 0, rewards = rewards }
end

-- Pays `player`'s claim `id` from their inbox (every claim for nil): Cogs, titles, cosmetics. Returns the Cogs paid.
function AccountLevel.claim(player: Player, id: number?): number
	local data = Profiles.get(player)
	if not data then
		return 0
	end
	local paid, titled, dressed = 0, false, false
	for _, claim in RewardInbox.take(player, id) do
		if claim.cogs > 0 then
			paid += claim.cogs
			data.cogs += claim.cogs
			Analytics.cogs(
				player,
				Enum.AnalyticsEconomyFlowType.Source,
				claim.cogs,
				data.cogs,
				Enum.AnalyticsEconomyTransactionType.Gameplay,
				if claim.level then `Level:{claim.level}` else "Run"
			)
		end
		if claim.title then
			own(data.titles, claim.title)
			titled = true
		end
		if claim.cosmetic then
			own(data.cosmetics, claim.cosmetic)
			dressed = true
		end
	end
	mirror(player, data)
	if titled then
		Titles.mirror(player, data)
	end
	if dressed then
		Cosmetics.mirror(player, data)
	end
	return paid
end

-- Calls `listener` with the player and the XP whenever `bank` is given account XP.
function AccountLevel.onBanked(listener: (Player, number) -> ())
	table.insert(banked, listener)
end

-- Gives `player` `amount` Cogs for `sku` (e.g. "Achievement:FirstWin"), counted as `transaction` (default Gameplay;
-- IAP for Cogs bought with Robux). False when their profile isn't loaded.
function AccountLevel.grantCogs(
	player: Player,
	amount: number,
	sku: string,
	transaction: Enum.AnalyticsEconomyTransactionType?
): boolean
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
		transaction or Enum.AnalyticsEconomyTransactionType.Gameplay,
		sku
	)
	ShopFunnel.bought(player, "Cogs")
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
		hold(player, data)
		mirror(player, data)
	end)
	RemoteService.listen("RequestClaimRewards", { Validate.optional(Validate.integer(1, 2 ^ 31)) }, function(player, id)
		AccountLevel.claim(player, id :: number?)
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
