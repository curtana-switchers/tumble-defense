--!strict
-- The progression pacing model (0.4.7.1; stages, tiered achievements, Codex and the form goal 0.6.16.0; maps bought
-- with Cogs 0.8.1.0; first-buy discounts 0.8.2.0; daily deals 0.8.3.0): how many runs a player needs for their first Cog unlock and map, every form, every map,
-- everything, account levels 10 and 30, the first stage 10 clear and every stage, from the real rules and Config, and
-- where the Cogs come from and how many by a run. Below level 10 every finished run is one level (AccountRules.gain).
-- The Cog Shelf (0.9.36.0, Config.COG_SHELF and TITLE_LOOKS) is priced from its last table: the Cogs a run earns
-- once everything is bought, and how many such runs each shelf item costs; while the shelf is hidden (0.10.19.0)
-- that table shows how many stock goods (StockRules) such a run buys instead. 0.9.44.3: the Challenges' first-win
-- bonuses (Config.CHALLENGE.bonus: a player of 2+ runs a day plays the Daily as one of them, 3+ the Weekly once a
-- week, won at the win rate, the Weekly at half of it) and the daily box's Cogs (one free roll a day, its expected
-- Cogs) count too.
-- Paste into MCP execute_luau (Server, during a playtest: Edit mode can serve a stale module). Returns markdown, the
-- assumptions first.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = ReplicatedStorage.Shared
local AccountRules = require(Shared.AccountRules)
local BossRules = require(Shared.BossRules)
local CodexRules = require(Shared.CodexRules)
local CogPrices = require(Shared.CogPrices)
local CosmeticRules = require(Shared.CosmeticRules)
local Config = require(Shared.Config)
local DailyRules = require(Shared.DailyRules)
local EmblemRules = require(Shared.EmblemRules)
local LevelRules = require(Shared.LevelRules)
local StockRules = require(Shared.StockRules)
local UnlockRules = require(Shared.UnlockRules)
local WaveRules = require(Shared.WaveRules)
local SurvivalWaves = require(ServerScriptService.SurvivalWaves)

local LOSS_WAVES = 6 -- waves cleared in a lost run (pays the flat loss)
local GOAL_RUNS = 2 -- runs a day it takes to finish the day's pool goals
local DAILY_FROM, WEEKLY_FROM = 2, 3 -- runs a day from which a player plays the Daily / the Weekly Challenge
-- The daily box's expected Cogs a roll (Config.DAILY_BOX): one free roll a day, plus one earned with each Daily and
-- Weekly Challenge win bonus.
local BOX_COGS = (function(): number
	local total, cogs = 0, 0
	for _, roll in Config.DAILY_BOX.rolls do
		total += roll.weight
		if roll.kind == "Cogs" then
			cogs += roll.weight
		end
	end
	local range = Config.DAILY_BOX.cogs
	return cogs / total * (range.min + range.max) / 2
end)()
local CODEX_RUNS = 10 -- runs over which every enemy and status is found
local THREAD_RUNS = 30 -- runs over which every thread is dealt (about 45 cards a run; Rares need their form)
local MAIN_SHARE = 0.25 -- share of the player's kill XP each main form gets
-- The main forms' level a player needs to win a stage (stage tuning 0.6.16.0: stage 7 asks about +12% over stage 6,
-- stage 10 about +20% plus good threads); stages not listed need none.
local GATE: { [number]: number } = { [7] = 6, [8] = 8, [9] = 10, [10] = 10 }
local DAYS = 400
local SCENARIOS = { { perDay = 1, winRate = 0.5 }, { perDay = 3, winRate = 0.5 }, { perDay = 5, winRate = 0.7 } }
-- How a player spends: "Forms" buys the cheapest of the next form and the next map as soon as affordable (maps come
-- last); "Maps" saves for the next map, buying forms only with the Cogs above its price.
local ORDERS = { "Forms", "Maps" }

-- The campaign maps, the free one (EmblemRules.free) first, then the rest cheapest first (list order on a tie).
local MAPS = {}
for _, map in Config.SURVIVAL_MAPS do
	if not map.test then
		table.insert(MAPS, map.id)
	end
end
local FREE = EmblemRules.free() :: string
-- Map `id`'s price with `bought` maps already bought (EmblemRules.mapPrice: half for the first of its group).
local function mapPrice(id: string, bought: { string }): number
	return if id == FREE then 0 else (EmblemRules.mapPrice(bought, id))
end
-- The buying order: the free map, then always the cheapest map left at its price then (list order on a tie).
do
	local rest = table.clone(MAPS)
	table.remove(rest, table.find(rest, FREE) :: number)
	local ordered, bought = { FREE }, {}
	while #rest > 0 do
		local best = 1
		for i, id in rest do
			if mapPrice(id, bought) < mapPrice(rest[best], bought) then
				best = i
			end
		end
		local id = table.remove(rest, best) :: string
		table.insert(ordered, id)
		table.insert(bought, id)
	end
	MAPS = ordered
end
-- The price of MAPS[index] once the maps before it are bought.
local function mapCost(index: number): number
	return mapPrice(MAPS[index], table.move(MAPS, 2, index - 1, 1, {}))
end
local mapTotal = 0
for index in MAPS do
	mapTotal += mapCost(index)
end
-- The price of form `order[index]` once the forms before it are bought (UnlockRules.price: the first weapon and the
-- first trap at the first-buy discount, 1 in DEAL_EVERY on a daily deal: Config.DEAL). 2 since 0.9.43.0 (was 3): 6
-- deals a day (were 2) make the next cheapest form a deal about every other buy.
local DEAL_EVERY = 2
local order: { string }
local function formCost(index: number): number
	local deals = if index % DEAL_EVERY == 0 then { order[index] } else nil
	return UnlockRules.price(order[index], index - 1, table.move(order, 1, index - 1, 1, {}), deals)
end

-- A solo run's waves, kills, Elites and bosses on `map` at `stage` (cached).
local runCache: { [string]: { number } } = {}
local function runOf(map: string, stage: number): (number, number, number, number)
	local key = `{map}:{stage}`
	local cached = runCache[key]
	if not cached then
		local waves = SurvivalWaves.build(map, stage)
		local kills, elites, bosses = 0, 0, 0
		for i, wave in waves do
			for _, spawn in WaveRules.schedule(wave) do
				kills += 1
				elites += if spawn.elite then 1 else 0
			end
			bosses += if BossRules.waveBoss(i, #waves) then 1 else 0
		end
		cached = { #waves, kills, elites, bosses }
		runCache[key] = cached
	end
	return cached[1], cached[2], cached[3], cached[4]
end

-- Every locked form is bought cheapest first, each priced by how many came before (no level picks: 0.7.8.0).
order = table.clone(UnlockRules.LOCKED)
table.sort(order, function(a, b)
	return UnlockRules.price(a, 0, UnlockRules.LOCKED) < UnlockRules.price(b, 0, UnlockRules.LOCKED)
end)
local total = 0
for index in order do
	total += formCost(index)
end
local poolCogs, poolXp = 0, 0
for _, goal in Config.DAILY_GOALS do
	poolCogs += goal.cogs / #Config.DAILY_GOALS * (Config.DAILY.goals - 1)
	poolXp += goal.xp / #Config.DAILY_GOALS * (Config.DAILY.goals - 1)
end
local _, enemyEntries = CodexRules.count({}, "Enemies")
local _, statusEntries = CodexRules.count({}, "Statuses")
local _, formEntries = CodexRules.count({}, "Forms")
local _, threadEntries = CodexRules.count({}, "Threads")
local stagesInAll = #MAPS * #Config.STAGES

local out = {
	"Assumptions:",
	`- Solo (every clear also earns its crown); a loss clears {LOSS_WAVES} waves; a run's kills are its map and stage's whole waves`,
	`- Stages are climbed in order, stage 1 on every owned map first, then stage 2, and so on. A stage needs the main forms at level {GATE[7]} (stage 7), {GATE[8]} (8), {GATE[9]} (9-10); with nothing to climb the player replays their top stage on the first map`,
	`- {math.floor(MAIN_SHARE * 100)}% of the player's form XP goes to each main form (4 main forms)`,
	`- The day's pool goals (about {math.round(poolCogs)} Cogs) take {GOAL_RUNS} runs; the form goal ({Config.DAILY.formGoal.cogs} Cogs) is met by the day's first win; the streak is never broken`,
	`- Codex: the {enemyEntries + statusEntries} enemies and statuses found over the first {CODEX_RUNS} runs, a form ({formEntries} in all) each time one is picked or bought, the {threadEntries} threads over the first {THREAD_RUNS} runs at {Config.CODEX.threadCogs} each`,
	"- Achievements from wins, waves, kills, Elites, bosses, stages (top, top solo, all), Cog unlocks and account level; not flawless wins, pits, slams, juggles, reactions, mastered forms or stars",
	`- No level picks; forms ({#order}, {total} Cogs, cheapest first, the first weapon and trap at the first-buy discount, 1 in {DEAL_EVERY} on a daily deal at {CogPrices.dealShare()} of its price) and maps ({#MAPS - 1} bought, {mapTotal} Cogs, cheapest at the time first, the first of each group discounted: {MAPS[1]} free), {total + mapTotal} Cogs in all, bought as soon as affordable. Forms first: the cheaper of the next form and map; maps first: forms only with the Cogs above the next map's price`,
	"",
	"| Runs a day | Win rate | Buys | First unlock | Second map | Every form | Every map | Everything | Account 10 | Account 30 | Stage 10 | Every stage |",
	"|---|---|---|---|---|---|---|---|---|---|---|---|",
}
local MARKS = { 25, 50, 100, 200, 300 }

local sources = {}
local SIMS = {}
for _, run in SCENARIOS do
	for _, buys in ORDERS do
		table.insert(SIMS, { perDay = run.perDay, winRate = run.winRate, buys = buys })
	end
end
for _, scenario in SIMS do
	local xp, cogs, runs, formXp, bought = 0, 0, 0, 0, 0
	local counters = {
		wins = 0,
		waves = 0,
		kills = 0,
		eliteKills = 0,
		bossKills = 0,
		topStage = 0,
		topSolo = 0,
		stages = 0,
		unlocks = 0,
		level = 1,
	}
	local progress = table.create(#MAPS, 0)
	local mapsOwned = 1
	local earned, marks = 0, {}
	local paid: { [string]: boolean } = {}
	local from = {
		runs = 0,
		levels = 0,
		streak = 0,
		goals = 0,
		achievements = 0,
		emblems = 0,
		codex = 0,
		challenges = 0,
		box = 0,
	}
	local dailies, weeklies = 0, 0
	local first, firstMap, every, everyMap, everything, level10, level30, stage10, allStages
	-- Cogs saved and earned when everything was bought (the Cog Shelf's table).
	local atEverything: { cogs: number, earned: number }? = nil
	local function addCogs(source: string, amount: number)
		cogs += amount
		earned += amount
		from[source] += amount
	end
	local function gain(source: string, addXp: number, plusCogs: number, run: boolean?)
		local before = AccountRules.level(xp)
		xp += AccountRules.gain(xp, addXp, run == true)
		addCogs(source, plusCogs)
		for _, reward in AccountRules.rewards(before, (AccountRules.level(xp))) do
			addCogs("levels", reward.cogs)
		end
	end
	-- The next stage to climb (map index, stage), or nil.
	local function target(formLevel: number): (number?, number?)
		for stage = 1, #Config.STAGES do
			if formLevel < (GATE[stage] or 0) then
				return nil, nil
			end
			for index in MAPS do
				if index <= mapsOwned and progress[index] == stage - 1 then
					return index, stage
				end
			end
		end
		return nil, nil
	end
	for day = 1, DAYS do
		local streak = DailyRules.streakReward(day)
		gain("streak", streak.xp, streak.cogs)
		addCogs("box", BOX_COGS)
		if scenario.perDay >= DAILY_FROM then
			dailies += 1
			if math.floor(dailies * scenario.winRate) > math.floor((dailies - 1) * scenario.winRate) then
				local bonus = Config.CHALLENGE.bonus.Daily
				gain("challenges", bonus.xp, bonus.cogs)
				-- Its earned box roll (DailyBoxRules.bank), opened the same day (never over the cap).
				addCogs("box", BOX_COGS)
			end
		end
		if scenario.perDay >= WEEKLY_FROM and day % 7 == 1 then
			weeklies += 1
			local rate = scenario.winRate / 2
			if math.floor(weeklies * rate) > math.floor((weeklies - 1) * rate) then
				local bonus = Config.CHALLENGE.bonus.Weekly
				gain("challenges", bonus.xp, bonus.cogs)
				addCogs("box", BOX_COGS)
			end
		end
		local wonToday = false
		for run = 1, scenario.perDay do
			runs += 1
			local won = math.floor(runs * scenario.winRate) > math.floor((runs - 1) * scenario.winRate)
			local formLevel = LevelRules.level(formXp)
			local mapIndex, stage = target(formLevel)
			local climbing = mapIndex ~= nil
			if not mapIndex then
				mapIndex, stage = 1, math.max(1, progress[1])
			end
			local count, kills, elites, bosses = runOf(MAPS[mapIndex :: number], stage :: number)
			local cleared = if won then count else math.min(LOSS_WAVES, count - 1)
			local share = cleared / count
			counters.wins += if won then 1 else 0
			counters.waves += cleared
			counters.kills += kills * share
			counters.eliteKills += elites * share
			counters.bossKills += if won then bosses else math.floor(bosses * share)
			formXp += (kills * share * Config.FORM_LEVEL.kill + elites * share * Config.FORM_LEVEL.eliteKill + (if won
				then bosses
				else 0) * Config.FORM_LEVEL.bossKill) * MAIN_SHARE
			gain("runs", AccountRules.xp(cleared, won), AccountRules.cogs(cleared, won), true)
			if won and climbing then
				progress[mapIndex :: number] = stage :: number
				addCogs("emblems", Config.EMBLEMS.bonus[stage :: number] + Config.EMBLEMS.crown[stage :: number])
				counters.topStage = math.max(counters.topStage, stage :: number)
				counters.topSolo = counters.topStage
				counters.stages += 1
			end
			if won and not wonToday then
				wonToday = true
				gain("goals", Config.DAILY.formGoal.xp, Config.DAILY.formGoal.cogs)
			end
			if run == GOAL_RUNS then
				gain("goals", poolXp, poolCogs)
			end
			if runs <= CODEX_RUNS then
				addCogs("codex", (enemyEntries + statusEntries) / CODEX_RUNS * Config.CODEX.cogs)
			end
			if runs <= THREAD_RUNS then
				addCogs("codex", threadEntries / THREAD_RUNS * Config.CODEX.threadCogs)
			end
			counters.level = AccountRules.level(xp)
			-- Buy forms and maps by the scenario's order (ORDERS) while anything is affordable.
			while true do
				local form = if bought < #order then formCost(bought + 1) else math.huge
				local map = if mapsOwned < #MAPS then mapCost(mapsOwned + 1) else math.huge
				local takeForm
				if scenario.buys == "Maps" then
					if cogs >= map then
						takeForm = false
					elseif form < math.huge and cogs - form >= (if map < math.huge then map else 0) then
						takeForm = true
					else
						break
					end
				else
					if math.min(form, map) == math.huge or cogs < math.min(form, map) then
						break
					end
					takeForm = form <= map
				end
				cogs -= if takeForm then form else map
				if takeForm then
					bought += 1
					counters.unlocks = bought
					addCogs("codex", Config.CODEX.cogs)
					first = first or runs
				else
					mapsOwned += 1
					firstMap = firstMap or runs
				end
			end
			for _, achievement in Config.ACHIEVEMENTS do
				local value = counters[achievement.stat]
				if value and value >= achievement.goal and not paid[achievement.id] then
					paid[achievement.id] = true
					addCogs("achievements", achievement.cogs)
				end
			end
			every = every or (bought >= #order and runs)
			everyMap = everyMap or (mapsOwned >= #MAPS and runs)
			everything = everything or (every and everyMap and runs)
			if everything and not atEverything then
				atEverything = { cogs = cogs, earned = earned }
			end
			level10 = level10 or (counters.level >= 10 and runs)
			level30 = level30 or (counters.level >= 30 and runs)
			if table.find(MARKS, runs) then
				marks[runs] = earned
			end
			stage10 = stage10 or (counters.topStage >= 10 and runs)
			allStages = allStages or (counters.stages >= stagesInAll and runs)
		end
	end
	table.insert(
		out,
		`| {scenario.perDay} | {scenario.winRate} | {scenario.buys} | {first or "-"} | {firstMap or "-"} | {every or "-"} | {everyMap or "-"} | {everything or "-"} | {level10 or "-"} | {level30 or "-"} | {stage10 or "-"} | {allStages or "-"} |`
	)
	table.insert(sources, {
		scenario = scenario,
		from = from,
		runs = runs,
		marks = marks,
		everything = everything,
		atEverything = atEverything,
		earned = earned,
	})
end

-- Where the Cogs came from over the whole stretch, per scenario.
table.insert(out, "")
table.insert(out, `Cogs earned over {DAYS} days, by source:`)
table.insert(
	out,
	"| Runs a day | Buys | Runs | Runs' pay | Levels | Streak | Goals | Achievements | Emblems | Codex | Challenges | Box | Total |"
)
table.insert(out, "|---|---|---|---|---|---|---|---|---|---|---|---|---|")
for _, entry in sources do
	local f = entry.from
	local sum = f.runs + f.levels + f.streak + f.goals + f.achievements + f.emblems + f.codex + f.challenges + f.box
	table.insert(
		out,
		string.format(
			"| %d | %s | %d | %d | %d | %d | %d | %d | %d | %d | %d | %d | %d |",
			entry.scenario.perDay,
			entry.scenario.buys,
			entry.runs,
			f.runs,
			f.levels,
			f.streak,
			f.goals,
			f.achievements,
			f.emblems,
			f.codex,
			f.challenges,
			f.box,
			sum
		)
	)
end

-- Cogs earned (all sources, before spending) by a run.
table.insert(out, "")
table.insert(out, "Cogs earned by run:")
local head, line = { "| Runs a day | Buys" }, { "|---|---" }
for _, mark in MARKS do
	table.insert(head, ` | {mark}`)
	table.insert(line, "|---")
end
table.insert(out, table.concat(head) .. " |")
table.insert(out, table.concat(line) .. "|")
for _, entry in sources do
	local row = { `| {entry.scenario.perDay} | {entry.scenario.buys}` }
	for _, mark in MARKS do
		table.insert(row, ` | {if entry.marks[mark] then math.round(entry.marks[mark]) else "-"}`)
	end
	table.insert(out, table.concat(row) .. " |")
end

-- Form levels: runs to level 10 for a form credited with `share` of the player's kills (stage 1, first normal map).
local capXp = 0
for level = 1, Config.FORM_LEVEL.cap do
	capXp += LevelRules.cost(level)
end
local normal = MAPS[1]
for _, info in Config.SURVIVAL_MAPS do
	if not info.test and info.group == "Normal" then
		normal = info.id
		break
	end
end
table.insert(out, "")
table.insert(out, `Form level {Config.FORM_LEVEL.cap} ({capXp} XP), runs won in a row on {normal} stage 1:`)
table.insert(out, "| Players | 15% of kills | 25% | 40% |")
table.insert(out, "|---|---|---|---|")
local _, kills, elites, bosses = runOf(normal, 1)
for _, players in { 1, 2, 4, 6 } do
	local scale = WaveRules.countScale(players)
	local perPlayer = (
		kills * scale * Config.FORM_LEVEL.kill
		+ elites * scale * Config.FORM_LEVEL.eliteKill
		+ bosses * Config.FORM_LEVEL.bossKill
	) / players
	local row = { `| {players}` }
	for _, share in { 0.15, 0.25, 0.4 } do
		table.insert(row, string.format("%.1f", capXp / (perPlayer * share)))
	end
	table.insert(out, table.concat(row, " | ") .. " |")
end

-- The late Cog sink, once everything is bought: the Cog Shelf while it's on (Config.COG_SHELF.on; how many such
-- runs its items cost), else the stock (StockRules; how many goods such a run buys).
local function lateRate(entry): number?
	local at = entry.atEverything
	return if at then (entry.earned - at.earned) / math.max(1, entry.runs - entry.everything) else nil
end
table.insert(out, "")
if Config.COG_SHELF.on then
	local shelfTotal, confetti, core, looks = 0, Config.COG_SHELF.confetti, Config.COG_SHELF.core, {}
	for _, id in CosmeticRules.COG_ITEMS do
		local price = Config.COSMETICS[id].cogs :: number
		shelfTotal += price
		if Config.COSMETICS[id].kind == "TitleLook" then
			table.insert(looks, price)
		end
	end
	table.sort(looks)
	table.insert(
		out,
		`Cog Shelf ({#CosmeticRules.COG_ITEMS} items, {shelfTotal} Cogs in all; Confetti {confetti}, Core {core}, title effects {looks[1] or "-"}-{looks[#looks] or "-"}): runs once everything is bought`
	)
	table.insert(
		out,
		"| Runs a day | Buys | Everything at run | Cogs saved then | Cogs a run after | Cheapest title effect | Confetti | Core | Whole shelf (days) |"
	)
	table.insert(out, "|---|---|---|---|---|---|---|---|---|")
	for _, entry in sources do
		local at, rate = entry.atEverything, lateRate(entry)
		if not at or not rate then
			table.insert(out, `| {entry.scenario.perDay} | {entry.scenario.buys} | - | - | - | - | - | - | - |`)
			continue
		end
		local whole = math.max(0, shelfTotal - at.cogs) / rate
		table.insert(
			out,
			string.format(
				"| %d | %s | %d | %d | %.0f | %s | %.1f | %.1f | %.0f (%.0f) |",
				entry.scenario.perDay,
				entry.scenario.buys,
				entry.everything,
				at.cogs,
				rate,
				if looks[1] then string.format("%.1f", looks[1] / rate) else "-",
				confetti / rate,
				core / rate,
				whole,
				whole / entry.scenario.perDay
			)
		)
	end
else
	local cheap, dear, sum = math.huge, 0, 0
	for _, id in StockRules.STOCKABLE do
		local price = StockRules.cogPrice(id) :: number
		cheap, dear, sum = math.min(cheap, price), math.max(dear, price), sum + price
	end
	local mean = sum / #StockRules.STOCKABLE
	table.insert(
		out,
		`Cog Shelf hidden (Config.COG_SHELF.on false): the stock is the late sink ({#StockRules.STOCKABLE} goods, {cheap}-{dear} Cogs, {string.format(
			"%.0f",
			mean
		)} on average): goods a run buys once everything is bought`
	)
	table.insert(
		out,
		"| Runs a day | Buys | Everything at run | Cogs saved then | Cogs a run after | Goods a run (average) | Cheapest a run | Dearest a run |"
	)
	table.insert(out, "|---|---|---|---|---|---|---|---|")
	for _, entry in sources do
		local at, rate = entry.atEverything, lateRate(entry)
		if not at or not rate then
			table.insert(out, `| {entry.scenario.perDay} | {entry.scenario.buys} | - | - | - | - | - | - |`)
			continue
		end
		table.insert(
			out,
			string.format(
				"| %d | %s | %d | %d | %.0f | %.1f | %.1f | %.1f |",
				entry.scenario.perDay,
				entry.scenario.buys,
				entry.everything,
				at.cogs,
				rate,
				rate / mean,
				rate / cheap,
				rate / dear
			)
		)
	end
end
return table.concat(out, "\n")
