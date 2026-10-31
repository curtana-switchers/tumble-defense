--!strict
-- A tower picks a target among the enemies in range (its zone, DefenseRules.pickTarget with its `target`
-- mode), fires, then waits out its cooldown. Its hit lands on that target after the windup
-- (DefenseService.strike). Target then FiredAt tell clients where it shot.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local DefenseService = require(script.Parent.Parent.Services.DefenseService)
local EnemyService = require(script.Parent.Parent.Services.EnemyService)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = BuildRules.ATTR

return function(instance: Instance): Types.Cleanup
	local stats = Config.DEFENSES[instance:GetAttribute(ATTR.Defense) :: string]
	local zone = DefenseRules.readZone(instance:GetAttributes())
	if not instance:IsA("Model") or not instance.PrimaryPart or not stats or not zone then
		warn(`[Tower] {instance:GetFullName()} is not a placed defense`)
		return function() end
	end
	local tower = instance
	local body = instance.PrimaryPart.CFrame
	local mode: Types.TargetMode = stats.target or "First"
	local alive = true
	local nextCheck, readyAt = 0, 0

	local connection = RunService.Heartbeat:Connect(function()
		local time = workspace:GetServerTimeNow()
		if time < nextCheck or time < readyAt then
			return
		end
		nextCheck = time + Config.DEFENSE_TICK
		local inRange: { EnemyService.EnemyBody } = {}
		local candidates: { DefenseRules.Candidate } = {}
		for _, enemy in EnemyService.bodies(time) do
			if DefenseRules.contains(zone, enemy.position, enemy.radius) then
				table.insert(inRange, enemy)
				table.insert(candidates, {
					position = enemy.position,
					radius = enemy.radius,
					progress = enemy.progress,
					hp = enemy.hp,
				})
			end
		end
		local pick = DefenseRules.pickTarget(candidates, mode, body.Position)
		if not pick then
			return
		end
		local target = inRange[pick]
		readyAt = time + stats.cooldown
		tower:SetAttribute(ATTR.Target, target.position + Vector3.new(0, target.radius, 0))
		tower:SetAttribute(ATTR.FiredAt, time)
		local function land()
			local position = EnemyService.getPosition(target.instance)
			if alive and position then
				target.position = position
				DefenseService.strike(stats, body, zone, target)
			end
		end
		if stats.windup > 0 then
			task.delay(stats.windup, land)
		else
			land()
		end
	end)

	return function()
		alive = false
		connection:Disconnect()
	end
end
