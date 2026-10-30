--!strict
-- Each match player's weapon: the equipped id (WeaponRules.ATTR.Weapon), a held Tool rebuilt on every spawn,
-- and attacks. An attack arrives as an aim direction only. The server checks the cooldown, starts from the
-- character's shoulders and finds the hits itself, against enemy positions rewound by half the player's
-- ping so it matches what they saw.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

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

-- A chunky placeholder: a hammer for melee, a blaster for ranged. Weapon art comes with 0.1.9.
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
		head.CFrame = handle.CFrame * CFrame.new(0, 0, 1.6) * CFrame.Angles(0, math.pi / 2, 0)
		-- Held at the bottom of the handle, head up.
		tool.Grip = CFrame.new(0, 0, -1) * CFrame.Angles(math.pi / 2, 0, 0)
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

-- Equips `weapon` now, in hand too if the player has a character.
function WeaponService.equip(player: Player, weapon: Types.WeaponId)
	local holder = holders[player]
	if not holder or holder.weapon == weapon then
		return
	end
	holder.weapon = weapon
	holder.nextAttackAt = 0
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
	local _, root = PlayerService.getAlive(player)
	if not holder or not root or not player.Character then
		return
	end
	local stats = Config.WEAPONS[holder.weapon]
	local time = now()
	if time < holder.nextAttackAt - Config.ATTACK_SLACK then
		return
	end
	-- Counted from the schedule, not the arrival, so early packets never raise the rate.
	holder.nextAttackAt = math.max(holder.nextAttackAt, time) + stats.cooldown

	local origin = WeaponRules.aimOrigin(root.Position)
	local seenAt = time - math.min(player:GetNetworkPing() / 2, Config.HIT_REWIND_MAX)
	for _, body in findHits(stats, player.Character, origin, aim, seenAt) do
		local defeated = EnemyService.damage(body.instance, stats.damage)
		if not defeated and (stats.knockback > 0 or stats.lift > 0) then
			local velocity = WeaponRules.knockVelocity(origin, body.position, aim, stats.knockback, stats.lift)
			EnemyService.knock(body.instance, velocity)
		end
	end
end

-- `canSwap` says whether a player may change weapons right now. Call once.
function WeaponService.start(canSwap: (player: Player) -> boolean)
	RemoteService.listen("RequestEquipWeapon", { Validate.oneOf(WeaponRules.IDS) }, function(player, weapon)
		local id = WeaponRules.toWeapon(weapon)
		if id and holders[player] and canSwap(player) then
			WeaponService.equip(player, id)
		end
	end)
	RemoteService.listen("RequestAttack", { Validate.unitVector3() }, function(player, aim)
		attack(player, aim :: Vector3)
	end)
end

return WeaponService
