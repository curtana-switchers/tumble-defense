--!strict
-- Owns every enemy: spawns them, moves each along its route (spawns and their routes taken in turn, `setRoutes`), knocks them around and reports the ones
-- that reach the Core (in the test range, `setLooping`, they walk their routes again instead). Walking enemies also hit nearby players (PlayerService). Movement is kinematic. Each enemy's motion is set once as attributes (EnemyRules.ATTR)
-- and clients interpolate it; the server only rewrites them when the motion changes (spawn, knock, rejoin).
-- Hits go through `hit`, which runs the status engine (StatusRules): statuses change speed, attacks, damage
-- and knockback, and deal damage over time on a tick. Crowd control (stuns, roots, Staggered, knocks) builds
-- short-term resistance per effect (StatusRules.resist). Each hit is also passed to the `onHit` listener (SurfaceService hits the cell
-- under the enemy), and surfaces add statuses through `applyStatus`. Defeats go to the `onDefeated` listener
-- (kill rewards) with their Combo Multiplier (EnemyRules.comboMultiplier, from the distinct statuses at death). Armored enemies (ArmorRules) soak damage with their pieces first and only take some statuses;
-- Shatter knocks a piece off. A knock that slams an enemy into a wall Staggers and hurts it when it lands
-- (EnemyRules.slam). Defense hits also track the enemy's Juggle (`juggle`), with bonus coins via `onJuggle`.
-- Enchanted enemies carry an aura (AuraRules): every Config.AURA_TICK the carriers are listed, auras speed up,
-- heal (Mending) and ward (Warding: shorter statuses) enemies in them, slow and weaken players in them (Gloom,
-- BuffService debuffs that run out unless renewed), and `cooldownAt` tells DefenseService how much they jam a spot; Hushed carriers' auras
-- are off. Elites (`spawn`'s `elite`, EnemyRules.elite) are bigger and tougher, pay more, hit the Core harder
-- and keep a lasting share of resistance to every crowd control, and each rolls a trait (Config.ELITE_TRAITS):
-- Enrage (faster below half HP), Splitter (splits into smaller copies on death, not in a pit), Bouncer (weaker
-- knocks, then a charge), Regenerating (heals when left alone, capped by HP steps), Rally (speeds up enemies
-- near it) or Vampiric (heals off its hits). Ogres and some auras' carriers also hit defenses in reach (the `setDefenses` list and hit function, which Dazes them
-- or damages ones with HP; never blocking ones), checked every Config.ENEMY_ATTACK_TICK. Walls (Barricades, the
-- `setDefenses` walls) only redirect enemies: one is attacked only by an enemy whose route breaks through it
-- (FlowField route `breaks`), which stops on reaching it and attacks it until it is gone, then walks on. A wall
-- placed in front of enemies already walking puts each one it cuts off on a route of its own from where it is
-- (`setDetours`).
-- Ranged enemies (EnemyBow) don't hit players: in sight and range of one they stop and draw (DrawAt, AimAt),
-- then loose an arrow (ShotAt/ShotFrom/ShotDirection) that flies straight, run here every frame, until it hits
-- a player, a wall or its reach. A knock, stun or interrupting status cuts the draw short.
-- Casters (Config.SPELLS) cast the same way, by school: Hex sends a bolt that Dazes a trap (`setDefenses` daze),
-- Ward shields enemies near it (Shield/ShieldMax: soaks damage before armor and HP), Curse looses a bolt like
-- an arrow that also slows and weakens the player it hits (BuffService). Hushed casters can't cast.
-- Bosses (`spawnBoss`; BossService runs their attacks) resist most crowd control, climb back out of a Tumble
-- Pit for Config.BOSS_PIT_DAMAGE of their max HP, and a smashing one walks the `setRoutes` smash routes, which
-- go through blocking defenses: it stops at each (the `setDefenses` blockers) and hits it for its `wallDamage`
-- (the smash function) until it falls. `hold` stops an enemy for a while (a boss winding up); `haste` speeds up
-- the enemies around a point (War Roar) and `dash` one enemy (Boar Charge). A boss's defeat also goes to the
-- `onBossDown` listener, with where it fell (a dismount spawns its next phase there, `spawnBoss`'s `at`; a crew
-- tumbles out there, `spawnAt`). A vehicle (the Siege Engine) isn't moved by knocks, which Slow it instead, and
-- statuses never slow it below Config.VEHICLE_MIN_SPEED.
-- Flyers (Config.FLYING) spawn on the `setRoutes` air lanes (nothing blocks them) and fly Config.FLYING.height
-- over them (EnemyRules.lift): floor traps, Barricades and gates pass under, and they don't attack. A direct hit
-- or a knock grounds one: it drops onto the nearest ground route and walks it like any enemy, until it has gone
-- Config.FLYING.grounded seconds unhurt and on its feet (not stunned; stopped at a wall is fine), then takes off
-- again onto the nearest air lane.
-- Hits, statuses and knocks carry a stats credit (Types.Credit) that StatsService counts: damage over time goes
-- to whoever applied the status, slams and pit falls to whoever knocked the enemy, a kill to its last credited damage.
-- Defenses read `snapshot`, every enemy's body built once per frame. `mark` tags an enemy Marked for a while
-- (not a status: no Combo Multiplier), which bodies carry so towers shoot it first. `primeKillbox` (Killbox Mark)
-- also Marks it and readies a damage bonus that the next defense hit uses up (`takeKillbox`).
-- In Studio, ServerStorage.DebugKnockEnemy (BindableEvent: enemy Folder, velocity) knocks an enemy and
-- ServerStorage.DebugHitEnemy (enemy Folder, amount, element, and optionally a UserId and form to credit) hits
-- one, ServerStorage.DebugStatusEnemy (enemy Folder, status, userId?, form?) adds a stack of a status and
-- ServerStorage.DebugSpawnEnemy (kind, comma-separated armor pieces, aura or "", a Caster's SpellId or "", true or
-- an EliteTrait for an Elite) spawns one, for tests.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local ArmorRules = require(ReplicatedStorage.Shared.ArmorRules)
local AuraRules = require(ReplicatedStorage.Shared.AuraRules)
local BuffService = require(script.Parent.BuffService)
local BossRules = require(ReplicatedStorage.Shared.BossRules)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local FlowField = require(ReplicatedStorage.Shared.FlowField)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local PlayerService = require(script.Parent.PlayerService)
local StatsService = require(script.Parent.StatsService)
local StatusRules = require(ReplicatedStorage.Shared.StatusRules)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = EnemyRules.ATTR

type Enemy = {
	kind: Types.EnemyKind,
	stats: Types.EnemyStats,
	-- Its route (one of field.routes) and the lane of it that it walks.
	route: Types.EnemyPath,
	path: Types.EnemyPath,
	-- The walk cells its route breaks through (walls there are attacked; others only redirect it).
	breaks: { [number]: true },
	distance: number,
	speed: number,
	startedAt: number,
	hp: number,
	armor: Types.ArmorState,
	-- How many pieces it spawned with (kill reward).
	armored: number,
	aura: Types.AuraId?,
	-- Speed multiplier from the auras it stands in (AuraRules.speed).
	auraSpeed: number,
	-- Share cut off its statuses' durations by the auras it stands in (AuraRules.ward).
	ward: number,
	-- The most HP a second the auras may heal it (Config.AURA_HEAL_CAP times the HP scale it spawned with).
	healCap: number,
	-- Set while knocked; walking resumes when it ends.
	plan: Types.KnockPlan?,
	-- When the plan's slam lands (EnemyRules.slam, or a pull slam: EnemyService.pullSlam) and its damage, until it does.
	slamAt: number?,
	slamDamage: number,
	-- A knock's `landed` (KnockExtra): when the flight touches down and what to call with where it is then.
	landing: { at: number, call: (position: Vector3) -> () }?,
	nextAttackAt: number,
	-- The `nextAttackAt` a melee hit already put off (EnemyService.delayAttack), so each attack is put off once.
	delayedAttackAt: number?,
	statuses: Types.StatusState,
	cc: Types.CcState,
	-- Juggle count and the defense that hit it last (EnemyRules.juggleCount).
	juggle: number,
	juggledBy: Instance?,
	-- The wall it stopped at, while it stands.
	blocker: Model?,
	-- The Lure it stopped to fight; a boss lets go at lureUntil and ignores Lures until lureReadyAt.
	lure: Types.Lure?,
	lureUntil: number,
	lureReadyAt: number,
	-- Server time its Marked tag ends (0 = never marked).
	markedUntil: number,
	-- Coins its Bounty pays when defeated (0 = none).
	bounty: number,
	-- Killbox Mark: the bonus the next defense hit gets, until when.
	killboxBonus: number,
	killboxUntil: number,
	-- Ranged and Casters: what it is drawing or casting on (a Player, a defense Model, nil for a Ward), since
	-- when; `cut` = an interrupting status will end it.
	drawing: { at: number, target: Instance?, lure: Types.Lure?, cut: boolean? }?,
	-- Caster: its school.
	spell: Types.SpellId?,
	-- Ward shield HP left and when it runs out.
	shield: number,
	shieldUntil: number,
	-- Dares' boost (its copies get it too).
	boost: Types.DareBoost?,
	-- Elite: its trait.
	trait: Types.EliteTrait?,
	-- Its hunter tags (EnemyRules.tags), shared read-only with its bodies.
	tags: { [Types.EnemyTag]: true },
	-- Enrage: set in.
	enraged: boolean,
	-- Bouncer: a knock is under way (it charges when it ends), and when the charge ends (0 = none).
	charge: boolean,
	chargeUntil: number,
	-- Regenerating: server time of its last damage, the share of max HP it may heal to, and whether it heals.
	hurtAt: number,
	regenCap: number,
	regen: boolean,
	-- `hold`: it stands still until then. `haste`: its speed multiplier until `hasteUntil`.
	holdUntil: number,
	-- Never attacks, shoots or casts (`setHarmless`: a standing practice dummy).
	harmless: boolean?,
	-- Damage never takes its HP under this (`setHpFloor`: the tutorial's troll until its dodge lesson is done).
	hpFloor: number?,
	haste: number,
	hasteUntil: number,
	-- `dash`: its own speed multiplier until `dashUntil`.
	dash: number,
	dashUntil: number,
	-- Match stats (StatsService): who dealt its last credited damage (the kill's), knocked it last (slams and
	-- pits), and applied each status it has (damage over time); every player's form that damaged, knocked or
	-- statused it, by "userId:form" (assists).
	credit: Types.Credit?,
	knockedBy: Types.Credit?,
	statusBy: { [Types.StatusId]: Types.Credit },
	helpers: { [string]: Types.Credit },
	-- Flyers: on its air lane (`route` is one); while lifting off, from where (`liftFrom`) and when (`liftAt`).
	airborne: boolean,
	liftFrom: Vector3?,
	liftAt: number?,
	-- Flyers: server time it last came down (dropped or knocked back onto its feet).
	groundedAt: number,
}

-- A Ranged enemy's arrow or a Curse bolt in flight: it is at `from + direction * speed * (time - at)`, up to
-- `reach` studs. A Curse bolt also debuffs the player it hits (`curse`).
type Arrow = {
	from: Vector3,
	direction: Vector3,
	speed: number,
	at: number,
	reach: number,
	damage: number,
	radius: number,
	curse: Types.SpellStats?,
	-- Who loosed it (a Vampiric one heals when it hits).
	source: Folder,
}

-- More a trap's threads add to a knock (EnemyService.knock).
export type KnockExtra = { slam: number?, landed: ((position: Vector3) -> ())? }

-- An enemy's body at some moment: `position` is its ground point, `radius` its body radius, `left` its route
-- distance to the Core (from where it rejoins, while knocked; EnemyRules.leftToEnd) and `hp` its HP; `tags` are
-- its hunter tags (read only).
export type EnemyBody = {
	instance: Folder,
	position: Vector3,
	radius: number,
	left: number,
	hp: number,
	maxHp: number,
	marked: boolean,
	tags: { [Types.EnemyTag]: true },
	-- A flyer on its air lane: `position` is up in the air (floor surfaces don't reach it).
	flying: boolean,
	boss: boolean,
}

-- A player's root counts as in reach up to this far above the top of an enemy's body.
local ATTACK_HEIGHT = 4
-- Seconds a defeated enemy's instance stays, so its final Hp replicates before it goes.
local DEFEAT_LINGER = 0.2
-- Studs past its skid a pulled enemy may rejoin its path (EnemyService.knock).
local PULL_REJOIN_SLACK = 1

local EnemyService = {}

local folder = Instance.new("Folder")
folder.Name = EnemyRules.FOLDER

local enemies: { [Folder]: Enemy } = {}
-- Spawns queued for the next resumption point (a Splitter's copies, a boss's crew and next phase). They count as
-- alive, so a wave can't end in the gap between the last enemy's defeat and what it leaves behind.
local pending = 0
local field: Types.EnemyField = { routes = {}, pits = {}, min = Vector3.zero, max = Vector3.zero }
-- Each of field.routes' broken-through walk cells, by index.
local routeBreaks: { { [number]: true } } = {}
-- Each wall's walk cells (its Cells attribute), decoded once.
local wallCells: { [Model]: { number } } = setmetatable({}, { __mode = "k" }) :: any
-- The current routes' indices in field.routes, by spawn, and the next turn of each; the smash routes' by spawn.
local current: { { number } } = {}
local currentSmash: { { number } } = {}
-- The air lanes' indices by spawn (flyers), their next turn each, and every air lane index as a set.
local currentAir: { { number } } = {}
local airTurns: { number } = {}
local airRoutes: { [number]: true } = {}
local spawnTurn = 0
-- How many of the first spawns send enemies (`setOpenSpawns`; lanes open as the game goes on).
local openSpawns = math.huge
local routeTurns: { number } = {}
-- The spawn each route index was made for (kept while an enemy still walks it after `setRoutes` dropped it).
local madeFor: { [number]: number } = {}
local routesVersion = 0
-- The test range (`setLooping`): an enemy at the end of its route starts it again instead of reaching the Core.
local looping = false
-- Splitters don't split when it would put more than this many enemies out (`capSplits`).
local splitCap = math.huge
-- Spawns whose enemies still reach their end while looping (`setLooping`), and who hears of each that does.
local reachingSpawns: { [number]: true } = {}
local reachListener: ((instance: Folder, damage: number) -> ())? = nil
-- The routes new enemies get (the last `setRoutes`), set again once no enemy is out to drop old ones.
local latestRoutes: { FlowField.Route } = {}
local latestSmash: { FlowField.Route } = {}
local latestAir: { FlowField.Route } = {}
-- Max HP multipliers for ordinary enemies and bosses spawned from now on (`setToughness`).
local hpScale = 1
-- Every enemy's walking speed x this (`setPace`: the tutorial's quicker rounds), and a flying enemy's while it's in
-- the air.
local pace = 1
local airPace = 1
-- Every enemy attack's damage x this (`setHitScale`: the tutorial's gentler fights).
local hitScale = 1
-- Whether bosses spawned from now on smash (`setBossesSmash`): off, so bosses walk the routes ordinary enemies
-- take, through the kill box (M10 playtest 2026-11-18: smashing past it left them to the players alone); only the
-- tutorial hook's troll smashes.
local bossesSmash = false
-- Picks a new enemy's lane (its sideways offset) from its route and the widest lane it may take, or nil: a random one
-- (`setLanePick`: the tutorial's wave over the Spring Pad).
local lanePick: ((route: Types.EnemyPath, widest: number) -> number)? = nil
local bossHpScale = 1
local nextId = 0
local nextStatusTick = 0
local nextAuraTick = 0
local nextAttackTick = 0
-- This frame's bodies (`snapshot`), built on first use; cleared each frame and when an enemy comes or goes.
local frameBodies: { EnemyBody }? = nil
-- The Enchanted enemies as of the last aura tick.
local carriers: { AuraRules.Carrier } = {}
local defenseList: () -> { Types.DefenseBody } = function()
	return {}
end
local wallList: () -> { Types.DefenseBody } = function()
	return {}
end
local blockerList: () -> { Types.DefenseBody } = function()
	return {}
end
local summonLures: () -> { Types.Lure } = function()
	return {}
end
-- Lures that stay for the run (a map's sub-core, `addLure`), and the frame's list of every Lure (built once a frame).
local fixedLures: { Types.Lure } = {}
local frameLures: { Types.Lure }? = nil
local function lureList(): { Types.Lure }
	if #fixedLures == 0 then
		return summonLures()
	end
	if frameLures then
		return frameLures
	end
	local list = table.clone(summonLures())
	table.move(fixedLures, 1, #fixedLures, #list + 1, list)
	frameLures = list
	return list
end
local defenseHit: (defense: Model, damage: number) -> () = function(_defense: Model, _damage: number) end
local defenseSmash: (defense: Model, damage: number) -> () = function(_defense: Model, _damage: number) end
local defenseDaze: (defense: Model) -> () = function(_defense: Model) end
local hitListener: ((position: Vector3, element: Types.Element, credit: Types.Credit?) -> ())?
local defeatListener: DefeatListener?
-- The defenses an enemy dying at a point counts as helped by (DefenseService.reachHelpers), or nil.
local reachHelpers: ((position: Vector3) -> { Types.Credit })?
-- Where an enemy is at a time (defined below).
local locate: (enemy: Enemy, time: number) -> (Vector3, number)
local damageListener: ((instance: Folder, dealt: number, credit: Types.Credit?) -> ())?
local spawnListener: ((kind: Types.EnemyKind) -> ())?
local statusListener: ((credit: Types.Credit, status: Types.StatusId) -> ())?
local juggleListener: ((coins: number) -> ())?
-- Told each enemy a knock sends into a Tumble Pit, as it starts to fall (the tutorial's first fall).
local pitListener: ((instance: Folder, credit: Types.Credit?) -> ())? = nil
-- Told each status combo a hit sets off (the tutorial's first reaction, Codex finds), with the hit's element and
-- whom it counts for.
local comboListener: ((instance: Folder, combo: Types.StatusCombo, element: Types.Element, credit: Types.Credit?) -> ())? =
	nil
-- Told each direct weapon hit on an enemy, with who it counts for (the tutorial's punch lesson).
local weaponHitListener: ((credit: Types.Credit, weapon: Types.WeaponId) -> ())? = nil
-- Told each knock that moves an enemy, with its kind (the tutorial: an Ogre shrugging off the Spring Pad).
local knockListener: ((instance: Folder, kind: Types.EnemyKind, credit: Types.Credit?) -> ())? = nil
-- Told each hit as it lands (EnemyService.hit), before its damage (the tutorial's counters lessons).
export type Strike = {
	kind: Types.EnemyKind,
	element: Types.Element,
	credit: Types.Credit?,
	-- A direct weapon hit's weapon.
	weapon: Types.WeaponId?,
	-- Flying on its air lane, and wearing armor, as the hit lands.
	airborne: boolean,
	armored: boolean,
}
local strikeListener: ((instance: Folder, strike: Strike) -> ())? = nil
-- Bends a knock's velocity before it's used (the tutorial: the Flail's knocks by the drop go over it), or nil.
local knockBend: ((position: Vector3, velocity: Vector3, credit: Types.Credit?) -> Vector3)? = nil
local bossDownListener: ((instance: Folder, kind: Types.EnemyKind, spawn: number?, position: Vector3) -> ())?
local arrows: { Arrow } = {}
-- Arrows and archers' sight lines stop at the arena and placed defenses (set each frame in `start`).
local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Include
sightParams.RespectCanCollide = true

local function now(): number
	return MatchClock.now()
end

local function remove(instance: Folder)
	enemies[instance] = nil
	frameBodies = nil
	instance:Destroy()
	-- The last enemy out: routes kept only for walkers go, and the current ones renumber from 1.
	if next(enemies) == nil and #field.routes > #latestRoutes + #latestSmash + #latestAir and #latestRoutes > 0 then
		EnemyService.setRoutes(latestRoutes, latestSmash, latestAir)
	end
end

-- Remembers `credit`'s form as one that helped against `enemy` (an assist if another form gets the kill).
local function helped(enemy: Enemy, credit: Types.Credit)
	enemy.helpers[`{credit.userId}:{credit.form}`] = credit
end

-- Tells clients a defeated enemy's Combo Multiplier when above 1 (before its instance goes), passes the
-- defeat to the listener and credits the kill: to whoever knocked it in, for a pit (`pitted`), else to whoever
-- dealt its last credited damage. Every other form that helped gets an assist.
local function defeated(instance: Folder, enemy: Enemy, pitted: boolean?)
	local multiplier = EnemyRules.comboMultiplier(StatusRules.distinct(enemy.statuses, now()))
	if multiplier > 1 then
		instance:SetAttribute(ATTR.Multiplier, multiplier)
	end
	if defeatListener then
		defeatListener(
			enemy.stats.reward,
			enemy.armored,
			multiplier,
			enemy.aura ~= nil,
			enemy.trait ~= nil,
			enemy.bounty,
			enemy.kind
		)
	end
	local credit = if pitted then enemy.knockedBy or enemy.credit else enemy.credit
	if credit and credit.userId > 0 then
		instance:SetAttribute(ATTR.Killer, credit.userId)
	end
	if credit then
		StatsService.count(credit, "kills")
		StatsService.count(credit, "coreSaved", enemy.stats.coreDamage)
		if enemy.trait then
			StatsService.count(credit, "eliteKills")
		end
		if enemy.stats.boss then
			StatsService.count(credit, "bossKills")
		end
		if pitted then
			StatsService.count(credit, "pitKills")
		end
	end
	local counted: { [string]: true } = {}
	if credit then
		counted[`{credit.userId}:{credit.form}`] = true
	end
	for key, helper in enemy.helpers do
		if not counted[key] then
			counted[key] = true
			StatsService.count(helper, "assists")
		end
	end
	if reachHelpers then
		for _, helper in reachHelpers((locate(enemy, now()))) do
			local key = `{helper.userId}:{helper.form}`
			if not counted[key] then
				counted[key] = true
				StatsService.count(helper, "assists")
			end
		end
	end
end

local ENRAGE = Config.ELITE_TRAITS["Enrage" :: Types.EliteTrait]
local SPLITTER = Config.ELITE_TRAITS["Splitter" :: Types.EliteTrait]
local REBOUND = Config.ELITE_TRAITS["Bouncer" :: Types.EliteTrait]
local REGENERATING = Config.ELITE_TRAITS["Regenerating" :: Types.EliteTrait]
local RALLY = Config.ELITE_TRAITS["Rally" :: Types.EliteTrait]
local VAMPIRIC = Config.ELITE_TRAITS["Vampiric" :: Types.EliteTrait]

-- Walking speed after statuses, auras (Rally too), haste and traits; 0 while a wall stops it, it draws its bow
-- or it is held.
local function speedOf(enemy: Enemy): number
	local time = now()
	if enemy.blocker or enemy.lure or enemy.drawing or time < enemy.holdUntil then
		return 0
	end
	local statusSpeed = StatusRules.speed(enemy.statuses)
	if enemy.stats.vehicle then
		statusSpeed = math.max(statusSpeed, Config.VEHICLE_MIN_SPEED)
	end
	local speed = enemy.stats.speed * statusSpeed * enemy.auraSpeed * (if enemy.airborne then airPace else pace)
	if time < enemy.hasteUntil then
		speed *= enemy.haste
	end
	if time < enemy.dashUntil then
		speed *= enemy.dash
	end
	if enemy.enraged then
		speed *= ENRAGE.speed or 1
	end
	if time < enemy.chargeUntil then
		speed *= REBOUND.speed or 1
	end
	return speed
end

local function walk(instance: Folder, enemy: Enemy, distance: number, startedAt: number)
	enemy.plan = nil
	enemy.distance, enemy.startedAt = distance, startedAt
	enemy.speed = speedOf(enemy)
	instance:SetAttribute(ATTR.Distance, distance)
	instance:SetAttribute(ATTR.StartedAt, startedAt)
	instance:SetAttribute(ATTR.Speed, enemy.speed)
	for _, name in { ATTR.KnockOrigin, ATTR.KnockVelocity, ATTR.KnockAt, ATTR.KnockRejoinMax, ATTR.KnockSpeed } do
		instance:SetAttribute(name, nil)
	end
end

-- Where an enemy is at `time` (ground position, may be in the air) and its path distance to rejoin at.
locate = function(enemy: Enemy, time: number): (Vector3, number)
	local plan = enemy.plan
	if plan then
		local position = EnemyRules.planAt(field, plan, time)
		return position, plan.knock.rejoinMax
	end
	local distance = EnemyRules.distanceAt(enemy.path, enemy.distance, enemy.speed, enemy.startedAt, time)
	local position = EnemyRules.sample(enemy.path, distance)
	if enemy.airborne then
		position = EnemyRules.lift(position, enemy.liftFrom, enemy.liftAt, time, field.overfly)
	else
		position = EnemyRules.ground(field, position)
	end
	return position, distance
end

-- Restarts a walking enemy's walk from where it is at `time` if its speed changed. A knocked enemy picks up
-- its new speed when it rejoins the path.
local function rewalk(instance: Folder, enemy: Enemy, time: number)
	if not enemy.plan and speedOf(enemy) ~= enemy.speed then
		local distance = EnemyRules.distanceAt(enemy.path, enemy.distance, enemy.speed, enemy.startedAt, time)
		walk(instance, enemy, distance, time)
	end
end

-- Makes an enemy of `kind` with `stats` on route `route`, `distance` along a random lane (EnemyRules.maxLane),
-- wearing the `armor` pieces and carrying the `aura` if any. A Caster casts `spell` if it is one of its
-- schools, else one rolled at random. `add` puts it in the world.
local function create(
	kind: Types.EnemyKind,
	stats: Types.EnemyStats,
	route: number,
	distance: number,
	armor: { Types.ArmorId }?,
	aura: Types.AuraId?,
	spell: Types.SpellId?
): (Folder, Enemy)
	if aura and not Config.AURAS[aura] then
		aura = nil
	end
	local scale = if stats.boss then bossHpScale else hpScale
	if scale ~= 1 then
		stats = table.clone(stats)
		stats.maxHp = math.floor(stats.maxHp * scale + 0.5)
	end
	local armorState = ArmorRules.new(armor, stats.maxHp)
	local schools = stats.spells
	if schools and not (spell and table.find(schools, spell)) then
		spell = schools[math.random(#schools)]
	elseif not schools then
		spell = nil
	end
	local widest = EnemyRules.maxLane(stats.size)
	local picked = if lanePick then math.clamp(lanePick(field.routes[route], widest), -widest, widest) else nil
	local lane = math.floor((picked or (math.random() * 2 - 1) * widest) * 100 + 0.5) / 100
	local path = EnemyRules.lanePath(field.routes[route], lane)
	nextId += 1
	local enemy: Enemy = {
		kind = kind,
		stats = stats,
		route = field.routes[route],
		path = path,
		breaks = routeBreaks[route] or {},
		distance = math.clamp(distance, 0, path.length),
		speed = stats.speed * (if stats.flying and airRoutes[route] then airPace else pace),
		startedAt = now(),
		hp = stats.maxHp,
		armor = armorState,
		armored = #armorState,
		aura = aura,
		auraSpeed = 1,
		ward = 0,
		healCap = Config.AURA_HEAL_CAP * scale,
		slamDamage = 0,
		nextAttackAt = 0,
		statuses = {},
		cc = {},
		juggle = 0,
		markedUntil = 0,
		bounty = 0,
		killboxBonus = 1,
		killboxUntil = 0,
		spell = spell,
		shield = 0,
		shieldUntil = 0,
		enraged = false,
		charge = false,
		chargeUntil = 0,
		hurtAt = -math.huge,
		regenCap = 1,
		regen = false,
		holdUntil = 0,
		lureUntil = 0,
		lureReadyAt = 0,
		haste = 1,
		hasteUntil = 0,
		dash = 1,
		dashUntil = 0,
		tags = EnemyRules.tags(stats),
		statusBy = {},
		helpers = {},
		airborne = stats.flying == true and airRoutes[route] == true,
		groundedAt = now(),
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
	instance:SetAttribute(ATTR.Aura, aura)
	instance:SetAttribute(ATTR.School, spell)
	instance:SetAttribute(ATTR.Airborne, if enemy.airborne then true else nil)
	for _, piece in armorState do
		instance:SetAttribute(ArmorRules.attr(piece.id), piece.hp)
	end
	return instance, enemy
end

local function add(instance: Folder, enemy: Enemy)
	instance:AddTag(EnemyRules.TAG)
	instance.Parent = folder
	enemies[instance] = enemy
	frameBodies = nil
	if spawnListener then
		spawnListener(enemy.kind)
	end
end

-- `stats` with Dares' `boost` (speed and max HP).
local function boosted(stats: Types.EnemyStats, boost: Types.DareBoost?): Types.EnemyStats
	if boost and (boost.speed ~= 1 or boost.hp ~= 1) then
		local result = table.clone(stats)
		result.speed *= boost.speed
		result.maxHp = math.floor(result.maxHp * boost.hp + 0.5)
		return result
	end
	return stats
end

-- Spawns one enemy at the start of the next route in turn, on a random lane (EnemyRules.maxLane), wearing
-- the `armor` pieces and carrying the `aura` if any, its speed and max HP multiplied by `boost` (Dares). A
-- Caster casts `spell` if it is one of its schools, else one rolled at random. An `elite` one has an Elite's
-- stats (EnemyRules.elite) and `trait`, or one rolled at random. With `at` (a spawn index, MapService.getSpawns
-- order) it starts there instead, out of turn: the spawns' turns go on as they were (a fallen sub-core's extras).
function EnemyService.spawn(
	kind: Types.EnemyKind,
	armor: { Types.ArmorId }?,
	aura: Types.AuraId?,
	boost: Types.DareBoost?,
	spell: Types.SpellId?,
	elite: boolean?,
	trait: Types.EliteTrait?,
	at: number?
): Folder
	local stats = Config.ENEMIES[kind]
	if elite then
		stats = EnemyRules.elite(stats)
	end
	local turn: number
	if at and current[at] then
		turn = at
	else
		spawnTurn = spawnTurn % math.min(openSpawns, #current) + 1
		turn = spawnTurn
	end
	local route: number
	local air = currentAir[turn]
	if stats.flying and air and #air > 0 then
		airTurns[turn] = (airTurns[turn] or 0) % #air + 1
		route = air[airTurns[turn]]
	else
		local choices = current[turn]
		routeTurns[turn] = (routeTurns[turn] or 0) % #choices + 1
		route = choices[routeTurns[turn]]
	end
	local instance, enemy = create(kind, boosted(stats, boost), route, 0, armor, aura, spell)
	enemy.boost = boost
	if elite then
		if not (trait and Config.ELITE_TRAITS[trait]) then
			trait = EnemyRules.TRAITS[math.random(#EnemyRules.TRAITS)]
		end
		enemy.trait = trait
		enemy.tags["Elite" :: Types.EnemyTag] = true
		instance:SetAttribute(ATTR.Elite, true)
		instance:SetAttribute(ATTR.Trait, trait)
	end
	add(instance, enemy)
	return instance
end

-- Makes spawn `index` (MapService.getSpawns order) the next in turn, for `spawn` or `spawnBoss` right after.
function EnemyService.setSpawnTurn(index: number)
	if current[index] then
		spawnTurn = index - 1
	end
end

-- The spawn whose current or smash routes include route index `r`, if any (none once `setRoutes` dropped it).
local function spawnOf(r: number): number?
	for spawn, list in current do
		if table.find(list, r) then
			return spawn
		end
	end
	for spawn, list in currentSmash do
		if table.find(list, r) then
			return spawn
		end
	end
	for spawn, list in currentAir do
		if table.find(list, r) then
			return spawn
		end
	end
	return nil
end

-- The spawn `instance` came from (by its route; a Splitter's copies share it), or nil.
function EnemyService.spawnIndexOf(instance: Folder): number?
	local r = instance:GetAttribute(ATTR.Route)
	return if typeof(r) == "number" then spawnOf(r) else nil
end

-- The current route (a smash route if `smash` and there is one, an air lane if `air` and there is one) of
-- spawn `spawn`, or of any spawn without it, passing closest to `position`, and the distance along it there less
-- `back` studs. Nil with no routes.
local function spotNear(
	spawn: number?,
	position: Vector3,
	smash: boolean?,
	back: number?,
	air: boolean?
): (number?, number)
	local best: number?, bestGap = nil, math.huge
	for s, list in current do
		if spawn and current[spawn] and s ~= spawn then
			continue
		end
		local choices: { number } = if smash and currentSmash[s]
			then currentSmash[s]
			elseif air and currentAir[s] then currentAir[s]
			else list
		for _, r in choices do
			local gap = EnemyRules.gap(field.routes[r], position)
			if gap < bestGap then
				best, bestGap = r, gap
			end
		end
	end
	if not best then
		return nil, 0
	end
	local distance = EnemyRules.closestDistance(field.routes[best :: number], position, math.huge)
	return best, math.max(0, distance - (back or 0))
end

-- Spawns the boss of enemy `kind` in `size` (BossRules.stats) at the start of the next route in turn: a smashing
-- one takes one of that spawn's smash routes, if there are any. With `at`, it starts where its last phase fell
-- (`at.position`), on the route of `at.spawn` it fits (`spotNear`), so one that doesn't smash never walks a
-- smash route through Barricades.
function EnemyService.spawnBoss(
	kind: Types.EnemyKind,
	size: Types.BossSize,
	at: { spawn: number?, position: Vector3 }?
): Folder
	local stats = BossRules.stats(kind, size)
	if stats.smash and not bossesSmash then
		stats = table.clone(stats)
		stats.smash = nil
	end
	local route: number?, distance = nil, 0
	if at then
		route, distance = spotNear(at.spawn, at.position, stats.smash)
	end
	if not route then
		spawnTurn = spawnTurn % math.min(openSpawns, #current) + 1
		local choices = if stats.smash and currentSmash[spawnTurn] then currentSmash[spawnTurn] else current[spawnTurn]
		route = choices[math.random(#choices)]
	end
	local instance, enemy = create(kind, stats, route :: number, distance, nil, nil, nil)
	instance:SetAttribute(ATTR.Boss, stats.boss)
	instance:SetAttribute(ATTR.Mini, if size == "Mini" then true else nil)
	add(instance, enemy)
	return instance
end

-- Spawns an ordinary enemy of `kind` on the route of `spawn` closest to `position`, `back` studs behind it
-- (a boss's crew where it fell; `spotNear`), wearing the `armor` pieces if any.
function EnemyService.spawnAt(
	kind: Types.EnemyKind,
	spawn: number?,
	position: Vector3,
	back: number,
	armor: { Types.ArmorId }?
): Folder?
	local route, distance = spotNear(spawn, position, false, back)
	if not route then
		return nil
	end
	local instance, enemy = create(kind, Config.ENEMIES[kind], route, distance, armor, nil, nil)
	add(instance, enemy)
	return instance
end

-- Counts `clear` calls, so spawns put off to after a loop don't land in a cleared match.
local clears = 0

-- A Splitter's copies (Config.ELITE_TRAITS.Splitter): normal, smaller enemies of its kind where it fell (where
-- it would rejoin, if knocked), a body apart along the path. They join after the loop that killed it (adding
-- to `enemies` while it is being walked is undefined).
local function splitUp(instance: Folder, enemy: Enemy)
	local r = instance:GetAttribute(ATTR.Route)
	if typeof(r) ~= "number" or not field.routes[r] then
		return
	end
	-- Not past the enemy cap (`capSplits`, the Practice Yard's).
	if EnemyService.count() + (SPLITTER.count or 0) > splitCap then
		return
	end
	local _, distance = locate(enemy, now())
	local stats = boosted(EnemyRules.split(Config.ENEMIES[enemy.kind]), enemy.boost)
	for i = 1, SPLITTER.count or 0 do
		local copy, state = create(enemy.kind, stats, r, distance - (i - 1) * stats.size, nil, nil, nil)
		state.boost = enemy.boost
		copy:SetAttribute(ATTR.Split, true)
		local generation = clears
		EnemyService.defer(function()
			if clears == generation then
				add(copy, state)
			else
				copy:Destroy()
			end
		end)
	end
end

-- Vampiric: the enemy behind `instance` heals its share of the `damage` it just dealt.
local function drain(instance: Folder, damage: number)
	local enemy = enemies[instance]
	if enemy and enemy.trait == "Vampiric" and damage > 0 and enemy.hp < enemy.stats.maxHp then
		enemy.hp = math.min(enemy.stats.maxHp, enemy.hp + damage * (VAMPIRIC.drain or 0))
		instance:SetAttribute(ATTR.Hp, enemy.hp)
		instance:SetAttribute(ATTR.DrainAt, now())
	end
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

-- Sets an enemy's Ward shield HP (0 = none) and mirrors it.
local function setShield(instance: Folder, enemy: Enemy, amount: number)
	enemy.shield = amount
	instance:SetAttribute(ATTR.Shield, if amount > 0 then amount else nil)
	if amount <= 0 then
		instance:SetAttribute(ATTR.ShieldMax, nil)
	end
end

-- An enemy's shield, armor and HP together: what damage has to get through.
local function toughness(enemy: Enemy): number
	local total = enemy.shield + enemy.hp
	for _, piece in enemy.armor do
		total += piece.hp
	end
	return total
end

-- Credits how much of an enemy's toughness a hit took off (no overkill) to `credit` (also the enemy's kill
-- credit from now on) and tells the damage listener.
local function reportDamage(
	instance: Folder,
	enemy: Enemy,
	before: number,
	element: Types.Element,
	credit: Types.Credit?
)
	local dealt = before - toughness(enemy)
	if dealt <= 0 then
		return
	end
	if credit then
		enemy.credit = credit
		helped(enemy, credit)
		StatsService.damage(credit, dealt, element)
	end
	if damageListener then
		damageListener(instance, dealt, credit)
	end
end

-- Deals `element` damage to an enemy's Ward shield, then its armor (skipped with `piercesArmor`), then its HP,
-- and removes it at 0. Returns true when this damage defeated it. A defeated enemy's instance stays
-- DEFEAT_LINGER seconds so clients see its last hit (Hp 0). `credit` is who it counts for in the stats; `weapon`
-- marks a direct weapon hit (HitWeapon: its clients play that weapon's hit sound).
function EnemyService.damage(
	instance: Folder,
	amount: number,
	element: Types.Element,
	piercesArmor: boolean?,
	credit: Types.Credit?,
	weapon: Types.WeaponId?
): boolean
	local enemy = enemies[instance]
	if not enemy or amount <= 0 then
		return false
	end
	local before = toughness(enemy)
	if weapon and credit and weaponHitListener then
		weaponHitListener(credit, weapon)
	end
	instance:SetAttribute(ATTR.HitWeapon, weapon)
	instance:SetAttribute(ATTR.HitBy, if weapon and credit then credit.userId else nil)
	instance:SetAttribute(ATTR.HitElement, element)
	enemy.hurtAt = now()
	if enemy.shield > 0 then
		local soaked = math.min(enemy.shield, amount)
		setShield(instance, enemy, enemy.shield - soaked)
		amount -= soaked
		if amount <= 0 then
			reportDamage(instance, enemy, before, element, credit)
			return false
		end
	end
	if #enemy.armor > 0 and not piercesArmor then
		amount = ArmorRules.absorb(enemy.armor, amount, element, StatusRules.armorDamage(enemy.statuses))
		showArmor(instance, enemy)
	end
	enemy.hp = math.max(enemy.hpFloor or 0, enemy.hp - amount)
	reportDamage(instance, enemy, before, element, credit)
	if enemy.hp == 0 then
		enemies[instance] = nil
		frameBodies = nil
		defeated(instance, enemy)
		local route = instance:GetAttribute(ATTR.Route)
		if enemy.stats.boss and bossDownListener and typeof(route) == "number" then
			local position = locate(enemy, now())
			bossDownListener(instance, enemy.kind, spawnOf(route), position)
		end
		-- A Splitter falling into a pit doesn't split (DESIGN).
		if enemy.trait == "Splitter" and not (enemy.plan and enemy.plan.pitted) then
			splitUp(instance, enemy)
		end
		instance:SetAttribute(ATTR.Hp, 0)
		MatchClock.delay(DEFEAT_LINGER, instance.Destroy, instance)
		return true
	end
	instance:SetAttribute(ATTR.Hp, enemy.hp)
	local share = enemy.hp / enemy.stats.maxHp
	if enemy.trait == "Regenerating" then
		enemy.regenCap = EnemyRules.regenCap(enemy.regenCap, share, REGENERATING.steps or 1)
	elseif enemy.trait == "Enrage" and not enemy.enraged and share < (ENRAGE.below or 0) then
		enemy.enraged = true
		instance:SetAttribute(ATTR.Enraged, true)
		rewalk(instance, enemy, now())
	end
	return false
end

-- Adds `stacks` of `status` unless the enemy's armor keeps it out (ArmorRules.allows; not with `throughArmor`).
-- One that `interrupts` restarts the enemy's attack. A landed one counts for `credit` (as crowd control too,
-- by what it `becomes` when full), which gets that status's damage over time.
local function addStatus(
	enemy: Enemy,
	status: Types.StatusId,
	stacks: number,
	time: number,
	throughArmor: boolean?,
	credit: Types.Credit?,
	length: number?
)
	if
		not (throughArmor or ArmorRules.allows(enemy.armor, status))
		or not StatusRules.apply(
			enemy.statuses,
			enemy.cc,
			status,
			stacks,
			time,
			enemy.stats.buildUp,
			enemy.ward,
			enemy.stats.ccResist,
			length
		)
	then
		return
	end
	local stats = Config.STATUSES[status]
	if credit then
		local landed = if stats.becomes
				and not enemy.statuses[status]
				and enemy.statuses[stats.becomes]
			then stats.becomes
			else status
		local landedStats = Config.STATUSES[landed]
		enemy.statusBy[landed] = credit
		helped(enemy, credit)
		StatsService.count(credit, "statuses")
		if statusListener then
			statusListener(credit, landed)
		end
		if landedStats.cc or landedStats.stun or landedStats.root then
			StatsService.count(credit, "cc")
		end
	end
	if stats.interrupts then
		enemy.nextAttackAt = math.max(enemy.nextAttackAt, time + enemy.stats.attackCooldown)
		if enemy.drawing then
			enemy.drawing.cut = true
		end
	end
end

-- Mirrors an enemy's statuses to its attributes and restarts its walk if they (or auras) changed its speed.
local function refresh(instance: Folder, enemy: Enemy, time: number)
	for status in Config.STATUSES do
		local entry = enemy.statuses[status]
		instance:SetAttribute(StatusRules.attr(status), if entry then entry.stacks else nil)
	end
	rewalk(instance, enemy, time)
end

-- Adds `combo.apply` to the enemies near `source` (see Types.StatusCombo), chaining through ones that had
-- `combo.spreadNeeds`, for `credit`.
local function spread(source: Folder, combo: Types.StatusCombo, time: number, credit: Types.Credit?)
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
			addStatus(enemy, apply, 1, time, nil, credit)
			refresh(instance, enemy, time)
		end
	end
end

-- Hits an enemy with `amount` of `element` damage, after its statuses' damage multipliers. Sets off the first
-- matching combo (Config.STATUS_COMBOS) or else adds a stack of the element's status. A `knocksArmor` combo
-- (Shatter) also knocks off the outermost armor piece. With `piercesArmor` the damage skips armor. Returns true
-- when this hit defeated it. `credit` is who it counts for in the stats. A hit credited to a weapon is a weapon
-- hit (HitWeapon), except a slam (`strike` with no weapon).
-- Grounds an airborne flyer where it is (defined with `knock`).
local drop: (instance: Folder, enemy: Enemy, time: number) -> ()

local function strike(
	instance: Folder,
	amount: number,
	element: Types.Element,
	piercesArmor: boolean?,
	credit: Types.Credit?,
	weapon: Types.WeaponId?
): boolean
	local enemy = enemies[instance]
	if not enemy then
		return false
	end
	local time = now()
	if strikeListener then
		strikeListener(instance, {
			kind = enemy.kind,
			element = element,
			credit = credit,
			weapon = weapon,
			airborne = enemy.airborne == true,
			armored = #enemy.armor > 0,
		})
	end
	local statuses = enemy.statuses
	local total = amount * StatusRules.damageTaken(statuses, element)
	local combo = StatusRules.combo(statuses, element)
	if combo then
		statuses[combo.status] = nil
		if credit then
			StatsService.count(credit, "combos")
		end
		if combo.apply then
			addStatus(enemy, combo.apply, combo.applyStacks or 1, time, nil, credit)
		end
		if combo.knocksArmor and ArmorRules.knockOff(enemy.armor) then
			showArmor(instance, enemy)
		end
		total += combo.damage
		instance:SetAttribute(ATTR.Combo, combo.displayName)
		instance:SetAttribute(ATTR.ComboAt, time)
		spread(instance, combo, time, credit)
		if comboListener then
			comboListener(instance, combo, element, credit)
		end
	else
		local status = Config.ELEMENT_STATUS[element]
		if status then
			local form = credit and credit.form
			local defense = if form and not weapon then Config.DEFENSES[form] else nil
			addStatus(enemy, status, defense and defense.elementStacks or 1, time, nil, credit)
		end
	end
	refresh(instance, enemy, time)
	if hitListener then
		hitListener((locate(enemy, time)), element, credit)
	end
	local dead = EnemyService.damage(instance, total, element, piercesArmor, credit, weapon)
	if not dead and enemy.airborne then
		drop(instance, enemy, time)
	end
	return dead
end

function EnemyService.hit(
	instance: Folder,
	amount: number,
	element: Types.Element,
	piercesArmor: boolean?,
	credit: Types.Credit?
): boolean
	local form = credit and credit.form
	local weapon = if form and Config.WEAPONS[form] then form else nil
	return strike(instance, amount, element, piercesArmor, credit, weapon)
end

-- How many armor pieces an enemy still wears (0 once it's gone).
function EnemyService.armorPieces(instance: Folder): number
	local enemy = enemies[instance]
	return if enemy then #enemy.armor else 0
end

-- Shows the next hit on an enemy as a critical one (its client pops a crit number). Call before the hit.
function EnemyService.showCrit(instance: Folder)
	if enemies[instance] then
		instance:SetAttribute(ATTR.CritAt, now())
	end
end

-- Shows the next hit on an enemy as an Echo thread's second landing (its client ripples). Call before the hit.
function EnemyService.showEcho(instance: Folder)
	if enemies[instance] then
		instance:SetAttribute(ATTR.EchoAt, now())
	end
end

-- Calls `listener` with the ground position, element and stats credit of every hit.
function EnemyService.onHit(listener: (position: Vector3, element: Types.Element, credit: Types.Credit?) -> ())
	hitListener = listener
end

-- Sets the one listener told how much toughness (shield, armor, HP) each bit of damage took off an enemy, and
-- whom it counts for (its `credit`, if any). The test range's readout.
function EnemyService.onDamage(listener: (instance: Folder, dealt: number, credit: Types.Credit?) -> ())
	damageListener = listener
end

-- Sets the one listener told the kind of each enemy defeated (by damage or a Tumble Pit, not the Core) and how
-- many armor pieces it spawned with, and its Combo Multiplier.
-- Whether it carried an aura (`enchanted`) goes along too, and its `kind`.
export type DefeatListener = (
	reward: number,
	armored: number,
	multiplier: number,
	enchanted: boolean,
	elite: boolean,
	bounty: number,
	kind: Types.EnemyKind
) -> ()

function EnemyService.onDefeated(listener: DefeatListener)
	defeatListener = listener
end

-- Sets who an enemy dying at a point counts as helped by besides those that hit it (reach assists).
function EnemyService.setReachHelpers(helpers: (position: Vector3) -> { Types.Credit })
	reachHelpers = helpers
end

-- Sets the one listener told the kind of each enemy that spawns (bosses, crews and summons too).
function EnemyService.onSpawned(listener: (kind: Types.EnemyKind) -> ())
	spawnListener = listener
end

-- Sets the one listener told each status that lands with a stats credit, and whom it counts for.
function EnemyService.onStatus(listener: (credit: Types.Credit, status: Types.StatusId) -> ())
	statusListener = listener
end

-- True while a knock still has the enemy flying or skidding.
local function knocked(enemy: Enemy, time: number): boolean
	local plan = enemy.plan
	return plan ~= nil and not plan.pitted and time < plan.returnAt
end

-- True while a knock has the enemy flying or skidding.
function EnemyService.isKnocked(instance: Folder): boolean
	local enemy = enemies[instance]
	return enemy ~= nil and knocked(enemy, now())
end

-- Hook Crossbow's pull slam (WeaponStats.pullSlam): right after a knock, if its flight or skid touches a wall or
-- another grounded enemy (EnemyRules.contactAt), the enemy takes a slam then: Staggered and `damage`, credited to
-- whoever knocked it. A wall slam the plan already has keeps the earlier time and the bigger damage.
function EnemyService.pullSlam(instance: Folder, damage: number)
	local enemy = enemies[instance]
	local plan = if enemy then enemy.plan else nil
	if not enemy or not plan or plan.pitted then
		return
	end
	local function flat(vector: Vector3): Vector3
		return Vector3.new(vector.X, 0, vector.Z)
	end
	local time = now()
	local reach = flat(plan.returnPath[1] - plan.knock.origin).Magnitude + enemy.stats.size
	local others = {}
	for other, state in enemies do
		if other ~= instance and not state.airborne and not (state.plan and state.plan.pitted) then
			local position = locate(state, time)
			if flat(position - plan.knock.origin).Magnitude <= reach + state.stats.size then
				table.insert(others, { position = position, radius = state.stats.size / 2 })
			end
		end
	end
	local at = EnemyRules.contactAt(plan, others)
	if not at then
		return
	end
	enemy.slamAt = if enemy.slamAt then math.min(enemy.slamAt, at) else at
	enemy.slamDamage = math.max(enemy.slamDamage, damage)
end

-- True while a knock plan moves the enemy: flying, skidding, walking back to its path or falling into a pit.
function EnemyService.isOffPath(instance: Folder): boolean
	local enemy = enemies[instance]
	return enemy ~= nil and enemy.plan ~= nil
end

-- Records a hit from `defense` and returns the enemy's Juggle count (EnemyRules.juggleCount). From 2 up it tells
-- clients (Juggle/JuggleAt), pays the step's bonus coins to the `onJuggle` listener and counts it for `credit`.
function EnemyService.juggle(instance: Folder, defense: Instance, credit: Types.Credit?): number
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
		if credit then
			StatsService.count(credit, "juggles")
		end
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

-- Adds one stack of `status` to an enemy, as from a surface it stands on, for `credit`; `length` scales its
-- duration (StatusRules.apply).
function EnemyService.applyStatus(instance: Folder, status: Types.StatusId, credit: Types.Credit?, length: number?)
	local enemy = enemies[instance]
	if not enemy then
		return
	end
	local time = now()
	addStatus(enemy, status, 1, time, nil, credit, length)
	refresh(instance, enemy, time)
end

-- True when an enemy has `status` right now.
function EnemyService.hasStatus(instance: Folder, status: Types.StatusId): boolean
	local enemy = enemies[instance]
	local entry = enemy and enemy.statuses[status]
	return entry ~= nil and now() < entry.expires
end

-- Puts a Bounty of `coins` on an enemy (elites pay Config.SUPPORT.bountyElite times that). False when it already has one.
function EnemyService.bounty(instance: Folder, coins: number): boolean
	local enemy = enemies[instance]
	if not enemy or enemy.bounty > 0 then
		return false
	end
	enemy.bounty = if enemy.trait ~= nil then coins * Config.SUPPORT.bountyElite else coins
	instance:SetAttribute(ATTR.Bounty, true)
	return true
end

-- Marks an enemy for `seconds` (from now, or longer if it already was).
function EnemyService.mark(instance: Folder, seconds: number)
	local enemy = enemies[instance]
	if not enemy then
		return
	end
	enemy.markedUntil = math.max(enemy.markedUntil, now() + seconds)
	instance:SetAttribute(ATTR.Marked, true)
end

-- Marks an enemy for `seconds` and readies `bonus` for the next defense hit on it in that time (Killbox Mark).
function EnemyService.primeKillbox(instance: Folder, seconds: number, bonus: number)
	local enemy = enemies[instance]
	if not enemy then
		return
	end
	EnemyService.mark(instance, seconds)
	enemy.killboxUntil = now() + seconds
	enemy.killboxBonus = bonus
end

-- The damage multiplier a defense hit on an enemy gets from its Killbox Mark (1 = none), using it up.
function EnemyService.takeKillbox(instance: Folder): number
	local enemy = enemies[instance]
	if not enemy or now() >= enemy.killboxUntil then
		return 1
	end
	enemy.killboxUntil = 0
	return enemy.killboxBonus
end

-- Ends expired statuses, Marks, haste and Ward shields, deals damage over time and heals Regenerating Elites left
-- alone long enough (up to their cap). Runs every Config.STATUS_TICK.
local function tickStatuses(time: number)
	for instance, enemy in enemies do
		if enemy.trait == "Regenerating" then
			local cap = enemy.stats.maxHp * enemy.regenCap
			local regen = time - enemy.hurtAt >= (REGENERATING.delay or 0) and enemy.hp < cap
			if regen then
				enemy.hp = math.min(cap, enemy.hp + enemy.stats.maxHp * (REGENERATING.heal or 0) * Config.STATUS_TICK)
				instance:SetAttribute(ATTR.Hp, enemy.hp)
			end
			if regen ~= enemy.regen then
				enemy.regen = regen
				instance:SetAttribute(ATTR.Regen, if regen then true else nil)
			end
		end
		if enemy.markedUntil > 0 and time >= enemy.markedUntil then
			enemy.markedUntil = 0
			instance:SetAttribute(ATTR.Marked, nil)
		end
		if enemy.shield > 0 and time >= enemy.shieldUntil then
			setShield(instance, enemy, 0)
		end
		if enemy.hasteUntil > 0 and time >= enemy.hasteUntil then
			enemy.hasteUntil = 0
			rewalk(instance, enemy, time)
		end
		if StatusRules.expire(enemy.statuses, time) then
			refresh(instance, enemy, time)
		end
		-- Each status's damage over time counts for whoever applied it.
		for status, entry in enemy.statuses do
			local stats = Config.STATUSES[status]
			local dot = stats.dot
			if
				dot
				and EnemyService.damage(
					instance,
					dot * entry.stacks * Config.STATUS_TICK,
					stats.dotElement or "Physical",
					nil,
					enemy.statusBy[status]
				)
			then
				break
			end
		end
	end
end

-- How long a Gloom debuff lasts unless the next aura tick renews it.
local GLOOM_HOLD = Config.AURA_TICK * 2

-- Lists the Enchanted enemies (not Hushed ones), gives every enemy its aura speed (and Rally's, from another
-- enemy) and ward, heals the ones in Mending and debuffs the players in Gloom. Runs every Config.AURA_TICK.
local function tickAuras(time: number)
	table.clear(carriers)
	local positions: { [Folder]: Vector3 } = {}
	local rallies: { [Folder]: Vector3 } = {}
	for instance, enemy in enemies do
		local position = locate(enemy, time)
		positions[instance] = position
		if enemy.aura and not StatusRules.hushed(enemy.statuses) then
			table.insert(carriers, { aura = enemy.aura, position = position })
		end
		if enemy.trait == "Rally" then
			rallies[instance] = position
		end
	end
	for instance, enemy in enemies do
		local position = positions[instance]
		enemy.ward = AuraRules.ward(carriers, position)
		local heal = AuraRules.healRate(AuraRules.heal(carriers, position), enemy.stats, enemy.healCap)
		if heal > 0 and enemy.hp < enemy.stats.maxHp then
			enemy.hp = math.min(enemy.stats.maxHp, enemy.hp + heal * Config.AURA_TICK)
			instance:SetAttribute(ATTR.Hp, enemy.hp)
		end
		local auraSpeed = AuraRules.speed(carriers, position)
		for rallier, at in rallies do
			local offset = position - at
			if
				rallier ~= instance
				and Vector3.new(offset.X, 0, offset.Z).Magnitude <= (RALLY.radius or 0) + enemy.stats.size / 2
			then
				auraSpeed *= RALLY.speed or 1
				break
			end
		end
		if auraSpeed ~= enemy.auraSpeed then
			enemy.auraSpeed = auraSpeed
			refresh(instance, enemy, time)
		end
	end
	if #carriers == 0 then
		return
	end
	for _, target in PlayerService.targets() do
		local speed, damage = AuraRules.gloom(carriers, target.position)
		if speed < 1 then
			BuffService.add(target.player, "Gloom:Speed", "Speed", speed, GLOOM_HOLD)
		end
		if damage < 1 then
			BuffService.add(target.player, "Gloom:Damage", "Damage", damage, GLOOM_HOLD)
		end
	end
end

-- Sets what enemies may go for besides players (SummonService). The list is shared and read only.
function EnemyService.setLures(list: () -> { Types.Lure })
	summonLures = list
end

-- Adds a Lure that stays for the run (SubCoreService), shared and changing like the summons'.
function EnemyService.addLure(lure: Types.Lure)
	table.insert(fixedLures, lure)
end

-- The cooldown multiplier the auras put on a defense at `position` (1 when none reach it).
function EnemyService.cooldownAt(position: Vector3): number
	return AuraRules.cooldown(carriers, position)
end

-- Sets where enemies that attack defenses (and Hex casters) find them (`list`), the standing walls that stop
-- walking enemies (`walls`), every standing blocking defense a smashing boss stops at (`blockers`), what an
-- attack of `damage` does to a defense (`hit`) and a boss's smash (`smash`), and what a Hex does (`daze`).
function EnemyService.setDefenses(
	list: () -> { Types.DefenseBody },
	walls: () -> { Types.DefenseBody },
	blockers: () -> { Types.DefenseBody },
	hit: (defense: Model, damage: number) -> (),
	smash: (defense: Model, damage: number) -> (),
	daze: (defense: Model) -> ()
)
	defenseList, wallList, blockerList = list, walls, blockers
	defenseHit, defenseSmash, defenseDaze = hit, smash, daze
end

-- Stops an enemy where it stands until server time `untilTime` (a boss winding up); 0 lets it walk again.
function EnemyService.hold(instance: Folder, untilTime: number)
	local enemy = enemies[instance]
	if enemy then
		enemy.holdUntil = untilTime
		rewalk(instance, enemy, now())
	end
end

-- Stands an enemy `distance` studs along its path for good (the test range's still dummies). A knock still moves
-- it; it stands where it rejoins.
-- `instance` never attacks, shoots or casts from now on (a standing practice dummy: user 2026-11-13, the Goblin
-- Archer dummy shot players).
function EnemyService.setHarmless(instance: Folder)
	local enemy = enemies[instance]
	if enemy then
		enemy.harmless = true
	end
end

-- Damage never takes `instance`'s HP under `floor` (nil: it can fall again).
function EnemyService.setHpFloor(instance: Folder, floor: number?)
	local enemy = enemies[instance]
	if enemy then
		enemy.hpFloor = floor
	end
end

function EnemyService.standAt(instance: Folder, distance: number)
	local enemy = enemies[instance]
	if enemy then
		enemy.holdUntil = math.huge
		walk(instance, enemy, math.clamp(distance, 0, enemy.path.length), now())
	end
end

-- Speeds up every enemy but `except` whose body is within `radius` studs of `position` to `multiplier` times its
-- speed for `seconds` (a faster haste it has keeps going). Returns how many it reached.
function EnemyService.haste(
	position: Vector3,
	radius: number,
	multiplier: number,
	seconds: number,
	except: Folder?
): number
	local time = now()
	local reached = 0
	for instance, enemy in enemies do
		local offset = locate(enemy, time) - position
		if instance ~= except and Vector3.new(offset.X, 0, offset.Z).Magnitude <= radius + enemy.stats.size / 2 then
			reached += 1
			if time >= enemy.hasteUntil or multiplier >= enemy.haste then
				enemy.haste = multiplier
			end
			enemy.hasteUntil = math.max(enemy.hasteUntil, time + seconds)
			rewalk(instance, enemy, time)
		end
	end
	return reached
end

-- Runs an enemy at `multiplier` times its speed for `seconds` (Boar Charge).
function EnemyService.dash(instance: Folder, multiplier: number, seconds: number)
	local enemy = enemies[instance]
	if enemy then
		enemy.dash = multiplier
		enemy.dashUntil = now() + seconds
		rewalk(instance, enemy, now())
	end
end

-- Points along the lane an enemy walks, every `step` studs from where it is (where it rejoins, if knocked) to
-- `length` studs on (less at the Core); empty once it is gone.
function EnemyService.pathAhead(instance: Folder, length: number, step: number): { Vector3 }
	local enemy = enemies[instance]
	if not enemy then
		return {}
	end
	local _, distance = locate(enemy, now())
	local finish = math.min(distance + length, enemy.path.length)
	local points = {}
	local along = distance
	while along < finish do
		table.insert(points, (EnemyRules.sample(enemy.path, along)))
		along += step
	end
	table.insert(points, (EnemyRules.sample(enemy.path, finish)))
	return points
end

-- Where an enemy will be `seconds` from now if its walk (or knock) carries on as it is; nil once it is gone.
function EnemyService.predict(instance: Folder, seconds: number): Vector3?
	local enemy = enemies[instance]
	if not enemy then
		return nil
	end
	return (locate(enemy, now() + seconds))
end

-- Sets the one listener told of each boss defeated by damage: its instance and kind, the spawn its route came
-- from (nil once that route is gone) and where it fell.
function EnemyService.onBossDown(
	listener: (instance: Folder, kind: Types.EnemyKind, spawn: number?, position: Vector3) -> ()
)
	bossDownListener = listener
end

-- True while an enemy is stunned (StatusRules.stunned).
function EnemyService.isStunned(instance: Folder): boolean
	local enemy = enemies[instance]
	return enemy ~= nil and StatusRules.stunned(enemy.statuses)
end

-- What is holding an enemy back right now: held in place (a stun or root), knocked (flying or skidding), or
-- slowed (by statuses, not auras or haste). The test range's readout.
function EnemyService.crowdControl(instance: Folder): (boolean, boolean, boolean)
	local enemy = enemies[instance]
	if not enemy then
		return false, false, false
	end
	local speed = StatusRules.speed(enemy.statuses)
	return speed == 0, knocked(enemy, now()), speed > 0 and speed < 1
end

-- An enemy's HP and max HP (0, 0 once it is gone).
function EnemyService.hpOf(instance: Folder): (number, number)
	local enemy = enemies[instance]
	if not enemy then
		return 0, 0
	end
	return enemy.hp, enemy.stats.maxHp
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
		local position, distance = locate(enemy, time)
		table.insert(result, {
			instance = instance,
			position = position,
			radius = enemy.stats.size / 2,
			left = EnemyRules.leftToEnd(enemy.route, enemy.path, distance),
			hp = enemy.hp,
			maxHp = enemy.stats.maxHp,
			marked = time < enemy.markedUntil,
			tags = enemy.tags,
			flying = enemy.airborne,
			boss = enemy.stats.boss ~= nil,
		})
	end
	return result
end

-- Every enemy's body this frame, shared by every caller until the frame ends or an enemy comes or goes. Read
-- only: copy a body before changing it.
function EnemyService.snapshot(): { EnemyBody }
	local bodies = frameBodies or EnemyService.bodies(now())
	frameBodies = bodies
	return bodies
end

-- True when an enemy may attack at `time`: walking, not held, its cooldown up and not stunned.
local function mayAttack(enemy: Enemy, time: number): boolean
	return not enemy.plan
		and not enemy.airborne
		and time >= enemy.nextAttackAt
		and time >= enemy.holdUntil
		and not StatusRules.stunned(enemy.statuses)
end

-- How far up or down a Lure can be and still count as on the same level.
local LURE_HEIGHT = 8
-- How far past its attack reach (studs) a held enemy lets its Lure get before it walks on.
local LURE_SLACK = 2

-- How far a body of `radius` at `position` is from a Lure, over the floor (huge when on another level): to its
-- `box`'s sides when it has one.
local function lureGap(lure: Types.Lure, position: Vector3, radius: number): number
	local offset = lure.position - position
	if math.abs(offset.Y) > LURE_HEIGHT then
		return math.huge
	end
	local box = lure.box
	if box then
		local x = math.max(0, math.abs(offset.X) - box.X)
		local z = math.max(0, math.abs(offset.Z) - box.Z)
		return math.sqrt(x * x + z * z) - radius
	end
	return Vector3.new(offset.X, 0, offset.Z).Magnitude - radius - lure.radius
end

-- The point of a Lure an enemy at `position` faces while it stands at it: the nearest on its `box`, else its middle.
local function lureFace(lure: Types.Lure, position: Vector3): Vector3
	local box = lure.box
	if not box then
		return lure.position
	end
	local center = lure.position
	return Vector3.new(
		math.clamp(position.X, center.X - box.X, center.X + box.X),
		center.Y,
		math.clamp(position.Z, center.Z - box.Z, center.Z + box.Z)
	)
end

-- A melee enemy on foot stops for the first Lure that stops enemies once one is in its reach, and walks on when
-- that goes. A boss stands only Config.SUMMON.bossHold seconds, then ignores Lures for a while.
local function checkLure(instance: Folder, enemy: Enemy, time: number)
	local stats = enemy.stats
	local held = enemy.lure
	if held then
		local bossDone = stats.boss and time >= enemy.lureUntil
		-- A Lure that walked off (a gnome going home) or that it was knocked away from no longer holds it.
		local gone = lureGap(held, locate(enemy, time), stats.size / 2)
			> stats.attackReach + (held.reach or 0) + LURE_SLACK
		if held.dead or bossDone or gone then
			enemy.lure = nil
			instance:SetAttribute(ATTR.FaceAt, nil)
			if bossDone then
				enemy.lureReadyAt = time + Config.SUMMON.bossGap
			end
			refresh(instance, enemy, time)
		end
		return
	end
	if
		enemy.blocker
		or enemy.airborne
		or stats.bow
		or enemy.spell
		or stats.attackDamage <= 0
		or time < enemy.lureReadyAt
	then
		return
	end
	local position = locate(enemy, time)
	for _, lure in lureList() do
		if
			not lure.dead
			and lure.stops
			and lureGap(lure, position, stats.size / 2) <= stats.attackReach + (lure.reach or 0)
		then
			enemy.lure = lure
			enemy.lureUntil = time + Config.SUMMON.bossHold
			if lure.box then
				instance:SetAttribute(ATTR.FaceAt, lureFace(lure, position))
			end
			refresh(instance, enemy, time)
			return
		end
	end
end

-- A walking enemy that may attack hits the wall stopping it, else the nearest living player in reach (or defense,
-- if it attacks defenses).
local function attack(
	instance: Folder,
	enemy: Enemy,
	time: number,
	targets: { PlayerService.Target },
	defenses: { Types.DefenseBody }
)
	if enemy.harmless then
		return
	end
	local stats = enemy.stats
	local damage = stats.attackDamage * StatusRules.damageDealt(enemy.statuses) * hitScale
	if enemy.blocker then
		enemy.nextAttackAt = time + stats.attackCooldown
		instance:SetAttribute(ATTR.AttackAt, time)
		if stats.wallDamage then
			defenseSmash(enemy.blocker, stats.wallDamage)
		else
			defenseHit(enemy.blocker, damage)
			drain(instance, damage)
		end
		return
	end
	local lure = enemy.lure
	if lure then
		enemy.nextAttackAt = time + stats.attackCooldown
		instance:SetAttribute(ATTR.AttackAt, time)
		lure.hit(damage)
		drain(instance, damage)
		return
	end
	local position = locate(enemy, time)
	local radius = stats.size / 2
	local nearest: Player?, nearestDefense: Model?, nearestGap = nil, nil, math.huge
	local nearestLure: Types.Lure? = nil
	for _, target in targets do
		local offset = target.position - position
		local gap = Vector3.new(offset.X, 0, offset.Z).Magnitude - radius
		if gap <= stats.attackReach and offset.Y <= stats.size + ATTACK_HEIGHT and gap < nearestGap then
			nearest, nearestGap = target.player, gap
		end
	end
	local aura = if StatusRules.hushed(enemy.statuses) then nil else enemy.aura
	if AuraRules.attacksDefenses(stats, aura) then
		for _, defense in defenses do
			local distance, height = DefenseRules.bodyGap(defense.cframe, defense.size, position, stats.size)
			local gap = distance - radius
			if
				gap <= stats.attackReach
				and height <= stats.size + ATTACK_HEIGHT
				and gap < nearestGap
				and not (stats.sparesFloorTraps and defense.floorTrap)
			then
				nearest, nearestDefense, nearestGap = nil, defense.instance, gap
			end
		end
	end
	for _, other in lureList() do
		local gap = lureGap(other, position, radius)
		if not other.dead and not other.stops and gap <= stats.attackReach and gap < nearestGap then
			nearest, nearestDefense, nearestLure, nearestGap = nil, nil, other, gap
		end
	end
	if nearest or nearestDefense or nearestLure then
		enemy.nextAttackAt = time + stats.attackCooldown
		instance:SetAttribute(ATTR.AttackAt, time)
		if nearest then
			PlayerService.damage(nearest, damage)
		elseif nearestDefense then
			defenseHit(nearestDefense, damage)
		elseif nearestLure then
			nearestLure.hit(damage)
		end
		drain(instance, damage)
	end
end

-- Ends a Ranged enemy's draw without a shot; it walks on.
local function cancelDraw(instance: Folder, enemy: Enemy, time: number)
	if enemy.drawing then
		enemy.drawing = nil
		instance:SetAttribute(ATTR.DrawAt, nil)
		refresh(instance, enemy, time)
	end
end

-- Spellbreaker: cuts short the bow draw or cast `instance` is in (as a knock would), with a pop for clients.
-- True when there was one to cut.
-- A melee hit: puts off its next attack by Config.MELEE_HIT_DELAY (less its `ccResist`), once per attack.
function EnemyService.delayAttack(instance: Folder)
	local enemy = enemies[instance]
	if not enemy or enemy.delayedAttackAt == enemy.nextAttackAt then
		return
	end
	local delay = Config.MELEE_HIT_DELAY * (1 - (enemy.stats.ccResist or 0))
	enemy.nextAttackAt = math.max(enemy.nextAttackAt, now()) + delay
	enemy.delayedAttackAt = enemy.nextAttackAt
end

function EnemyService.interrupt(instance: Folder): boolean
	local enemy = enemies[instance]
	local drawing = enemy and enemy.drawing
	if not drawing or drawing.cut then
		return false
	end
	drawing.cut = true
	instance:SetAttribute(ATTR.InterruptAt, now())
	return true
end

-- True when nothing solid stands between `from` and `to`.
local function inSight(from: Vector3, to: Vector3): boolean
	return workspace:Raycast(from, to - from, sightParams) == nil
end

-- Where the line from `from` to `to` first meets the arena (not defenses), with that surface's normal.
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Include
wallParams.RespectCanCollide = true
function EnemyService.castWall(from: Vector3, to: Vector3): (Vector3?, Vector3?)
	local result = workspace:Raycast(from, to - from, wallParams)
	if result then
		return result.Position, result.Normal
	end
	return nil, nil
end

-- True when nothing of the arena or the defenses is between two points.
function EnemyService.inSight(from: Vector3, to: Vector3): boolean
	return inSight(from, to)
end

-- A Ranged enemy's turn: while drawing it keeps aiming at its target and looses the arrow once the draw is done
-- (or gives up if it was knocked, stunned or interrupted, or the target is gone); else, with its cooldown up, it
-- starts drawing on the nearest living player in range and in sight.
local function shoot(
	instance: Folder,
	enemy: Enemy,
	bow: Types.EnemyBow,
	time: number,
	targets: { PlayerService.Target }
)
	if enemy.harmless then
		return
	end
	local drawing = enemy.drawing
	local from = EnemyRules.bowPoint((locate(enemy, time)), enemy.stats.size)
	if drawing then
		local player = drawing.target
		local lure = drawing.lure
		local target = if lure
			then (if lure.dead then nil else lure.position)
			elseif player and player:IsA("Player") then PlayerService.position(player)
			else nil
		if drawing.cut or enemy.plan or StatusRules.stunned(enemy.statuses) or not target then
			cancelDraw(instance, enemy, time)
			return
		end
		instance:SetAttribute(ATTR.AimAt, target)
		if time < drawing.at + bow.draw then
			return
		end
		local offset = target - from
		if offset.Magnitude > 1e-3 and lure then
			local damage = bow.damage * StatusRules.damageDealt(enemy.statuses) * hitScale
			MatchClock.delay(offset.Magnitude / bow.arrowSpeed, function()
				if not lure.dead then
					lure.hit(damage)
				end
			end)
			instance:SetAttribute(ATTR.ShotFrom, from)
			instance:SetAttribute(ATTR.ShotDirection, offset.Unit)
			instance:SetAttribute(ATTR.ShotAt, time)
		elseif offset.Magnitude > 1e-3 then
			table.insert(arrows, {
				from = from,
				direction = offset.Unit,
				speed = bow.arrowSpeed,
				at = time,
				reach = bow.reach,
				damage = bow.damage * StatusRules.damageDealt(enemy.statuses) * hitScale,
				radius = bow.arrowRadius,
				source = instance,
			})
			instance:SetAttribute(ATTR.ShotFrom, from)
			instance:SetAttribute(ATTR.ShotDirection, offset.Unit)
			instance:SetAttribute(ATTR.ShotAt, time)
		end
		enemy.drawing = nil
		refresh(instance, enemy, time)
		return
	end
	if enemy.plan or time < enemy.nextAttackAt or StatusRules.stunned(enemy.statuses) then
		return
	end
	-- A Decoy in range and in sight comes first; sight stops short of its own body.
	local decoy: Types.Lure?, decoyGap = nil, bow.range
	for _, lure in lureList() do
		local offset = lure.position - from
		local gap = offset.Magnitude
		if
			lure.decoy
			and not lure.dead
			and gap <= decoyGap
			and gap > lure.radius + 1
			and inSight(from, lure.position - offset.Unit * (lure.radius + 1))
		then
			decoy, decoyGap = lure, gap
		end
	end
	if decoy then
		enemy.drawing = { at = time, lure = decoy }
		enemy.nextAttackAt = time + bow.draw + bow.cooldown
		instance:SetAttribute(ATTR.DrawAt, time)
		instance:SetAttribute(ATTR.AimAt, decoy.position)
		refresh(instance, enemy, time)
		return
	end
	local nearest: PlayerService.Target?, nearestGap = nil, bow.range
	for _, target in targets do
		local gap = (target.position - from).Magnitude
		if gap <= nearestGap and inSight(from, target.position) then
			nearest, nearestGap = target, gap
		end
	end
	if not nearest then
		return
	end
	enemy.drawing = { at = time, target = nearest.player :: Instance }
	enemy.nextAttackAt = time + bow.draw + bow.cooldown
	instance:SetAttribute(ATTR.DrawAt, time)
	instance:SetAttribute(ATTR.AimAt, nearest.position)
	refresh(instance, enemy, time)
end

-- Gives every enemy within a Ward's radius of `position` (the caster too) a shield of the Ward's share of its
-- max HP for the Ward's time, keeping a bigger one it already has.
local function ward(spell: Types.SpellStats, position: Vector3, time: number)
	local radius, share = spell.radius or 0, spell.shield or 0
	for instance, enemy in enemies do
		local offset = locate(enemy, time) - position
		if Vector3.new(offset.X, 0, offset.Z).Magnitude <= radius + enemy.stats.size / 2 then
			local amount = enemy.stats.maxHp * share
			setShield(instance, enemy, math.max(enemy.shield, amount))
			instance:SetAttribute(ATTR.ShieldMax, math.max(enemy.shield, amount))
			enemy.shieldUntil = time + (spell.shieldTime or 0)
			instance:SetAttribute(ATTR.ShieldUntil, enemy.shieldUntil)
		end
	end
end

-- A Caster's turn, like a Ranged enemy's: while casting it keeps aiming and releases the spell once the cast is
-- done (or gives up if knocked, stunned, interrupted, Hushed or its target is gone); else, with its cooldown up,
-- it starts casting when its school has a target (SpellStats). Releasing sets ShotAt, and ShotFrom/ShotDirection
-- for the bolts (Hex, Curse).
local function cast(
	instance: Folder,
	enemy: Enemy,
	school: Types.SpellId,
	time: number,
	targets: { PlayerService.Target },
	defenses: { Types.DefenseBody }
)
	if enemy.harmless then
		return
	end
	local spell = Config.SPELLS[school]
	local drawing = enemy.drawing
	local position = locate(enemy, time)
	local from = EnemyRules.bowPoint(position, enemy.stats.size)
	local hushed = StatusRules.hushed(enemy.statuses)
	if drawing then
		local target = drawing.target
		local goal: Vector3? = position
		if target and target:IsA("Player") then
			goal = PlayerService.position(target)
		elseif target and target:IsA("Model") then
			goal = if target.Parent then target:GetPivot().Position else nil
		end
		if drawing.cut or enemy.plan or StatusRules.stunned(enemy.statuses) or hushed or not goal then
			cancelDraw(instance, enemy, time)
			return
		end
		if target then
			instance:SetAttribute(ATTR.AimAt, goal)
		end
		if time < drawing.at + spell.cast then
			return
		end
		enemy.drawing = nil
		local offset = goal - from
		if school == "Ward" or offset.Magnitude < 1e-3 then
			instance:SetAttribute(ATTR.ShotFrom, nil)
			instance:SetAttribute(ATTR.ShotDirection, nil)
			if school == "Ward" then
				ward(spell, position, time)
			end
		else
			instance:SetAttribute(ATTR.ShotFrom, from)
			instance:SetAttribute(ATTR.ShotDirection, offset.Unit)
			if school == "Curse" then
				table.insert(arrows, {
					from = from,
					direction = offset.Unit,
					speed = spell.boltSpeed or 1,
					at = time,
					reach = spell.reach or 0,
					damage = (spell.damage or 0) * StatusRules.damageDealt(enemy.statuses) * hitScale,
					radius = spell.boltRadius or 0,
					curse = spell,
					source = instance,
				})
			elseif target and target:IsA("Model") then
				local defense = target
				MatchClock.delay(offset.Magnitude / (spell.boltSpeed or 1), function()
					if defense.Parent then
						defenseDaze(defense)
					end
				end)
			end
		end
		instance:SetAttribute(ATTR.ShotAt, time)
		refresh(instance, enemy, time)
		return
	end
	if enemy.plan or time < enemy.nextAttackAt or StatusRules.stunned(enemy.statuses) or hushed then
		return
	end
	local chosen: Instance?, aim: Vector3? = nil, nil
	if school == "Curse" then
		local nearestGap = spell.range
		for _, target in targets do
			local gap = (target.position - from).Magnitude
			if gap <= nearestGap and inSight(from, target.position) then
				chosen, aim, nearestGap = target.player, target.position, gap
			end
		end
	elseif school == "Hex" then
		local nearestGap = spell.range
		for _, defense in defenses do
			local dazedUntil = defense.instance:GetAttribute(BuildRules.ATTR.DazedUntil)
			local gap = (defense.cframe.Position - from).Magnitude
			if gap <= nearestGap and not (typeof(dazedUntil) == "number" and dazedUntil > time) then
				chosen, aim, nearestGap = defense.instance, defense.cframe.Position, gap
			end
		end
	else
		-- A Ward waits for another enemy without a shield to be close.
		local radius = spell.radius or 0
		for other, ally in enemies do
			local offset = locate(ally, time) - position
			if
				other ~= instance
				and ally.shield <= 0
				and Vector3.new(offset.X, 0, offset.Z).Magnitude <= radius + ally.stats.size / 2
			then
				aim = position
				break
			end
		end
	end
	if not aim then
		return
	end
	enemy.drawing = { at = time, target = chosen }
	enemy.nextAttackAt = time + spell.cast + spell.cooldown
	instance:SetAttribute(ATTR.DrawAt, time)
	instance:SetAttribute(ATTR.AimAt, if chosen then aim else nil)
	refresh(instance, enemy, time)
end

-- Moves every arrow on from where it was at `previous` to where it is at `time`: one that passes within its
-- radius of a living player hits the first of them and is gone, as is one that meets a wall or flies its reach.
local function stepArrows(time: number, previous: number)
	if #arrows == 0 then
		return
	end
	local targets = PlayerService.targets()
	for i = #arrows, 1, -1 do
		local arrow = arrows[i]
		local before = math.max(0, (previous - arrow.at) * arrow.speed)
		local after = math.min(arrow.reach, (time - arrow.at) * arrow.speed)
		local a = arrow.from + arrow.direction * before
		local b = arrow.from + arrow.direction * after
		local wall = workspace:Raycast(a, b - a, sightParams)
		if wall then
			b = wall.Position
		end
		local hit: Player?, hitAlong = nil, math.huge
		for _, target in targets do
			local along = (target.position - a):Dot(arrow.direction)
			if along < hitAlong and EnemyRules.segmentGap(a, b, target.position) <= arrow.radius then
				hit, hitAlong = target.player, along
			end
		end
		if hit then
			PlayerService.damage(hit, arrow.damage)
			drain(arrow.source, arrow.damage)
			local curse = arrow.curse
			if curse then
				BuffService.add(hit, "Curse:Speed", "Speed", curse.slow or 1, curse.curseTime)
				BuffService.add(hit, "Curse:Damage", "Damage", curse.weaken or 1, curse.curseTime)
			end
		end
		if hit or wall or after >= arrow.reach then
			table.remove(arrows, i)
		end
	end
end

-- The cells of the standing blocking defenses and checkpoint gates, for knocks to bounce off (BuildRules.blockedCells): built on the
-- frame's first knock and kept for the rest of it (a slam can knock dozens).
local frameBlocked: { [number]: true }? = nil
local function blockedCells(): { [number]: true }
	if frameBlocked then
		return frameBlocked
	end
	local defenses = workspace:FindFirstChild(BuildRules.DEFENSES_FOLDER)
	local list = {}
	local children: { Instance } = if defenses then defenses:GetChildren() else {}
	for _, defense in children do
		table.insert(list, defense:GetAttributes())
	end
	local gates = {}
	for _, gate in CollectionService:GetTagged("CheckpointGate") do
		table.insert(gates, gate:GetAttributes())
	end
	local blocked = BuildRules.blockedCells(list, gates)
	frameBlocked = blocked
	return blocked
end

-- Starts `knock` on an enemy: its plan (EnemyRules.plan), wall slam and the attributes clients plan it from.
local function launch(instance: Folder, enemy: Enemy, knock: Types.Knock)
	field.blocked = blockedCells()
	local plan = EnemyRules.plan(field, enemy.path, knock, enemy.stats.size / 2)
	enemy.plan = plan
	local slamAt, impact = EnemyRules.slam(plan)
	enemy.slamAt, enemy.slamDamage = slamAt, EnemyRules.slamDamage(impact)
	enemy.landing = nil
	instance:SetAttribute(ATTR.KnockSpeed, knock.speed)
	instance:SetAttribute(ATTR.KnockOrigin, knock.origin)
	instance:SetAttribute(ATTR.KnockVelocity, knock.velocity)
	instance:SetAttribute(ATTR.KnockRejoinMax, knock.rejoinMax)
	instance:SetAttribute(ATTR.KnockAt, knock.at)
end

-- Moves an enemy onto route `route` (an index into field.routes), keeping its lane.
local function reroute(instance: Folder, enemy: Enemy, route: number)
	enemy.route = field.routes[route]
	local lane = instance:GetAttribute(ATTR.Lane)
	enemy.path = EnemyRules.lanePath(enemy.route, if typeof(lane) == "number" then lane else 0)
	enemy.breaks = routeBreaks[route] or {}
	enemy.blocker = nil
	instance:SetAttribute(ATTR.Route, route)
end

-- Grounds an airborne flyer: it moves onto the nearest ground route of its spawn and drops from where it flies,
-- rejoining that route where it lands.
drop = function(instance: Folder, enemy: Enemy, time: number)
	local origin = locate(enemy, time)
	local r = instance:GetAttribute(ATTR.Route)
	local route, distance = spotNear(if typeof(r) == "number" then spawnOf(r) else nil, origin)
	enemy.airborne, enemy.liftFrom, enemy.liftAt = false, nil, nil
	enemy.groundedAt = time
	instance:SetAttribute(ATTR.Airborne, nil)
	instance:SetAttribute(ATTR.LiftAt, nil)
	instance:SetAttribute(ATTR.LiftFrom, nil)
	if route then
		reroute(instance, enemy, route)
	else
		distance = EnemyRules.closestDistance(enemy.path, origin, math.huge)
	end
	local speed = enemy.stats.speed * enemy.auraSpeed
	launch(
		instance,
		enemy,
		{ origin = origin, velocity = Vector3.zero, at = time, rejoinMax = distance, speed = speed }
	)
end

-- A grounded flyer takes off from where it walks onto the nearest air lane of its spawn (EnemyRules.lift).
local function takeOff(instance: Folder, enemy: Enemy, time: number)
	local position = locate(enemy, time)
	local r = instance:GetAttribute(ATTR.Route)
	local route, distance = spotNear(if typeof(r) == "number" then spawnOf(r) else nil, position, false, nil, true)
	if not route or not airRoutes[route] then
		enemy.groundedAt = time
		return
	end
	reroute(instance, enemy, route)
	-- In the air nothing holds it (a Lure it stood at would keep its speed at 0).
	enemy.lure = nil
	instance:SetAttribute(ATTR.FaceAt, nil)
	enemy.airborne, enemy.liftFrom, enemy.liftAt = true, position, time
	instance:SetAttribute(ATTR.LiftFrom, position)
	instance:SetAttribute(ATTR.LiftAt, time)
	instance:SetAttribute(ATTR.Airborne, true)
	walk(instance, enemy, distance, time)
end

-- Holds an enemy still, not attacking, for `seconds` (Iron Claw's grip), shorter as it builds resistance to being
-- held in place (the Rooted crowd control, and its ccResist); never cuts a longer hold short. Ends a Ranged enemy's
-- draw. Returns the seconds it holds for (0: shrugged off, gone or falling into a pit).
function EnemyService.grip(instance: Folder, seconds: number): number
	local enemy = enemies[instance]
	if not enemy or (enemy.plan and enemy.plan.pitted) then
		return 0
	end
	local time = now()
	local held = seconds * StatusRules.resist(enemy.cc, "Rooted", time, enemy.stats.ccResist)
	if held <= 0 then
		return 0
	end
	cancelDraw(instance, enemy, time)
	enemy.holdUntil = math.max(enemy.holdUntil, time + held)
	rewalk(instance, enemy, time)
	return held
end

-- Launches an enemy from where it is with `velocity` (studs per second), scaled by its weight and size's knockback
-- and its armor (ArmorRules.knockResist), never below Config.KNOCK_MIN_SHARE of it, and by its resistance to
-- knocks (the sideways part Knockback, the upward part Launch; StatusRules.resist, weaker still for an Elite and
-- Bouncer). A boss is Staggered in place instead, unless `thrown` (its own scripted throw, as a dismount).
-- It flies, skids, then walks back to the path, never further along than it was. Returns false if the
-- enemy is gone or already falling into a pit. Counts for `credit`, which its slam and pit fall go to (a knock
-- without one, as a boss throwing its own, takes that away). A `pull` (Lodestone Rune, Magnet Core) drags toward a
-- spot: light enemies go no further than it aims, and one dragged along its path walks on from where it stops. A
-- `dragged` pull (Iron Claw) ignores the enemy's weight and size, so it reaches the spot unless armor or resistance
-- holds it back. `extra` (trap threads): its wall slam deals `slam` times as much, and `landed` is called with
-- where it is once its flight touches down (not when it falls into a pit).
function EnemyService.knock(
	instance: Folder,
	velocity: Vector3,
	credit: Types.Credit?,
	pull: boolean?,
	thrown: boolean?,
	dragged: boolean?,
	extra: KnockExtra?
): boolean
	local enemy = enemies[instance]
	if not enemy or (enemy.plan and enemy.plan.pitted) or velocity.Magnitude ~= velocity.Magnitude then
		return false
	end
	enemy.knockedBy = credit
	if credit then
		helped(enemy, credit)
		StatsService.count(credit, "knocks")
	end
	local time = now()
	cancelDraw(instance, enemy, time)
	if enemy.airborne then
		drop(instance, enemy, time)
	end
	if enemy.stats.vehicle then
		addStatus(enemy, "Slowed", 1, time, true)
		refresh(instance, enemy, time)
		return true
	end
	if enemy.stats.boss and not thrown then
		addStatus(enemy, "Staggered", 1, time, true)
		refresh(instance, enemy, time)
		return true
	end
	if knockBend then
		velocity = knockBend((locate(enemy, time)), velocity, credit)
	end
	local sideways = Vector3.new(velocity.X, 0, velocity.Z)
	if sideways.Magnitude > 0 then
		sideways *= StatusRules.resist(enemy.cc, "Knockback", time, enemy.stats.ccResist)
	end
	local up = if velocity.Y > 0
		then velocity.Y * StatusRules.resist(enemy.cc, "Launch", time, enemy.stats.ccResist)
		else velocity.Y
	local weight = if dragged then 1 else enemy.stats.knockback
	local scaled = (sideways + Vector3.new(0, up, 0))
		* math.max(weight * (1 - ArmorRules.knockResist(enemy.armor)), Config.KNOCK_MIN_SHARE)
		* StatusRules.knockback(enemy.statuses)
	if enemy.trait == "Bouncer" then
		scaled *= REBOUND.knock or 1
		enemy.charge = true
	end
	local cap = if pull then math.min(velocity.Magnitude, Config.KNOCK_MAX_SPEED) else Config.KNOCK_MAX_SPEED
	if scaled.Magnitude > cap then
		scaled = scaled.Unit * cap
	end
	local origin, rejoinMax = locate(enemy, time)
	if pull then
		-- It may rejoin as far along as it slides (no lift, so it skids from where it stands).
		local skid = scaled.Magnitude * Config.KNOCK_SLIDE_KEEP
		rejoinMax += skid * skid / (2 * Config.KNOCK_FRICTION) + PULL_REJOIN_SLACK
	end
	enemy.blocker = nil
	enemy.lure = nil
	instance:SetAttribute(ATTR.FaceAt, nil)
	-- A stunned or stopped enemy (speed 0) still walks back, at its unstunned speed, rather than snapping to the path.
	local speed = if enemy.speed > 0 then enemy.speed else enemy.stats.speed * enemy.auraSpeed
	launch(instance, enemy, { origin = origin, velocity = scaled, at = time, rejoinMax = rejoinMax, speed = speed })
	local plan = enemy.plan
	if extra and plan then
		enemy.slamDamage *= extra.slam or 1
		local landed = extra.landed
		if landed and not plan.pitted then
			enemy.landing = { at = plan.landAt, call = landed }
		end
	end
	if knockListener then
		knockListener(instance, enemy.kind, credit)
	end
	if pitListener and enemy.plan and enemy.plan.pitted then
		pitListener(instance, credit)
	end
	return true
end

-- Sets the one listener told each enemy a knock sends into a Tumble Pit, as it starts to fall (nil: none).
function EnemyService.onPitted(listener: ((instance: Folder, credit: Types.Credit?) -> ())?)
	pitListener = listener
end

-- Sets the one listener told each knock that moves an enemy (nil: none).
function EnemyService.onKnocked(listener: ((instance: Folder, kind: Types.EnemyKind, credit: Types.Credit?) -> ())?)
	knockListener = listener
end

-- Sets the one listener told each hit as it lands, before its damage (nil: none).
function EnemyService.onStrike(listener: ((instance: Folder, strike: Strike) -> ())?)
	strikeListener = listener
end

-- Sets the one listener told each direct weapon hit on an enemy (nil: none).
function EnemyService.onWeaponHit(listener: ((credit: Types.Credit, weapon: Types.WeaponId) -> ())?)
	weaponHitListener = listener
end

-- Sets the one listener told each status combo a hit sets off, after it's applied (nil: none).
function EnemyService.onCombo(listener: ((
	instance: Folder,
	combo: Types.StatusCombo,
	element: Types.Element,
	credit: Types.Credit?
) -> ())?)
	comboListener = listener
end

-- Sets the one bend every knock's velocity goes through first, given where the enemy stands (nil: none).
function EnemyService.setKnockBend(bend: ((position: Vector3, velocity: Vector3, credit: Types.Credit?) -> Vector3)?)
	knockBend = bend
end

-- Takes `instance` away without a defeat (the test range swapping a lane's dummy).
function EnemyService.despawn(instance: Folder)
	if enemies[instance] then
		remove(instance)
	end
end

-- Takes away, without a defeat, every enemy walking a route from spawn `index` (the test range's Clear lane).
function EnemyService.despawnSpawn(index: number)
	for instance in enemies do
		local route = instance:GetAttribute(ATTR.Route)
		-- madeFor first: a detour or a route dropped since is in no spawn's current list.
		if typeof(route) == "number" and (madeFor[route] or spawnOf(route)) == index then
			remove(instance)
		end
	end
end

-- On (the test range): enemies walk their routes on a loop and never reach the Core, except those from the
-- spawns in `reaching` (the Core stand-in), which reach their route's end as in a match.
-- Elite Splitters don't split when their copies would put more than `cap` enemies out (the Practice Yard's cap).
function EnemyService.capSplits(cap: number)
	splitCap = cap
end

function EnemyService.setLooping(on: boolean, reaching: { [number]: true }?)
	looping = on
	reachingSpawns = reaching or {}
end

-- Calls `listener` with each enemy that reaches its route's end and the Core damage it brings, before it goes.
function EnemyService.onReachedEnd(listener: (instance: Folder, damage: number) -> ())
	reachListener = listener
end

-- Runs `spawn` at the next resumption point (outside the frame's loops); until then it counts in `count`.
function EnemyService.defer(spawn: () -> ())
	pending += 1
	local generation = clears
	task.defer(function()
		pending -= 1
		-- Not once the field was cleared meanwhile (the Core fell or the match ended in the same frame).
		if clears == generation then
			spawn()
		end
	end)
end

-- Live enemies, plus the deferred spawns not yet in (EnemyService.defer).
function EnemyService.count(): number
	local count = pending
	for _ in enemies do
		count += 1
	end
	return count
end

function EnemyService.clear()
	clears += 1
	for instance in enemies do
		remove(instance)
	end
	table.clear(carriers)
	table.clear(arrows)
	frameBodies = nil
end

-- How many waypoints (and widths) each route has published on the folder.
local routePoints: { [number]: number } = {}

-- Removes route `r`'s published waypoints and widths past `keep` (all of them by default). By index, never by
-- scanning the folder's attributes: with every route's points there it took a quarter second per route change.
local function clearRoute(r: number, keep: number?)
	local count = routePoints[r] or 0
	local kept = math.min(keep or 0, count)
	for i = kept + 1, count do
		folder:SetAttribute(EnemyRules.waypointAttr(r, i), nil)
		folder:SetAttribute(EnemyRules.widthAttr(r, i), nil)
	end
	if kept > 0 then
		routePoints[r] = kept
	else
		routePoints[r] = nil
	end
end

-- Sets the routes new enemies walk (FlowField.routes: spawn first, Core last) and the `smash` routes smashing
-- bosses walk. Walking enemies keep theirs, so their indices in field.routes still hold: the new routes take the
-- indices no enemy walks, then go after the rest, and unused ones at the end are dropped.
-- Multiplies the max HP of ordinary enemies spawned from now on by `scale` and of bosses by `bossScale`
-- (WaveRules.hpScale).
-- Multiplies every enemy's walking speed by `scale` (the tutorial match: Config.TUTORIAL_MATCH.pace), and a flying
-- enemy's by `air` instead while it's in the air (`scale` when nil). Call before the first spawn.
function EnemyService.setPace(scale: number, air: number?)
	pace = scale
	airPace = air or scale
end

-- `on` true: bosses spawned from now on smash (smash routes through Barricades, bashing walls in the way); `on`
-- false (the default): they don't (no smash routes through Barricades, no bashing walls in the
-- way); they walk the routes ordinary enemies take.
function EnemyService.setBossesSmash(on: boolean)
	bossesSmash = on
end

-- Multiplies every enemy attack's damage (on players and defenses) by `scale` from now on.
function EnemyService.setHitScale(scale: number)
	hitScale = scale
end

-- Sets what picks new enemies' lanes (nil: at random); EnemyRules.lanePath's sign: + is to the right of the way
-- the route goes.
function EnemyService.setLanePick(pick: ((route: Types.EnemyPath, widest: number) -> number)?)
	lanePick = pick
end

function EnemyService.setToughness(scale: number, bossScale: number)
	hpScale = scale
	bossHpScale = bossScale
end

-- Tells clients the open spawns' routes (route ghosts show only those).
local function publishRoutes()
	local function publish(lists: { [number]: { number } }, attribute: string)
		local routes = {}
		for spawn, list in lists do
			if spawn <= openSpawns then
				table.move(list, 1, #list, #routes + 1, routes)
			end
		end
		table.sort(routes)
		folder:SetAttribute(attribute, table.concat(routes, ","))
	end
	publish(current, ATTR.WalkRoutes)
	publish(currentAir, ATTR.AirRoutes)
end

-- How many enemy spawns there are.
function EnemyService.spawnCount(): number
	return #current
end

-- Only the first `count` spawns (MapService.getSpawns order) send enemies from now on.
function EnemyService.setOpenSpawns(count: number)
	if count ~= openSpawns then
		openSpawns = count
		publishRoutes()
		routesVersion += 1
		folder:SetAttribute(ATTR.RoutesVersion, routesVersion)
	end
end

-- Publishes `route` as route index `r` (its waypoints and widths, then its breaks).
local function putRoute(r: number, route: FlowField.Route)
	clearRoute(r, #route.points)
	field.routes[r] = EnemyRules.newPath(route.points, route.widths)
	routeBreaks[r] = {}
	madeFor[r] = route.spawn
	for _, i in route.breaks do
		routeBreaks[r][i] = true
	end
	for i, point in route.points do
		folder:SetAttribute(EnemyRules.waypointAttr(r, i), point)
		folder:SetAttribute(EnemyRules.widthAttr(r, i), route.widths[i])
	end
	routePoints[r] = #route.points
end

-- A route change closes cells (`closed`): every enemy then on the ground gets checked once it walks (`detour`).
local closedCells: { [number]: true } = {}
local unchecked: { [Folder]: true } = {}
-- Works out routes from walking enemies' spots to the Core with the blockers as they are (RouteService:
-- `setDetours`); nil where none is found.
local detourFrom: ((from: { Vector3 }, smash: boolean) -> { FlowField.Route? })? = nil

-- `closed`: the cells closed (unbreakable) blockers stand in now, which enemies already walking may still have on
-- their routes (`detour`).
function EnemyService.setRoutes(
	routes: { FlowField.Route },
	smash: { FlowField.Route }?,
	air: { FlowField.Route }?,
	closed: { [number]: true }?
)
	latestRoutes, latestSmash, latestAir = routes, smash or {}, air or {}
	closedCells = closed or {}
	for instance in enemies do
		unchecked[instance] = true
	end
	local held: { [number]: true } = {}
	for instance in enemies do
		local r = instance:GetAttribute(ATTR.Route)
		if typeof(r) == "number" then
			held[r] = true
		end
	end
	local free = {}
	for r = 1, #field.routes do
		if not held[r] then
			table.insert(free, r)
		end
	end
	table.clear(current)
	table.clear(currentSmash)
	table.clear(currentAir)
	local all = table.clone(routes)
	for _, route in latestSmash do
		table.insert(all, route)
	end
	for _, route in latestAir do
		table.insert(all, route)
	end
	for k, route in all do
		local r = table.remove(free, 1) or #field.routes + 1
		putRoute(r, route)
		local isAir = k > #routes + #latestSmash
		if isAir then
			airRoutes[r] = true
		else
			airRoutes[r] = nil
		end
		local list = if k <= #routes then current elseif isAir then currentAir else currentSmash
		list[route.spawn] = list[route.spawn] or {}
		table.insert(list[route.spawn], r)
	end
	while #free > 0 and free[#free] == #field.routes do
		local r = table.remove(free) :: number
		clearRoute(r)
		field.routes[r] = nil
		routeBreaks[r] = nil
		airRoutes[r] = nil
	end
	publishRoutes()
	spawnTurn = 0
	table.clear(routeTurns)
	table.clear(airTurns)
	routesVersion += 1
	folder:SetAttribute(ATTR.RoutesVersion, routesVersion)
end

-- Uses `from` for detours (see `detourFrom`). Call before the first spawn.
function EnemyService.setDetours(from: (from: { Vector3 }, smash: boolean) -> { FlowField.Route? })
	detourFrom = from
end

-- True when `enemy`'s path ahead of `distance` crosses a closed cell its route doesn't break through: a blocker
-- placed after it set off.
local function cutOff(enemy: Enemy, distance: number): boolean
	local grid = field.walls
	if not grid or next(closedCells) == nil then
		return false
	end
	local step = grid.cell / 2
	local path = enemy.path
	local at = distance
	while at < path.length do
		local i = FlowField.cellAt(grid, (EnemyRules.sample(path, at)))
		if i and closedCells[i] and not enemy.breaks[i] then
			return true
		end
		at += step
	end
	return false
end

-- Puts every enemy checked since the last route change and cut off by a new blocker on a route of its own from
-- where it walks (on that route's middle lane), so none walks through a Barricade placed while it
-- was on its way. Knocked ones are checked once they walk again; flyers in the air pass over.
local function detour(time: number)
	if not detourFrom or next(unchecked) == nil then
		return
	end
	local batches: { [boolean]: { instances: { Folder }, from: { Vector3 } } } = {}
	for instance in unchecked do
		local enemy = enemies[instance]
		if not enemy or enemy.airborne then
			unchecked[instance] = nil
			continue
		elseif enemy.plan then
			continue
		end
		unchecked[instance] = nil
		local distance = EnemyRules.distanceAt(enemy.path, enemy.distance, enemy.speed, enemy.startedAt, time)
		if cutOff(enemy, distance) then
			local smash = enemy.stats.smash == true
			local batch = batches[smash] or { instances = {}, from = {} }
			batches[smash] = batch
			table.insert(batch.instances, instance)
			table.insert(batch.from, (EnemyRules.sample(enemy.path, distance)))
		end
	end
	for smash, batch in batches do
		local routes = (detourFrom :: any)(batch.from, smash)
		for k, instance in batch.instances do
			local route, enemy = routes[k], enemies[instance]
			if route and enemy then
				local old = instance:GetAttribute(ATTR.Route)
				local r = #field.routes + 1
				putRoute(r, route)
				-- Made from where the enemy stood, not from a spawn: it keeps the spawn of the route it left.
				if typeof(old) == "number" and madeFor[old] then
					madeFor[r] = madeFor[old]
				end
				instance:SetAttribute(ATTR.Lane, 0)
				reroute(instance, enemy, r)
				walk(instance, enemy, 0, time)
			end
		end
	end
end

-- True when `wall` stands in a cell `enemy`'s route breaks through.
local function breaksThrough(enemy: Enemy, wall: Model): boolean
	local cells = wallCells[wall]
	if not cells then
		cells = FlowField.decodeCells(wall:GetAttribute(BuildRules.ATTR.Cells))
		wallCells[wall] = cells
	end
	for _, i in cells do
		if enemy.breaks[i] then
			return true
		end
	end
	return false
end

-- Stops a walking enemy at the first wall its route breaks through, on its lane just ahead (never inside it:
-- EnemyRules.blockedBy), or lets it walk on once that wall is gone (not in `standing`). Other walls only redirect
-- it, so it never stops at them.
local function checkWall(
	instance: Folder,
	enemy: Enemy,
	time: number,
	walls: { Types.DefenseBody },
	standing: { [Model]: true }
)
	if enemy.blocker then
		if not standing[enemy.blocker] then
			enemy.blocker = nil
			refresh(instance, enemy, time)
		end
		return
	end
	if #walls == 0 or next(enemy.breaks) == nil then
		return
	end
	local mine = {}
	for _, wall in walls do
		if breaksThrough(enemy, wall.instance) then
			table.insert(mine, wall)
		end
	end
	if #mine == 0 then
		return
	end
	local distance = EnemyRules.distanceAt(enemy.path, enemy.distance, enemy.speed, enemy.startedAt, time)
	local ahead = enemy.speed * Config.ENEMY_ATTACK_TICK + Config.WALL_LOOKAHEAD
	local wall, stopAt = EnemyRules.blockedBy(enemy.path, distance, enemy.stats.size / 2, ahead, mine)
	if wall then
		enemy.blocker = wall.instance
		-- Stops where its body meets the wall, stepping back out if it walked into it since the last check.
		if stopAt < distance then
			walk(instance, enemy, stopAt, time)
		end
		refresh(instance, enemy, time)
	end
end

-- Airborne flyers climb over these Stone Walls (EnemyRules.lift; DefenseService, as they come and go).
function EnemyService.setOverfly(walls: { Types.Overfly })
	field.overfly = if #walls > 0 then walls else nil
	folder:SetAttribute(ATTR.Overfly, EnemyRules.encodeOverfly(walls))
end

-- Knocked enemies bounce off the walk grid's closed cells and edge (EnemyRules.plan). Clients read the same grid
-- from RouteService's FlowField.FOLDER. Call before the first spawn.
function EnemyService.setWalls(walls: Types.WalkGrid)
	field.walls = walls
end

-- Uses `pits` as Tumble Pits and `min`/`max` as the floor bounds; routes come from `setRoutes`, before the
-- first spawn. Arrows stop at `arena` and placed defenses. `onReachedCore` gets the Core damage and the kind of each
-- enemy that walks to the end; that enemy is removed. Call once.
function EnemyService.start(
	arena: Model,
	pits: { Types.Pit },
	min: Vector3,
	max: Vector3,
	onReachedCore: (damage: number, kind: string) -> ()
)
	field.pits, field.min, field.max = pits, min, max
	wallParams.FilterDescendantsInstances = { arena }
	for i, pit in pits do
		folder:SetAttribute(EnemyRules.pitAttr(i), pit.cframe)
		folder:SetAttribute(EnemyRules.pitSizeAttr(i), pit.size)
	end
	folder:SetAttribute(ATTR.BoundsMin, min)
	folder:SetAttribute(ATTR.BoundsMax, max)
	folder.Parent = ReplicatedStorage

	RunService.Stepped:Connect(function()
		frameBodies = nil
	end)
	local lastStep = now()
	RunService.Heartbeat:Connect(function()
		frameBlocked = nil
		frameLures = nil
		local time = now()
		detour(time)
		local defenses = workspace:FindFirstChild(BuildRules.DEFENSES_FOLDER)
		sightParams.FilterDescendantsInstances = if defenses then { arena, defenses } else { arena }
		stepArrows(time, lastStep)
		lastStep = time
		if time >= nextStatusTick then
			nextStatusTick = time + Config.STATUS_TICK
			tickStatuses(time)
		end
		if time >= nextAuraTick then
			nextAuraTick = time + Config.AURA_TICK
			tickAuras(time)
		end
		local attackTick = time >= nextAttackTick
		if attackTick then
			nextAttackTick = time + Config.ENEMY_ATTACK_TICK
		end
		-- Built the first time an enemy may attack this tick.
		local targets: { PlayerService.Target }?, defenseBodies: { Types.DefenseBody }? = nil, nil
		-- The standing walls, read once per attack tick.
		local walls: { Types.DefenseBody } = if attackTick then wallList() else {}
		local standing: { [Model]: true } = {}
		for _, wall in walls do
			standing[wall.instance] = true
		end
		-- Every standing blocker, read the first time a smashing boss looks this tick.
		local blockers: { Types.DefenseBody }?, standingBlockers: { [Model]: true }? = nil, nil
		for instance, enemy in enemies do
			local slamAt = enemy.slamAt
			if slamAt and time >= slamAt then
				enemy.slamAt = nil
				local by = enemy.knockedBy
				if by then
					StatsService.count(by, "slams")
				end
				addStatus(enemy, "Staggered", 1, time, true, by)
				if strike(instance, enemy.slamDamage, "Physical", nil, by) then
					continue
				end
			end
			local landing = enemy.landing
			if landing and time >= landing.at then
				enemy.landing = nil
				task.spawn(landing.call, (locate(enemy, time)))
			end
			local plan = enemy.plan
			-- A boss climbs back out where it fell in, hurt.
			if plan and time >= plan.endsAt and plan.pitted and enemy.stats.boss then
				walk(instance, enemy, plan.knock.rejoinMax, time)
				addStatus(enemy, "Staggered", 1, time, true)
				refresh(instance, enemy, time)
				local damage = enemy.stats.maxHp * Config.BOSS_PIT_DAMAGE
				if EnemyService.damage(instance, damage, "Physical", true, enemy.knockedBy) then
					continue
				end
				plan = nil
			end
			if plan and time >= plan.endsAt then
				if plan.pitted then
					defeated(instance, enemy, true)
					remove(instance)
					continue
				end
				-- Bouncer: charges off once back on its feet.
				if enemy.charge then
					enemy.charge = false
					enemy.chargeUntil = plan.endsAt + (REBOUND.time or 0)
					instance:SetAttribute(ATTR.ChargeUntil, enemy.chargeUntil)
				end
				walk(instance, enemy, plan.rejoinDistance, plan.endsAt)
				enemy.groundedAt = plan.endsAt
			elseif enemy.chargeUntil > 0 and time >= enemy.chargeUntil then
				enemy.chargeUntil = 0
				instance:SetAttribute(ATTR.ChargeUntil, nil)
				rewalk(instance, enemy, time)
			elseif enemy.holdUntil > 0 and time >= enemy.holdUntil then
				enemy.holdUntil = 0
				rewalk(instance, enemy, time)
			end
			if enemy.dashUntil > 0 and time >= enemy.dashUntil then
				enemy.dashUntil = 0
				rewalk(instance, enemy, time)
			end
			if
				attackTick
				and enemy.stats.flying
				and not enemy.airborne
				and not enemy.plan
				and time >= enemy.holdUntil
				and not StatusRules.stunned(enemy.statuses)
				and time - math.max(enemy.hurtAt, enemy.groundedAt) >= Config.FLYING.grounded
			then
				takeOff(instance, enemy, time)
			end
			if
				not enemy.plan
				and EnemyRules.distanceAt(enemy.path, enemy.distance, enemy.speed, enemy.startedAt, time)
					>= enemy.path.length
			then
				local route = instance:GetAttribute(ATTR.Route)
				local spawn = if typeof(route) == "number" then madeFor[route] else nil
				if looping and not (spawn and reachingSpawns[spawn]) then
					-- Each lap on its spawn's current route, so blockers and gates placed since count.
					local choices = spawn
						and (if enemy.stats.smash and currentSmash[spawn] then currentSmash[spawn] else current[spawn])
					if spawn and choices and #choices > 0 and not enemy.airborne then
						local turn = (routeTurns[spawn] or 0) % #choices + 1
						routeTurns[spawn] = turn
						reroute(instance, enemy, choices[turn])
					end
					walk(instance, enemy, 0, time)
				else
					if reachListener then
						reachListener(instance, enemy.stats.coreDamage)
					end
					local kind = tostring(instance:GetAttribute(ATTR.Kind))
					remove(instance)
					onReachedCore(enemy.stats.coreDamage, kind)
					continue
				end
			end
			if attackTick and not enemy.plan and enemy.stats.smash then
				if not blockers then
					local list = blockerList()
					local set: { [Model]: true } = {}
					for _, wall in list do
						set[wall.instance] = true
					end
					blockers, standingBlockers = list, set
				end
				checkWall(
					instance,
					enemy,
					time,
					blockers :: { Types.DefenseBody },
					standingBlockers :: { [Model]: true }
				)
			elseif attackTick and not enemy.plan then
				checkWall(instance, enemy, time, walls, standing)
			end
			if attackTick and not enemy.plan then
				checkLure(instance, enemy, time)
			end
			-- Ranged enemies shoot players; at a wall they hit it like any other.
			local bow = enemy.stats.bow
			if attackTick and bow and not enemy.blocker then
				targets = targets or PlayerService.targets()
				shoot(instance, enemy, bow, time, targets :: { PlayerService.Target })
			elseif attackTick and enemy.spell and not enemy.blocker then
				targets = targets or PlayerService.targets()
				defenseBodies = defenseBodies or defenseList()
				cast(
					instance,
					enemy,
					enemy.spell,
					time,
					targets :: { PlayerService.Target },
					defenseBodies :: { Types.DefenseBody }
				)
			elseif attackTick then
				cancelDraw(instance, enemy, time)
				if mayAttack(enemy, time) then
					targets = targets or PlayerService.targets()
					defenseBodies = defenseBodies or defenseList()
					attack(
						instance,
						enemy,
						time,
						targets :: { PlayerService.Target },
						defenseBodies :: { Types.DefenseBody }
					)
				end
			end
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
		debugHit.Event:Connect(
			function(instance: unknown, amount: unknown, element: unknown, userId: unknown, form: unknown)
				if
					typeof(instance) == "Instance"
					and instance:IsA("Folder")
					and typeof(amount) == "number"
					and typeof(element) == "string"
					and (Config.ELEMENT_COLORS :: any)[element]
				then
					local credit: Types.Credit? = if typeof(userId) == "number" and typeof(form) == "string"
						then { userId = userId, form = form }
						else nil
					EnemyService.hit(instance, amount, element :: Types.Element, nil, credit)
				end
			end
		)
		debugHit.Parent = ServerStorage
		local debugStatus = Instance.new("BindableEvent")
		debugStatus.Name = "DebugStatusEnemy"
		debugStatus.Event:Connect(function(instance: unknown, status: unknown, userId: unknown, form: unknown)
			if
				typeof(instance) == "Instance"
				and instance:IsA("Folder")
				and typeof(status) == "string"
				and Config.STATUSES[status]
			then
				local credit: Types.Credit? = if typeof(userId) == "number" and typeof(form) == "string"
					then { userId = userId, form = form }
					else nil
				EnemyService.applyStatus(instance, status, credit)
			end
		end)
		debugStatus.Parent = ServerStorage
		local debugSpawn = Instance.new("BindableEvent")
		debugSpawn.Name = "DebugSpawnEnemy"
		debugSpawn.Event:Connect(function(kind: unknown, armor: unknown, aura: unknown, spell: unknown, elite: unknown)
			if typeof(kind) == "string" and (Config.ENEMIES :: any)[kind] and typeof(armor) == "string" then
				local pieces = string.split(armor, ",")
				EnemyService.spawn(
					kind :: Types.EnemyKind,
					pieces,
					if typeof(aura) == "string" and aura ~= "" then aura else nil,
					nil,
					if typeof(spell) == "string" and spell ~= "" then spell :: Types.SpellId else nil,
					elite == true or typeof(elite) == "string",
					if typeof(elite) == "string" then elite :: Types.EliteTrait else nil
				)
			end
		end)
		debugSpawn.Parent = ServerStorage
	end
end

return EnemyService
