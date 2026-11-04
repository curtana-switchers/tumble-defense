--!strict
-- The progression pacing model (0.4.7.1, levels and picks 0.4.10.0): how many runs a player needs for their first
-- Cog unlock, every unlock, account levels 10 and 30, and a form's level 10, from the real rules and Config. Below
-- level 10 every finished run is one level (AccountRules.gain) and runs are tutorial runs (WaveRules.tutorial). Paste
-- into MCP execute_luau (Server, during a playtest: Edit mode can serve a stale module). Returns markdown, the
-- assumptions first.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = ReplicatedStorage.Shared
local AccountRules = require(Shared.AccountRules)
local BossRules = require(Shared.BossRules)
local Config = require(Shared.Config)
local DailyRules = require(Shared.DailyRules)
local LevelRules = require(Shared.LevelRules)
local UnlockRules = require(Shared.UnlockRules)
local WaveRules = require(Shared.WaveRules)
local SurvivalWaves = require(ServerScriptService.SurvivalWaves)

local LOSS_WAVES = 6 -- waves cleared in a lost run (pays the flat loss)
local GOAL_RUNS = 2 -- runs a day it takes to finish the day's goals
local DAYS = 400
local SCENARIOS = { { perDay = 1, winRate = 0.5 }, { perDay = 3, winRate = 0.5 }, { perDay = 5, winRate = 0.7 } }

-- The run's waves, toughness and boss sizes when the highest account level is `level` (a tutorial run below 10).
local waves = SurvivalWaves[Config.SURVIVAL_MAP]
local function runOf(level: number?): ({ any }, number, { any }?)
	local run = level and WaveRules.tutorial(level)
	if run and level then
		return WaveRules.tutorialWaves(waves, level), run.toughness, run.bosses
	end
	return waves, 1, nil
end

-- Enemies, Elites and bosses in a whole run with `players` players, the highest at account level `level`.
local function runKills(players: number, level: number?): (number, number, number)
	local kills, elites, bosses = 0, 0, 0
	local list, toughness, sizes = runOf(level)
	local scale = WaveRules.countScale(players) * toughness
	for i, wave in list do
		for _, spawn in WaveRules.schedule(wave, scale) do
			kills += 1
			elites += if spawn.elite then 1 else 0
		end
		bosses += if BossRules.waveBoss(i, #list, sizes) then 1 else 0
	end
	return kills, elites, bosses
end

-- The level picks take the first form of each pair; the rest are bought cheapest first, each priced by how many
-- came before.
local picks = {}
for level = 2, Config.ACCOUNT_LEVEL.earlyLevels do
	table.insert(picks, Config.LEVEL_PICKS[level][1])
end
local order = {}
for _, id in UnlockRules.LOCKED do
	if not table.find(picks, id) then
		table.insert(order, id)
	end
end
table.sort(order, function(a, b)
	return UnlockRules.price(a, 0) < UnlockRules.price(b, 0)
end)
local prices, total = {}, 0
for owned, id in order do
	local price = UnlockRules.price(id, owned - 1)
	table.insert(prices, `{id} {price}`)
	total += price
end
local cheapest = UnlockRules.price(order[1], 0)
local goalCogs, goalXp = 0, 0
for _, goal in Config.DAILY_GOALS do
	goalCogs += goal.cogs / #Config.DAILY_GOALS * Config.DAILY.goals
	goalXp += goal.xp / #Config.DAILY_GOALS * Config.DAILY.goals
end
local kills1, elites1, bosses1 = runKills(1)

local out = {
	"Assumptions:",
	`- A loss clears {LOSS_WAVES} waves; a run's kills are the map's whole waves ({kills1} enemies, {elites1} Elites, {bosses1} boss solo), split evenly in a team`,
	`- The day's goals (about {math.round(goalCogs)} Cogs, {math.round(goalXp)} XP) take {GOAL_RUNS} runs; the streak is never broken`,
	"- Achievements from wins, waves, kills, Elites and bosses only; nothing is spent until the total is reached",
	`- Level picks: {table.concat(picks, ", ")}`,
	`- Unlocks in the order bought: {table.concat(prices, ", ")} (total {total})`,
	"",
	"| Runs a day | Win rate | First unlock | Every unlock | Account 10 | Account 30 |",
	"|---|---|---|---|---|---|",
}

for _, scenario in SCENARIOS do
	local xp, cogs, runs = 0, 0, 0
	local counters = { wins = 0, waves = 0, kills = 0, eliteKills = 0, bossKills = 0 }
	local paid: { [string]: boolean } = {}
	local first, every, level10, level30
	local function gain(addXp: number, addCogs: number, run: boolean?)
		local before = AccountRules.level(xp)
		xp += AccountRules.gain(xp, addXp, run == true)
		cogs += addCogs
		for _, reward in AccountRules.rewards(before, (AccountRules.level(xp))) do
			cogs += reward.cogs
		end
	end
	for day = 1, DAYS do
		local streak = DailyRules.streakReward(day)
		gain(streak.xp, streak.cogs)
		for run = 1, scenario.perDay do
			runs += 1
			local won = math.floor(runs * scenario.winRate) > math.floor((runs - 1) * scenario.winRate)
			local level = AccountRules.level(xp)
			local count = #(runOf(level))
			local cleared = if won then count else math.min(LOSS_WAVES, count - 1)
			local share = cleared / count
			local kills, elites, bosses = runKills(1, level)
			counters.wins += if won then 1 else 0
			counters.waves += cleared
			counters.kills += kills * share
			counters.eliteKills += elites * share
			counters.bossKills += if won then bosses else 0
			gain(AccountRules.xp(cleared, won), AccountRules.cogs(cleared, won), true)
			if run == GOAL_RUNS then
				gain(goalXp, goalCogs)
			end
			for _, achievement in Config.ACHIEVEMENTS do
				local count = counters[achievement.stat]
				if count and count >= achievement.goal and not paid[achievement.id] then
					paid[achievement.id] = true
					cogs += achievement.cogs
				end
			end
			local level = AccountRules.level(xp)
			first = first or (cogs >= cheapest and runs)
			every = every or (cogs >= total and runs)
			level10 = level10 or (level >= 10 and runs)
			level30 = level30 or (level >= 30 and runs)
		end
	end
	table.insert(
		out,
		`| {scenario.perDay} | {scenario.winRate} | {first or "-"} | {every or "-"} | {level10 or "-"} | {level30 or "-"} |`
	)
end

-- Form levels: runs to level 10 for a form credited with `share` of the player's kills.
local capXp = 0
for level = 1, Config.FORM_LEVEL.cap do
	capXp += LevelRules.cost(level)
end
table.insert(out, "")
table.insert(out, `Form level {Config.FORM_LEVEL.cap} ({capXp} XP), runs won in a row:`)
table.insert(out, "| Players | 15% of kills | 25% | 40% |")
table.insert(out, "|---|---|---|---|")
for _, players in { 1, 2, 4, 6 } do
	local kills, elites, bosses = runKills(players)
	local perPlayer = (
		kills * Config.FORM_LEVEL.kill
		+ elites * Config.FORM_LEVEL.eliteKill
		+ bosses * Config.FORM_LEVEL.bossKill
	) / players
	local row = { `| {players}` }
	for _, share in { 0.15, 0.25, 0.4 } do
		table.insert(row, string.format("%.1f", capXp / (perPlayer * share)))
	end
	table.insert(out, table.concat(row, " | ") .. " |")
end
return table.concat(out, "\n")
