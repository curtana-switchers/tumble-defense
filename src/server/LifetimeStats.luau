--!strict
-- Each player's saved match stats (profile `lifetime`, `best`, `runs`, `lastRun`; StatsRules): `bank` (the match's
-- ProgressService) adds what a run gained to the lifetime record, raises the best run, counts the run once and
-- keeps a copy of it as the last run. RequestLifetimeStats sends a player their saved stats
-- (LeaderboardRules.Saved: the lobby's Stats menu). Their board numbers go to Leaderboards as the profile loads,
-- after each bank and as they leave. In the lobby, RequestMapBoard reads a "Maps" board (Leaderboards.showMap) and
-- RequestChallengeBoard this week's Weekly Challenge board (Leaderboards.showChallenge), RequestEndlessBoard an
-- Endless board (Leaderboards.showEndless), RequestFriendBests a board's rows for the player and their friends
-- (Leaderboards.friendBests).
-- Studio: ServerStorage.DebugLifetimeStats (player, run: StatsRules.Run) banks `run` as if it had just been played
-- (the player's own record in it as the gain).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local LeaderboardRules = require(ReplicatedStorage.Shared.LeaderboardRules)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local Leaderboards = require(script.Parent.Leaderboards)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local StatsRules = require(ReplicatedStorage.Shared.StatsRules)
local Validate = require(ReplicatedStorage.Shared.Validate)

local LifetimeStats = {}

local function copy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value :: any do
		result[key] = copy(item)
	end
	return result :: any
end

function LifetimeStats.saved(data: ProfileSchema.Data): LeaderboardRules.Saved
	return {
		lifetime = data.lifetime,
		best = data.best,
		kindBest = data.kindBest,
		runs = data.runs,
		counters = data.counters,
		accountXp = data.accountXp,
		lastRun = data.lastRun,
	}
end

-- Adds `gained` (what `player`'s record gained since the last bank) to their lifetime record and saves `run` as
-- their last run, raising their best; `newRun`: the first bank of this run, which counts it.
function LifetimeStats.bank(player: Player, gained: StatsRules.PlayerRecord, run: StatsRules.Run, newRun: boolean)
	local data = Profiles.get(player)
	if not data then
		return
	end
	StatsRules.add(data.lifetime :: any, gained :: any)
	if newRun then
		data.runs += 1
	end
	for _, entry in run.snapshot.players do
		if entry.userId == player.UserId then
			StatsRules.raiseBest(data.best, run.score, run.snapshot.team.waves, entry.record)
			-- The run's kind's best too (the board sections' Best Run Score).
			local kindBest = if run.kind then data.kindBest[run.kind] else nil
			if kindBest then
				StatsRules.raiseBest(kindBest, run.score, run.snapshot.team.waves, entry.record)
			end
		end
	end
	data.lastRun = copy(run)
	-- A run left before its end stops its clock now.
	local team = data.lastRun.snapshot.team
	if team.endedAt <= 0 then
		team.endedAt = workspace:GetServerTimeNow()
	end
	Leaderboards.submit(player, LifetimeStats.saved(data))
end

-- Call once per place, after Profiles.start. `show`: the lobby (Leaderboards.start).
function LifetimeStats.start(show: boolean)
	Leaderboards.start(show)
	local function submit(player: Player, data: ProfileSchema.Data)
		Leaderboards.submit(player, LifetimeStats.saved(data))
	end
	Profiles.onLoaded(submit)
	Profiles.onLeaving(submit)
	RemoteService.listen("RequestLifetimeStats", {}, function(player)
		local data = Profiles.get(player)
		if data then
			RemoteService.fireClient("RequestLifetimeStats", player, LifetimeStats.saved(data))
		end
	end)
	if show then
		local maps, boards = {}, {}
		for _, info in MapRules.campaign() do
			table.insert(maps, info.id)
		end
		for _, board in Config.MAP_BOARDS do
			table.insert(boards, board.id)
		end
		local section = Validate.oneOf(LeaderboardRules.SECTIONS)
		RemoteService.listen(
			"RequestMapBoard",
			{ Validate.oneOf(maps), Validate.integer(1, #Config.STAGES), Validate.oneOf(boards), section },
			function(_player, map, stage, board, kind)
				Leaderboards.showMap(map :: string, stage :: number, board :: string, kind :: LeaderboardRules.Section)
			end
		)
		-- This week's Weekly Challenge board: true for the team board, false for solo.
		RemoteService.listen("RequestChallengeBoard", { Validate.boolean() }, function(_player, team)
			Leaderboards.showChallenge(team == true)
		end)
		-- The Endless board: true for the team board, false for solo, and the section.
		RemoteService.listen("RequestEndlessBoard", { Validate.boolean(), section }, function(_player, team, kind)
			Leaderboards.showEndless(team == true, kind :: LeaderboardRules.Section)
		end)
		-- A board's key (any; unknown ones have no rows) and the friends the client sees online.
		RemoteService.listen(
			"RequestFriendBests",
			{ Validate.string(80, 1), Validate.array(Validate.integer(1, 2 ^ 53), Config.LEADERBOARD.friends) },
			function(player, key, online)
				Leaderboards.friendBests(player, key :: string, online :: { number })
			end
		)
	end
	if RunService:IsStudio() then
		local debugStats = Instance.new("BindableEvent")
		debugStats.Name = "DebugLifetimeStats"
		debugStats.Event:Connect(function(player: unknown, run: unknown)
			if typeof(player) ~= "Instance" or not player:IsA("Player") or type(run) ~= "table" then
				return
			end
			local saved = run :: StatsRules.Run
			for _, entry in saved.snapshot.players do
				if entry.userId == player.UserId then
					LifetimeStats.bank(player, entry.record, saved, true)
				end
			end
		end)
		debugStats.Parent = ServerStorage
	end
end

return LifetimeStats
