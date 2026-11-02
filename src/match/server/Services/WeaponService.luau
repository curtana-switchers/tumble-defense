--!strict
-- Each match player's weapon: the equipped id (WeaponRules.ATTR.Weapon), a held Tool rebuilt on every spawn,
-- and attacks. An attack arrives as an aim direction and where the client attacked from. The server checks the
-- interval, then runs each of the form's strikes on time: from the character's trusted shoulders where they are
-- then, moved by the client's lead when that is close and in sight (WeaponRules.originOffset; the trusted
-- position runs behind a moving player), finding the hits itself (its framework's hit shape) against enemy
-- positions rewound by half the player's ping so it matches what they saw. A burst's later shots follow the
-- enemy its first one hit (WeaponRules.track). Damage is raised by the player's Damage buff (BuffService); a
-- strike's status goes on every enemy it hits.
-- The player's weapon threads (PerkService, PerkRules) change the attack's numbers, add statuses to every
-- strike, an Infusion's element hit to the last one, bonus damage per enemy, Livewire's and Ricochet's arcs,
-- Penetration (a Ray shot goes on through more enemies), Killbox Mark (EnemyService.primeKillbox) and Finisher's
-- Momentum (a kill near a working trap, `setNearTrap`, speeds attacks up; MomentumUntil). A Thrown
-- weapon's strike flies out and back (WeaponRules.flight), checked every frame, hitting each enemy it meets
-- once per leg; the player's Aim attribute lets every client draw it. Weapons with `marks` Mark what they hit.
-- In Studio, ServerStorage.DebugEquipWeapon (BindableEvent: player, weapon id) equips any weapon, for tests, and a
-- player with the DebugHits attribute (set on the server) gets every ray strike printed: origin, aim, wall and
-- how far each enemy is from the shot.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local BuffService = require(script.Parent.BuffService)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local EnemyService = require(script.Parent.EnemyService)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local PerkService = require(script.Parent.PerkService)
local PlayerService = require(script.Parent.PlayerService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

type Holder = {
	weapon: Types.WeaponId,
	-- The earliest server time the next attack may start (less Config.ATTACK_SLACK).
	nextAttackAt: number,
	-- The last attack's chain step and server time (WeaponRules.chainStep).
	step: number?,
	attackedAt: number,
	-- When each arc (PerkRules.arcs) may arc again.
	arcReadyAt: { [Types.PerkArc]: number },
	-- Server time Finisher's Momentum ends.
	momentumUntil: number,
	connection: RBXScriptConnection,
}

local TOOL_NAME = "Weapon"

local WeaponService = {}

local holders: { [Player]: Holder } = {}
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

local function makePart(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Parent = parent
	return part
end

local function weldTo(handle: Part, part: Part)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = part
	weld.Parent = handle
end

-- A chunky placeholder for the framework's model: a hammer, a crossbow, a sword, a wand, a bow, a boomerang, or
-- nothing for fists. Ray weapons' "Muzzle" part is where tracers start. Real models come in 0.3.5.
local function buildTool(stats: Types.WeaponStats): Tool
	local tool = Instance.new("Tool")
	tool.Name = TOOL_NAME
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	local model = WeaponRules.framework(stats).model
	tool.RequiresHandle = model ~= "Fists"
	if model == "Fists" then
		return tool
	end
	local handle = makePart("Handle", Vector3.new(0.4, 0.4, 1.2), Color3.fromRGB(90, 70, 60), tool)
	local head
	if model == "Sword" then
		-- Blade up out of the fist, with a crossguard; the slash poses swing it.
		head = makePart("Blade", Vector3.new(0.35, 0.9, 4), stats.color, tool)
		head.CFrame = handle.CFrame * CFrame.new(0, 0, -2.55)
		local guard = makePart("Guard", Vector3.new(0.5, 1.6, 0.3), Color3.fromRGB(250, 220, 90), tool)
		guard.CFrame = handle.CFrame * CFrame.new(0, 0, -0.65)
		weldTo(handle, guard)
		tool.Grip = CFrame.new(0, 0, 0.3) * CFrame.Angles(math.rad(-90), 0, 0)
	elseif model == "Wand" then
		handle.Size = Vector3.new(0.25, 0.25, 2)
		handle.Color = Color3.fromRGB(250, 245, 255)
		head = makePart("Muzzle", Vector3.new(0.7, 0.7, 0.7), stats.color, tool)
		head.Shape = Enum.PartType.Ball
		head.Material = Enum.Material.Neon
		head.CFrame = handle.CFrame * CFrame.new(0, 0, -1.2)
	elseif model == "Bow" then
		-- Held upright in the fist, string toward the player.
		head = makePart("Muzzle", Vector3.new(0.3, 4.6, 0.3), stats.color, tool)
		head.CFrame = handle.CFrame * CFrame.new(0, 0, -0.3)
		local bowString = makePart("String", Vector3.new(0.05, 4.4, 0.05), Color3.fromRGB(245, 245, 235), tool)
		bowString.CFrame = head.CFrame * CFrame.new(0, 0, 0.6)
		weldTo(handle, bowString)
		handle.Transparency = 1
	elseif model == "Boomerang" then
		handle.Transparency = 1
		head = makePart("Boomerang", Vector3.new(2.4, 0.25, 0.6), stats.color, tool)
		head.CFrame = handle.CFrame * CFrame.new(0.9, 0, 0)
		local arm = makePart("Arm", Vector3.new(0.6, 0.25, 2.4), stats.color, tool)
		arm.CFrame = head.CFrame * CFrame.new(-0.9, 0, -0.9)
		weldTo(handle, arm)
	elseif model == "Hammer" then
		handle.Size = Vector3.new(0.4, 0.4, 3.2)
		head = makePart("Head", Vector3.new(1.6, 1.6, 2.4), stats.color, tool)
		-- Long way across the handle, in the swing plane, so a face leads the slam.
		head.CFrame = handle.CFrame * CFrame.new(0, 0, 1.6) * CFrame.Angles(math.pi / 2, 0, 0)
		-- Held at the bottom of the handle, which points 60 degrees forward of the arm (down-forward with the
		-- arm hanging), so WeaponAnimator's swing ends head-down in front.
		tool.Grip = CFrame.new(0, 0, -1) * CFrame.fromOrientation(math.rad(-60), math.rad(180), 0)
	else
		head = makePart("Muzzle", Vector3.new(0.9, 0.9, 2.6), stats.color, tool)
		head.CFrame = handle.CFrame * CFrame.new(0, 0.6, -0.6)
	end
	weldTo(handle, head)
	return tool
end

-- Gives a character its holder's weapon in hand, replacing any it had.
local function arm(player: Player, character: Model)
	local holder = holders[player]
	if not holder then
		return
	end
	local old = character:FindFirstChild(TOOL_NAME)
	if old then
		old:Destroy()
	end
	character:WaitForChild("Humanoid")
	if player.Character == character and holders[player] == holder then
		buildTool(Config.WEAPONS[holder.weapon]).Parent = character
	end
end

-- The weapon `player` holds, or nil when they have none.
function WeaponService.weaponOf(player: Player): Types.WeaponId?
	local holder = holders[player]
	return holder and holder.weapon
end

-- Equips `weapon` now, in hand too if the player has a character.
function WeaponService.equip(player: Player, weapon: Types.WeaponId)
	local holder = holders[player]
	if not holder or holder.weapon == weapon then
		return
	end
	holder.weapon = weapon
	holder.nextAttackAt = 0
	holder.step = nil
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
		nextAttackAt = 0,
		attackedAt = 0,
		arcReadyAt = {},
		momentumUntil = 0,
		connection = player.CharacterAdded:Connect(function(character)
			arm(player, character)
		end),
	}
	player:SetAttribute(WeaponRules.ATTR.Weapon, weapon)
	if player.Character then
		task.spawn(arm, player, player.Character)
	end
end

function WeaponService.remove(player: Player)
	local holder = holders[player]
	if holder then
		holder.connection:Disconnect()
		holders[player] = nil
	end
end

-- Raycasts that only the arena stops: players (the shooter and teammates) and defenses (solid Barricades) don't.
local function arenaParams(character: Model): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = { character }
	local defenses = workspace:FindFirstChild(BuildRules.DEFENSES_FOLDER)
	if defenses then
		table.insert(ignore, defenses)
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

-- The enemies a weapon hits when swung or fired from `origin` toward `aim` at server time `time`. A Ray shot hits
-- the nearest enemy along the aim and `pierce` more behind it, nearest first.
local function findHits(
	stats: Types.WeaponStats,
	link: Types.WeaponLink,
	character: Model,
	origin: Vector3,
	aim: Vector3,
	time: number,
	pierce: number
): { EnemyService.EnemyBody }
	local bodies = EnemyService.bodies(time)
	local hits = {}
	if WeaponRules.framework(stats).hit == "Arc" then
		local range = link.range + Config.MELEE_REACH_FORGIVE
		for _, body in bodies do
			local center = body.position + Vector3.new(0, body.radius, 0)
			local inReach = math.abs(center.Y - origin.Y) <= range + body.radius
			if inReach and WeaponRules.inArc(origin, aim, center, body.radius, range, link.arc) then
				table.insert(hits, body)
			end
		end
		return hits
	end
	-- Ray: the nearest enemies along the aim, stopped by the arena's solid parts.
	local wall = workspace:Raycast(origin, aim * link.range, arenaParams(character))
	local reach = if wall then wall.Distance else link.range
	local along: { { body: EnemyService.EnemyBody, distance: number } } = {}
	local width = stats.width or 0
	local player = Players:GetPlayerFromCharacter(character)
	local debug = RunService:IsStudio() and player ~= nil and player:GetAttribute("DebugHits") == true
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
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local trusted = PlayerService.position(player)
	if not holder or not trusted or not root or not root:IsA("BasePart") then
		return
	end
	local maxGap = Config.PLAYER_WALK_SPEED * BuffService.get(player, "Speed") * Config.ATTACK_ORIGIN_TIME
		+ Config.ATTACK_ORIGIN_SLACK
	local originOffset = WeaponRules.originOffset(WeaponRules.aimOrigin(trusted), sentOrigin, maxGap)
	-- Held to the facing, as the client aims (WeaponRules.forwardAim, turned further by aim assist), so nobody
	-- shoots behind themselves.
	local facing = root.CFrame.LookVector
	local maxYaw = math.max(Config.AIM_MAX_YAW, Config.AIM_ASSIST_MAX_YAW) + Config.AIM_SERVER_YAW_SLACK
	local aim = WeaponRules.forwardAim(facing, sentAim, maxYaw)
	local weapon = holder.weapon
	local stats = Config.WEAPONS[weapon]
	local time = now()
	if time < holder.nextAttackAt - Config.ATTACK_SLACK then
		return
	end
	local chainStep = WeaponRules.chainStep(holder.step, time - holder.attackedAt, stats.interval)
	local threads = PerkService.threads(player, weapon)
	local link = PerkRules.weaponLink(WeaponRules.link(stats, chainStep), threads, time < holder.momentumUntil)
	local statuses = PerkRules.strikeStatuses(threads)
	local infusion = PerkRules.infusion(threads)
	local arcs = PerkRules.arcs(threads)
	local pierce, pierceFalloff = PerkRules.pierce(threads)
	local killbox = PerkRules.killbox(threads)
	local momentum = PerkRules.momentum(threads)
	holder.step, holder.attackedAt = chainStep, time
	-- Counted from the schedule, not the arrival, so early packets never raise the rate.
	holder.nextAttackAt = math.max(holder.nextAttackAt, time) + link.interval
	player:SetAttribute(WeaponRules.ATTR.AimPitch, WeaponRules.pitch(aim))
	player:SetAttribute(WeaponRules.ATTR.Aim, aim)
	player:SetAttribute(WeaponRules.ATTR.AttackStep, chainStep)
	player:SetAttribute(WeaponRules.ATTR.AttackAt, time)

	-- Livewire and Ricochet: part of a hit jumps to the nearest other enemy in reach.
	local function arc(chosen: Types.PerkArc, from: EnemyService.EnemyBody, damage: number, at: number)
		if at < (holder.arcReadyAt[chosen] or 0) then
			return
		end
		local nearest: EnemyService.EnemyBody?, nearestDistance = nil, chosen.radius
		for _, body in EnemyService.bodies(at) do
			local distance = (body.position - from.position).Magnitude - body.radius - from.radius
			if body.instance ~= from.instance and distance <= nearestDistance then
				nearest, nearestDistance = body, distance
			end
		end
		if nearest then
			holder.arcReadyAt[chosen] = at + chosen.cooldown
			EnemyService.hit(nearest.instance, damage * chosen.share, chosen.element or stats.element)
		end
	end

	local function stillHeld(): boolean
		return holders[player] == holder and holder.weapon == weapon
	end
	local function lag(): number
		return math.min(player:GetNetworkPing() / 2, Config.HIT_REWIND_MAX)
	end

	-- One enemy hit by a strike, knocked away from `from`, taking `share` of the damage (Penetration).
	local function land(
		body: EnemyService.EnemyBody,
		step: Types.WeaponStrike,
		last: boolean,
		from: Vector3,
		share: number?
	)
		local instance = body.instance
		local damage = link.damage * BuffService.get(player, "Damage") * (share or 1)
		local function has(status: Types.StatusId): boolean
			return EnemyService.hasStatus(instance, status)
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
			knocked = EnemyService.isKnocked(instance),
			large = DefenseRules.isLarge(body.radius),
		}
		local dealt = damage * PerkRules.hitBonus(threads, target)
		local killed = EnemyService.hit(instance, dealt, stats.element)
		for _, chosen in arcing do
			arc(chosen, body, dealt, now())
		end
		if killed then
			if momentum and nearTrap(body.position, momentum.radius) then
				holder.momentumUntil = now() + momentum.seconds
				player:SetAttribute(WeaponRules.ATTR.MomentumUntil, holder.momentumUntil)
			end
			return
		end
		if stats.marks then
			EnemyService.mark(instance, stats.marks)
		end
		if killbox then
			EnemyService.primeKillbox(instance, killbox.seconds, killbox.bonus)
		end
		if step.status then
			EnemyService.applyStatus(instance, step.status)
		end
		for _, status in statuses do
			EnemyService.applyStatus(instance, status)
		end
		if infusion and last and EnemyService.hit(instance, 0, infusion :: Types.Element) then
			return
		end
		if link.knockback > 0 or link.lift > 0 then
			local velocity = WeaponRules.knockVelocity(from, body.position, aim, link.knockback, link.lift)
			EnemyService.knock(instance, velocity)
		end
	end

	-- Out to `range` (or just short of a wall) and back to the player, hitting each enemy once per leg. Ends
	-- early on a swap or once the player is down.
	local function throw(step: Types.WeaponStrike, origin: Vector3, character: Model)
		local flight = stats.flight or 0
		local wall = workspace:Raycast(origin, aim * link.range, arenaParams(character))
		local far = if wall then origin + aim * math.max(0, wall.Distance - 1) else origin + aim * link.range
		local width = stats.width or 0
		local startedAt = now()
		local position = origin
		local hitOut: { [Folder]: true } = {}
		local hitBack: { [Folder]: true } = {}
		local connection
		connection = RunService.Heartbeat:Connect(function()
			local current = now()
			local at = PlayerService.position(player)
			if not at or not stillHeld() then
				connection:Disconnect()
				return
			end
			local before = position
			local back
			position, back = WeaponRules.flight(origin, far, WeaponRules.aimOrigin(at), current - startedAt, flight)
			local heading = position - before
			-- Knocked along the flight.
			local from = position - (if heading.Magnitude > 1e-3 then heading.Unit else aim)
			local hit = if back then hitBack else hitOut
			for _, body in EnemyService.bodies(current - lag()) do
				local center = body.position + Vector3.new(0, body.radius, 0)
				if not hit[body.instance] and (center - position).Magnitude <= body.radius + width then
					hit[body.instance] = true
					land(body, step, true, from)
				end
			end
			if current - startedAt >= flight then
				connection:Disconnect()
			end
		end)
	end

	-- The enemy a burst's first hit landed on; later shots follow it (WeaponRules.track).
	local tracked: Folder? = nil

	-- From where the player is when it lands; a swap or going down since then cancels it.
	local function strike(step: Types.WeaponStrike, last: boolean)
		local position = PlayerService.position(player)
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
			throw(step, origin, character)
			return
		end
		local seen = now() - lag()
		local strikeAim = aim
		if hit == "Ray" and tracked then
			for _, body in EnemyService.bodies(seen) do
				if body.instance == tracked then
					local center = body.position + Vector3.new(0, body.radius, 0)
					strikeAim = WeaponRules.track(origin, aim, center, body.radius) or aim
				end
			end
		end
		for i, body in findHits(stats, link, character, origin, strikeAim, seen, pierce) do
			tracked = tracked or body.instance
			land(body, step, last, origin, pierceFalloff ^ (i - 1))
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

-- Call once. Weapon swaps arrive through LoadoutService.
function WeaponService.start()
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
