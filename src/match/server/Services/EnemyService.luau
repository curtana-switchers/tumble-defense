--!strict
-- Owns every enemy: spawns them, moves each along its route (forks taken in turn), knocks them around and reports the ones
-- that reach the Core. Walking enemies also hit nearby players (PlayerService). Movement is kinematic. Each enemy's motion is set once as attributes (EnemyRules.ATTR)
-- and clients interpolate it; the server only rewrites them when the motion changes (spawn, knock, rejoin).
-- Hits go through `hit`, which runs the status engine (StatusRules): statuses change speed, attacks, damage
-- and knockback, and burn on a tick. Each hit is also passed to the `onHit` listener (SurfaceService hits the cell
-- under the enemy), and surfaces add statuses through `applyStatus`. Defeats go to the `onDefeated` listener
-- (kill rewards). Armored enemies (ArmorRules) soak damage with their pieces first and only take some statuses;
-- Shatter knocks a piece off. Defense hits also track the enemy's Juggle (`juggle`), with bonus coins via `onJuggle`.
-- In Studio, ServerStorage.DebugKnockEnemy (BindableEvent: enemy Folder, velocity) knocks an enemy and
-- ServerStorage.DebugHitEnemy (enemy Folder, amount, element) hits one and ServerStorage.DebugSpawnEnemy (kind,
-- comma-separated armor pieces) spawns one, for tests.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local ArmorRules = require(ReplicatedStorage.Shared.ArmorRules)
local Config = require(ReplicatedStorage.Shared.Config)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local PlayerService = require(script.Parent.PlayerService)
local StatusRules = require(ReplicatedStorage.Shared.StatusRules)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = EnemyRules.ATTR

type Enemy = {
	kind: Types.EnemyKind,
	stats: Types.EnemyStats,
	-- The route it walks (one of field.routes).
	path: Types.EnemyPath,
	distance: number,
	speed: number,
	startedAt: number,
	hp: number,
	armor: Types.ArmorState,
	-- How many pieces it spawned with (kill reward).
	armored: number,
	-- Set while knocked; walking resumes when it ends.
	plan: Types.KnockPlan?,
	nextAttackAt: number,
	statuses: Types.StatusState,
	-- Juggle count and the defense that hit it last (EnemyRules.juggleCount).
	juggle: number,
	juggledBy: Instance?,
}

-- An enemy's body at some moment: `position` is its ground point, `radius` its body radius, `progress` how far
-- along its route it is (where it rejoins, while knocked) and `hp` its HP.
export type EnemyBody = { instance: Folder, position: Vector3, radius: number, progress: number, hp: number }

-- A player's root counts as in reach up to this far above the top of an enemy's body.
local ATTACK_HEIGHT = 4
-- Seconds a defeated enemy's instance stays, so its final Hp replicates before it goes.
local DEFEAT_LINGER = 0.2

local EnemyService = {}

local folder = Instance.new("Folder")
folder.Name = EnemyRules.FOLDER

local enemies: { [Folder]: Enemy } = {}
local field: Types.EnemyField
local nextRoute: () -> number
local nextId = 0
local nextStatusTick = 0
local hitListener: ((position: Vector3, element: Types.Element) -> ())?
local defeatListener: ((kind: Types.EnemyKind, armored: number) -> ())?
local juggleListener: ((coins: number) -> ())?

local function now(): number
	return workspace:GetServerTimeNow()
end

local function remove(instance: Folder)
	enemies[instance] = nil
	instance:Destroy()
end

local function walk(instance: Folder, enemy: Enemy, distance: number, startedAt: number)
	enemy.plan = nil
	enemy.distance, enemy.startedAt = distance, startedAt
	enemy.speed = enemy.stats.speed * StatusRules.speed(enemy.statuses)
	instance:SetAttribute(ATTR.Distance, distance)
	instance:SetAttribute(ATTR.StartedAt, startedAt)
	instance:SetAttribute(ATTR.Speed, enemy.speed)
	for _, name in { ATTR.KnockOrigin, ATTR.KnockVelocity, ATTR.KnockAt, ATTR.KnockRejoinMax } do
		instance:SetAttribute(name, nil)
	end
end

-- Spawns one enemy at the start of the next route in turn, on a random lane (EnemyRules.maxLane), wearing
-- the `armor` pieces if any.
function EnemyService.spawn(kind: Types.EnemyKind, armor: { Types.ArmorId }?): Folder
	local stats = Config.ENEMIES[kind]
	local armorState = ArmorRules.new(armor, stats.maxHp)
	local route = nextRoute()
	local lane = math.floor((math.random() * 2 - 1) * EnemyRules.maxLane(stats.size) * 100 + 0.5) / 100
	nextId += 1
	local enemy: Enemy = {
		kind = kind,
		stats = stats,
		path = EnemyRules.lanePath(field.routes[route], lane),
		distance = 0,
		speed = stats.speed,
		startedAt = now(),
		hp = stats.maxHp,
		armor = armorState,
		armored = #armorState,
		nextAttackAt = 0,
		statuses = {},
		juggle = 0,
	}
	local instance = Instance.new("Folder")
	instance.Name = `{kind}{nextId}`
	instance:SetAttribute(ATTR.Kind, kind)
	instance:SetAttribute(ATTR.Route, route)
	instance:SetAttribute(ATTR.Lane, lane)
	instance:SetAttribute(ATTR.Distance, enemy.distance)
	instance:SetAttribute(ATTR.StartedAt, enemy.startedAt)
	instance:SetAttribute(ATTR.Speed, enemy.speed)
	instance:SetAttribute(ATTR.Hp, enemy.hp)
	instance:SetAttribute(ATTR.MaxHp, stats.maxHp)
	for _, piece in armorState do
		instance:SetAttribute(ArmorRules.attr(piece.id), piece.hp)
	end
	instance:AddTag(EnemyRules.TAG)
	instance.Parent = folder
	enemies[instance] = enemy
	return instance
end

-- Mirrors an enemy's armor pieces to their attributes (nil once a piece is gone).
local function showArmor(instance: Folder, enemy: Enemy)
	local left = {}
	for _, piece in enemy.armor do
		left[piece.id] = piece.hp
	end
	for id in Config.ARMOR do
		instance:SetAttribute(ArmorRules.attr(id), left[id])
	end
end

-- Deals `element` damage to an enemy's armor, then its HP, and removes it at 0. Returns true when this damage
-- defeated it. A defeated enemy's instance stays DEFEAT_LINGER seconds so clients see its last hit (Hp 0).
function EnemyService.damage(instance: Folder, amount: number, element: Types.Element): boolean
	local enemy = enemies[instance]
	if not enemy or amount <= 0 then
		return false
	end
	instance:SetAttribute(ATTR.HitElement, element)
	if #enemy.armor > 0 then
		amount = ArmorRules.absorb(enemy.armor, amount, element)
		showArmor(instance, enemy)
	end
	enemy.hp = math.max(0, enemy.hp - amount)
	instance:SetAttribute(ATTR.Hp, enemy.hp)
	if enemy.hp == 0 then
		enemies[instance] = nil
		task.delay(DEFEAT_LINGER, instance.Destroy, instance)
		if defeatListener then
			defeatListener(enemy.kind, enemy.armored)
		end
		return true
	end
	return false
end

-- Where an enemy is at `time` (ground position, may be in the air) and its path distance to rejoin at.
local function locate(enemy: Enemy, time: number): (Vector3, number)
	local plan = enemy.plan
	if plan then
		local position = EnemyRules.planAt(field, plan, time)
		return position, plan.knock.rejoinMax
	end
	local distance = EnemyRules.distanceAt(enemy.path, enemy.distance, enemy.speed, enemy.startedAt, time)
	local position = EnemyRules.sample(enemy.path, distance)
	return position, distance
end

-- Adds `stacks` of `status` unless the enemy's armor keeps it out (ArmorRules.allows).
local function addStatus(enemy: Enemy, status: Types.StatusId, stacks: number, time: number)
	if ArmorRules.allows(enemy.armor, status) then
		StatusRules.apply(enemy.statuses, status, stacks, time, enemy.stats.buildUp)
	end
end

-- Mirrors an enemy's statuses to its attributes and restarts its walk if they changed its speed. A knocked
-- enemy picks up its new speed when it rejoins the path.
local function refresh(instance: Folder, enemy: Enemy, time: number)
	for status in Config.STATUSES do
		local entry = enemy.statuses[status]
		instance:SetAttribute(StatusRules.attr(status), if entry then entry.stacks else nil)
	end
	if not enemy.plan and enemy.stats.speed * StatusRules.speed(enemy.statuses) ~= enemy.speed then
		local distance = EnemyRules.distanceAt(enemy.path, enemy.distance, enemy.speed, enemy.startedAt, time)
		walk(instance, enemy, distance, time)
	end
end

-- Adds `combo.apply` to the enemies near `source` (see Types.StatusCombo), chaining through ones that had
-- `combo.spreadNeeds`.
local function spread(source: Folder, combo: Types.StatusCombo, time: number)
	local radius, apply, needs = combo.spread, combo.apply, combo.spreadNeeds
	if not radius or not apply then
		return
	end
	local positions: { [Folder]: Vector3 } = {}
	for instance, enemy in enemies do
		positions[instance] = locate(enemy, time)
	end
	local reached = { [source] = true }
	local queue = { source }
	while #queue > 0 do
		local from = table.remove(queue) :: Folder
		local fromEnemy = enemies[from]
		if not fromEnemy then
			continue
		end
		for instance, position in positions do
			local enemy = enemies[instance]
			local offset = position - positions[from]
			local gap = Vector3.new(offset.X, 0, offset.Z).Magnitude - (enemy.stats.size + fromEnemy.stats.size) / 2
			if reached[instance] or gap > radius or (needs and not enemy.statuses[needs]) then
				continue
			end
			reached[instance] = true
			if needs then
				enemy.statuses[needs] = nil
				table.insert(queue, instance)
			end
			addStatus(enemy, apply, 1, time)
			refresh(instance, enemy, time)
		end
	end
end

-- Hits an enemy with `amount` of `element` damage, after its statuses' damage multipliers. Sets off the first
-- matching combo (Config.STATUS_COMBOS) or else adds a stack of the element's status. A `knocksArmor` combo
-- (Shatter) also knocks off the outermost armor piece. Returns true when this hit defeated it.
function EnemyService.hit(instance: Folder, amount: number, element: Types.Element): boolean
	local enemy = enemies[instance]
	if not enemy then
		return false
	end
	local time = now()
	local statuses = enemy.statuses
	local total = amount * StatusRules.damageTaken(statuses, element)
	local combo = StatusRules.combo(statuses, element)
	if combo then
		statuses[combo.status] = nil
		if combo.apply then
			addStatus(enemy, combo.apply, 1, time)
		end
		if combo.knocksArmor and ArmorRules.knockOff(enemy.armor) then
			showArmor(instance, enemy)
		end
		total += combo.damage
		instance:SetAttribute(ATTR.Combo, combo.displayName)
		instance:SetAttribute(ATTR.ComboAt, time)
		spread(instance, combo, time)
	else
		local status = Config.ELEMENT_STATUS[element]
		if status then
			addStatus(enemy, status, 1, time)
		end
	end
	refresh(instance, enemy, time)
	if hitListener then
		hitListener((locate(enemy, time)), element)
	end
	return EnemyService.damage(instance, total, element)
end

-- Calls `listener` with the ground position and element of every hit.
function EnemyService.onHit(listener: (position: Vector3, element: Types.Element) -> ())
	hitListener = listener
end

-- Sets the one listener told the kind of each enemy defeated (by damage or a Tumble Pit, not the Core) and how
-- many armor pieces it spawned with.
function EnemyService.onDefeated(listener: (kind: Types.EnemyKind, armored: number) -> ())
	defeatListener = listener
end

-- True while a knock still has the enemy flying or skidding.
local function knocked(enemy: Enemy, time: number): boolean
	local plan = enemy.plan
	return plan ~= nil and not plan.pitted and time < plan.returnAt
end

-- Records a hit from `defense` and returns the enemy's Juggle count (EnemyRules.juggleCount). From 2 up it tells
-- clients (Juggle/JuggleAt) and pays the step's bonus coins to the `onJuggle` listener.
function EnemyService.juggle(instance: Folder, defense: Instance): number
	local enemy = enemies[instance]
	if not enemy then
		return 1
	end
	local time = now()
	enemy.juggle = EnemyRules.juggleCount(enemy.juggle, enemy.juggledBy, defense, knocked(enemy, time))
	enemy.juggledBy = defense
	if enemy.juggle >= 2 then
		instance:SetAttribute(ATTR.Juggle, enemy.juggle)
		instance:SetAttribute(ATTR.JuggleAt, time)
		local _, coins = EnemyRules.juggleBonus(enemy.juggle)
		if juggleListener and coins > 0 then
			juggleListener(coins)
		end
	end
	return enemy.juggle
end

-- True when an enemy is mid-juggle from a defense other than `defense` (it may re-arm early, Config.JUGGLE_REARM).
function EnemyService.juggledByOther(instance: Folder, defense: Instance): boolean
	local enemy = enemies[instance]
	return enemy ~= nil and enemy.juggledBy ~= nil and enemy.juggledBy ~= defense and knocked(enemy, now())
end

-- Sets the one listener given the bonus coins of each Juggle step.
function EnemyService.onJuggle(listener: (coins: number) -> ())
	juggleListener = listener
end

-- Adds one stack of `status` to an enemy, as from a surface it stands on.
function EnemyService.applyStatus(instance: Folder, status: Types.StatusId)
	local enemy = enemies[instance]
	if not enemy then
		return
	end
	local time = now()
	addStatus(enemy, status, 1, time)
	refresh(instance, enemy, time)
end

-- True when an enemy has `status` right now.
function EnemyService.hasStatus(instance: Folder, status: Types.StatusId): boolean
	local enemy = enemies[instance]
	return enemy ~= nil and enemy.statuses[status] ~= nil
end

-- Ends expired statuses and deals burn damage. Runs every Config.STATUS_TICK.
local function tickStatuses(time: number)
	for instance, enemy in enemies do
		if StatusRules.expire(enemy.statuses, time) then
			refresh(instance, enemy, time)
		end
		local burn = StatusRules.burn(enemy.statuses)
		if burn > 0 then
			EnemyService.damage(instance, burn * Config.STATUS_TICK, "Fire")
		end
	end
end

-- Where an enemy is right now, or nil if it is gone.
function EnemyService.getPosition(instance: Folder): Vector3?
	local enemy = enemies[instance]
	if not enemy then
		return nil
	end
	local position = locate(enemy, now())
	return position
end

-- Every enemy's body at server time `time` (now, or slightly earlier to match what a lagging player saw).
function EnemyService.bodies(time: number): { EnemyBody }
	local result = {}
	for instance, enemy in enemies do
		local position, progress = locate(enemy, time)
		table.insert(result, {
			instance = instance,
			position = position,
			radius = enemy.stats.size / 2,
			progress = progress,
			hp = enemy.hp,
		})
	end
	return result
end

-- A walking enemy hits the nearest living player in reach, once its cooldown is up.
local function attackPlayers(instance: Folder, enemy: Enemy, time: number, targets: { PlayerService.Target })
	if enemy.plan or time < enemy.nextAttackAt or StatusRules.stunned(enemy.statuses) then
		return
	end
	local stats = enemy.stats
	local position = locate(enemy, time)
	local radius = stats.size / 2
	local nearest: Player?, nearestGap = nil, math.huge
	for _, target in targets do
		local offset = target.position - position
		local gap = Vector3.new(offset.X, 0, offset.Z).Magnitude - radius
		if gap <= stats.attackReach and offset.Y <= stats.size + ATTACK_HEIGHT and gap < nearestGap then
			nearest, nearestGap = target.player, gap
		end
	end
	if nearest then
		enemy.nextAttackAt = time + stats.attackCooldown
		instance:SetAttribute(ATTR.AttackAt, time)
		PlayerService.damage(nearest, stats.attackDamage)
	end
end

-- Launches an enemy from where it is with `velocity` (studs per second), scaled by its size's knockback.
-- It flies, skids, then walks back to the path, never further along than it was. Returns false if the
-- enemy is gone or already falling into a pit.
function EnemyService.knock(instance: Folder, velocity: Vector3): boolean
	local enemy = enemies[instance]
	if not enemy or (enemy.plan and enemy.plan.pitted) or velocity.Magnitude ~= velocity.Magnitude then
		return false
	end
	local scaled = velocity * enemy.stats.knockback * StatusRules.knockback(enemy.statuses)
	if scaled.Magnitude > Config.KNOCK_MAX_SPEED then
		scaled = scaled.Unit * Config.KNOCK_MAX_SPEED
	end
	local time = now()
	local origin, rejoinMax = locate(enemy, time)
	local knock: Types.Knock = { origin = origin, velocity = scaled, at = time, rejoinMax = rejoinMax }
	enemy.plan = EnemyRules.plan(field, enemy.path, knock, enemy.speed, enemy.stats.size / 2)
	instance:SetAttribute(ATTR.KnockOrigin, knock.origin)
	instance:SetAttribute(ATTR.KnockVelocity, knock.velocity)
	instance:SetAttribute(ATTR.KnockRejoinMax, knock.rejoinMax)
	instance:SetAttribute(ATTR.KnockAt, knock.at)
	return true
end

function EnemyService.count(): number
	local count = 0
	for _ in enemies do
		count += 1
	end
	return count
end

function EnemyService.clear()
	for instance in enemies do
		remove(instance)
	end
end

-- Uses `routes` (each as ground positions, spawn first, Core last) for enemies to walk, `pickRoute` to pick
-- each new enemy's route index, `pits` as Tumble Pits and `min`/`max` as the floor bounds. `onReachedCore`
-- gets the Core damage of each enemy that walks to the end; that enemy is removed. Call once.
function EnemyService.start(
	routes: { { Vector3 } },
	pickRoute: () -> number,
	pits: { Types.Pit },
	min: Vector3,
	max: Vector3,
	onReachedCore: (damage: number) -> ()
)
	local paths = {}
	for r, points in routes do
		table.insert(paths, EnemyRules.newPath(points))
		for i, point in points do
			folder:SetAttribute(EnemyRules.waypointAttr(r, i), point)
		end
	end
	field = { routes = paths, pits = pits, min = min, max = max }
	nextRoute = pickRoute
	for i, pit in pits do
		folder:SetAttribute(EnemyRules.pitAttr(i), pit.cframe)
		folder:SetAttribute(EnemyRules.pitSizeAttr(i), pit.size)
	end
	folder:SetAttribute(ATTR.BoundsMin, min)
	folder:SetAttribute(ATTR.BoundsMax, max)
	folder.Parent = ReplicatedStorage

	RunService.Heartbeat:Connect(function()
		local time = now()
		if time >= nextStatusTick then
			nextStatusTick = time + Config.STATUS_TICK
			tickStatuses(time)
		end
		local targets = PlayerService.targets()
		for instance, enemy in enemies do
			local plan = enemy.plan
			if plan and time >= plan.endsAt then
				if plan.pitted then
					remove(instance)
					if defeatListener then
						defeatListener(enemy.kind, enemy.armored)
					end
					continue
				end
				walk(instance, enemy, plan.rejoinDistance, plan.endsAt)
			end
			if
				not enemy.plan
				and EnemyRules.distanceAt(enemy.path, enemy.distance, enemy.speed, enemy.startedAt, time)
					>= enemy.path.length
			then
				remove(instance)
				onReachedCore(enemy.stats.coreDamage)
				continue
			end
			attackPlayers(instance, enemy, time, targets)
		end
	end)

	if RunService:IsStudio() then
		local debugKnock = Instance.new("BindableEvent")
		debugKnock.Name = "DebugKnockEnemy"
		debugKnock.Event:Connect(function(instance: unknown, velocity: unknown)
			if typeof(instance) == "Instance" and instance:IsA("Folder") and typeof(velocity) == "Vector3" then
				EnemyService.knock(instance, velocity)
			end
		end)
		debugKnock.Parent = ServerStorage
		local debugHit = Instance.new("BindableEvent")
		debugHit.Name = "DebugHitEnemy"
		debugHit.Event:Connect(function(instance: unknown, amount: unknown, element: unknown)
			if
				typeof(instance) == "Instance"
				and instance:IsA("Folder")
				and typeof(amount) == "number"
				and typeof(element) == "string"
				and (Config.ELEMENT_COLORS :: any)[element]
			then
				EnemyService.hit(instance, amount, element :: Types.Element)
			end
		end)
		debugHit.Parent = ServerStorage
		local debugSpawn = Instance.new("BindableEvent")
		debugSpawn.Name = "DebugSpawnEnemy"
		debugSpawn.Event:Connect(function(kind: unknown, armor: unknown)
			if typeof(kind) == "string" and (Config.ENEMIES :: any)[kind] and typeof(armor) == "string" then
				local pieces = string.split(armor, ",")
				EnemyService.spawn(kind :: Types.EnemyKind, pieces)
			end
		end)
		debugSpawn.Parent = ServerStorage
	end
end

return EnemyService
