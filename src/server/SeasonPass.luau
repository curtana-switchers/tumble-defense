--!strict
-- Each player's season pass (SeasonRules) from their profile (Profiles, `season`). `refresh` moves the profile to
-- the season running (starting over at 0 XP once a new one has begun; the old one's rewards were paid as its tiers
-- were reached, and are settled once more first) and deals each new week's goals; it runs when the profile loads and
-- every minute. Season XP comes from every account XP bank (AccountLevel.onBanked) and the weekly goals (`record`,
-- from the match's ProgressService with the daily goals). Reaching a tier pays its free reward, and its paid one
-- when the player owns the season's pass (Marketplace); the pass showing as owned (bought, or its lookup landing)
-- pays every paid tier reached. Cogs go through AccountLevel, titles through Titles, cosmetics through Cosmetics.
-- Mirrored to clients in SeasonRules.ATTR. In the lobby, RequestBuySeasonPass prompts the running season's pass.
-- Studio: ServerStorage.DebugSeasonXp (player, xp) adds season XP; DebugSeasonWeeks (weeks) moves this server's
-- season clock ahead, then refreshes everyone.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local AccountLevel = require(script.Parent.AccountLevel)
local Analytics = require(script.Parent.Analytics)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(script.Parent.Cosmetics)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local Marketplace = require(script.Parent.Marketplace)
local Products = require(ReplicatedStorage.Shared.Products)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local SeasonRules = require(ReplicatedStorage.Shared.SeasonRules)
local Titles = require(script.Parent.Titles)

local REFRESH_EVERY = 60

local SeasonPass = {}

-- Seconds added to the clock (`shiftWeeks`).
local offset = 0

local function now(): number
	return os.time() + offset
end

local function mirror(player: Player, data: ProfileSchema.Data)
	local season = data.season
	player:SetAttribute(SeasonRules.ATTR.Season, SeasonRules.encode(season.id, season.xp))
	player:SetAttribute(
		SeasonRules.ATTR.Weekly,
		SeasonRules.encodeWeekly(season.week, season.goals or {}, season.progress)
	)
end

-- Pays every tier of the profile's season reached and not yet paid: the free track's, and the paid track's when
-- `player` owns its pass.
local function pay(player: Player, data: ProfileSchema.Data)
	local state = data.season
	local season = Config.SEASONS[state.id]
	if not season then
		return
	end
	local tier = SeasonRules.tier(state.xp)
	local rewards = SeasonRules.rewards(season, "free", state.freePaid, tier)
	state.freePaid = math.max(state.freePaid, tier)
	if Marketplace.ownsPass(player, season.pass) then
		local last = math.min(tier, #season.paid)
		for _, reward in SeasonRules.rewards(season, "paid", state.paidPaid, last) do
			table.insert(rewards, reward)
		end
		state.paidPaid = math.max(state.paidPaid, last)
	end
	local titled, dressed = false, false
	for _, reward in rewards do
		if reward.cogs > 0 then
			AccountLevel.grantCogs(player, reward.cogs, `Season{state.id}:{reward.track}{reward.tier}`)
		end
		if reward.title and not table.find(data.titles, reward.title) then
			table.insert(data.titles, reward.title)
			titled = true
		end
		for _, id in reward.cosmetics do
			if not table.find(data.cosmetics, id) then
				table.insert(data.cosmetics, id)
				dressed = true
			end
		end
		Analytics.event(player, "SeasonTier", reward.tier, { tostring(state.id), reward.track })
	end
	if titled then
		Titles.mirror(player, data)
	end
	if dressed then
		Cosmetics.mirror(player, data)
	end
end

-- Moves `player`'s profile to the season and week running, pays what it owes and mirrors.
function SeasonPass.refresh(player: Player)
	local data = Profiles.get(player)
	if not data then
		return
	end
	local time = now()
	local n, season = SeasonRules.current(time)
	if data.season.id > n then
		-- This server's clock runs behind the one that moved the profile on: keep it as it is.
		return
	end
	if data.season.id ~= n then
		local old = Config.SEASONS[data.season.id]
		if old and not Marketplace.passSettled(player, old.pass) and not Marketplace.ownsPass(player, old.pass) then
			-- The old season's paid tiers are paid before it ends: wait for the pass lookup (the next refresh).
			mirror(player, data)
			return
		end
		pay(player, data)
		data.season = { id = n, xp = 0, freePaid = 0, paidPaid = 0, week = 0, progress = {} }
	end
	local state = data.season
	local week = if season then math.max(SeasonRules.week(time), state.week) else 0
	if state.week ~= week then
		state.week, state.goals, state.progress = week, nil, {}
	end
	if season and not state.goals then
		state.goals =
			SeasonRules.deal(week, player.UserId, data.unlocks, EmblemRules.stagesLeft(EmblemRules.clean(data.maps)))
	end
	pay(player, data)
	mirror(player, data)
end

-- Adds `xp` season XP to `player`'s profile while a season runs, paying the tiers it reaches.
function SeasonPass.addXp(player: Player, xp: number)
	SeasonPass.refresh(player)
	local data = Profiles.get(player)
	if not data or xp <= 0 or not Config.SEASONS[data.season.id] then
		return
	end
	data.season.xp += math.floor(xp)
	pay(player, data)
	mirror(player, data)
end

-- Adds `counts` (run counters, AchievementRules.RUN_STATS) to `player`'s weekly goals, paying the season XP of each
-- one it reaches. Returns the goals it reached.
function SeasonPass.record(player: Player, counts: { [string]: number }): { string }
	SeasonPass.refresh(player)
	local data = Profiles.get(player)
	if not data then
		return {}
	end
	local state = data.season
	local reached, xp = {}, 0
	for _, goal in SeasonRules.byIds(state.goals or {}) do
		local before = state.progress[goal.id] or 0
		local amount = counts[goal.stat] or 0
		if before < goal.goal and amount > 0 then
			state.progress[goal.id] = math.min(before + amount, goal.goal)
			if state.progress[goal.id] >= goal.goal then
				table.insert(reached, goal.id)
				xp += goal.xp
				Analytics.event(player, "WeeklyGoal", state.week, { goal.id })
			end
		end
	end
	mirror(player, data)
	if xp > 0 then
		SeasonPass.addXp(player, xp)
	end
	return reached
end

-- Testing only (DebugSeasonWeeks, TestTools): moves this server's clock `weeks` weeks ahead, then refreshes everyone.
function SeasonPass.shiftWeeks(weeks: number)
	offset += weeks * SeasonRules.WEEK
	for _, player in Players:GetPlayers() do
		SeasonPass.refresh(player)
	end
end

local function follow(player: Player)
	for _, season in Config.SEASONS do
		player:GetAttributeChangedSignal(Products.passAttr(season.pass)):Connect(function()
			SeasonPass.refresh(player)
		end)
	end
end

-- Call once per place, after Profiles, AccountLevel, Titles, Cosmetics and Marketplace start. `sells`: listen for
-- RequestBuySeasonPass (the lobby).
function SeasonPass.start(sells: boolean)
	Profiles.onLoaded(function(player)
		SeasonPass.refresh(player)
	end)
	AccountLevel.onBanked(SeasonPass.addXp)
	Players.PlayerAdded:Connect(follow)
	for _, player in Players:GetPlayers() do
		follow(player)
	end
	task.spawn(function()
		while true do
			task.wait(REFRESH_EVERY)
			for _, player in Players:GetPlayers() do
				SeasonPass.refresh(player)
			end
		end
	end)
	if sells then
		RemoteService.listen("RequestBuySeasonPass", {}, function(player)
			local _, season = SeasonRules.current(now())
			if season then
				Marketplace.promptPass(player, season.pass)
			end
		end)
	end
	if RunService:IsStudio() then
		local debugXp = Instance.new("BindableEvent")
		debugXp.Name = "DebugSeasonXp"
		debugXp.Event:Connect(function(player: unknown, xp: unknown)
			if typeof(player) == "Instance" and player:IsA("Player") and type(xp) == "number" and xp == xp then
				SeasonPass.addXp(player, xp)
			end
		end)
		debugXp.Parent = ServerStorage
		local debugWeeks = Instance.new("BindableEvent")
		debugWeeks.Name = "DebugSeasonWeeks"
		debugWeeks.Event:Connect(function(weeks: unknown)
			if type(weeks) == "number" and weeks == weeks then
				SeasonPass.shiftWeeks(math.floor(weeks))
			end
		end)
		debugWeeks.Parent = ServerStorage
	end
end

return SeasonPass
