--!strict
-- Run by the match place (the lobby's training yard that also ran it became the Practice Yard): what it hits, the
-- player's weapon threads, buffs and trusted position come from the `Hooks` given to `start` (EnemyService,
-- PerkService, BuffService, PlayerService).
-- Each player's weapon: the equipped id (WeaponRules.ATTR.Weapon), a held Tool (WeaponModel) rebuilt on every spawn,
-- and attacks. An attack arrives as an aim direction and where the client attacked from. The server checks the
-- interval, then runs each of the form's strikes on time: from the character's trusted shoulders where they are
-- then, moved by the client's lead when that is close and in sight (WeaponRules.originOffset; the trusted
-- position runs behind a moving player), finding the hits itself (its framework's hit shape) against enemy
-- positions rewound by half the player's ping so it matches what they saw. A burst's later shots follow the
-- enemy its first one hit (WeaponRules.track). Damage is raised by the player's Damage buff (BuffService) and the weapon's level (FormLevels); a
-- strike's status goes on every enemy it hits.
-- The player's weapon threads (PerkService, PerkRules) change the attack's numbers, add statuses to every
-- strike, an element thread's hit to the last one, bonus damage per enemy, Livewire's and Ricochet's arcs,
-- Penetration (a Ray shot goes on through more enemies), Killbox Mark (targets.primeKillbox), Spellbreaker
-- (targets.interrupt, once per its cooldown) and Finisher's Momentum (a kill near a working trap,
-- `setNearTrap`, speeds attacks up; MomentumUntil). A Thrown weapon's strike flies out, bounces from enemy to
-- enemy and comes back (WeaponRules.boomerangStep), run every frame; an attack that arrives while it is out
-- waits for it (up to Config.THROWN_QUEUE seconds) instead of being dropped. The player's Aim attribute lets
-- every client draw it. A Missile weapon's strike is a homing bolt run every frame (`cast`); clients draw their own copy from the same aim. An Arrow weapon's strike is an arrow
-- lofted onto what the aim points at, run every frame (`loose`), drawn the same way. Weapons with `marks` Mark
-- what they hit.
-- In Studio, ServerStorage.DebugEquipWeapon (BindableEvent: player, weapon id) equips any weapon, for tests, and a
-- player with the DebugHits attribute (set on the server) gets every ray strike printed: origin, aim, wall and
-- how far each enemy is from the shot. A player's DebugCrit attribute (a number) sets their crit chance (Config.CRIT).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ServerScriptService.Common.Cosmetics)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local FormLevels = require(ServerScriptService.Common.FormLevels)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WeaponModel = require(ReplicatedStorage.Shared.WeaponModel)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

-- A target a strike can hit, where it is at a given server time.
export type Body = {
	instance: Folder,
	position: Vector3,
	radius: number,
	hp: number,
	maxHp: number,
}

-- What strikes hit (the match's EnemyService, the lobby's dummies).
export type Targets = {
	bodies: (time: number) -> { Body },
	-- Whether `player`'s weapon may touch enemy `instance` at all (nil = every enemy; the Practice Yard's private
	-- lanes).
	canHit: ((player: Player, instance: Folder) -> boolean)?,
	hit: (
		instance: Folder,
		amount: number,
		element: Types.Element,
		piercesArmor: boolean?,
		credit: Types.Credit?
	) -> boolean,
	applyStatus: (instance: Folder, status: Types.StatusId, credit: Types.Credit?) -> (),
	hasStatus: (instance: Folder, status: Types.StatusId) -> boolean,
	isKnocked: (instance: Folder) -> boolean,
	showCrit: (instance: Folder) -> (),
	-- Shows the next hit as an Echo thread's second landing (EnemyService.showEcho).
	showEcho: (instance: Folder) -> (),
	mark: (instance: Folder, seconds: number) -> (),
	primeKillbox: (instance: Folder, seconds: number, bonus: number) -> (),
	interrupt: (instance: Folder) -> boolean,
	-- A melee hit puts off the enemy's next attack (EnemyService.delayAttack).
	delayAttack: (instance: Folder) -> (),
	knock: (instance: Folder, velocity: Vector3, credit: Types.Credit?) -> boolean,
	-- A pull slam on a just-knocked enemy (EnemyService.pullSlam).
	pullSlam: (instance: Folder, damage: number) -> (),
	-- How many armor pieces an enemy still wears (Shrapnel; 0 once it's gone).
	armorPieces: (instance: Folder) -> number,
	-- Leaves a surface under a point (the match's SurfaceService; none in the lobby).
	leave: ((position: Vector3, surface: Types.SurfaceKind, radius: number, credit: Types.Credit?) -> ())?,
}

export type Hooks = {
	targets: Targets,
	-- The player's active weapon threads (PerkService.threads).
	threads: (player: Player, weapon: Types.WeaponId) -> { Types.PerkStats },
	-- A buff multiplier (BuffService.get).
	buff: (player: Player, kind: Types.BuffKind) -> number,
	-- Where the server trusts the player's character is, nil while down (PlayerService.position).
	position: (player: Player) -> Vector3?,
}

type Holder = {
	weapon: Types.WeaponId,
	-- Counts equips, so a flight from before a swap away and back knows it was dropped.
	equips: number,
	-- The earliest server time the next attack may start (less Config.ATTACK_SLACK).
	nextAttackAt: number,
	-- The last attack's chain step and server time (WeaponRules.chainStep).
	step: number?,
	attackedAt: number,
	-- When each arc (PerkRules.arcs), hit blast and surface trail may go again.
	arcReadyAt: { [Types.PerkArc]: number },
	blastReadyAt: { [Types.PerkBlast]: number },
	trailReadyAt: { [Types.PerkTrail]: number },
	-- Counts the attacks made, for an every-nth thread.
	attackCount: number,
	-- Server time Finisher's Momentum ends.
	momentumUntil: number,
	-- Server time Spellbreaker may cut a cast short again.
	spellbreakAt: number,
	-- Momentum (a `streak` weapon): strikes in a row that hit, and how many hits started over so far, so a lapse
	-- timer knows whether a later hit came.
	streak: number,
	streakHits: number,
	-- Riposte: an enemy hurt the player since their last hit landed (`hurt`).
	riposte: boolean,
	-- A thrown weapon is out, and the attack that came in meanwhile (aim, origin, when).
	thrownOut: boolean,
	queued: { aim: Vector3, origin: Vector3, at: number }?,
	connection: RBXScriptConnection,
}

local WeaponService = {}

-- Seconds after a Bowling Blow's knock that the enemies in its way are hit.
local BOWL_DELAY = 0.15

local holders: { [Player]: Holder } = {}
local hooks: Hooks
local targets: Targets
-- True when a working trap is within some studs of a position (DefenseService.nearTrap, set at start).
local nearTrap: (position: Vector3, radius: number) -> boolean = function(_position, _radius)
	return false
end

-- Sets how Finisher's Momentum finds working traps (DefenseService.nearTrap).
function WeaponService.setNearTrap(check: (position: Vector3, radius: number) -> boolean)
	nearTrap = check
end

local function now(): number
	return workspace:GetServerTimeNow()
end

-- Rolls weapon crits (PerkRules.crit).
local critRandom = Random.new()

-- Sets a holder's Momentum streak: the player's Streak attribute and the held blade's Glow, brighter as it builds.
local function setStreak(player: Player, holder: Holder, streak: number)
	local rules = Config.WEAPONS[holder.weapon].streak
	streak = if rules then math.min(streak, rules.max) else 0
	holder.streak = streak
	player:SetAttribute(WeaponRules.ATTR.Streak, if rules then streak else nil)
	local tool = player.Character and player.Character:FindFirstChild(WeaponModel.TOOL_NAME)
	if tool then
		WeaponModel.showStreak(tool, if rules then streak / rules.max else 0)
	end
end

-- Gives a character its holder's weapon in hand (in their skin for it), replacing any it had.
local function arm(player: Player, character: Model)
	local holder = holders[player]
	if not holder then
		return
	end
	local old = character:FindFirstChild(WeaponModel.TOOL_NAME)
	if old then
		old:Destroy()
	end
	character:WaitForChild("Humanoid")
	if player.Character == character and holders[player] == holder then
		WeaponModel.build(Config.WEAPONS[holder.weapon], Cosmetics.skin(player, holder.weapon)).Parent = character
	end
end

-- The weapon `player` holds, or nil when they have none.
function WeaponService.weaponOf(player: Player): Types.WeaponId?
	local holder = holders[player]
	return holder and holder.weapon
end

-- How many attacks `player` has made with their weapon (any swing or shot, hit or miss; the tutorial's lessons).
function WeaponService.attacksOf(player: Player): number
	local holder = holders[player]
	return if holder then holder.attackCount else 0
end

-- Equips `weapon` now, in hand too if the player has a character.
function WeaponService.equip(player: Player, weapon: Types.WeaponId)
	local holder = holders[player]
	if not holder or holder.weapon == weapon then
		return
	end
	holder.weapon = weapon
	holder.equips += 1
	-- The cooldown carries over: swapping back and forth must not attack faster than the weapons allow.
	holder.step = nil
	holder.thrownOut, holder.queued = false, nil
	holder.streakHits += 1
	setStreak(player, holder, 0)
	player:SetAttribute(WeaponRules.ATTR.Weapon, weapon)
	if player.Character then
		task.spawn(arm, player, player.Character)
	end
end

function WeaponService.add(player: Player, weapon: Types.WeaponId)
	if holders[player] then
		return
	end
	holders[player] = {
		weapon = weapon,
		equips = 0,
		nextAttackAt = 0,
		attackedAt = 0,
		arcReadyAt = {},
		blastReadyAt = {},
		trailReadyAt = {},
		attackCount = 0,
		momentumUntil = 0,
		spellbreakAt = 0,
		streak = 0,
		streakHits = 0,
		riposte = false,
		thrownOut = false,
		connection = player.CharacterAdded:Connect(function(character)
			arm(player, character)
		end),
	}
	player:SetAttribute(WeaponRules.ATTR.Weapon, weapon)
	if player.Character then
		task.spawn(arm, player, player.Character)
	end
end

-- An enemy hurt `player` (PlayerService.onHit): their next hit that lands gets Riposte's bonus, if they have it.
function WeaponService.hurt(player: Player)
	local holder = holders[player]
	if holder then
		holder.riposte = true
	end
end

-- Takes `player`'s weapon away, out of their hand too.
function WeaponService.remove(player: Player)
	local holder = holders[player]
	if holder then
		holder.connection:Disconnect()
		holders[player] = nil
	end
	local tool = player.Character and player.Character:FindFirstChild(WeaponModel.TOOL_NAME)
	if tool then
		tool:Destroy()
	end
end

-- Raycasts that only the arena stops: players (the shooter and teammates) and defenses (solid Barricades) don't.
local function arenaParams(character: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { character }
	-- Enemy looks (client side) and the lobby's training dummies: strikes test their bodies, not their parts.
	for _, name in { BuildRules.DEFENSES_FOLDER, "EnemyVisuals" } do
		local folder = workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	for _, other in Players:GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = true
	return params
end

-- Every enemy body at server time `time` that `player`'s weapon may touch (Targets.canHit).
local function bodiesFor(player: Player, time: number): { Body }
	local all = targets.bodies(time)
	local can = targets.canHit
	if not can then
		return all
	end
	local out = {}
	for _, body in all do
		if can(player, body.instance) then
			table.insert(out, body)
		end
	end
	return out
end

-- The enemies `player`'s weapon hits when swung or fired from `origin` toward `aim` at server time `time`. A Ray shot hits
-- the nearest enemy along the aim and `pierce` more behind it, nearest first.
local function findHits(
	player: Player,
	stats: Types.WeaponStats,
	link: Types.WeaponLink,
	character: Model,
	origin: Vector3,
	aim: Vector3,
	time: number,
	pierce: number
): { Body }
	local bodies = bodiesFor(player, time)
	local hits = {}
	if WeaponRules.framework(stats).hit == "Arc" then
		local range = link.range + Config.MELEE_REACH_FORGIVE
		local params: RaycastParams? = nil
		for _, body in bodies do
			local center = body.position + Vector3.new(0, body.radius, 0)
			local inReach = math.abs(center.Y - origin.Y) <= range + body.radius
			local thrust = stats.thrust
			local inShape = if thrust
				then WeaponRules.inLine(origin, aim, center, body.radius, range, thrust)
				else WeaponRules.inArc(origin, aim, center, body.radius, range, link.arc)
			if inReach and inShape then
				-- Not through the arena's solid parts: a wall short of the enemy's body blocks the swing.
				params = params or arenaParams(character)
				local offset = center - origin
				local wall = workspace:Raycast(origin, offset, params)
				if not wall or wall.Distance >= offset.Magnitude - body.radius then
					table.insert(hits, body)
				end
			end
		end
		if stats.single then
			local nearest: Body? = nil
			for _, body in hits do
				if not nearest or (body.position - origin).Magnitude < (nearest.position - origin).Magnitude then
					nearest = body
				end
			end
			return if nearest then { nearest } else {}
		end
		return hits
	end
	-- Ray: the nearest enemies along the aim, stopped by the arena's solid parts.
	local wall = workspace:Raycast(origin, aim * link.range, arenaParams(character))
	local reach = if wall then wall.Distance else link.range
	local along: { { body: Body, distance: number } } = {}
	local width = stats.width or 0
	local debug = RunService:IsStudio() and player:GetAttribute("DebugHits") == true
	if debug then
		print(
			`[DebugHits] origin {origin} aim {aim} wall {if wall then wall.Instance:GetFullName() else "-"} at {reach}`
		)
	end
	for _, body in bodies do
		local center = body.position + Vector3.new(0, body.radius, 0)
		local distance = WeaponRules.raySphere(origin, aim, center, body.radius + width)
		if debug then
			local ahead = (center - origin):Dot(aim)
			local off = (center - origin - aim * ahead).Magnitude
			print(
				`[DebugHits]   {body.instance.Name} center {center} along {ahead} off {off} reach {body.radius + width}`
			)
		end
		if distance and distance <= reach then
			table.insert(along, { body = body, distance = distance })
		end
	end
	table.sort(along, function(a, b)
		return a.distance < b.distance
	end)
	for i = 1, math.min(#along, 1 + pierce) do
		table.insert(hits, along[i].body)
	end
	return hits
end

local function attack(player: Player, sentAim: Vector3, sentOrigin: Vector3)
	local holder = holders[player]
	if holder and holder.thrownOut then
		holder.queued = { aim = sentAim, origin = sentOrigin, at = now() }
		return
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local trusted = hooks.position(player)
	if not holder or not trusted or not root or not root:IsA("BasePart") then
		return
	end
	local maxGap = Config.PLAYER_WALK_SPEED * hooks.buff(player, "Speed") * Config.ATTACK_ORIGIN_TIME
		+ Config.ATTACK_ORIGIN_SLACK
	local originOffset = WeaponRules.originOffset(WeaponRules.aimOrigin(trusted), sentOrigin, maxGap)
	-- Held to the facing, as the client aims (WeaponRules.forwardAim, turned further by aim assist), so nobody
	-- shoots behind themselves; any way in the tutorial's hook (AnyWay, set by the server).
	local facing = root.CFrame.LookVector
	local maxYaw = if player:GetAttribute(WeaponRules.ATTR.AnyWay) == true
		then 180
		else math.max(Config.AIM_MAX_YAW, Config.AIM_ASSIST_MAX_YAW) + Config.AIM_SERVER_YAW_SLACK
	local aim = WeaponRules.forwardAim(facing, sentAim, maxYaw)
	local weapon = holder.weapon
	-- Who this attack's hits count for in the match stats.
	local credit: Types.Credit = { userId = player.UserId, form = weapon, player = player }
	local stats = Config.WEAPONS[weapon]
	local level = FormLevels.damage(player.UserId, weapon)
	local time = now()
	if time < holder.nextAttackAt - Config.ATTACK_SLACK then
		return
	end
	local chainStep = WeaponRules.chainStep(holder.step, time - holder.attackedAt, stats.interval)
	local threads = hooks.threads(player, weapon)
	local link = PerkRules.weaponLink(WeaponRules.link(stats, chainStep), threads, time < holder.momentumUntil)
	local statuses = PerkRules.strikeStatuses(threads)
	local infusion = PerkRules.infusion(threads)
	local arcs = PerkRules.arcs(threads)
	local pierce, pierceFalloff = PerkRules.pierce(threads)
	pierce += stats.pierce or 0
	local killbox = PerkRules.killbox(threads)
	local momentum = PerkRules.momentum(threads)
	local spellbreak = PerkRules.spellbreak(threads)
	local blasts = PerkRules.blasts(threads)
	local killBlast = PerkRules.killBlast(threads)
	local echo = PerkRules.echo(threads)
	local trails = PerkRules.trails(threads)
	local killHeal = PerkRules.killHeal(threads)
	local lifesteal = PerkRules.lifesteal(threads)
	local shrapnel = PerkRules.shrapnel(threads)
	local fullSwing = PerkRules.fullSwing(threads)
	local bowl = PerkRules.bowl(threads)
	local riposte = PerkRules.riposte(threads)
	-- The chain's last link: its hard blow (Bowling Blow).
	local chain = stats.chain
	local hardBlow = chain ~= nil and (chainStep - 1) % #chain + 1 == #chain
	local melee = Config.WEAPON_FRAMEWORKS[stats.framework].hit == "Arc"
	holder.attackCount += 1
	local nthDamage = PerkRules.nthDamage(threads, holder.attackCount)
	holder.step, holder.attackedAt = chainStep, time
	-- Counted from the schedule, not the arrival, so early packets never raise the rate.
	holder.nextAttackAt = math.max(holder.nextAttackAt, time) + link.interval
	player:SetAttribute(WeaponRules.ATTR.AimPitch, WeaponRules.pitch(aim))
	player:SetAttribute(WeaponRules.ATTR.Aim, aim)
	player:SetAttribute(WeaponRules.ATTR.AttackStep, chainStep)
	player:SetAttribute(WeaponRules.ATTR.AttackAt, time)

	-- Livewire and Ricochet: part of a hit jumps to the nearest other enemy in reach.
	local function arc(chosen: Types.PerkArc, from: Body, damage: number, at: number)
		if at < (holder.arcReadyAt[chosen] or 0) then
			return
		end
		local nearby: { { body: Body, distance: number } } = {}
		for _, body in bodiesFor(player, at) do
			local distance = (body.position - from.position).Magnitude - body.radius - from.radius
			if body.instance ~= from.instance and distance <= chosen.radius then
				table.insert(nearby, { body = body, distance = distance })
			end
		end
		table.sort(nearby, function(a, b)
			return a.distance < b.distance
		end)
		for index = 1, math.min(#nearby, chosen.count or 1) do
			holder.arcReadyAt[chosen] = at + chosen.cooldown
			targets.hit(nearby[index].body.instance, damage * chosen.share, chosen.element or link.element, nil, credit)
		end
	end

	-- A blast at `from`: `damage` shared to the others within `radius` (at most Config.THREAD_BLAST_MAX).
	local function blastAround(from: Body, damage: number, blast: Types.PerkBlast, at: number)
		RemoteService.fireAllClients("ThreadBlast", from.position, blast.radius, link.element)
		local count = 0
		for _, body in bodiesFor(player, at) do
			local distance = (body.position - from.position).Magnitude - body.radius
			if body.instance ~= from.instance and distance <= blast.radius then
				count += 1
				if count > Config.THREAD_BLAST_MAX then
					return
				end
				targets.hit(body.instance, damage * blast.share, link.element, nil, credit)
			end
		end
	end

	-- Bowling Blow: `body`, knocked with `velocity`, bowls through the enemies within `bowl.length` studs behind it
	-- (on its way), each hit for `bowl.share` of `damage` and Staggered a moment later.
	local function bowlThrough(body: Body, velocity: Vector3, damage: number, rule: Types.PerkBowl)
		local flat = Vector3.new(velocity.X, 0, velocity.Z)
		if flat.Magnitude < 1e-3 then
			return
		end
		local start = body.position
		local finish = start + flat.Unit * rule.length
		local struck: { Folder } = {}
		for _, other in bodiesFor(player, now()) do
			local gap = WeaponRules.segmentDistance(start, finish, other.position) - other.radius - body.radius
			if other.instance ~= body.instance and gap <= 0 and #struck < Config.THREAD_BLAST_MAX then
				table.insert(struck, other.instance)
			end
		end
		if #struck == 0 then
			return
		end
		RemoteService.fireAllClients("ThreadWave", start, finish, body.radius * 2, link.element)
		task.delay(BOWL_DELAY, function()
			for _, instance in struck do
				if not targets.hit(instance, damage * rule.share, link.element, nil, credit) then
					targets.applyStatus(instance, "Staggered", credit)
				end
			end
		end)
	end

	local equips = holder.equips
	local function stillHeld(): boolean
		return holders[player] == holder and holder.equips == equips
	end
	local function lag(): number
		return math.min(player:GetNetworkPing() / 2, Config.HIT_REWIND_MAX)
	end

	-- Heals the player `amount` HP (lifesteal, kill heals).
	local function heal(amount: number)
		local character = player.Character
		local humanoid = if amount > 0 and character then character:FindFirstChildOfClass("Humanoid") else nil
		if humanoid and humanoid.Health > 0 then
			humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + amount)
		end
	end

	-- One enemy hit by a strike, knocked away from `from`, taking `share` of the damage (Penetration). A `splash`
	-- hit (a missile's burst) is not a direct one (WeaponRules.statusBonus).
	local function land(
		body: Body,
		step: Types.WeaponStrike,
		last: boolean,
		from: Vector3,
		share: number?,
		splash: boolean?
	)
		local instance = body.instance
		local damage = link.damage * hooks.buff(player, "Damage") * level * nthDamage * (share or 1)
		local function has(status: Types.StatusId): boolean
			return targets.hasStatus(instance, status)
		end
		local arcing = {}
		for _, chosen in arcs do
			if chosen.needs == nil or has(chosen.needs) then
				table.insert(arcing, chosen)
			end
		end
		local target = {
			hpShare = body.hp / body.maxHp,
			has = has,
			knocked = targets.isKnocked(instance),
			large = DefenseRules.isLarge(body.radius),
		}
		local critChance, critDamage, otherwise = PerkRules.crit(threads, target)
		local forced = if RunService:IsStudio() then player:GetAttribute("DebugCrit") else nil
		if typeof(forced) == "number" then
			critChance = forced
		end
		local crit = critRandom:NextNumber() < critChance
		-- Riposte: the first hit to land after an enemy hurt the player.
		local riposted = riposte > 1 and holder.riposte
		local dealt = damage
			* PerkRules.hitBonus(threads, target)
			* WeaponRules.debuffMultiplier(stats, has)
			* (if splash then 1 else WeaponRules.statusBonus(stats, has))
			* (if crit then critDamage else otherwise)
			* (if riposted then riposte else 1)
		holder.riposte = false
		if crit or riposted then
			targets.showCrit(instance)
		end
		local pieces = if shrapnel then targets.armorPieces(instance) else 0
		local killed = targets.hit(instance, dealt, link.element, nil, credit)
		heal(dealt * lifesteal)
		if melee and not killed then
			targets.delayAttack(instance)
		end
		local hitAt = now()
		for _, chosen in arcing do
			arc(chosen, body, dealt, hitAt)
		end
		for _, blast in blasts do
			if hitAt >= (holder.blastReadyAt[blast] or 0) then
				holder.blastReadyAt[blast] = hitAt + (blast.cooldown or 0)
				blastAround(body, dealt, blast, hitAt)
			end
		end
		-- Shrapnel: a spray at the enemies around, at full damage when the blow broke armor off.
		if shrapnel then
			local broke = pieces > 0 and targets.armorPieces(instance) < pieces
			blastAround(body, dealt, {
				radius = shrapnel.radius,
				share = if broke then shrapnel.armorShare else shrapnel.share,
			}, hitAt)
		end
		for _, trail in trails do
			local leave = targets.leave
			if leave and hitAt >= (holder.trailReadyAt[trail] or 0) then
				holder.trailReadyAt[trail] = hitAt + trail.cooldown
				leave(body.position, trail.surface, trail.radius, credit)
			end
		end
		if killed then
			if killBlast then
				blastAround(body, dealt, killBlast, hitAt)
			end
			heal(killHeal)
			if momentum and nearTrap(body.position, momentum.radius) then
				holder.momentumUntil = now() + momentum.seconds
				player:SetAttribute(WeaponRules.ATTR.MomentumUntil, holder.momentumUntil)
			end
			return
		end
		if echo then
			task.delay(echo.delay, function()
				targets.showEcho(instance)
				targets.hit(instance, dealt * echo.share, link.element, nil, credit)
			end)
		end
		if stats.marks then
			targets.mark(instance, stats.marks)
		end
		if killbox then
			targets.primeKillbox(instance, killbox.seconds, killbox.bonus)
		end
		if spellbreak and now() >= holder.spellbreakAt and targets.interrupt(instance) then
			holder.spellbreakAt = now() + spellbreak.cooldown
		end
		if step.status then
			targets.applyStatus(instance, step.status, credit)
		end
		for _, status in statuses do
			targets.applyStatus(instance, status, credit)
		end
		if infusion and last and targets.hit(instance, 0, infusion :: Types.Element, nil, credit) then
			return
		end
		local knockback = link.knockback
		local shrugged = stats.knocksSmallOnly and target.large
		if link.pullStop and knockback < 0 then
			local gap = Vector3.new(body.position.X - from.X, 0, body.position.Z - from.Z).Magnitude
			knockback = WeaponRules.pullKnockback(knockback, gap, link.pullStop, link.lift)
			shrugged = shrugged or knockback == 0
		end
		if not shrugged and (knockback ~= 0 or link.lift > 0) then
			local velocity = WeaponRules.knockVelocity(from, body.position, aim, knockback, link.lift)
			local knocked = targets.knock(instance, velocity, credit)
			if knocked and bowl and hardBlow and knockback > 0 then
				bowlThrough(body, velocity, dealt, bowl)
			end
			if knocked and knockback < 0 and stats.pullSlam then
				targets.pullSlam(instance, damage * stats.pullSlam)
			end
			if knocked and knockback < 0 and target.large and stats.largePullReload then
				holder.nextAttackAt += stats.largePullReload
			end
		end
	end

	-- Out, bouncing and back (WeaponRules.boomerangStep). Ends early on a swap or once the player is down; once
	-- it's back, an attack that waited for it goes.
	local function throw(step: Types.WeaponStrike, origin: Vector3, character: Model)
		local params = arenaParams(character)
		local flight = {
			speed = stats.speed or 0,
			range = link.range,
			width = stats.width or 0,
			bounces = (stats.bounces or 0) + PerkRules.bounces(threads),
			reach = stats.bounceReach or 0,
		}
		local function wall(from: Vector3, move: Vector3): Vector3?
			local result = workspace:Raycast(from, move, params)
			return result and result.Position
		end
		local function clear(from: Vector3, to: Vector3): boolean
			local result = workspace:Raycast(from, to - from, params)
			return result == nil or result.Distance >= (to - from).Magnitude - 1
		end
		local boomerang = WeaponRules.newBoomerang(origin, aim)
		local lastAt = now()
		local debug = RunService:IsStudio() and player:GetAttribute("DebugHits") == true
		holder.thrownOut, holder.queued = true, nil
		local connection
		local function finish()
			connection:Disconnect()
			if not stillHeld() or not holder.thrownOut then
				return
			end
			holder.thrownOut = false
			local queued = holder.queued
			holder.queued = nil
			if queued and now() - queued.at <= Config.THROWN_QUEUE then
				task.spawn(attack, player, queued.aim, queued.origin)
			end
		end
		connection = RunService.Heartbeat:Connect(function()
			local current = now()
			local at = hooks.position(player)
			if not at or not stillHeld() then
				finish()
				return
			end
			local bodies: { WeaponRules.BoomerangBody }, byKey: { [unknown]: Body } = {}, {}
			for _, body in bodiesFor(player, current - lag()) do
				local center = body.position + Vector3.new(0, body.radius, 0)
				table.insert(bodies, { key = body.instance, center = center, radius = body.radius })
				byKey[body.instance] = body
			end
			local before = boomerang.position
			local hits, caught = WeaponRules.boomerangStep(
				boomerang,
				current - lastAt,
				flight,
				bodies,
				WeaponRules.aimOrigin(at),
				wall,
				clear
			)
			lastAt = current
			for _, hit in hits do
				if debug then
					print(
						`[DebugHits] boomerang hit {byKey[hit.key].instance.Name} ({boomerang.hits} of {flight.bounces + 1})`
					)
				end
				land(byKey[hit.key], step, true, before)
			end
			if caught then
				if debug then
					print(`[DebugHits] boomerang caught after {boomerang.time} s, {boomerang.hits} hits`)
				end
				finish()
			end
		end)
	end

	-- Lobbed onto the enemy in sight nearest the aim, or the floor under it (WeaponRules.bombPoint); `flight` plus
	-- `fuse` seconds later it bursts, hitting every enemy within `radius` that a wall doesn't shelter and knocking
	-- each away from the blast. Never waits to come back: the next one is ready on the attack clock.
	local function lob(step: Types.WeaponStrike, origin: Vector3, character: Model, bomb: Types.WeaponBomb)
		local params = arenaParams(character)
		local function cast(from: Vector3, move: Vector3): Vector3?
			local result = workspace:Raycast(from, move, params)
			return result and result.Position
		end
		local seen = now() - lag()
		local before: { [Folder]: Vector3 } = {}
		for _, body in bodiesFor(player, seen - Config.ARROW_LEAD_SAMPLE) do
			before[body.instance] = body.position
		end
		local inSight = {}
		for _, body in bodiesFor(player, seen) do
			local center = body.position + Vector3.new(0, body.radius, 0)
			local offset = center - origin
			local wall = workspace:Raycast(origin, offset, params)
			if not wall or wall.Distance >= offset.Magnitude - body.radius then
				local was = before[body.instance]
				local velocity = if was then (body.position - was) / Config.ARROW_LEAD_SAMPLE else Vector3.zero
				table.insert(inSight, { center = center, radius = body.radius, velocity = velocity })
			end
		end
		local point = WeaponRules.bombPoint(origin, aim, link.range, bomb, inSight, cast)
		local debug = RunService:IsStudio() and player:GetAttribute("DebugHits") == true
		task.delay(bomb.flight + bomb.fuse, function()
			if holders[player] ~= holder then
				return
			end
			local hits = 0
			for _, body in bodiesFor(player, now() - lag()) do
				local center = body.position + Vector3.new(0, body.radius, 0)
				local offset = center - point
				if offset.Magnitude <= bomb.radius + body.radius then
					local wall = workspace:Raycast(point, offset, params)
					if not wall or wall.Distance >= offset.Magnitude - body.radius then
						land(body, step, true, point)
						hits += 1
					end
				end
			end
			if debug then
				print(`[DebugHits] bomb burst at {point}, {hits} hits`)
			end
		end)
	end

	-- Locks onto the enemy in sight nearest the aim (WeaponRules.missileTarget), launches off at a random angle
	-- and curves onto it, hitting the first enemy it touches (and `pierce` more), until a wall or `range` studs of
	-- flight. Once its target is gone it takes the nearest other within MISSILE_RETARGET studs, else flies on.
	local function cast(step: Types.WeaponStrike, origin: Vector3, character: Model)
		local speed = stats.speed or 0
		local width = stats.width or 0
		local params = arenaParams(character)
		local bodies = bodiesFor(player, now() - lag())
		local inSight, candidates = {}, {}
		for _, body in bodies do
			local center = body.position + Vector3.new(0, body.radius, 0)
			local offset = center - origin
			local wall = workspace:Raycast(origin, offset, params)
			if not wall or wall.Distance >= offset.Magnitude - body.radius then
				table.insert(inSight, body)
				table.insert(candidates, { center = center, radius = body.radius })
			end
		end
		local pick = WeaponRules.missileTarget(origin, aim, candidates, link.range)
		local target: Folder? = if pick then inSight[pick].instance else nil
		local debug = RunService:IsStudio() and player:GetAttribute("DebugHits") == true
		if debug then
			print(`[DebugHits] missile from {origin} aim {aim}: {#inSight}/{#bodies} in sight, locked {target}`)
		end
		local launch = WeaponRules.missileStart(stats, aim, Random.new(), function(heading)
			return workspace:Raycast(origin, heading * Config.MISSILE_LAUNCH_CLEAR, params) == nil
		end)
		local heading = launch
		local position = origin
		local travelled = 0
		local startedAt = now()
		local lastAt = startedAt
		local hit: { [Folder]: true } = {}
		local hits = 0
		-- A bursting missile's explosion at `at`: the nearest others in reach that no wall shelters.
		local function explode(at: Vector3, near: { Body })
			local burst = stats.burst
			if not burst then
				return
			end
			local inReach: { { body: Body, distance: number } } = {}
			for _, body in near do
				local offset = body.position + Vector3.new(0, body.radius, 0) - at
				if not hit[body.instance] and offset.Magnitude <= burst.radius + body.radius then
					local blocked = workspace:Raycast(at, offset, params)
					if not blocked or blocked.Distance >= offset.Magnitude - body.radius then
						table.insert(inReach, { body = body, distance = offset.Magnitude })
					end
				end
			end
			table.sort(inReach, function(a, b)
				return a.distance < b.distance
			end)
			for i = 1, math.min(#inReach, burst.max) do
				land(inReach[i].body, step, false, at, burst.share, true)
			end
			if debug then
				print(`[DebugHits] missile burst at {at}, {math.min(#inReach, burst.max)} more hits`)
			end
		end
		-- A beam lands at once, straight along the aim: the first enemy before any wall (and `pierce` more), bursting
		-- where it ends.
		if stats.beam then
			local wall = workspace:Raycast(origin, aim * link.range, params)
			local reach = if wall then wall.Distance else link.range
			local along: { { body: Body, distance: number } } = {}
			for _, body in bodies do
				local center = body.position + Vector3.new(0, body.radius, 0)
				local distance = WeaponRules.raySphere(origin, aim, center, body.radius + width)
				if distance and distance < reach then
					table.insert(along, { body = body, distance = distance })
				end
			end
			table.sort(along, function(a, b)
				return a.distance < b.distance
			end)
			local last: Body? = nil
			for i = 1, math.min(#along, pierce + 1) do
				local body = along[i].body
				hit[body.instance] = true
				land(body, step, true, origin, pierceFalloff ^ (i - 1))
				last = body
			end
			if last then
				explode(last.position + Vector3.new(0, last.radius, 0), bodies)
			elseif wall then
				explode(wall.Position - aim * Config.MISSILE_BURST_BACK, bodies)
			end
			if debug then
				print(`[DebugHits] beam from {origin}: {math.min(#along, pierce + 1)} hits, reach {reach}`)
			end
			return
		end
		local connection
		connection = RunService.Heartbeat:Connect(function()
			local current = now()
			local dt = current - lastAt
			lastAt = current
			if holders[player] ~= holder then
				connection:Disconnect()
				return
			end
			local seenBodies = bodiesFor(player, current - lag())
			local aimAt: Vector3? = nil
			if target then
				for _, body in seenBodies do
					if body.instance == target then
						aimAt = body.position + Vector3.new(0, body.radius, 0)
					end
				end
			end
			if not aimAt then
				target = nil
				local nearest = Config.MISSILE_RETARGET
				for _, body in seenBodies do
					local center = body.position + Vector3.new(0, body.radius, 0)
					local distance = (center - position).Magnitude - body.radius
					if not hit[body.instance] and distance <= nearest then
						target, aimAt, nearest = body.instance, center, distance
					end
				end
			end
			-- Toward the target; without one, back onto the aim while still turning, then straight on.
			local t = current - startedAt
			local toward = if t < Config.MISSILE_TURN_TIME then aim else heading
			if aimAt and (aimAt - position).Magnitude > 1e-3 then
				toward = (aimAt - position).Unit
			end
			heading = WeaponRules.missileSteer(stats, launch, heading, toward, t, dt)
			local before = position
			local move = heading * math.min(speed * dt, link.range - travelled)
			local wall = workspace:Raycast(before, move, params)
			position = if wall then wall.Position else before + move
			travelled += move.Magnitude
			for _, body in seenBodies do
				local center = body.position + Vector3.new(0, body.radius, 0)
				if
					not hit[body.instance]
					and WeaponRules.segmentDistance(before, position, center) <= body.radius + width
				then
					hit[body.instance] = true
					if debug then
						print(`[DebugHits] missile hit {body.instance.Name} after {travelled} studs`)
					end
					land(body, step, true, before, pierceFalloff ^ hits)
					hits += 1
					if body.instance == target then
						target = nil
					end
					if hits > pierce then
						connection:Disconnect()
						explode(center, seenBodies)
						return
					end
				end
			end
			if wall or travelled >= link.range then
				connection:Disconnect()
				if wall then
					explode(position - heading * Config.MISSILE_BURST_BACK, seenBodies)
				end
				if debug then
					local why = if wall then `wall {wall.Instance:GetFullName()}` else "range"
					print(`[DebugHits] missile ended at {position} after {travelled} studs: {why}, target {target}`)
				end
			end
		end)
	end

	-- An arrow lofted to come down on the first enemy along the aim (its middle, not its edge, so the falling arrow
	-- doesn't just graze it; led to where it will be, WeaponRules.arrowLead; else the wall, or `range` out),
	-- straight for
	-- ARROW_STRAIGHT studs and then falling (WeaponRules.arrowAt), hitting the first enemy it touches (and `pierce`
	-- more) until a wall or the floor, or ARROW_OVERFLY studs past `range`.
	local function loose(step: Types.WeaponStrike, origin: Vector3, character: Model, arrowAim: Vector3)
		local speed = stats.speed or 0
		local width = stats.width or 0
		local params = arenaParams(character)
		local wall = workspace:Raycast(origin, arrowAim * link.range, params)
		local reach = if wall then wall.Distance else link.range
		local point = origin + arrowAim * reach
		local seen = now() - lag()
		local aimed: Body? = nil
		for _, body in bodiesFor(player, seen) do
			local center = body.position + Vector3.new(0, body.radius, 0)
			local distance = WeaponRules.raySphere(origin, arrowAim, center, body.radius + width)
			if distance and distance < reach then
				reach, aimed = distance, body
				point = origin + arrowAim * math.max(distance, (center - origin):Dot(arrowAim))
			end
		end
		if aimed then
			for _, body in bodiesFor(player, seen - Config.ARROW_LEAD_SAMPLE) do
				if body.instance == aimed.instance then
					local velocity = (aimed.position - body.position) / Config.ARROW_LEAD_SAMPLE
					point = WeaponRules.arrowLead(origin, point, velocity, speed)
				end
			end
		end
		local heading = WeaponRules.arrowLoft(origin, point, speed, arrowAim)
		local debug = RunService:IsStudio() and player:GetAttribute("DebugHits") == true
		if debug then
			print(
				`[DebugHits] arrow from {origin} aim {arrowAim}: point {point} ({reach} studs out), heading {heading}`
			)
		end
		local position = origin
		local travelled = 0
		local startedAt = now()
		local hit: { [Folder]: true } = {}
		local hits = 0
		local connection
		connection = RunService.Heartbeat:Connect(function()
			local current = now()
			if holders[player] ~= holder then
				connection:Disconnect()
				return
			end
			local before = position
			local after = WeaponRules.arrowAt(origin, heading, speed, current - startedAt)
			local blocked = workspace:Raycast(before, after - before, params)
			position = if blocked then blocked.Position else after
			travelled += (position - before).Magnitude
			for _, body in bodiesFor(player, current - lag()) do
				local center = body.position + Vector3.new(0, body.radius, 0)
				if
					not hit[body.instance]
					and WeaponRules.segmentDistance(before, position, center) <= body.radius + width
				then
					hit[body.instance] = true
					if debug then
						print(`[DebugHits] arrow hit {body.instance.Name} after {travelled} studs`)
					end
					land(body, step, true, before, pierceFalloff ^ hits)
					hits += 1
					if hits > pierce then
						connection:Disconnect()
						return
					end
				end
			end
			if blocked or travelled >= link.range + Config.ARROW_OVERFLY then
				connection:Disconnect()
				if debug then
					local why = if blocked then `wall {blocked.Instance:GetFullName()}` else "range"
					print(`[DebugHits] arrow ended at {position} after {travelled} studs: {why}`)
				end
			end
		end)
	end

	-- The enemy a burst's first hit landed on; later shots follow it (WeaponRules.track).
	local tracked: Folder? = nil

	-- From where the player is when it lands; a swap or going down since then cancels it.
	local function strike(step: Types.WeaponStrike, last: boolean)
		local position = hooks.position(player)
		local character = player.Character
		if not position or not character or not stillHeld() then
			return
		end
		local origin = WeaponRules.aimOrigin(position)
		if not workspace:Raycast(origin, originOffset, arenaParams(character)) then
			origin += originOffset
		end
		local hit = WeaponRules.framework(stats).hit
		if hit == "Thrown" then
			if stats.bomb then
				lob(step, origin, character, stats.bomb)
			else
				throw(step, origin, character)
			end
			return
		elseif hit == "Missile" then
			cast(step, origin, character)
			return
		elseif hit == "Arrow" then
			for _, arrowAim in WeaponRules.fanAims(stats, aim) do
				loose(step, origin, character, arrowAim)
			end
			return
		end
		local seen = now() - lag()
		local strikeAim = aim
		if hit == "Ray" and tracked then
			for _, body in bodiesFor(player, seen) do
				if body.instance == tracked then
					local center = body.position + Vector3.new(0, body.radius, 0)
					strikeAim = WeaponRules.track(origin, aim, center, body.radius) or aim
				end
			end
		end
		local hits = findHits(player, stats, link, character, origin, strikeAim, seen, pierce)
		-- Momentum: this strike gets the streak so far, then a hit adds to it and a miss starts it over.
		local boost = WeaponRules.streakBoost(stats, holder.streak)
		local streakRules = stats.streak
		local full = streakRules ~= nil and holder.streak >= streakRules.max
		for i, body in hits do
			tracked = tracked or body.instance
			land(body, step, last, origin, pierceFalloff ^ (i - 1) * boost)
		end
		-- Full Swing: at full Momentum a wave goes on ahead past the swing's reach.
		local flat = Vector3.new(strikeAim.X, 0, strikeAim.Z)
		if fullSwing and full and flat.Magnitude > 1e-3 then
			flat = flat.Unit
			local already: { [Folder]: true } = {}
			for _, body in hits do
				already[body.instance] = true
			end
			local reach = link.range + fullSwing.length
			local wall = workspace:Raycast(origin, flat * reach, arenaParams(character))
			local length = if wall then wall.Distance else reach
			for _, body in bodiesFor(player, seen) do
				local center = body.position + Vector3.new(0, body.radius, 0)
				if
					not already[body.instance]
					and WeaponRules.inLine(origin, flat, center, body.radius, length, fullSwing.width / 2)
				then
					land(body, step, last, origin, fullSwing.share * boost)
				end
			end
			local ground = Vector3.new(origin.X, position.Y, origin.Z)
			RemoteService.fireAllClients(
				"ThreadWave",
				ground + flat * math.min(link.range, length),
				ground + flat * length,
				fullSwing.width,
				link.element
			)
		end
		local streak = stats.streak
		if streak and stillHeld() then
			holder.streakHits += 1
			setStreak(player, holder, if #hits > 0 then holder.streak + 1 else 0)
			local hitCount = holder.streakHits
			task.delay(streak.lapse, function()
				if holders[player] == holder and holder.streakHits == hitCount and holder.streak > 0 then
					setStreak(player, holder, 0)
				end
			end)
		end
	end
	for i, step in link.strikes do
		local last = i == #link.strikes
		if step.at > 0 then
			task.delay(step.at, strike, step, last)
		else
			strike(step, last)
		end
	end
end

-- Call once, before any `add`. Weapon swaps arrive through LoadoutService.
function WeaponService.start(given: Hooks)
	hooks, targets = given, given.targets
	-- A skin equipped or loaded after the weapon was handed out (the profile loads after the character).
	Cosmetics.onChanged(function(player)
		local holder, character = holders[player], player.Character
		local tool = character and character:FindFirstChild(WeaponModel.TOOL_NAME)
		if holder and character and tool and tool:GetAttribute("Skin") ~= Cosmetics.skin(player, holder.weapon) then
			task.spawn(arm, player, character)
		end
	end)
	RemoteService.listen(
		"RequestAttack",
		{ Validate.unitVector3(), Validate.vector3(1e5) },
		function(player, aim, origin)
			attack(player, aim :: Vector3, origin :: Vector3)
		end
	)
	if RunService:IsStudio() then
		local debugEquip = Instance.new("BindableEvent")
		debugEquip.Name = "DebugEquipWeapon"
		debugEquip.Event:Connect(function(player: unknown, weapon: unknown)
			local id = WeaponRules.toWeapon(weapon)
			if typeof(player) == "Instance" and player:IsA("Player") and id then
				WeaponService.equip(player, id)
			end
		end)
		debugEquip.Parent = ServerStorage
	end
end

return WeaponService
