--!strict
-- Each match player's weapon: the equipped id (WeaponRules.ATTR.Weapon), a held Tool rebuilt on every spawn,
-- and attacks. An attack arrives as an aim direction only. The server checks the interval, then runs each of
-- the form's strikes on time: from the character's shoulders where it is then, finding the hits itself (its
-- framework's hit shape) against enemy positions rewound by half the player's ping so it matches what they
-- saw. Damage is raised by the player's Damage buff (BuffService); a strike's status goes on every enemy it hits.
-- The player's weapon threads (PerkService, PerkRules) change the attack's numbers, add statuses to every
-- strike, an Infusion's element hit to the last one, bonus damage per enemy, and Livewire's arc.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BuffService = require(script.Parent.BuffService)
local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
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
	-- When Livewire may arc again.
	arcReadyAt: number,
	connection: RBXScriptConnection,
}

local TOOL_NAME = "Weapon"

local WeaponService = {}

local holders: { [Player]: Holder } = {}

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

-- A chunky placeholder for the framework's model: a hammer, a blaster, or nothing for fists. Real art comes with M5.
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
	if model == "Hammer" then
		handle.Size = Vector3.new(0.4, 0.4, 3.2)
		head = makePart("Head", Vector3.new(1.6, 1.6, 2.4), stats.color, tool)
		-- Long way across the handle, in the swing plane, so a face leads the slam.
		head.CFrame = handle.CFrame * CFrame.new(0, 0, 1.6) * CFrame.Angles(math.pi / 2, 0, 0)
		-- Held at the bottom of the handle, which points 60 degrees forward of the arm (down-forward with the
		-- arm hanging), so WeaponAnimator's swing ends head-down in front.
		tool.Grip = CFrame.new(0, 0, -1) * CFrame.fromOrientation(math.rad(-60), math.rad(180), 0)
	else
		head = makePart("Barrel", Vector3.new(0.9, 0.9, 2.6), stats.color, tool)
		head.CFrame = handle.CFrame * CFrame.new(0, 0.6, -0.6)
	end
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = head
	weld.Parent = handle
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
		arcReadyAt = 0,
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

-- The enemies a weapon hits when swung or fired from `origin` toward `aim` at server time `time`.
local function findHits(
	stats: Types.WeaponStats,
	link: Types.WeaponLink,
	character: Model,
	origin: Vector3,
	aim: Vector3,
	time: number
): { EnemyService.EnemyBody }
	local bodies = EnemyService.bodies(time)
	local hits = {}
	if WeaponRules.framework(stats).hit == "Arc" then
		for _, body in bodies do
			local center = body.position + Vector3.new(0, body.radius, 0)
			local inReach = math.abs(center.Y - origin.Y) <= link.range + body.radius
			if inReach and WeaponRules.inArc(origin, aim, center, body.radius, link.range, link.arc) then
				table.insert(hits, body)
			end
		end
		return hits
	end
	-- Ray: the nearest enemy along the aim, stopped by the arena's solid parts.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	-- Players (the shooter and teammates) and defenses (solid Barricades) don't stop shots.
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
	local wall = workspace:Raycast(origin, aim * link.range, params)
	local nearest: EnemyService.EnemyBody?, nearestDistance = nil, if wall then wall.Distance else link.range
	for _, body in bodies do
		local distance = WeaponRules.raySphere(origin, aim, body.position + Vector3.new(0, body.radius, 0), body.radius)
		if distance and distance <= nearestDistance then
			nearest, nearestDistance = body, distance
		end
	end
	if nearest then
		table.insert(hits, nearest)
	end
	return hits
end

local function attack(player: Player, sentAim: Vector3)
	local holder = holders[player]
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not holder or not PlayerService.position(player) or not root or not root:IsA("BasePart") then
		return
	end
	-- Held to the facing, as the client aims (WeaponRules.forwardAim), so nobody shoots behind themselves.
	local facing = root.CFrame.LookVector
	local aim = WeaponRules.forwardAim(facing, sentAim, Config.AIM_MAX_YAW + Config.AIM_SERVER_YAW_SLACK)
	local weapon = holder.weapon
	local stats = Config.WEAPONS[weapon]
	local time = now()
	if time < holder.nextAttackAt - Config.ATTACK_SLACK then
		return
	end
	local chainStep = WeaponRules.chainStep(holder.step, time - holder.attackedAt, stats.interval)
	local threads = PerkService.threads(player, weapon)
	local link = PerkRules.weaponLink(WeaponRules.link(stats, chainStep), threads)
	local statuses = PerkRules.strikeStatuses(threads)
	local infusion = PerkRules.infusion(threads)
	local arcs = PerkRules.arcs(threads)
	holder.step, holder.attackedAt = chainStep, time
	-- Counted from the schedule, not the arrival, so early packets never raise the rate.
	holder.nextAttackAt = math.max(holder.nextAttackAt, time) + link.interval
	player:SetAttribute(WeaponRules.ATTR.AimPitch, WeaponRules.pitch(aim))
	player:SetAttribute(WeaponRules.ATTR.AttackStep, chainStep)
	player:SetAttribute(WeaponRules.ATTR.AttackAt, time)

	-- Livewire: part of a hit on an enemy that had `arcs.needs` jumps to the nearest other enemy in reach.
	local function arc(from: EnemyService.EnemyBody, damage: number, at: number)
		if not arcs or at < holder.arcReadyAt then
			return
		end
		local nearest: EnemyService.EnemyBody?, nearestDistance = nil, arcs.radius
		for _, body in EnemyService.bodies(at) do
			local distance = (body.position - from.position).Magnitude - body.radius - from.radius
			if body.instance ~= from.instance and distance <= nearestDistance then
				nearest, nearestDistance = body, distance
			end
		end
		if nearest then
			holder.arcReadyAt = at + arcs.cooldown
			EnemyService.hit(nearest.instance, damage * arcs.share, arcs.element)
		end
	end

	-- From where the player is when it lands; a swap or going down since then cancels it.
	local function strike(step: Types.WeaponStrike, last: boolean)
		local position = PlayerService.position(player)
		local character = player.Character
		if not position or not character or holders[player] ~= holder or holder.weapon ~= weapon then
			return
		end
		local origin = WeaponRules.aimOrigin(position)
		local seenAt = now() - math.min(player:GetNetworkPing() / 2, Config.HIT_REWIND_MAX)
		local damage = link.damage * BuffService.get(player, "Damage")
		for _, body in findHits(stats, link, character, origin, aim, seenAt) do
			local instance = body.instance
			local function has(status: Types.StatusId): boolean
				return EnemyService.hasStatus(instance, status)
			end
			local wet = arcs ~= nil and has(arcs.needs)
			local target = { hpShare = body.hp / body.maxHp, has = has, knocked = EnemyService.isKnocked(instance) }
			local dealt = damage * PerkRules.hitBonus(threads, target)
			local killed = EnemyService.hit(instance, dealt, stats.element)
			if wet then
				arc(body, dealt, now())
			end
			if killed then
				continue
			end
			if step.status then
				EnemyService.applyStatus(instance, step.status)
			end
			for _, status in statuses do
				EnemyService.applyStatus(instance, status)
			end
			if infusion and last and EnemyService.hit(instance, 0, infusion :: Types.Element) then
				continue
			end
			if link.knockback > 0 or link.lift > 0 then
				local velocity = WeaponRules.knockVelocity(origin, body.position, aim, link.knockback, link.lift)
				EnemyService.knock(instance, velocity)
			end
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
	RemoteService.listen("RequestAttack", { Validate.unitVector3() }, function(player, aim)
		attack(player, aim :: Vector3)
	end)
end

return WeaponService
