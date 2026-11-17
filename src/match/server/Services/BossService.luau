--!strict
-- Runs every boss's attacks (Config.BOSSES and BOSS_ATTACKS; DESIGN: Bosses). `spawn` sends one (EnemyService
-- walks, hits and knocks it like any enemy). Every Config.ENEMY_ATTACK_TICK each boss that may attack (not winding
-- up, stunned or knocked, its gap since the last one up) picks the first of its size's attacks (BossRules.attacks)
-- that is off cooldown and has something to hit, and winds it up: it stands still (EnemyService.hold) facing it
-- while clients show the telegraph (EnemyRules.ATTR: BossAttack, DrawAt, AimAt, BossFrom, BossTarget), then
-- strikes (ShotAt). A stun or knock during the wind-up cuts it short (InterruptAt) and it tries again soon.
-- Ground Slam hurts players and defenses (DefenseService.blast) around it and knocks other enemies out; Log Roll
-- rolls a log down a lane, hurting each player and defense it rolls over once; Boulder Toss lands a rock where
-- its target stood; War Roar hastes the enemies around it (EnemyService.haste); Summon calls goblins from the
-- portal each time its HP falls below one of its shares; Boar Charge runs it down its route at a dash
-- (EnemyService.dash), trampling players, defenses and enemies in the way. The log, boulders and charges are run
-- here every frame. A boss with a dismount (Config.BOSSES) comes back as its next phase where it fell, thrown
-- off in a tumble (EnemyService.onBossDown), with that phase's attacks; one with a crew (the Siege Engine) lets
-- its crew tumble out there instead. Mortar Barrage lands shells like boulders on several rings at once.
-- In Studio, ServerStorage.DebugSpawnBoss (BindableEvent: BossId, "Mini" or "Full") spawns one and
-- ServerStorage.DebugBossAttack (boss Folder, BossAttack) makes it wind that attack up next, aimed at the nearest
-- player wherever they are (or at its feet), for tests.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local BossRules = require(ReplicatedStorage.Shared.BossRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseService = require(script.Parent.DefenseService)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local EnemyService = require(script.Parent.EnemyService)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local PlayerService = require(script.Parent.PlayerService)
local RouteService = require(script.Parent.RouteService)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = EnemyRules.ATTR
local ATTACKS = Config.BOSS_ATTACKS
-- Players count as hit this far beyond an attack's reach (their body's half-width).
local PLAYER_RADIUS = 1.5
-- Sight lines for aiming run this high above the ground.
local EYE_HEIGHT = 3
-- A Slam's knock on other enemies: this share of its speed goes upward.
local SLAM_LIFT = 0.4
-- The most landing points an attack shows (EnemyRules.bossTargetAttr).
local MAX_TARGETS = 6
-- A crew member is set this many studs behind the last along the route.
local CREW_GAP = 2

-- An attack being wound up: struck at `releaseAt`, from `from` (ground) at `target` (ground).
type WindUp = { attack: Types.BossAttack, releaseAt: number, from: Vector3, target: Vector3, targets: { Vector3 } }

-- A charge under way until `untilTime`; `players`, `defenses` and `enemies` are the ones it already ran over.
type Charge = {
	untilTime: number,
	stats: Types.BossAttackStats,
	players: { [Player]: true },
	defenses: { [Model]: true },
	enemies: { [Folder]: true },
}

type Boss = {
	instance: Folder,
	id: Types.BossId,
	size: Types.BossSize,
	attacks: { Types.BossAttack },
	radius: number,
	-- Its walking speed (a charge runs a multiple of it).
	speed: number,
	charge: Charge?,
	-- When each attack is next off cooldown, and when it may next attack at all.
	readyAt: { [Types.BossAttack]: number },
	nextAt: number,
	-- Its HP share last tick, and Summons owed.
	share: number,
	summons: number,
	windUp: WindUp?,
	-- DebugBossAttack or `force`: the attack it winds up next, whatever its cooldown and targets.
	forced: Types.BossAttack?,
	-- `script`: it picks no attack of its own, only forced ones (the tutorial hook's troll).
	scripted: boolean?,
}

-- A rolling log: at `from + direction * speed * (time - at)`, up to `length` studs; `players` and `defenses`
-- are the ones it already hurt.
type Log = {
	from: Vector3,
	direction: Vector3,
	length: number,
	at: number,
	stats: Types.BossAttackStats,
	players: { [Player]: true },
	defenses: { [Model]: true },
}

-- A boulder in flight, landing on `target` at `landAt`.
type Boulder = { target: Vector3, landAt: number, stats: Types.BossAttackStats }

local BossService = {}

local bosses: { [Folder]: Boss } = {}
local logs: { Log } = {}
local boulders: { Boulder } = {}
local nextTick = 0
-- Summons call their `count` times this, rounded (`setCountScale`: WaveRules.countScale, more players more goblins).
local countScale = 1
-- Told each log as it reaches its lane's end, with the players it hurt (the tutorial's dodge lesson).
local logListener: ((hit: { [Player]: true }) -> ())? = nil
-- Aiming sight lines and the log's lane stop at the arena (set in `start`).
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Include
sightParams.RespectCanCollide = true

local function now(): number
	return MatchClock.now()
end

local function flatGap(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function ground(point: Vector3): Vector3
	return Vector3.new(point.X, RouteService.heightAt(point), point.Z)
end

local function inSight(from: Vector3, to: Vector3): boolean
	local up = Vector3.new(0, EYE_HEIGHT, 0)
	return workspace:Raycast(ground(from) + up, ground(to) - ground(from), sightParams) == nil
end

-- The nearest living player within `range` studs (flat) of `position` and in sight of it; with `anywhere`, the
-- nearest at all.
local function nearestPlayer(position: Vector3, range: number, anywhere: boolean?): Vector3?
	local best: Vector3?, bestGap = nil, math.huge
	for _, target in PlayerService.targets() do
		local gap = flatGap(target.position, position)
		if gap < bestGap and (anywhere or (gap <= range and inSight(position, target.position))) then
			best, bestGap = target.position, gap
		end
	end
	return if best then ground(best) else nil
end

-- Damages every living player within `radius` studs (flat) of `position`, except those in `spared`, and adds the
-- ones it hit to it.
local function hurtPlayers(position: Vector3, radius: number, damage: number, spared: { [Player]: true }?)
	for _, target in PlayerService.targets() do
		if
			(not spared or not spared[target.player])
			and flatGap(target.position, position) <= radius + PLAYER_RADIUS
		then
			if spared then
				spared[target.player] = true
			end
			PlayerService.damage(target.player, damage)
		end
	end
end

-- Where `boss` at `position` would aim `attack`: the point it strikes from and the one it strikes at, or nil
-- when it has nothing to hit (with `forced`, it aims anyway).
local function aim(boss: Boss, attack: Types.BossAttack, position: Vector3, forced: boolean): (Vector3?, Vector3?)
	local stats = ATTACKS[attack]
	local feet = ground(position)
	if attack == "Mortar" then
		-- Its first ring; `targets` finds them all.
		local players = {}
		for _, target in PlayerService.targets() do
			table.insert(players, ground(target.position))
		end
		local first = table.clone(stats)
		first.count = 1
		if forced then
			first.range = math.huge
		end
		local rings = BossRules.mortarTargets(players, feet, first)
		return if rings[1] then feet else nil, rings[1]
	elseif attack == "Summon" then
		return if boss.summons > 0 or forced then feet else nil, feet
	elseif attack == "Slam" then
		local reach = stats.radius or 0
		if forced or nearestPlayer(feet, reach) then
			return feet, feet
		end
		for _, body in DefenseService.bodies() do
			if flatGap(body.cframe.Position, feet) <= reach + math.max(body.size.X, body.size.Z) / 2 then
				return feet, feet
			end
		end
		return nil, nil
	elseif attack == "Charge" then
		-- A player or defense near the route it would run.
		local points = EnemyService.pathAhead(boss.instance, stats.range or 0, 4)
		local reach = boss.radius + (stats.width or 0)
		local targets = PlayerService.targets()
		local defenses = DefenseService.bodies()
		for _, point in points do
			for _, target in targets do
				if flatGap(target.position, point) <= reach + PLAYER_RADIUS then
					return feet, ground(points[#points])
				end
			end
			for _, body in defenses do
				if flatGap(body.cframe.Position, point) <= reach + math.max(body.size.X, body.size.Z) / 2 then
					return feet, ground(points[#points])
				end
			end
		end
		return if forced and #points > 0 then feet else nil, ground(points[#points] or feet)
	elseif attack == "Roar" then
		local near = 0
		for _, body in EnemyService.snapshot() do
			if body.instance ~= boss.instance and flatGap(body.position, feet) <= (stats.radius or 0) + body.radius then
				near += 1
			end
		end
		return if near >= (stats.needs or 1) or forced then feet else nil, feet
	end
	local target = nearestPlayer(feet, stats.range or 0, forced)
	if not target then
		return if forced then feet else nil, feet
	elseif attack == "Boulder" then
		return feet, target
	end
	-- Log Roll: from just in front of it to the lane's far end, cut short at the arena's walls.
	local laneEnd = BossRules.laneEnd(feet, target, stats.range or 0)
	if not laneEnd then
		return nil, nil
	end
	local direction = (laneEnd - feet).Unit
	local from = feet + direction * boss.radius
	local up = Vector3.new(0, EYE_HEIGHT, 0)
	local wall = workspace:Raycast(from + up, laneEnd - from, sightParams)
	local to = if wall then ground(wall.Position) else laneEnd
	if flatGap(to, from) < 1 then
		return nil, nil
	end
	return from, to
end

-- Ends `boss`'s wind-up without a strike ("Interrupted!"); it tries that attack again in Config.BOSS_RETRY.
local function interrupt(boss: Boss, time: number)
	local windUp = boss.windUp :: WindUp
	boss.windUp = nil
	boss.readyAt[windUp.attack] = time + Config.BOSS_RETRY
	boss.nextAt = time + Config.BOSS_RETRY
	local instance = boss.instance
	instance:SetAttribute(ATTR.DrawAt, nil)
	instance:SetAttribute(ATTR.BossAttack, nil)
	instance:SetAttribute(ATTR.InterruptAt, time)
	EnemyService.hold(instance, 0)
end

-- `boss` strikes with its wound-up attack.
local function strike(boss: Boss, windUp: WindUp, time: number)
	local stats = ATTACKS[windUp.attack]
	local attack = windUp.attack
	local instance = boss.instance
	if attack == "Slam" then
		local reach = stats.radius or 0
		hurtPlayers(windUp.from, reach, stats.damage or 0)
		DefenseService.blast(windUp.from, reach, stats.defenseDamage or 0, stats.edge or 1)
		for _, body in EnemyService.snapshot() do
			local offset = Vector3.new(body.position.X - windUp.from.X, 0, body.position.Z - windUp.from.Z)
			if body.instance ~= instance and offset.Magnitude <= reach + body.radius then
				local out = if offset.Magnitude > 1e-3 then offset.Unit else Vector3.xAxis
				local speed = stats.knock or 0
				EnemyService.knock(body.instance, out * speed + Vector3.new(0, speed * SLAM_LIFT, 0))
			end
		end
	elseif attack == "LogRoll" then
		local lane = windUp.target - windUp.from
		table.insert(logs, {
			from = windUp.from,
			direction = Vector3.new(lane.X, 0, lane.Z).Unit,
			length = Vector3.new(lane.X, 0, lane.Z).Magnitude,
			at = time,
			stats = stats,
			players = {},
			defenses = {},
		})
	elseif attack == "Boulder" then
		table.insert(boulders, { target = windUp.target, landAt = time + (stats.flight or 0), stats = stats })
	elseif attack == "Mortar" then
		for _, target in windUp.targets do
			table.insert(boulders, { target = target, landAt = time + (stats.flight or 0), stats = stats })
		end
	elseif attack == "Roar" then
		EnemyService.haste(windUp.from, stats.radius or 0, stats.speed or 1, stats.time or 0, instance)
	elseif attack == "Charge" then
		local seconds = (stats.range or 0) / math.max(boss.speed * (stats.speed or 1), 1)
		EnemyService.hold(instance, 0)
		EnemyService.dash(instance, stats.speed or 1, seconds)
		boss.charge = { untilTime = time + seconds, stats = stats, players = {}, defenses = {}, enemies = {} }
		boss.nextAt = time + seconds + Config.BOSS_ATTACK_GAP
	elseif attack == "Summon" then
		boss.summons = math.max(0, boss.summons - 1)
		for _ = 1, math.floor((stats.count or 0) * countScale + 0.5) do
			EnemyService.spawn(stats.kind or "Goblin")
		end
	end
end

-- One boss's turn: follows its HP for Summons, then carries on its wind-up or starts the next attack.
local function turn(boss: Boss, time: number)
	local instance = boss.instance
	local hp, maxHp = EnemyService.hpOf(instance)
	local share = if maxHp > 0 then hp / maxHp else 0
	local summon = ATTACKS["Summon" :: Types.BossAttack]
	if table.find(boss.attacks, "Summon" :: Types.BossAttack) then
		boss.summons += BossRules.summonsDue(boss.share, share, summon.at or {})
	end
	-- The lowest share so far, so healing back over a threshold doesn't summon again.
	boss.share = math.min(boss.share, share)
	-- No wind-up while a knock still moves it (walking back or falling in too), from where it stood.
	local busy = EnemyService.isStunned(instance) or EnemyService.isOffPath(instance)
	local windUp = boss.windUp
	if windUp then
		-- A scripted boss's wind-ups go through whatever hits it (the tutorial's set pieces).
		if busy and not boss.scripted then
			interrupt(boss, time)
		elseif time >= windUp.releaseAt then
			boss.windUp = nil
			strike(boss, windUp, time)
			instance:SetAttribute(ATTR.ShotAt, time)
		end
		return
	end
	local position = EnemyService.getPosition(instance)
	if boss.scripted and not boss.forced then
		return
	end
	if busy or boss.charge or not position or (time < boss.nextAt and not boss.forced) then
		return
	end
	local forced: Types.BossAttack? = boss.forced
	boss.forced = nil
	local list: { Types.BossAttack } = if forced then { forced } else boss.attacks
	for _, attack: Types.BossAttack in list do
		if not forced and time < (boss.readyAt[attack] or 0) then
			continue
		end
		local from, target = aim(boss, attack, position, forced ~= nil)
		if from and target then
			local stats = ATTACKS[attack]
			local releaseAt = time + stats.windUp
			local targets = { target }
			if attack == "Mortar" then
				local players = {}
				for _, player in PlayerService.targets() do
					table.insert(players, ground(player.position))
				end
				local reach = table.clone(stats)
				if forced then
					reach.range = math.huge
				end
				targets = BossRules.mortarTargets(players, from, reach)
				if #targets == 0 then
					targets = { target }
				end
			end
			for i = 1, MAX_TARGETS do
				instance:SetAttribute(EnemyRules.bossTargetAttr(i), targets[i])
			end
			boss.windUp = { attack = attack, releaseAt = releaseAt, from = from, target = target, targets = targets }
			boss.readyAt[attack] = releaseAt + stats.cooldown
			boss.nextAt = releaseAt + Config.BOSS_ATTACK_GAP
			EnemyService.hold(instance, releaseAt + Config.BOSS_RECOVER)
			instance:SetAttribute(ATTR.BossAttack, attack)
			instance:SetAttribute(ATTR.BossFrom, from)
			instance:SetAttribute(ATTR.AimAt, if target ~= from then target else nil)
			instance:SetAttribute(ATTR.DrawAt, time)
			return
		end
	end
end

-- Rolls each log on from where it was at `previous` to where it is at `time`, hurting each player and defense in
-- its lane once; at the lane's end it is gone.
local function stepLogs(time: number, previous: number)
	for i = #logs, 1, -1 do
		local log = logs[i]
		local stats = log.stats
		local half = (stats.width or 0) / 2
		local speed = stats.speed or 1
		local before = math.clamp((previous - log.at) * speed, 0, log.length)
		local after = math.clamp((time - log.at) * speed, 0, log.length)
		-- Every stud or so of this step, so a long frame doesn't jump over anyone.
		local steps = math.max(1, math.ceil(after - before))
		for k = 1, steps do
			local point = log.from + log.direction * (before + (after - before) * k / steps)
			hurtPlayers(point, half, stats.damage or 0, log.players)
			DefenseService.blast(point, half, stats.defenseDamage or 0, 1, log.defenses)
		end
		if after >= log.length then
			table.remove(logs, i)
			if logListener then
				logListener(log.players)
			end
		end
	end
end

-- Each charging boss runs over the players, defenses and other enemies its body (and the charge's width) reaches,
-- each once: players and defenses are hurt, enemies knocked aside.
local function stepCharges(time: number)
	for instance, boss in bosses do
		local charge = boss.charge
		if not charge then
			continue
		end
		local position = EnemyService.getPosition(instance)
		if time >= charge.untilTime or not position then
			boss.charge = nil
			continue
		end
		local stats = charge.stats
		local reach = boss.radius + (stats.width or 0)
		hurtPlayers(position, reach, stats.damage or 0, charge.players)
		DefenseService.blast(position, reach, stats.defenseDamage or 0, 1, charge.defenses)
		for _, body in EnemyService.snapshot() do
			local offset = Vector3.new(body.position.X - position.X, 0, body.position.Z - position.Z)
			if
				body.instance ~= instance
				and not charge.enemies[body.instance]
				and offset.Magnitude <= reach + body.radius
			then
				charge.enemies[body.instance] = true
				local out = if offset.Magnitude > 1e-3 then offset.Unit else Vector3.xAxis
				local speed = stats.knock or 0
				EnemyService.knock(body.instance, out * speed + Vector3.new(0, speed * SLAM_LIFT, 0))
			end
		end
	end
end

-- Lands each boulder whose flight is over.
local function stepBoulders(time: number)
	for i = #boulders, 1, -1 do
		local boulder = boulders[i]
		if time >= boulder.landAt then
			table.remove(boulders, i)
			local stats = boulder.stats
			hurtPlayers(boulder.target, stats.radius or 0, stats.damage or 0)
			DefenseService.blast(boulder.target, stats.radius or 0, stats.defenseDamage or 0, 0.5)
		end
	end
end

-- Spawns boss `id` in `size` as enemy `kind` (`dismounted` = its second phase), from the portal or `at` a spot
-- on a route, and runs its attacks.
local function spawnPhase(
	id: Types.BossId,
	size: Types.BossSize,
	kind: Types.EnemyKind,
	dismounted: boolean,
	at: { spawn: number?, position: Vector3 }?
): Folder
	local instance = EnemyService.spawnBoss(kind, size, at)
	local stats = BossRules.stats(kind, size)
	bosses[instance] = {
		instance = instance,
		id = id,
		size = size,
		attacks = BossRules.attacks(id, size, dismounted),
		radius = stats.size / 2,
		speed = stats.speed,
		readyAt = {},
		nextAt = now() + Config.BOSS_FIRST_ATTACK,
		share = 1,
		summons = 0,
	}
	return instance
end

-- Sends the boss `id` in `size` from the portal. Returns its enemy Folder.
function BossService.spawn(id: Types.BossId, size: Types.BossSize): Folder
	return spawnPhase(id, size, Config.BOSSES[id].kind, false)
end

-- `on`: boss `instance` picks no attacks of its own from now on, only `force`d ones, and nothing interrupts their
-- wind-ups (the tutorial's set pieces: the hook's slams, the boss beat's logs).
function BossService.script(instance: Folder, on: boolean)
	local boss = bosses[instance]
	if boss then
		boss.scripted = on
	end
end

-- Boss `instance` winds up `attack` next, whatever its cooldown and targets (aimed at the nearest player
-- wherever they are, or its feet).
function BossService.force(instance: Folder, attack: Types.BossAttack)
	local boss = bosses[instance]
	if boss then
		boss.forced = attack
	end
end

-- Sets the one listener told each log as it reaches its lane's end, with the players it hurt (nil: none).
function BossService.onLogDone(listener: ((hit: { [Player]: true }) -> ())?)
	logListener = listener
end

-- Drops every boss, log and boulder (the match is over).
-- Scales Summons' goblin counts from now on (WaveRules.countScale).
function BossService.setCountScale(scale: number)
	countScale = scale
end

function BossService.clear()
	table.clear(bosses)
	table.clear(logs)
	table.clear(boulders)
end

-- Aims and stops logs at `arena`'s walls. Call once, after EnemyService.start.
function BossService.start(arena: Model)
	sightParams.FilterDescendantsInstances = { arena }
	-- A fallen boss with a dismount comes back as its next phase, thrown off where it fell (next frame, outside
	-- EnemyService's loops).
	EnemyService.onBossDown(function(instance, kind, spawn, position)
		local boss = bosses[instance]
		local nextKind: Types.EnemyKind? = BossRules.nextPhase(kind)
		bosses[instance] = nil
		local crew = if boss then Config.BOSSES[boss.id].crew else nil
		if boss and crew and kind == Config.BOSSES[boss.id].kind then
			local crewKind: Types.EnemyKind = crew.kind
			local count = if boss.size == "Mini" then crew.miniCount else crew.count
			EnemyService.defer(function()
				for i = 1, count do
					local member = EnemyService.spawnAt(crewKind, spawn, position, (i - 1) * CREW_GAP)
					if member then
						local angle = math.random() * 2 * math.pi
						local throw = Config.BOSS_DISMOUNT_KNOCK
						local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * throw.out
						EnemyService.knock(member, out + Vector3.new(0, throw.up, 0))
					end
				end
			end)
		end
		if not boss or not nextKind then
			return
		end
		local riderKind: Types.EnemyKind = nextKind
		EnemyService.defer(function()
			local rider = spawnPhase(boss.id, boss.size, riderKind, true, { spawn = spawn, position = position })
			local angle = math.random() * 2 * math.pi
			local throw = Config.BOSS_DISMOUNT_KNOCK
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * throw.out
			EnemyService.knock(rider, out + Vector3.new(0, throw.up, 0), nil, nil, true)
			rider:SetAttribute(ATTR.Dismounted, true)
		end)
	end)
	local lastStep = now()
	RunService.Heartbeat:Connect(function()
		local time = now()
		stepLogs(time, lastStep)
		stepBoulders(time)
		stepCharges(time)
		lastStep = time
		if time < nextTick then
			return
		end
		nextTick = time + Config.ENEMY_ATTACK_TICK
		for instance, boss in bosses do
			if not instance.Parent or select(2, EnemyService.hpOf(instance)) == 0 then
				bosses[instance] = nil
			else
				turn(boss, time)
			end
		end
	end)

	if RunService:IsStudio() then
		local debugSpawn = Instance.new("BindableEvent")
		debugSpawn.Name = "DebugSpawnBoss"
		debugSpawn.Event:Connect(function(id: unknown, size: unknown)
			if typeof(id) == "string" and (Config.BOSSES :: any)[id] and (size == "Mini" or size == "Full") then
				BossService.spawn(id :: Types.BossId, size :: Types.BossSize)
			end
		end)
		debugSpawn.Parent = ServerStorage
		local debugAttack = Instance.new("BindableEvent")
		debugAttack.Name = "DebugBossAttack"
		debugAttack.Event:Connect(function(instance: unknown, attack: unknown)
			local boss = if typeof(instance) == "Instance" and instance:IsA("Folder") then bosses[instance] else nil
			if boss and typeof(attack) == "string" and (ATTACKS :: any)[attack] then
				BossService.force(instance :: Folder, attack :: Types.BossAttack)
			end
		end)
		debugAttack.Parent = ServerStorage
	end
end

return BossService
