--!strict
-- The tutorial match (mode "Tutorial", TutorialRules; DESIGN: Tutorial): walks each player through its steps, one
-- at a time, checked here on the server and mirrored in player attributes (TutorialRules.ATTR) for TutorialGuide.
-- A step comes up when the match reaches its wave and phase; a Task passes once its check holds (at once when the
-- player already did it), an Info step on RequestTutorial "Next", and any step whose phase has gone by is passed.
-- While a step is up, the player's coins are kept topped up to its `coins` (the shop step's to its cheapest offer
-- too), and a Task can be passed with RequestTutorial "Pass" (the guide's Skip step). MatchService asks `mayReady` before a Ready, `holds`
-- before ending a wave (a held combat Task keeps enemies coming), `waveOf` for each wave's enemies (the rush wave's
-- first try is Config.TUTORIAL_MATCH.rush) and hands over the Core's fall to `coreFell` (no loss: the wave is
-- retried). The first pick step levels a level 1 player up mid-match (ProgressService.levelNow), whose level pick
-- (LevelPicks) the guide shows; players already past level 1 skip the pick steps. Finishing or RequestTutorial
-- "Skip" marks the tutorial done in their profile (TutorialFlag); Skip also gives the level 2 lesson finishing would
-- (a level 1 player levels up, the pick waiting in the lobby) and sends them to the lobby.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AccountRules = require(ReplicatedStorage.Shared.AccountRules)
local Analytics = require(ServerScriptService.Common.Analytics)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseService = require(script.Parent.DefenseService)
local EconomyService = require(script.Parent.EconomyService)
local LoadoutRules = require(ReplicatedStorage.Shared.LoadoutRules)
local PickRules = require(ReplicatedStorage.Shared.PickRules)
local PlayerService = require(script.Parent.PlayerService)
local ProgressService = require(script.Parent.ProgressService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local StatsService = require(script.Parent.StatsService)
local Teleport = require(ServerScriptService.Common.Teleport)
local TutorialFlag = require(ServerScriptService.Common.TutorialFlag)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local Types = require(ReplicatedStorage.Shared.Types)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Unlocks = require(ServerScriptService.Common.Unlocks)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WeaponService = require(ServerScriptService.Common.WeaponService)

local ATTR = TutorialRules.ATTR
-- Studs a player walks from where they first stood for the Move step.
local MOVE_DISTANCE = 12

export type Match = {
	phase: () -> string,
	wave: () -> number,
	players: () -> { Player },
}

type Progress = {
	step: TutorialRules.Step?,
	-- The step that last came up for them (its coins paid, its pick decided), and when (os.clock()).
	entered: TutorialRules.Step?,
	enteredAt: number,
	-- Where the steps pick up after the Again step (the retried wave's Ready step).
	resume: TutorialRules.Step?,
	-- Whether this tutorial gave them a level pick (nil until the first pick step decides).
	picked: boolean?,
	-- Where they first stood, for the Move step.
	origin: Vector3?,
	-- Whether they ever rented a trap at the shop.
	bought: boolean,
}

local TutorialService = {}

local enabled = false
local match: Match
local progress: { [Player]: Progress } = {}
-- Whether the rush took the Core: nil until the rush wave is over.
local lost: boolean? = nil
-- Wave -> how many times the Core fell in it (besides the rush): each fall halves its enemies' HP for the retry,
-- so a struggling player can't loop a round forever.
local falls: { [number]: number } = {}

-- The form `player` picked at level 2 (Config.LEVEL_PICKS[2]), if they own one.
local function pickedForm(player: Player): Types.DefenseId?
	local unlocks = Unlocks.of(player)
	if not unlocks then
		return nil
	end
	for _, id in Config.LEVEL_PICKS[2] do
		if UnlockRules.has(unlocks, id) then
			return id :: Types.DefenseId
		end
	end
	return nil
end

local function placed(player: Player, id: string?): boolean
	return id ~= nil and table.find(DefenseService.formsOf(player), id :: Types.DefenseId) ~= nil
end

-- The sum of stat `stat` over `player`'s forms this match, or one form's (`form`).
local function counted(player: Player, stat: string, form: string?): number
	local record = StatsService.record(player.UserId)
	local total = 0
	if record then
		for id, formRecord in record.forms do
			if not form or id == form then
				local value = (formRecord :: any)[stat]
				if type(value) == "number" then
					total += value
				elseif type(value) == "table" then
					for _, amount in value do
						total += amount
					end
				end
			end
		end
	end
	return total
end

-- Whether `player` has done Task `step`.
local function done(player: Player, own: Progress, step: TutorialRules.Step): boolean
	local id = step.id
	if id == "Move" then
		local position = PlayerService.position(player)
		if position and not own.origin then
			own.origin = position
		end
		return position ~= nil and own.origin ~= nil and (position - own.origin :: Vector3).Magnitude >= MOVE_DISTANCE
	elseif id == "Tower" then
		return placed(player, "ArrowTower")
	elseif id == "Punch" then
		local weapon = WeaponService.weaponOf(player)
		return weapon ~= nil and (counted(player, "damage", weapon) > 0 or counted(player, "knocks", weapon) > 0)
	elseif id == "Barricade" then
		return placed(player, "Barricade")
	elseif id == "Pick" then
		return pickedForm(player) ~= nil and player:GetAttribute(PickRules.ATTR.Pick) == nil
	elseif id == "PlaceNew" then
		return placed(player, pickedForm(player))
	elseif id == "PitKill" then
		return counted(player, "pitKills") > 0
	elseif id == "Upgrade" then
		return DefenseService.upgradedBy(player)
	elseif id == "Shop" then
		return own.bought
	end
	-- Ready steps and the perk pick pass when their phase does.
	return false
end

local function mirror(player: Player, own: Progress)
	local step = own.step
	local list = TutorialRules.steps(own.picked ~= false, lost)
	-- Shown only once it has come up (`update` enters it in its wave and phase): a step passed early doesn't open
	-- the next one's window ahead of time.
	player:SetAttribute(ATTR.Step, if step and own.entered == step then step.id else "")
	player:SetAttribute(ATTR.Index, if step then table.find(list, step) or #list else #list)
	player:SetAttribute(ATTR.Count, #list)
	player:SetAttribute(ATTR.Form, pickedForm(player))
end

-- Moves `player` on to the step after their current one that comes for them.
local function advance(player: Player, own: Progress)
	local from = own.step
	if own.resume then
		own.step, own.resume = own.resume, nil
	else
		own.step = TutorialRules.after(if from then from.id else nil, own.picked ~= false, lost)
	end
	if from then
		Analytics.event(player, "TutorialStep", table.find(TutorialRules.STEPS, from) or 0, { from.id })
	end
	mirror(player, own)
end

-- Keeps `player`'s coins up to what step `step` needs: its `coins`, and on the shop step a rental and placing the
-- dearest offer too.
local function topUp(player: Player, step: TutorialRules.Step)
	local need = step.coins or 0
	if step.id == "Shop" then
		for _, offer in ShopRules.readOffers(player:GetAttributes()) do
			local stats = Config.DEFENSES[offer]
			if stats then
				need = math.max(need, ShopRules.rentCost(offer) + stats.cost)
			end
		end
	end
	local short = need - EconomyService.get(player)
	if short > 0 then
		EconomyService.give(player, short, "Tutorial")
	end
end

-- The step comes up for `player`: tops up their coins, and the first pick step decides whether they get a level.
-- Returns false when the step was passed instead (no pick for them).
local function enter(player: Player, own: Progress, step: TutorialRules.Step): boolean
	if step.pick and own.picked == nil then
		local data = player:GetAttribute(AccountRules.ATTR.Xp)
		own.picked = typeof(data) == "number" and ProgressService.levelNow(player)
		if not own.picked then
			return false
		end
	end
	topUp(player, step)
	return true
end

-- Runs `player`'s steps as far as the match allows.
local function update(player: Player, own: Progress)
	local phase, wave = match.phase(), match.wave()
	for _ = 1, #TutorialRules.STEPS do
		if next(LoadoutRules.readRented(player:GetAttributes())) then
			own.bought = true
		end
		local step = own.step
		if not step then
			return
		end
		if TutorialRules.isPast(step, wave, phase) then
			advance(player, own)
		elseif not TutorialRules.isNow(step, wave, phase) then
			return
		else
			if player:GetAttribute(ATTR.Step) ~= step.id or own.entered ~= step then
				own.entered, own.enteredAt = step, os.clock()
				if not enter(player, own, step) then
					advance(player, own)
					continue
				end
				mirror(player, own)
			end
			if step.kind == "Task" and done(player, own, step) then
				advance(player, own)
			else
				-- A lesson's Task keeps its coins topped up until it's done; Info and Ready steps pay once.
				if step.kind == "Task" and not step.ready then
					topUp(player, step)
				end
				return
			end
		end
	end
end

-- `player`'s set shop offers (ShopService.curate): the cheapest Config.SHOP_OFFERS traps they don't own and don't
-- have in a slot.
function TutorialService.offers(player: Player): { [number]: Types.DefenseId }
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

-- Whether the match is the tutorial.
function TutorialService.enabled(): boolean
	return enabled
end

function TutorialService.add(player: Player)
	if not enabled or progress[player] then
		return
	end
	local own: Progress = { step = TutorialRules.STEPS[1], picked = nil, bought = false, enteredAt = 0 }
	progress[player] = own
	mirror(player, own)
end

function TutorialService.remove(player: Player)
	progress[player] = nil
end

-- Whether `player` may ready up: only on a Ready step (or once every step is behind them).
function TutorialService.mayReady(player: Player): boolean
	local own = progress[player]
	if not enabled or not own or not own.step then
		return true
	end
	return own.step.ready == true and own.entered == own.step
end

-- Whether the wave must go on: someone's current step is a held combat Task not done yet, for at most
-- Config.TUTORIAL_MATCH.holdMax seconds (then the wave ends and the step is passed, so nobody is stuck).
function TutorialService.holds(): boolean
	if not enabled then
		return false
	end
	for _, own in progress do
		local step = own.step
		if
			step
			and step.hold
			and own.entered == step
			and TutorialRules.isNow(step, match.wave(), match.phase())
			and os.clock() - own.enteredAt < Config.TUTORIAL_MATCH.holdMax
		then
			return true
		end
	end
	return false
end

-- Wave `wave`'s enemies and HP scale: the rush on the rush wave's first try.
function TutorialService.waveOf(wave: number): (Types.Wave, number)
	local tutorial = Config.TUTORIAL_MATCH
	if wave == TutorialRules.RUSH_WAVE and lost == nil then
		return tutorial.rush, tutorial.rushToughness
	end
	return tutorial.waves[wave] or {}, tutorial.toughness * 0.5 ^ (falls[wave] or 0)
end

-- The Core fell in wave `wave`, and MatchService has already put the team back in that wave's build phase (the
-- tutorial never loses). The rush's fall brings up the Oops step; any other, the Again step (its retry easier:
-- `falls`) and then that wave's Ready step.
function TutorialService.coreFell(wave: number)
	local rush = wave == TutorialRules.RUSH_WAVE and lost == nil
	if rush then
		lost = true
	else
		falls[wave] = (falls[wave] or 0) + 1
	end
	for player, own in progress do
		own.step = TutorialRules.get(if rush then "Oops" else "Again")
		own.resume = if rush then nil else TutorialRules.readyOf(wave, own.picked ~= false, lost)
		own.entered = nil
		mirror(player, own)
	end
end

-- The match ended: the tutorial is done for everyone here.
function TutorialService.finish(players: { Player })
	if not enabled then
		return
	end
	for _, player in players do
		TutorialFlag.set(player, TutorialFlag.DONE)
		local own = progress[player]
		if own then
			own.step = nil
			mirror(player, own)
		end
		Analytics.event(player, "TutorialFinished", 1)
	end
end

-- `on`: this match is the tutorial. Call once, before players join.
function TutorialService.start(on: boolean, given: Match)
	enabled = on
	match = given
	if not on then
		return
	end
	RemoteService.listen("RequestTutorial", { Validate.oneOf(TutorialRules.ACTIONS) }, function(player, action)
		local own = progress[player]
		if not own then
			return
		end
		if action == "Skip" then
			if TutorialFlag.set(player, TutorialFlag.DONE) then
				-- Skipping leaves them where finishing would: the level 2 lesson (once; its pick waits in the
				-- lobby's PickMenu and the level up in their reward inbox).
				ProgressService.levelNow(player)
				Analytics.event(player, "TutorialSkipped", table.find(TutorialRules.STEPS, own.step :: any) or 0)
				task.spawn(Teleport.toLobby, { player })
			end
			return
		end
		local step = own.step
		if not step or own.entered ~= step then
			return
		end
		-- "Pass": the guide's Skip step on a Task.
		local stuck = action == "Pass" and TutorialRules.passable(step)
		if (action == "Next" and step.kind == "Info") or stuck then
			if stuck then
				Analytics.event(player, "TutorialStepPassed", table.find(TutorialRules.STEPS, step) or 0, { step.id })
			end
			advance(player, own)
			update(player, own)
		end
	end)
	task.spawn(function()
		while true do
			-- The rush is over once the match is past it without the Core falling.
			if lost == nil and match.wave() > TutorialRules.RUSH_WAVE then
				lost = false
			end
			for player, own in progress do
				xpcall(update, function(message)
					warn(`[TutorialService] update failed: {message}`, debug.traceback())
				end, player, own)
			end
			task.wait(Config.MATCH_TICK)
		end
	end)
end

return TutorialService
