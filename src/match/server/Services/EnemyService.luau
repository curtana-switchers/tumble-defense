--!strict
-- Owns every enemy: spawns them, moves them along the arena path and reports the ones that reach the Core.
-- Movement is kinematic. Each enemy's motion is set once as attributes (EnemyRules.ATTR) and clients
-- interpolate it; the server only rewrites them when the motion changes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = EnemyRules.ATTR

type Enemy = {
	stats: Types.EnemyStats,
	distance: number,
	speed: number,
	startedAt: number,
	hp: number,
}

local EnemyService = {}

local folder = Instance.new("Folder")
folder.Name = EnemyRules.FOLDER

local enemies: { [Folder]: Enemy } = {}
local path: Types.EnemyPath
local nextId = 0

local function now(): number
	return workspace:GetServerTimeNow()
end

local function remove(instance: Folder)
	enemies[instance] = nil
	instance:Destroy()
end

-- Spawns one enemy at the start of the path.
function EnemyService.spawn(kind: Types.EnemyKind): Folder
	local stats = Config.ENEMIES[kind]
	nextId += 1
	local enemy: Enemy = { stats = stats, distance = 0, speed = stats.speed, startedAt = now(), hp = stats.maxHp }
	local instance = Instance.new("Folder")
	instance.Name = `{kind}{nextId}`
	instance:SetAttribute(ATTR.Kind, kind)
	instance:SetAttribute(ATTR.Distance, enemy.distance)
	instance:SetAttribute(ATTR.StartedAt, enemy.startedAt)
	instance:SetAttribute(ATTR.Speed, enemy.speed)
	instance:SetAttribute(ATTR.Hp, enemy.hp)
	instance:SetAttribute(ATTR.MaxHp, stats.maxHp)
	instance:AddTag(EnemyRules.TAG)
	instance.Parent = folder
	enemies[instance] = enemy
	return instance
end

-- Lowers an enemy's HP and removes it at 0. Returns true when this damage defeated it.
function EnemyService.damage(instance: Folder, amount: number): boolean
	local enemy = enemies[instance]
	if not enemy or amount <= 0 then
		return false
	end
	enemy.hp = math.max(0, enemy.hp - amount)
	instance:SetAttribute(ATTR.Hp, enemy.hp)
	if enemy.hp == 0 then
		remove(instance)
		return true
	end
	return false
end

-- Where an enemy is right now, or nil if it is gone.
function EnemyService.getPosition(instance: Folder): Vector3?
	local enemy = enemies[instance]
	if not enemy then
		return nil
	end
	local position =
		EnemyRules.sample(path, EnemyRules.distanceAt(path, enemy.distance, enemy.speed, enemy.startedAt, now()))
	return position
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

-- Uses `points` (ground positions, spawn first, Core last) as the path. `onReachedCore` gets the Core
-- damage of each enemy that walks to the end; that enemy is removed. Call once.
function EnemyService.start(points: { Vector3 }, onReachedCore: (damage: number) -> ())
	path = EnemyRules.newPath(points)
	for i, point in points do
		folder:SetAttribute(EnemyRules.waypointAttr(i), point)
	end
	folder.Parent = ReplicatedStorage

	RunService.Heartbeat:Connect(function()
		local time = now()
		for instance, enemy in enemies do
			if EnemyRules.distanceAt(path, enemy.distance, enemy.speed, enemy.startedAt, time) >= path.length then
				remove(instance)
				onReachedCore(enemy.stats.coreDamage)
			end
		end
	end)
end

return EnemyService
