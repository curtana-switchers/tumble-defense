--!strict
-- The test range (mode "Range"; DESIGN: Test range): each EnemySpawn is a lane (RangeRules). A lane can hold a
-- dummy (RequestRangeDummy) that walks it on a loop (EnemyService.setLooping) and, after it dies, comes back
-- Config.RANGE_RESPAWN later; its time to kill (first damage, to HP or armor, or knock, until death) goes to the lane's
-- Ttk attribute. A boss sent down a lane walks it once. Lanes and their dummies reach clients as RangeRules
-- attributes on MatchState, with each lane's readout (damage, DPS, kills and times to kill, crowd control) since
-- the last RequestRangeReset; each player's weapon readout (damage their weapon hits dealt to any enemy here,
-- from EnemyService.onDamage) goes on the Player. A lane's EnemySpawn (SandboxMap) can fill it on arrival (Fill),
-- stand its dummies where they spawn (Still: EnemyService.standAt) and hold several at once (Count, Gap studs
-- apart along it; each comes back on its own), send a walking pack (Pack: they come back together, Config.RANGE_PACK_GAP
-- apart, once the whole pack is down), or let its dummies reach its end (Reach: the Core stand-in, counting Leaks and
-- CoreDamage). A dummy's Dares change each spawn (PerkRules.dareSpawn) and add extras to each pack (dareExtra).
-- Checkpoint gates (CheckpointService) stand again Config.RANGE_GATE_BACK after one breaks, and on a reset.
-- RequestRangeLevel pins every form of the player's at one level (FormLevels.pin).
-- RequestRangePay (with the pass) picks the stage the range's kills pay as (payStage); each player's kill coins
-- since their reset are their RangeRules.ATTR.Coins (`paid`).
-- The map's TestSpots are published for Go to (RequestSandboxGoTo). RequestRangeClear (Clear lane) empties a lane
-- and takes the caller's defenses off it (RangeRules.laneOf over each lane's mouth to its RouteGoal).
-- In Studio, ServerStorage.DebugRangeDummy (BindableEvent: lane or 0 for every lane, kind or "" to empty it,
-- armor pieces) sets lane dummies and ServerStorage.DebugRangeReset clears every lane's readout, for tests
-- (tests/TtkLive.luau).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local ArmorRules = require(ReplicatedStorage.Shared.ArmorRules)
local BossRules = require(ReplicatedStorage.Shared.BossRules)
local BossService = require(script.Parent.BossService)
local CheckpointService = require(script.Parent.CheckpointService)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseService = require(script.Parent.DefenseService)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local EnemyService = require(script.Parent.EnemyService)
local FormLevels = require(ServerScriptService.Common.FormLevels)
local MapService = require(script.Parent.MapService)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local PlayerService = require(script.Parent.PlayerService)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local StatusRules = require(ReplicatedStorage.Shared.StatusRules)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WeaponReadout = require(ServerScriptService.Common.WeaponReadout)

local TICK = 0.1
local MAX_COUNT = RangeRules.MAX_COUNT

-- A lane's readout since the last reset (RangeRules.FIELDS).
type Stats = {
	damage: number,
	-- Seconds from first hit to death of the dummies that died.
	engaged: number,
	kills: number,
	ttkSum: number,
	stun: number,
	knocked: number,
	slow: number,
	knocks: number,
	statuses: { [string]: number },
	leaks: number,
	coreDamage: number,
}

-- One of a lane's dummies.
type Slot = {
	-- The dummy out now, the armor it wears, its HP plus armor when it spawned, and when it was first hurt or
	-- knocked (0 = not yet).
	instance: Folder?,
	armor: { Types.ArmorId },
	full: number,
	hitAt: number,
	-- When its HP hit 0 (0 = not yet): a defeated enemy lingers a moment before it is removed.
	diedAt: number,
	-- It reached the lane's end (a leak, not a kill).
	leaked: boolean,
	-- A dummy is due at `respawnAt`.
	armed: boolean,
	respawnAt: number,
	connection: RBXScriptConnection?,
	-- A boss dummy's second stage (its next phase or its crew): never comes back on its own.
	stage: boolean?,
}

type Lane = {
	dummy: RangeRules.Dummy?,
	stats: Stats,
	-- Its dummies stand where they spawn, slot k `gap` * (k - 1) studs along the lane: `count` of them, each
	-- back on its own.
	still: boolean,
	gap: number,
	count: number,
	-- A walking lane's pack size when its dummy names none.
	pack: number,
	-- Its dummies reach its end (the Core stand-in).
	reach: boolean,
	slots: { Slot },
	-- A boss dummy fell and its second stage is out: the boss comes back once all of it is down.
	staging: boolean?,
}

local RangeService = {}

local lanes: { Lane } = {}
-- Each lane's walk seen from above, mouth to RouteGoal (a Still lane's: its mouth), for RangeRules.laneOf.
local walks: { { from: Vector3, to: Vector3 } } = {}
local state: Folder
local lastStep = 0
-- The match ended (`stop`): no more respawns.
local ended = false
-- No lane dummy spawns while this many enemies are out (`capEnemies`; the Practice Yard's).
local enemyCap = math.huge
local random = Random.new()
-- When a checkpoint gate was first seen down (0 = all stand).
local gateDownAt = 0
-- The readout fields `show` writes.
local SHOWN =
	{ "Kills", "TtkAvg", "Damage", "Dps", "Stun", "Knocked", "Slow", "Knocks", "Statuses", "Leaks", "CoreDamage" }
-- Status attribute names to their display names.
local statusAttrs: { [string]: string } = {}
for status, stats in Config.STATUSES do
	statusAttrs[StatusRules.attr(status)] = stats.displayName
end

local function now(): number
	return workspace:GetServerTimeNow()
end

-- `instance`'s HP plus what its `armor` has left.
local function toughness(instance: Folder, armor: { Types.ArmorId }): number
	local total = instance:GetAttribute(EnemyRules.ATTR.Hp) :: number? or 0
	for _, piece in armor do
		total += instance:GetAttribute(ArmorRules.attr(piece)) :: number? or 0
	end
	return total
end

local function newStats(): Stats
	return {
		damage = 0,
		engaged = 0,
		kills = 0,
		ttkSum = 0,
		stun = 0,
		knocked = 0,
		slow = 0,
		knocks = 0,
		statuses = {},
		leaks = 0,
		coreDamage = 0,
	}
end

-- Tenths, so attributes only change (and replicate) when the shown number does.
local function tenths(value: number): number
	return math.round(value * 10) / 10
end

local function newSlot(): Slot
	return { armor = {}, full = 0, hitAt = 0, diedAt = 0, leaked = false, armed = false, respawnAt = 0 }
end

-- How many walk lane `lane` at once.
local function packOf(lane: Lane): number
	local dummy = lane.dummy
	return if lane.still then lane.count else math.clamp(dummy and dummy.pack or lane.pack, 1, MAX_COUNT)
end

-- Arms `count` slots of `lane` (more made as needed), the first at `from`, a walking pack's next ones
-- Config.RANGE_PACK_GAP apart.
local function arm(lane: Lane, count: number, from: number)
	for at = 1, math.min(count, MAX_COUNT) do
		local slot = lane.slots[at] or newSlot()
		lane.slots[at] = slot
		slot.armed = true
		slot.respawnAt = from + if lane.still then 0 else (at - 1) * Config.RANGE_PACK_GAP
	end
end

-- Writes lane `index`'s readout attributes.
local function show(index: number, lane: Lane, time: number)
	local stats = lane.stats
	local engaged = stats.engaged
	for _, slot in lane.slots do
		engaged += if slot.instance and slot.hitAt > 0 then time - slot.hitAt else 0
	end
	local values: { [string]: number | string | nil } = {
		Kills = stats.kills,
		TtkAvg = if stats.kills > 0 then tenths(stats.ttkSum / stats.kills) else nil,
		Damage = math.round(stats.damage),
		Dps = tenths(RangeRules.dps(stats.damage, engaged)),
		Stun = tenths(stats.stun),
		Knocked = tenths(stats.knocked),
		Slow = tenths(stats.slow),
		Knocks = stats.knocks,
		Statuses = RangeRules.statusText(stats.statuses),
		Leaks = if lane.reach then stats.leaks else nil,
		CoreDamage = if lane.reach then stats.coreDamage else nil,
	}
	for _, field in SHOWN do
		state:SetAttribute(RangeRules.laneAttr(index, field), values[field])
	end
end

local function drop(lane: Lane)
	for _, slot in lane.slots do
		if slot.connection then
			slot.connection:Disconnect()
			slot.connection = nil
		end
		if slot.instance then
			EnemyService.despawn(slot.instance)
			slot.instance = nil
		end
		slot.armed = false
	end
end

-- Empties lane `index`'s readout and time to kill; its next dummies come at once.
local function restart(index: number, lane: Lane)
	drop(lane)
	for at = #lane.slots, 1, -1 do
		if lane.slots[at].stage then
			table.remove(lane.slots, at)
		end
	end
	lane.staging = nil
	if lane.dummy then
		arm(lane, packOf(lane), now())
	end
	lane.stats = newStats()
	state:SetAttribute(RangeRules.laneAttr(index, "Ttk"), nil)
	state:SetAttribute(RangeRules.laneAttr(index, "TtkAt"), nil)
	show(index, lane, now())
end

local function set(index: number, dummy: RangeRules.Dummy?)
	local lane = lanes[index]
	lane.dummy = dummy
	state:SetAttribute(
		RangeRules.laneAttr(index, "Dummy"),
		if dummy then RangeRules.label(dummy, packOf(lane)) else nil
	)
	restart(index, lane)
end

-- Sets lane `index`'s dummy, or every lane's for 0 (emptying every lane also drops the strays).
local function setLanes(index: number, dummy: RangeRules.Dummy?)
	if index ~= 0 then
		set(index, dummy)
		if not dummy then
			-- Clear lane: bosses and anything else walking it, not only its dummies.
			EnemyService.despawnSpawn(index)
		end
		return
	end
	for i in lanes do
		set(i, dummy)
	end
	if not dummy then
		EnemyService.clear()
	end
end

-- Clears every lane's readout; walking dummies start over, so no time to kill is cut short. Broken gates stand again.
local function resetLanes()
	for index, lane in lanes do
		restart(index, lane)
	end
	CheckpointService.restore()
	gateDownAt = 0
end

-- A dummy reached its lane's end (only a Reach lane's do): a leak.
local function onReached(instance: Folder, damage: number)
	for _, lane in lanes do
		for _, slot in lane.slots do
			if slot.instance == instance then
				slot.leaked = true
				lane.stats.leaks += 1
				lane.stats.coreDamage += damage
			end
		end
	end
end

-- Counts damage to a lane's dummy, and a player's weapon hit on any enemy.
local function onDamage(instance: Folder, dealt: number, credit: Types.Credit?)
	for _, lane in lanes do
		for _, slot in lane.slots do
			if slot.instance == instance then
				lane.stats.damage += dealt
			end
		end
	end
	WeaponReadout.record(credit, dealt)
end

local track: (lane: Lane, slot: Slot, instance: Folder, pieces: { Types.ArmorId }) -> ()

-- Spawns slot `at` of lane `index`'s dummies, with its Dares.
local function spawn(index: number, lane: Lane, at: number, dummy: RangeRules.Dummy)
	local slot = lane.slots[at]
	EnemyService.setSpawnTurn(index)
	local armor, aura, elite, boost =
		PerkRules.dareSpawn(dummy.dares, if #dummy.armor > 0 then dummy.armor else nil, dummy.aura, dummy.elite, random)
	local pieces = RangeRules.armorSet(armor or {})
	-- A boss dummy is only its body: never registered with BossService, so no attacks, crew or next phase.
	local instance = if dummy.boss
		then EnemyService.spawnBoss(dummy.kind, dummy.boss)
		else EnemyService.spawn(dummy.kind, pieces, aura, boost, nil, elite)
	if lane.still then
		-- A standing dummy is a target only: it never attacks (user 2026-11-13).
		EnemyService.standAt(instance, lane.gap * (at - 1))
		EnemyService.setHarmless(instance)
	end
	track(lane, slot, instance, pieces)
	-- Kinds its Dares bring along (Sky Raid, Hexed) walk the lane too, untracked, as in a match (MatchService).
	if not dummy.boss and not lane.still then
		for _, kind in PerkRules.dareBrings(dummy.dares, random) do
			local extraArmor, extraAura, extraElite, extraBoost =
				PerkRules.dareSpawn(dummy.dares, nil, nil, nil, random)
			EnemyService.setSpawnTurn(index)
			EnemyService.spawn(
				kind :: Types.EnemyKind,
				RangeRules.armorSet(extraArmor or {}),
				extraAura,
				extraBoost,
				nil,
				extraElite
			)
		end
	end
end

-- Fills `slot` with `instance` (wearing `pieces`) and follows it for the lane's readout.
function track(lane: Lane, slot: Slot, instance: Folder, pieces: { Types.ArmorId })
	slot.instance, slot.armor, slot.hitAt, slot.diedAt = instance, pieces, 0, 0
	slot.leaked, slot.armed = false, false
	slot.full = toughness(instance, pieces)
	-- Each status's stacks last seen, so only added stacks count.
	local stacks: { [string]: number } = {}
	slot.connection = instance.AttributeChanged:Connect(function(name)
		if name == EnemyRules.ATTR.Hp and instance:GetAttribute(name) == 0 and slot.diedAt == 0 then
			slot.diedAt = now()
		end
		-- Set on a knock, cleared when it ends.
		local knocked = name == EnemyRules.ATTR.KnockAt and instance:GetAttribute(name) ~= nil
		if slot.hitAt == 0 and (knocked or toughness(instance, pieces) < slot.full) then
			slot.hitAt = now()
		end
		if knocked then
			lane.stats.knocks += 1
		end
		local status = statusAttrs[name]
		if status then
			local count = instance:GetAttribute(name) :: number? or 0
			local added = count - (stacks[name] or 0)
			stacks[name] = count
			if added > 0 then
				lane.stats.statuses[status] = (lane.stats.statuses[status] or 0) + added
			end
		end
	end)
end

-- A boss dummy on lane `index` just fell: its second stage stands where it stood, harmless (user 2026-11-13): a
-- boss with a dismount its next phase (the Warchief on foot), one with a crew its crew (the Siege Engine's Ogres).
-- True when anything came out.
local STAGE_GAP = 5
local function spawnStage(index: number, lane: Lane): boolean
	local dummy = lane.dummy
	local id = dummy and dummy.boss and Config.ENEMIES[dummy.kind].boss
	local at = state:GetAttribute(RangeRules.laneAttr(index, "At"))
	if not dummy or not dummy.boss or not id or typeof(at) ~= "Vector3" then
		return false
	end
	local boss = Config.BOSSES[id :: Types.BossId]
	local made: { Folder } = {}
	local nextKind = BossRules.nextPhase(dummy.kind)
	if nextKind then
		table.insert(
			made,
			EnemyService.spawnBoss(nextKind :: Types.EnemyKind, dummy.boss, { spawn = index, position = at :: Vector3 })
		)
	elseif boss.crew and dummy.kind == boss.kind then
		local count = if dummy.boss == "Mini" then boss.crew.miniCount else boss.crew.count
		for _ = 1, count do
			local member = EnemyService.spawnAt(boss.crew.kind :: Types.EnemyKind, index, at :: Vector3, 0)
			if member then
				table.insert(made, member)
			end
		end
	end
	for i, instance in made do
		EnemyService.standAt(instance, STAGE_GAP * (i - 1))
		EnemyService.setHarmless(instance)
		local slot = newSlot()
		slot.stage = true
		table.insert(lane.slots, slot)
		track(lane, slot, instance, {})
	end
	return #made > 0
end

local function step()
	if ended then
		return
	end
	local time = now()
	local elapsed = if lastStep > 0 then time - lastStep else 0
	lastStep = time
	for index, lane in lanes do
		local dummy = lane.dummy
		if not dummy then
			continue
		end
		local stats = lane.stats
		local out = false
		-- A boss dummy that fell this step (its second stage comes out after the loop).
		local fell: Slot? = nil
		for at, slot in lane.slots do
			local instance = slot.instance
			if instance and instance.Parent == nil then
				-- Died (or fell in the pit), or leaked.
				if slot.hitAt > 0 and not slot.leaked then
					local ttk = (if slot.diedAt > 0 then slot.diedAt else time) - slot.hitAt
					state:SetAttribute(RangeRules.laneAttr(index, "Ttk"), ttk)
					state:SetAttribute(RangeRules.laneAttr(index, "TtkAt"), time)
					stats.kills += 1
					stats.ttkSum += ttk
					stats.engaged += ttk
				end
				if slot.connection then
					slot.connection:Disconnect()
					slot.connection = nil
				end
				slot.instance = nil
				-- A still dummy comes back on its own; a walking pack once all of it is down. A boss dummy's second
				-- stage never does; a boss dummy that fell waits for its own (`fell`).
				slot.armed, slot.respawnAt = lane.still and not slot.stage, time + Config.RANGE_RESPAWN
				if dummy.boss and not slot.stage and slot.diedAt > 0 and not slot.leaked then
					slot.armed = false
					fell = slot
				end
			elseif not instance and slot.armed and time >= slot.respawnAt and EnemyService.count() < enemyCap then
				spawn(index, lane, at, dummy)
			elseif instance then
				local held, knocked, slowed = EnemyService.crowdControl(instance)
				stats.stun += if held then elapsed else 0
				stats.knocked += if knocked then elapsed else 0
				stats.slow += if slowed then elapsed else 0
			end
			out = out or slot.instance ~= nil or slot.armed
		end
		if fell then
			if spawnStage(index, lane) then
				lane.staging = true
			else
				fell.armed = true
			end
			out = true
		end
		if lane.staging then
			-- The boss comes back once its second stage is all down.
			local left = false
			for _, slot in lane.slots do
				left = left or (slot.stage == true and slot.instance ~= nil)
			end
			if not left then
				lane.staging = nil
				for at = #lane.slots, 1, -1 do
					if lane.slots[at].stage then
						table.remove(lane.slots, at)
					end
				end
				local first = lane.slots[1]
				if first then
					first.armed, first.respawnAt = true, time + Config.RANGE_RESPAWN
				end
			end
			out = true
		end
		if not out then
			-- The whole pack is down: the next, with its Dares' extras (Horde).
			local pack = packOf(lane)
			local extra = 0
			for _ = 1, pack do
				extra += PerkRules.dareExtra(dummy.dares, random)
			end
			arm(lane, pack + extra, time + Config.RANGE_RESPAWN)
		end
		show(index, lane, time)
	end
	-- Broken checkpoint gates stand again a while after.
	if CheckpointService.standing() < CheckpointService.count() then
		if gateDownAt == 0 then
			gateDownAt = time
		elseif time - gateDownAt >= Config.RANGE_GATE_BACK then
			CheckpointService.restore()
			gateDownAt = 0
		end
	else
		gateDownAt = 0
	end
end

-- The stage the range's kills pay as (RequestRangePay; Config.DEFAULT_STAGE until one is picked).
function RangeService.payStage(): number
	local stage = state and state:GetAttribute(RangeRules.ATTR.Pay)
	return if MatchRules.isStage(stage) then stage :: number else Config.DEFAULT_STAGE
end

-- Adds a kill's `share` of coins to each of `players`' kill coins since their reset.
function RangeService.paid(players: { Player }, share: number)
	if share <= 0 then
		return
	end
	for _, player in players do
		local coins = player:GetAttribute(RangeRules.ATTR.Coins)
		player:SetAttribute(RangeRules.ATTR.Coins, (if typeof(coins) == "number" then coins else 0) + share)
	end
end

-- The match ended: lanes stop respawning their dummies.
function RangeService.stop()
	ended = true
end

-- Lane dummies wait to spawn while `cap` enemies are out (the Practice Yard: no one floods the server).
function RangeService.capEnemies(cap: number)
	enemyCap = cap
end

-- How many dummies the lanes keep out at once when all are up: each lane's pack (a still lane's count).
function RangeService.planned(): number
	local total = 0
	for _, lane in lanes do
		total += if lane.dummy then packOf(lane) else 0
	end
	return total
end

-- Every standing (Still) lane's dummies out now.
function RangeService.stillDummies(): { Folder }
	local out = {}
	for _, lane in lanes do
		if lane.still then
			for _, slot in lane.slots do
				if slot.instance and slot.instance.Parent then
					table.insert(out, slot.instance)
				end
			end
		end
	end
	return out
end

-- Sets Still lane `index`'s dummy to boss phase `kind` standing in `size` (the Practice Yard's boss dummy).
function RangeService.setBoss(index: number, kind: Types.EnemyKind, size: Types.BossSize)
	local lane = lanes[index]
	if lane and lane.still then
		set(index, { kind = kind, armor = {}, aura = nil, elite = false, dares = {}, boss = size })
	end
end

-- Lane `index`'s pack size now (0 when it has no dummy).
function RangeService.packOf(index: number): number
	local lane = lanes[index]
	return if lane and lane.dummy then packOf(lane) else 0
end

-- Sets lane `index`'s dummy to `pack` enemies of `kind` wearing `armor`, carrying `aura`, Elite or not (no Dares),
-- sent at once.
function RangeService.setLane(
	index: number,
	kind: Types.EnemyKind,
	pack: number,
	armor: { Types.ArmorId },
	aura: Types.AuraId?,
	elite: boolean
)
	if lanes[index] then
		set(
			index,
			{ kind = kind, armor = RangeRules.armorSet(armor), aura = aura, elite = elite, dares = {}, pack = pack }
		)
	end
end

-- Nothing walks lane `index` (the Practice Yard's None), and anything else on it goes too.
function RangeService.emptyLane(index: number)
	if lanes[index] then
		setLanes(index, nil)
	end
end

-- Lane `index`'s readout emptied and its dummies sent again from its start (the Practice Yard's lane reset).
function RangeService.restartLane(index: number)
	local lane = lanes[index]
	if lane then
		restart(index, lane)
	end
end

-- Runs the range's lanes on `arena`'s spawns; RequestRangeDummy, RequestRangeLevel, RequestRangePay,
-- RequestSandboxGoTo and RequestRangeReset are taken from players `inRange` says are in it, and only with `tools`
-- (the Testing Range; the Practice Yard runs its lanes as the map fills them). Call once, after EnemyService and
-- RouteService start.
function RangeService.start(stateFolder: Folder, arena: Model, inRange: (player: Player) -> boolean, tools: boolean)
	state = stateFolder
	local allowed = inRange
	inRange = function(player)
		return tools and allowed(player)
	end
	local markers = MapService.getSpawnMarkers(arena)
	local reaching: { [number]: true } = {}
	-- Goal{id} ends Spawn{id}'s lane (SandboxMap).
	local goals: { [string]: Vector3 } = {}
	for _, goal in MapService.getTagged(arena, "RouteGoal") do
		goals[goal.Name] = goal.Position
	end
	for index, point in MapService.getSpawns(arena) do
		local marker = markers[index]
		walks[index] = { from = point, to = goals[(marker.Name:gsub("^Spawn", "Goal"))] or point }
		local count, gap, sign = marker:GetAttribute("Count"), marker:GetAttribute("Gap"), marker:GetAttribute("Sign")
		local pack = marker:GetAttribute("Pack")
		local reach = marker:GetAttribute("Reach") == true
		if reach then
			reaching[index] = true
		end
		lanes[index] = {
			stats = newStats(),
			still = marker:GetAttribute("Still") == true,
			gap = if typeof(gap) == "number" then gap else 0,
			count = if typeof(count) == "number" then math.clamp(math.floor(count), 1, MAX_COUNT) else 1,
			pack = if typeof(pack) == "number" then math.clamp(math.floor(pack), 1, MAX_COUNT) else 1,
			reach = reach,
			slots = {},
		}
		state:SetAttribute(RangeRules.laneAttr(index, "At"), point)
		if typeof(sign) == "Vector3" then
			state:SetAttribute(RangeRules.laneAttr(index, "Sign"), point + sign)
		end
		show(index, lanes[index], now())
	end
	state:SetAttribute(RangeRules.ATTR.Lanes, #lanes)
	EnemyService.setLooping(true, reaching)
	EnemyService.onReachedEnd(onReached)
	CheckpointService.mark()

	-- The stations, in their order, for Go to.
	local spots = MapService.getTagged(arena, RangeRules.SPOT_TAG)
	table.sort(spots, function(a, b)
		return (a:GetAttribute("Order") :: number? or 0) < (b:GetAttribute("Order") :: number? or 0)
	end)
	for index, spot in spots do
		-- Standing on the spot, facing the way it faces.
		local at = spot.CFrame * CFrame.new(0, 3 - spot.Size.Y / 2, 0)
		state:SetAttribute(RangeRules.spotAttr(index, "Station"), spot:GetAttribute("Station"))
		state:SetAttribute(RangeRules.spotAttr(index, "Icon"), spot:GetAttribute("Icon"))
		state:SetAttribute(RangeRules.spotAttr(index, "At"), at)
	end
	state:SetAttribute(RangeRules.ATTR.Spots, #spots)
	RemoteService.listen("RequestSandboxGoTo", { Validate.integer(1, math.max(#spots, 1)) }, function(player, spot)
		local at = state:GetAttribute(RangeRules.spotAttr(spot :: number, "At"))
		if inRange(player) and typeof(at) == "CFrame" then
			PlayerService.teleport(player, at)
		end
	end)

	local ids = RangeRules.spawnIds()
	local what = table.clone(ids.kinds)
	table.insert(what, "")
	table.move(ids.bosses, 1, #ids.bosses, #what + 1, what)
	local armorIds, auraIds, dareIds = ids.armor, ids.auras, RangeRules.dareIds()
	RemoteService.listen("RequestRangeDummy", {
		Validate.integer(0, #lanes),
		Validate.oneOf(what),
		Validate.array(Validate.oneOf(armorIds), #armorIds),
		Validate.oneOf(auraIds),
		Validate.boolean(),
		Validate.oneOf({ "Mini", "Full" }),
		Validate.array(Validate.oneOf(dareIds), #dareIds * Config.DARE_STACKS),
		Validate.integer(0, MAX_COUNT),
	}, function(player, lane, kind, armor, aura, elite, size, dares, pack)
		if not inRange(player) then
			return
		end
		local index = lane :: number
		if (Config.BOSSES :: any)[kind] then
			EnemyService.setSpawnTurn(math.max(index, 1))
			BossService.spawn(kind :: Types.BossId, size :: Types.BossSize)
			return
		end
		local pieces = RangeRules.armorSet(armor :: { Types.ArmorId })
		local dummy: RangeRules.Dummy? = if kind == ""
			then nil
			else {
				kind = kind :: Types.EnemyKind,
				armor = pieces,
				aura = if aura ~= "" then aura :: Types.AuraId else nil,
				elite = elite :: boolean,
				dares = RangeRules.dareSet(dares :: { Types.PerkId }),
				-- 0 = the lane's own.
				pack = if pack ~= 0 then pack :: number else nil,
			}
		setLanes(index, dummy)
	end)
	RemoteService.listen("RequestRangeClear", { Validate.integer(0, #lanes) }, function(player, lane)
		if not inRange(player) then
			return
		end
		local index = lane :: number
		setLanes(index, nil)
		DefenseService.removeOwned(
			player.UserId,
			if index == 0
				then nil
				else function(defense)
					return RangeRules.laneOf(defense:GetPivot().Position, walks) == index
				end
		)
	end)
	-- -1 = the player's own levels again.
	RemoteService.listen("RequestRangeLevel", { Validate.integer(-1, Config.FORM_LEVEL.cap) }, function(player, level)
		if not inRange(player) then
			return
		end
		local pinned = if level :: number >= 0 then level :: number else nil
		FormLevels.pin(player, pinned)
		player:SetAttribute(RangeRules.ATTR.Level, pinned)
	end)
	RemoteService.listen("RequestRangePay", { Validate.integer(1, #Config.STAGES) }, function(player, stage)
		if not inRange(player) then
			return
		end
		state:SetAttribute(RangeRules.ATTR.Pay, stage)
	end)
	-- Clears every lane's readout (walking dummies start over, so no time to kill is cut short) and the caller's
	-- weapon readout.
	RemoteService.listen("RequestRangeReset", {}, function(player)
		if not inRange(player) then
			return
		end
		resetLanes()
		WeaponReadout.reset(player)
		player:SetAttribute(RangeRules.ATTR.Coins, nil)
	end)
	EnemyService.onDamage(onDamage)
	if RunService:IsStudio() then
		local debugDummy = Instance.new("BindableEvent")
		debugDummy.Name = "DebugRangeDummy"
		debugDummy.Event:Connect(function(lane: unknown, kind: unknown, armor: unknown)
			if typeof(lane) ~= "number" or not lanes[lane] and lane ~= 0 or typeof(kind) ~= "string" then
				return
			end
			local pieces = if typeof(armor) == "table" then RangeRules.armorSet(armor :: { Types.ArmorId }) else {}
			local known = (Config.ENEMIES :: any)[kind] and not Config.ENEMIES[kind :: Types.EnemyKind].boss
			setLanes(
				lane,
				if known
					then { kind = kind :: Types.EnemyKind, armor = pieces, aura = nil, elite = false, dares = {} }
					else nil
			)
		end)
		debugDummy.Parent = ServerStorage
		local debugReset = Instance.new("BindableEvent")
		debugReset.Name = "DebugRangeReset"
		debugReset.Event:Connect(resetLanes)
		debugReset.Parent = ServerStorage
	end
	-- Lanes the map fills on arrival.
	for index, marker in markers do
		local fill = marker:GetAttribute("Fill")
		local stats = if typeof(fill) == "string" then (Config.ENEMIES :: any)[fill] :: Types.EnemyStats? else nil
		local size = marker:GetAttribute("Boss")
		if stats and stats.boss and lanes[index].still and (size == "Mini" or size == "Full") then
			set(index, {
				kind = fill :: Types.EnemyKind,
				armor = {},
				aura = nil,
				elite = false,
				dares = {},
				boss = size :: Types.BossSize,
			})
		elseif stats and not stats.boss then
			set(index, { kind = fill :: Types.EnemyKind, armor = {}, aura = nil, elite = false, dares = {} })
		end
	end

	task.spawn(function()
		while true do
			xpcall(step, function(message)
				warn(`[RangeService] step failed: {message}`, debug.traceback())
			end)
			task.wait(TICK)
		end
	end)
end

return RangeService
