--!strict
-- The tutorial match's beat runner (mode "Tutorial"; TutorialRules, the script in TutorialBeats, its handlers in
-- TutorialActions). The match is solo, so one script runs for the whole match, checked against its first player
-- and mirrored on every player's attributes (TutorialRules.ATTR) for TutorialGuide. Each step: its setup runs and it
-- comes up; while it's up its coins are topped up and only its live inputs work (`allows`, RemoteService's gate;
-- movement too unless `still`); only its check passes it (at once when already done: a replay): the tutorial waits
-- for the player (user 2026-11-13). Its fallback, a safety net for what the player can't fix, runs every `after`
-- seconds while it's up; its clock stops while the player is away (RequestTutorial Away/Back). Its cleanup runs as it ends. Each beat is a step of the
-- "Tutorial" funnel (Analytics). The Core never drops under `coreFloor` outside a `mayLose` step; a fall there
-- outside the hook goes back to the wave's Ready step (TutorialRules.readyBefore). Finishing or RequestTutorial
-- "Skip" marks the tutorial done (TutorialFlag; a Skip before the profile loads waits for it); Skip also banks level
-- 2 as finishing would and sends them to the lobby.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Analytics = require(ServerScriptService.Common.Analytics)
local Onboarding = require(ServerScriptService.Common.Onboarding)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseService = require(script.Parent.DefenseService)
local EconomyService = require(script.Parent.EconomyService)
local EnemyService = require(script.Parent.EnemyService)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local PlayerService = require(script.Parent.PlayerService)
local ProgressService = require(script.Parent.ProgressService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local ShopService = require(script.Parent.ShopService)
local Teleport = require(ServerScriptService.Common.Teleport)
local TutorialActions = require(script.Parent.TutorialActions)
local TutorialBeats = require(ReplicatedStorage.Shared.TutorialBeats)
local TutorialFlag = require(ServerScriptService.Common.TutorialFlag)
local TutorialHook = require(script.Parent.TutorialHook)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local TutorialSpots = require(script.Parent.TutorialSpots)
local Types = require(ReplicatedStorage.Shared.Types)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Validate = require(ReplicatedStorage.Shared.Validate)

local ATTR = TutorialRules.ATTR
local BEATS = TutorialBeats.BEATS
local FUNNEL = "Tutorial"
-- At most this many steps pass in one tick (steps already done chain at once).
local CHAIN_MAX = 20

local TutorialService = {}

local enabled = false
local match: TutorialActions.Match
-- The current beat and step (numbers into BEATS), nil before the first player joins and once done.
local beatAt: number? = nil
local stepAt: number? = nil
local done = false
-- When the current step came up (os.clock() and server time), and its memo.
local enteredAt = 0
local enteredServerAt = 0
local memo: TutorialActions.Memo = {}
-- The current step's valid cells, worked out from its spot (or line) as it comes up; a line's drop out as they're
-- built on (`refreshLine`). `cframe` is the first's face middle.
local tileAt: { grid: number, cells: { { number } }, cframe: CFrame }? = nil
-- One go through the funnel.
local session = HttpService:GenerateGUID(false)
local refreshLine: () -> boolean
-- The map spot the lead player is held on (Step `hold`), nil while they're free.
local held: string? = nil
-- When (os.clock()) the lead player went away (RequestTutorial Away), nil while they're here.
local awaySince: number? = nil
-- Which of the current step's lessons (Step `lessons`) have passed, and when (os.clock()) reinforcements last came.
local learned: { [number]: boolean } = {}
local reinforcedAt = 0
-- Players who pressed Skip (once is enough: the first one banks and teleports; the tutorial server is short-lived).
local skipping: { [Player]: true } = {}

-- The player the script is checked against: the match's first.
local function lead(): Player?
	return match.players()[1]
end

-- Form `form`'s footprint size (1 when it isn't a defense).
local function sizeOf(form: string?): number
	local stats = if form then Config.DEFENSES[form] else nil
	return if stats then stats.size else 1
end

local function current(): TutorialRules.Step?
	if not beatAt or not stepAt then
		return nil
	end
	return BEATS[beatAt].steps[stepAt]
end

-- Logs a failed handler instead of stopping the runner.
local function try(what: string, callback: () -> ()): boolean
	return xpcall(callback, function(message)
		warn(`[TutorialService] {what} failed: {message}`, debug.traceback())
	end)
end

local function runAll(player: Player, calls: { TutorialRules.Call }?)
	if not calls then
		return
	end
	for _, call in calls do
		try(call.kind, function()
			TutorialActions.runs[call.kind](player, call, memo)
		end)
	end
end

-- Mirrors the current step on `player`.
local function mirror(player: Player)
	local step = current()
	local beat = if beatAt then BEATS[beatAt] else nil
	player:SetAttribute(ATTR.Beat, if beat and step then beat.id else nil)
	player:SetAttribute(ATTR.Step, if step then step.id else nil)
	player:SetAttribute(ATTR.StepAt, if step then enteredServerAt else nil)
	player:SetAttribute(ATTR.Live, if step then TutorialRules.encodeLive(step.live) else nil)
	player:SetAttribute(ATTR.Form, if step then step.form else nil)
	local tile = if tileAt and #tileAt.cells > 0 then tileAt else nil
	player:SetAttribute(ATTR.Tile, if tile then TutorialRules.encodeTile(tile.grid, tile.cells) else nil)
	player:SetAttribute(ATTR.TileAt, if tile then tile.cframe else nil)
	player:SetAttribute(ATTR.Face, if step then step.face else nil)
	PlayerService.setStill(player, step ~= nil and (step.still == true or held ~= nil))
end

local function mirrorAll()
	for _, player in match.players() do
		mirror(player)
	end
end

-- A line step's cells: the whole line from its spots, less those something stands on now. Returns whether they
-- changed.
function refreshLine(): boolean
	local step = current()
	local line = step and step.line
	if not tileAt or not line then
		return false
	end
	local size = sizeOf(step and step.form)
	local _, cells = TutorialSpots.lineOf(line[1], line[2], size)
	local open = {}
	if cells then
		for _, cell in cells do
			if not DefenseService.at(tileAt.grid, cell[1], cell[2]) then
				table.insert(open, cell)
			end
		end
	end
	local was = TutorialRules.encodeTile(tileAt.grid, tileAt.cells)
	tileAt.cells = open
	local grid = DefenseService.grids()[tileAt.grid]
	tileAt.cframe = if grid and open[1]
		then BuildRules.footprintCFrame(grid, open[1][1], open[1][2], size, 0)
		else CFrame.identity
	return TutorialRules.encodeTile(tileAt.grid, open) ~= was
end

-- Brings up beat `beat`'s step `step`: its setup runs.
local function enter(player: Player, beat: number, step: number)
	beatAt, stepAt = beat, step
	enteredAt, enteredServerAt = os.clock(), workspace:GetServerTimeNow()
	if awaySince then
		awaySince = enteredAt
	end
	memo = {}
	tileAt = nil
	learned, reinforcedAt = {}, 0
	local now = BEATS[beat].steps[step]
	-- Held on the same spot from step to step; let go otherwise.
	if now.hold ~= held then
		held = nil
	end
	local tile, line = now.tile, now.line
	if tile then
		local grid, x, z, cframe = TutorialSpots.tileOf(tile, sizeOf(now.form))
		if grid and x and z and cframe then
			-- A bigger form's footprint: its corner cell (any footprint covering it fits).
			tileAt = { grid = grid, cells = { { x, z } }, cframe = cframe }
		else
			warn(`[TutorialService] no tile spot {tile} on a grid: placing anywhere`)
		end
	elseif line then
		local grid, cells = TutorialSpots.lineOf(line[1], line[2], sizeOf(now.form))
		if grid and cells then
			tileAt = { grid = grid, cells = cells, cframe = CFrame.identity }
			refreshLine()
		else
			warn(`[TutorialService] no line {line[1]}-{line[2]} on a grid: placing anywhere`)
		end
	end
	if step == 1 then
		Analytics.funnel(player, FUNNEL, session, beat, BEATS[beat].id)
		Onboarding.step(player, "TutorialStarted")
	end
	runAll(player, BEATS[beat].steps[step].setup)
	mirrorAll()
end

-- The current step ends: its cleanup runs and the next comes up (or the script is done).
local function leave(player: Player)
	local step = current()
	if not step or not beatAt or not stepAt then
		return
	end
	runAll(player, step.cleanup)
	local nextBeat, nextStep = TutorialRules.after(BEATS, beatAt, stepAt)
	if nextBeat and nextStep then
		enter(player, nextBeat, nextStep)
	else
		beatAt, stepAt, done = nil, nil, true
		tileAt = nil
		mirrorAll()
	end
end

local function passes(player: Player, call: TutorialRules.Call): boolean
	local passed = false
	try(call.kind, function()
		passed = TutorialActions.checks[call.kind](player, call, memo)
	end)
	return passed
end

local function checked(player: Player, step: TutorialRules.Step): boolean
	return passes(player, step.check)
end

-- A fight step's lessons (Step `lessons`): each checked until it passes; while one hasn't and no enemy is out,
-- reinforcements come for the first still to pass, every Config.TUTORIAL_MATCH.reinforce.every seconds.
local function teach(player: Player, step: TutorialRules.Step)
	local pending: TutorialRules.Call? = nil
	for index, lesson in step.lessons or {} :: { TutorialRules.Call } do
		if not learned[index] then
			learned[index] = passes(player, lesson)
			pending = if learned[index] then pending else pending or lesson
		end
	end
	local every = Config.TUTORIAL_MATCH.reinforce.every
	if
		pending
		and step.hold
		and match.phase() == "Combat"
		and match.enemiesLeft() == 0
		and os.clock() - reinforcedAt >= every
	then
		reinforcedAt = os.clock()
		local lesson, hold = pending, step.hold
		try(lesson.kind, function()
			TutorialActions.reinforce(lesson, hold)
		end)
	end
end

-- Runs the script as far as the match allows.
local function update()
	local player = lead()
	if not player or done then
		return
	end
	if not beatAt then
		enter(player, 1, 1)
	end
	for _ = 1, CHAIN_MAX do
		local step = current()
		if not step then
			return
		end
		local short = (step.coins or 0) - EconomyService.get(player)
		if short > 0 then
			EconomyService.give(player, short, "Tutorial")
		end
		if refreshLine() then
			mirrorAll()
		end
		-- Away from the spot while held (a respawn): let go, so they can walk back.
		local position = PlayerService.position(player)
		local holdSpot = if held then TutorialSpots.spot(held) else nil
		if holdSpot and position then
			local offset = position - holdSpot.Position
			if Vector3.new(offset.X, 0, offset.Z).Magnitude > Config.TUTORIAL_MATCH.hold * 2 then
				held = nil
				mirrorAll()
			end
		end
		-- Arrived at the spot to stay on: stood on it and held there.
		if step.hold and held ~= step.hold then
			local spot = TutorialSpots.spot(step.hold)
			local character = player.Character
			if spot and character and position then
				local offset = position - spot.Position
				if Vector3.new(offset.X, 0, offset.Z).Magnitude <= Config.TUTORIAL_MATCH.hold then
					local pivot = character:GetPivot()
					PlayerService.teleport(
						player,
						pivot.Rotation + Vector3.new(spot.Position.X, pivot.Position.Y, spot.Position.Z)
					)
					held = step.hold
					mirrorAll()
				end
			end
		end
		teach(player, step)
		if checked(player, step) then
			leave(player)
		else
			-- The safety net, every `after` seconds while the step is up and the player is here.
			local after = step.after
			if step.fallback and after and not awaySince and os.clock() - (memo.ranAt or enteredAt) >= after then
				memo.ranAt = os.clock()
				Analytics.event(player, "TutorialFallback", beatAt or 0, { step.id })
				runAll(player, { step.fallback })
			end
			return
		end
	end
end

-- `player`'s set shop offers (ShopService.curate): while the Core is hurt the Core Patch first (the counters' patch
-- lesson points at the first offer), then the cheapest traps they don't own and don't have in a slot, up to
-- Config.SHOP_OFFERS in all.
function TutorialService.offers(player: Player): { [number]: string }
	local traps = TutorialService.trapOffers(player)
	if match.coreHp() >= Config.CORE_MAX_HP then
		return traps
	end
	local offers: { string } = { "CorePatch" }
	table.move(traps, 1, math.min(#traps, Config.SHOP_OFFERS - 1), 2, offers)
	return offers
end

-- The cheapest Config.SHOP_OFFERS traps `player` doesn't own and doesn't have in a slot.
function TutorialService.trapOffers(player: Player): { [number]: Types.DefenseId }
	local unlocks = UnlockRules.decode(player:GetAttribute(UnlockRules.ATTR.Unlocks))
	local slots = LoadoutRules.readSlots(player:GetAttributes())
	local forms = {}
	for _, id in ShopRules.POOL do
		if not UnlockRules.has(unlocks, id) and not LoadoutRules.slotOf(slots, id) then
			table.insert(forms, id)
		end
	end
	table.sort(forms, function(a, b)
		local costA, costB = Config.DEFENSES[a].cost, Config.DEFENSES[b].cost
		return if costA ~= costB then costA < costB else Config.DEFENSES[a].order < Config.DEFENSES[b].order
	end)
	return table.move(forms, 1, math.min(#forms, Config.SHOP_OFFERS), 1, {})
end

-- Whether a placement (remote `name`, form `form`, then its grid and cells) fits the step's valid cells: a single
-- one (RequestPlaceDefense) by its footprint, turned the step's `face` way when it has one; a line
-- (RequestPlaceLine) only when every piece of it starts on a valid cell (the step's own pieces, edge to edge).
local function onTile(attributes: { [string]: unknown }, name: string, form: string, ...: unknown): boolean
	local grid, x1, z1, x2, z2 = ...
	if type(grid) ~= "number" or type(x1) ~= "number" or type(z1) ~= "number" then
		return true
	end
	if name == "RequestPlaceLine" then
		if type(x2) ~= "number" or type(z2) ~= "number" then
			return true
		end
		-- Cells already built on are skipped by the placement anyway.
		for _, cell in BuildRules.line(x1, z1, x2, z2, Config.LINE_MAX, sizeOf(form)) do
			if
				not TutorialRules.onTile(attributes, grid, cell[1], cell[2], 1)
				and not DefenseService.at(grid, cell[1], cell[2])
			then
				return false
			end
		end
		return true
	end
	local stats = Config.DEFENSES[form]
	local size = sizeOf(form)
	-- A line form's piece starts on a valid cell exactly, so the rest of the line still fits edge to edge.
	if not TutorialRules.onTile(attributes, grid, x1, z1, if stats and stats.line then 1 else size) then
		return false
	end
	-- RequestPlaceDefense's rotation follows the cell (`x2` here).
	local face = attributes[ATTR.Face]
	local gridAt = DefenseService.grids()[grid]
	if typeof(face) == "Vector3" and stats and stats.turns and gridAt then
		return x2 == BuildRules.facing(gridAt, x1, z1, size, face)
	end
	return true
end

-- RemoteService's gate: whether `player` may send remote `name` (first argument `first`) now. Outside the tutorial
-- and once it's done everything goes but what it never allows (TutorialRules.actionOf).
function TutorialService.allows(player: Player, name: string, first: unknown, ...: unknown): boolean
	if not enabled then
		return true
	end
	local action = TutorialRules.actionOf(name, first)
	if action == nil then
		return true
	elseif action == "Blocked" then
		return false
	elseif done then
		return true
	elseif not current() then
		-- Before the first step comes up (the runner's first tick), nothing is live yet.
		return false
	end
	-- The shop lesson's forms can't be equipped or set until they're unlocked.
	if name == "RequestEquipWeapon" and TutorialActions.isStaged(first) then
		return false
	elseif name == "RequestSetTrap" and TutorialActions.isStaged((...)) then
		return false
	end
	-- The sell lesson sells its one form (not the Barricade line or the kill box); the patch lesson, whose coins
	-- come back each tick, buys the patch (its first offer) and nothing else.
	local step = current()
	local check = step and step.check
	if action == "Sell" and check and check.kind == "Sold" then
		if typeof(first) ~= "Instance" or first:GetAttribute(BuildRules.ATTR.Defense) ~= check.form then
			return false
		end
	elseif action == "Shop" and check and check.kind == "Patched" then
		if name ~= "RequestBuyGood" or first ~= 1 then
			return false
		end
	end
	local attributes = player:GetAttributes()
	if (action == "Place" or action == "Barricade") and type(first) == "string" then
		return TutorialRules.mayPlace(attributes, first) and onTile(attributes, name, first, ...)
	end
	return TutorialRules.isLive(attributes, action :: TutorialRules.Action)
end

-- Whether the wave may not end yet (MatchService): one of the current step's lessons hasn't passed.
function TutorialService.holdsWave(): boolean
	local step = current()
	if not enabled or not step then
		return false
	end
	for index in step.lessons or {} :: { TutorialRules.Call } do
		if not learned[index] then
			return true
		end
	end
	return false
end

-- The share of the Core's HP it can't drop under now: none outside the tutorial or in a `mayLose` step.
function TutorialService.coreFloor(): number
	local step = current()
	if not enabled or (step and step.mayLose) then
		return 0
	end
	return Config.TUTORIAL_MATCH.coreFloor
end

-- Wave `wave`'s enemies and the HP scales of its enemies and bosses: while the hook runs (TutorialHook), its
-- horde with a troll nothing fells.
function TutorialService.waveOf(wave: number): (Types.Wave, number, number)
	local toughness = Config.TUTORIAL_MATCH.toughness
	if TutorialHook.running() then
		local hook = Config.TUTORIAL_MATCH.hook
		return hook.wave, toughness * hook.hp, toughness * hook.bossHp
	end
	-- The funnel's wave 2: goblins that live through a knock (Config.TUTORIAL_MATCH.funnel.hp); the counters' wave 5:
	-- an Ogre that reaches the Core (counters.hp); the rest gentle.
	local tutorial = Config.TUTORIAL_MATCH
	local hp = toughness
		* (if wave == 2 then tutorial.funnel.hp elseif wave == 5 then tutorial.counters.hp else tutorial.gentle.hp)
	return Config.TUTORIAL_MATCH.waves[wave] or {}, hp, toughness * tutorial.boss.hp
end

-- The size of wave `wave`'s boss (Config.TUTORIAL_MATCH.boss: the last wave's troll), or nil for none; the hook
-- sends its own (TutorialHook).
function TutorialService.bossSize(wave: number): Types.BossSize?
	return if wave == Config.TUTORIAL_MATCH.boss.wave and not TutorialHook.running() then "Full" else nil
end

-- Wave `wave`'s walking pace and flyers' pace in the air (EnemyService.setPace): the hook's horde at the usual
-- `pace`, the basics' wave 1 and the funnel's wave 2 at their own (Config.TUTORIAL_MATCH.basics.pace, funnel.pace),
-- the counters' wave 6 at the usual pace with its Glider at counters.airPace (slow enough to hit as it passes).
function TutorialService.paceOf(wave: number): (number, number)
	local tutorial = Config.TUTORIAL_MATCH
	if TutorialHook.running() then
		return tutorial.pace, tutorial.pace
	elseif wave == 1 then
		return tutorial.basics.pace, tutorial.basics.pace
	elseif wave == 2 then
		return tutorial.funnel.pace, tutorial.funnel.pace
	elseif wave == 6 then
		return tutorial.pace, tutorial.counters.airPace
	end
	return tutorial.pace, tutorial.pace
end

-- Whether wave `wave`'s end brings the perk pick (Config.TUTORIAL_MATCH.perkWaves); else the next build comes.
function TutorialService.perkAfter(wave: number): boolean
	return table.find(Config.TUTORIAL_MATCH.perkWaves, wave) ~= nil
end

-- The Core fell: shows the hook's loss (TutorialHook.showFall) and returns the seconds MatchService waits before
-- resetting the wave (its shatter and grey screen), 0 outside the hook.
function TutorialService.fallDelay(): number
	if not TutorialHook.running() then
		return 0
	end
	-- However the Core broke, the hook's loss shows.
	TutorialHook.showFall()
	return Config.TUTORIAL_MATCH.hook.fall
end

-- The Core fell in wave `wave` (only in a `mayLose` step; MatchService already put the team back in that wave's
-- build phase): the hook's loss.
function TutorialService.coreFell(wave: number)
	local player, step = lead(), current()
	if player then
		Analytics.event(player, "TutorialCoreFell", wave, { if step then step.id else "" })
	end
	if TutorialHook.running() then
		TutorialHook.onFell()
		return
	end
	-- Any other scripted loss: back to the wave's Ready step, as the wave is retried from its build phase.
	if not player or not step or not beatAt or not stepAt then
		return
	end
	local readyBeat, readyStep = TutorialRules.readyBefore(BEATS, beatAt, stepAt)
	if readyBeat and readyStep then
		runAll(player, step.cleanup)
		enter(player, readyBeat, readyStep)
	end
end

-- The lead player went away (`away`: the Roblox menu, or the window unfocused) or came back: fallback clocks stop
-- meanwhile, so the tutorial doesn't play itself while they can't see it.
local function setAway(away: boolean)
	local now = os.clock()
	if away and not awaySince then
		awaySince = now
	elseif not away and awaySince then
		local gone = now - awaySince
		enteredAt += gone
		if memo.ranAt then
			memo.ranAt += gone
		end
		awaySince = nil
	end
end

-- Skips the tutorial for `player` once their profile is loaded (TutorialFlag needs it).
local function skip(player: Player)
	if skipping[player] then
		return
	end
	skipping[player] = true
	while player.Parent and not TutorialFlag.set(player, TutorialFlag.DONE) do
		task.wait(0.5)
	end
	if not player.Parent then
		return
	end
	-- Skipping leaves them where finishing would: level 2 (once; the level up waits in their reward inbox). The
	-- starting kit is theirs either way.
	ProgressService.levelNow(player)
	local beat = if beatAt then BEATS[beatAt].id else "Done"
	local step = current()
	Analytics.event(player, "TutorialSkipped", beatAt or 0, { beat, if step then step.id else "" })
	Onboarding.step(player, "TutorialEnded")
	Teleport.toLobby({ player })
end

-- A player joins (after LoadoutService.add): only their filled slots are open; the beats open the rest as they hand
-- out traps (TutorialActions Give).
function TutorialService.add(player: Player)
	if enabled then
		local filled = 0
		for _ in LoadoutRules.readSlots(player:GetAttributes()) do
			filled += 1
		end
		player:SetAttribute(LoadoutRules.ATTR.OpenSlots, math.max(filled, 1))
		if player == lead() then
			-- A new lead starts here, not away.
			setAway(false)
		end
		mirror(player)
	end
end

-- The match ended: the tutorial is done for everyone here.
function TutorialService.finish(players: { Player })
	if not enabled then
		return
	end
	-- The step up when the match ended (the win ends it before the runner sees its check) cleans up too: the log
	-- lesson's loop, watches.
	local step, leader = current(), lead()
	if step and leader and not done then
		runAll(leader, step.cleanup)
	end
	beatAt, stepAt, done = nil, nil, true
	tileAt, held = nil, nil
	for _, player in players do
		TutorialFlag.set(player, TutorialFlag.DONE)
		mirror(player)
		Analytics.funnel(player, FUNNEL, session, #BEATS + 1, "Done")
		Analytics.event(player, "TutorialFinished", 1)
		Onboarding.step(player, "TutorialEnded")
	end
end

-- `on`: this match is the tutorial. Call once, before players join.
function TutorialService.start(on: boolean, given: TutorialActions.Match)
	enabled = on
	match = given
	if not on then
		return
	end
	local problem = TutorialActions.problem(BEATS)
	assert(not problem, `TutorialService: {problem}`)
	TutorialActions.start(given)
	EnemyService.setHitScale(Config.TUTORIAL_MATCH.gentle.hits)
	ShopService.onStaged(TutorialActions.buyStaged)
	RemoteService.setGate(TutorialService.allows)
	RemoteService.listen("RequestTutorial", { Validate.oneOf(TutorialRules.REQUESTS) }, function(player, action)
		if not table.find(match.players(), player) then
			return
		elseif action == "Skip" then
			task.spawn(skip, player)
		elseif action == "Short" then
			-- The coins lesson's refused placement (the client refuses it for coins before sending it).
			local step = current()
			if step and step.short then
				TutorialActions.noteShort()
			end
		elseif player == lead() then
			setAway(action == "Away")
		end
	end)
	task.spawn(function()
		while true do
			try("update", update)
			task.wait(Config.MATCH_TICK)
		end
	end)
end

return TutorialService
