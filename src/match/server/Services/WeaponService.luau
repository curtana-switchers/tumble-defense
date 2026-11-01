--!strict
-- Each match player's weapon: the equipped id (WeaponRules.ATTR.Weapon), a held Tool rebuilt on every spawn,
-- and attacks. An attack arrives as an aim direction only. The server checks the cooldown, starts from the
-- character's shoulders and finds the hits itself, against enemy positions rewound by half the player's
-- ping so it matches what they saw. Damage is raised by the player's Damage buff (BuffService). Specials work the same way; WeaponRules.ATTR.SpecialAt/SpecialTarget
-- tell every client where to show them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local BuffService = require(script.Parent.BuffService)
local Config = require(ReplicatedStorage.Shared.Config)
local EnemyService = require(script.Parent.EnemyService)
local PlayerService = require(script.Parent.PlayerService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WeaponRules = require(ReplicatedStorage.Shared.WeaponRules)

type Holder = {
	weapon: Types.WeaponId,
	-- The earliest server time the next attack may start (less Config.ATTACK_SLACK).
	nextAttackAt: number,
	-- The earliest server time the next special may start (less Config.ATTACK_SLACK).
	nextSpecialAt: number,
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

-- A chunky placeholder: a hammer for melee, a blaster for ranged. Real art comes with M5.
local function buildTool(stats: Types.WeaponStats): Tool
	local tool = Instance.new("Tool")
	tool.Name = TOOL_NAME
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	tool.RequiresHandle = true
	local handle = makePart("Handle", Vector3.new(0.4, 0.4, 1.2), Color3.fromRGB(90, 70, 60), tool)
	local head
	if stats.kind == "Melee" then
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
	holder.nextSpecialAt = 0
	player:SetAttribute(WeaponRules.ATTR.Weapon, weapon)
	player:SetAttribute(WeaponRules.ATTR.SpecialAt, nil)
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
		nextSpecialAt = 0,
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
	character: Model,
	origin: Vector3,
	aim: Vector3,
	time: number
): { EnemyService.EnemyBody }
	local bodies = EnemyService.bodies(time)
	local hits = {}
	if stats.kind == "Melee" then
		for _, body in bodies do
			local center = body.position + Vector3.new(0, body.radius, 0)
			local inReach = math.abs(center.Y - origin.Y) <= stats.range + body.radius
			if inReach and WeaponRules.inArc(origin, aim, center, body.radius, stats.range, stats.arc) then
				table.insert(hits, body)
			end
		end
		return hits
	end
	-- Ranged: the nearest enemy along the aim, stopped by the arena's solid parts.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local wall = workspace:Raycast(origin, aim * stats.range, params)
	local nearest: EnemyService.EnemyBody?, nearestDistance = nil, if wall then wall.Distance else stats.range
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

local function attack(player: Player, aim: Vector3)
	local holder = holders[player]
	if not holder or not PlayerService.position(player) or not player.Character then
		return
	end
	local stats = Config.WEAPONS[holder.weapon]
	local time = now()
	if time < holder.nextAttackAt - Config.ATTACK_SLACK then
		return
	end
	-- Counted from the schedule, not the arrival, so early packets never raise the rate.
	holder.nextAttackAt = math.max(holder.nextAttackAt, time) + stats.cooldown
	player:SetAttribute(WeaponRules.ATTR.AimPitch, WeaponRules.pitch(aim))
	player:SetAttribute(WeaponRules.ATTR.AttackAt, time)

	-- After the windup (the swing), from where the player is then.
	local function strike()
		local position = PlayerService.position(player)
		local character = player.Character
		if not position or not character then
			return
		end
		local origin = WeaponRules.aimOrigin(position)
		local seenAt = now() - math.min(player:GetNetworkPing() / 2, Config.HIT_REWIND_MAX)
		local damage = stats.damage * BuffService.get(player, "Damage")
		for _, body in findHits(stats, character, origin, aim, seenAt) do
			local defeated = EnemyService.hit(body.instance, damage, stats.element)
			if not defeated and (stats.knockback > 0 or stats.lift > 0) then
				local velocity = WeaponRules.knockVelocity(origin, body.position, aim, stats.knockback, stats.lift)
				EnemyService.knock(body.instance, velocity)
			end
		end
	end
	if stats.windup > 0 then
		task.delay(stats.windup, strike)
	else
		strike()
	end
end

-- Damages (as `element`, times the player's Damage buff `scale`) and launches every enemy (at server time
-- `time`) that touches the blast sphere around `center`. `aim` is the launch direction for enemies right at the center.
local function blast(
	special: Types.WeaponSpecial,
	element: Types.Element,
	scale: number,
	center: Vector3,
	aim: Vector3,
	time: number
)
	for _, body in EnemyService.bodies(time) do
		local point = body.position + Vector3.new(0, body.radius, 0)
		if WeaponRules.inBlast(center, point, body.radius, special.radius) then
			local defeated = EnemyService.hit(body.instance, special.damage * scale, element)
			if not defeated then
				local velocity = WeaponRules.knockVelocity(center, body.position, aim, special.knockback, special.lift)
				EnemyService.knock(body.instance, velocity)
			end
		end
	end
end

-- Where a grenade thrown from `origin` toward `aim` lands: the first enemy or solid part along the aim,
-- else the floor below the end of its range.
local function grenadeTarget(
	special: Types.WeaponSpecial,
	character: Model,
	origin: Vector3,
	aim: Vector3,
	time: number
): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local wall = workspace:Raycast(origin, aim * special.range, params)
	local nearest = if wall then wall.Distance else special.range
	for _, body in EnemyService.bodies(time) do
		local distance = WeaponRules.raySphere(origin, aim, body.position + Vector3.new(0, body.radius, 0), body.radius)
		if distance and distance < nearest then
			nearest = distance
		end
	end
	local target = origin + aim * nearest
	if nearest < special.range then
		return target
	end
	local floor = workspace:Raycast(target, Vector3.new(0, -200, 0), params)
	return if floor then floor.Position else target
end

local function useSpecial(player: Player, aim: Vector3)
	local holder = holders[player]
	local position = PlayerService.position(player)
	if not holder or not position or not player.Character then
		return
	end
	local stats = Config.WEAPONS[holder.weapon]
	local special = stats.special
	local time = now()
	if time < holder.nextSpecialAt - Config.ATTACK_SLACK then
		return
	end
	holder.nextSpecialAt = math.max(holder.nextSpecialAt, time) + special.cooldown

	local origin = WeaponRules.aimOrigin(position)
	local target = origin
	if special.kind == "Grenade" then
		local seenAt = time - math.min(player:GetNetworkPing() / 2, Config.HIT_REWIND_MAX)
		target = grenadeTarget(special, player.Character, origin, aim, seenAt)
		task.delay(special.windup + WeaponRules.flightTime(origin, target, special.speed), function()
			blast(special, stats.element, BuffService.get(player, "Damage"), target, aim, now())
		end)
	else
		target = position
		task.delay(special.windup, function()
			if PlayerService.getAlive(player) then
				blast(special, stats.element, BuffService.get(player, "Damage"), target, aim, now())
			end
		end)
	end
	player:SetAttribute(WeaponRules.ATTR.AimPitch, WeaponRules.pitch(aim))
	player:SetAttribute(WeaponRules.ATTR.SpecialTarget, target)
	player:SetAttribute(WeaponRules.ATTR.SpecialAt, time)
end

-- Call once. Weapon swaps arrive through LoadoutService.
function WeaponService.start()
	RemoteService.listen("RequestAttack", { Validate.unitVector3() }, function(player, aim)
		attack(player, aim :: Vector3)
	end)
	RemoteService.listen("RequestSpecial", { Validate.unitVector3() }, function(player, aim)
		useSpecial(player, aim :: Vector3)
	end)
end

return WeaponService
