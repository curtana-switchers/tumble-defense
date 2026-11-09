--!strict
-- A tower picks a target among the enemies in range (its zone, DefenseRules.pickTarget with its `target`
-- mode, its prey (Mage Hunter, Boss Hunter) then Marked enemies first), fires, then waits out its cooldown. With `chain`, the shot jumps on from the target to nearby enemies
-- that have `chainNeeds` (DefenseRules.chain), worked out as it fires. With `volley` it also shoots the next
-- enemies in range by its mode, up to `volley` in all (Chain carries a line from the tower to each). With
-- `pierce`, each shot goes on through that many enemies behind the one it hits (DefenseRules.pierce; Chain
-- carries a line on to each). After the
-- windup it hits the target, the chained or volleyed enemies and any within `splash` of the target
-- (DefenseService.strike), and leaves its surface under the target. Target and Chain, then FiredAt, tell clients
-- what it shot. Its modifiers (DefenseService) scale its
-- cooldown (Jamming) and power; while one switches it off (Dazed) it doesn't fire. An upgrade (Tier) reloads its stats and zone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local DefenseService = require(script.Parent.Parent.Services.DefenseService)
local EnemyService = require(script.Parent.Parent.Services.EnemyService)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)

local ATTR = BuildRules.ATTR

local function candidate(enemy: EnemyService.EnemyBody, prey: { Types.PerkPrey }?): DefenseRules.Candidate
	return {
		position = enemy.position,
		radius = enemy.radius,
		left = enemy.left,
		hp = enemy.hp,
		marked = enemy.marked,
		prey = PerkRules.isPrey(prey, enemy.tags),
	}
end

local function center(enemy: EnemyService.EnemyBody): Vector3
	return enemy.position + Vector3.new(0, enemy.radius, 0)
end

return function(instance: Instance): Types.Cleanup
	local id = instance:GetAttribute(ATTR.Defense) :: string
	-- Its tier's stats with its owner's Specializations (PerkRules.specialize).
	local function load(): Types.DefenseStats?
		local base = UpgradeRules.stats(id, UpgradeRules.tier(instance:GetAttribute(ATTR.Tier)))
		return base and PerkRules.specialize(base, PerkRules.decodeIds(instance:GetAttribute(PerkRules.ATTR.Specs)))
	end
	local foundStats = load()
	local foundZone = DefenseRules.readZone(instance:GetAttributes())
	if not instance:IsA("Model") or not instance.PrimaryPart or not foundStats or not foundZone then
		warn(`[Tower] {instance:GetFullName()} is not a placed defense`)
		return function() end
	end
	-- Its stats and zone, reloaded on an upgrade or a new Specialization.
	local stats: Types.DefenseStats, zone: Types.Zone = foundStats, foundZone
	local upgraded = instance:GetAttributeChangedSignal(ATTR.Tier):Connect(function()
		stats = load() or stats
		zone = DefenseRules.readZone(instance:GetAttributes()) or zone
	end)
	local specialized = instance:GetAttributeChangedSignal(PerkRules.ATTR.Specs):Connect(function()
		stats = load() or stats
		zone = DefenseRules.readZone(instance:GetAttributes()) or zone
	end)
	local tower = instance
	local body = instance.PrimaryPart.CFrame
	local mode: Types.TargetMode = stats.target or "First"
	local alive = true
	local nextCheck, readyAt = 0, 0

	-- The target first, then every enemy its chain jumps to, with the jumps for clients.
	local function chainFrom(bodies: { EnemyService.EnemyBody }, target: EnemyService.EnemyBody)
		local hits, jumps = { target }, {}
		local range = stats.chain
		if not range then
			return hits, jumps
		end
		local candidates, eligible, start = {}, {}, 1
		for i, enemy in bodies do
			candidates[i] = candidate(enemy)
			eligible[i] = stats.chainNeeds == nil or EnemyService.hasStatus(enemy.instance, stats.chainNeeds)
			if enemy.instance == target.instance then
				start = i
			end
		end
		for _, hop in DefenseRules.chain(candidates, start, range, eligible) do
			table.insert(hits, bodies[hop[1]])
			table.insert(jumps, { center(bodies[hop[2]]), center(bodies[hop[1]]) })
		end
		return hits, jumps
	end

	-- Magnet Core: every enemy near `point`, but `skip`, is pulled toward it.
	local function pullTo(point: Vector3, skip: Folder?)
		local speed = stats.magnet
		if not speed then
			return
		end
		local credit = DefenseService.credit(tower)
		for _, enemy in EnemyService.snapshot() do
			local offset = enemy.position - point
			if
				enemy.instance ~= skip
				and Vector3.new(offset.X, 0, offset.Z).Magnitude <= Config.RICOCHET.magnetRadius
			then
				EnemyService.knock(enemy.instance, DefenseRules.pull(enemy.position, point, speed), credit)
			end
		end
	end

	-- One bounce landing on `enemy` where it is now, at `share` of a full hit.
	local function impact(enemy: EnemyService.EnemyBody, share: number)
		local position = EnemyService.getPosition(enemy.instance)
		if not alive or not position or DefenseService.off(tower, workspace:GetServerTimeNow()) then
			return
		end
		local moved = table.clone(enemy)
		moved.position = position
		DefenseService.strike(tower, DefenseRules.scaled(stats, share), body, zone, moved)
		pullTo(position, enemy.instance)
	end

	-- Hits `hits` where they are now, plus anyone within `splash` of the first; leaves the surface under it.
	-- A Daze during the windup cancels the shot.
	local function land(hits: { EnemyService.EnemyBody })
		if not alive or DefenseService.off(tower, workspace:GetServerTimeNow()) then
			return
		end
		local struck: { [Folder]: boolean } = {}
		local targetPosition: Vector3? = nil
		for _, enemy in hits do
			local position = EnemyService.getPosition(enemy.instance)
			if position and not struck[enemy.instance] then
				struck[enemy.instance] = true
				enemy = table.clone(enemy)
				enemy.position = position
				targetPosition = targetPosition or position
				DefenseService.strike(tower, stats, body, zone, enemy)
			end
		end
		local splash = stats.splash
		local first = targetPosition or hits[1].position
		if splash then
			for _, enemy in EnemyService.snapshot() do
				local offset = enemy.position - first
				local gap = Vector3.new(offset.X, 0, offset.Z).Magnitude - enemy.radius
				if not struck[enemy.instance] and gap <= splash then
					struck[enemy.instance] = true
					DefenseService.strike(tower, stats, body, zone, enemy)
				end
			end
		end
		DefenseService.leave(tower, stats, first)
		pullTo(first, hits[1].instance)
	end

	local connection = RunService.Heartbeat:Connect(function()
		local time = workspace:GetServerTimeNow()
		if time < nextCheck or time < readyAt or DefenseService.off(tower, time) then
			return
		end
		nextCheck = time + Config.DEFENSE_TICK
		local bodies = EnemyService.snapshot()
		local inRange: { EnemyService.EnemyBody } = {}
		local candidates: { DefenseRules.Candidate } = {}
		for _, enemy in bodies do
			if DefenseRules.contains(zone, enemy.position, enemy.radius) then
				table.insert(inRange, enemy)
				table.insert(candidates, candidate(enemy, stats.prey))
			end
		end
		local picks = DefenseRules.pickTargets(candidates, mode, body.Position, stats.volley or 1)
		if #picks == 0 then
			return
		end
		local target = inRange[picks[1]]
		local hits, jumps = chainFrom(bodies, target)
		for i = 2, #picks do
			local enemy = inRange[picks[i]]
			table.insert(hits, enemy)
			table.insert(jumps, { body.Position, center(enemy) })
		end
		local pierced: { [number]: boolean } = {}
		if (stats.pierce or 0) > 0 then
			local all, index = {}, {}
			for i, enemy in bodies do
				all[i] = candidate(enemy)
				index[enemy.instance] = i
			end
			for _, pick in picks do
				local shot = inRange[pick]
				for _, behind in DefenseRules.pierce(all, index[shot.instance], body.Position, stats.pierce or 0) do
					pierced[behind] = true
					table.insert(hits, bodies[behind])
					table.insert(jumps, { center(shot), center(bodies[behind]) })
				end
			end
		end
		-- Ricochet: the bounces after the first hit, each landing Config.RICOCHET.gap after the one before.
		if (stats.bounces or 0) > 0 or (stats.split or 0) > 0 then
			local all, start = {}, 1
			for i, enemy in bodies do
				all[i] = candidate(enemy)
				if enemy.instance == target.instance then
					start = i
				end
			end
			local falloff = stats.bounceFalloff or 1
			local path = DefenseRules.bouncePath(
				all,
				start,
				stats.bounces or 0,
				Config.RICOCHET.range,
				stats.split or 0,
				pierced
			)
			for _, bounce in path do
				local share = if bounce.fragment
					then falloff ^ (bounce.hop - 1) * Config.RICOCHET.splitDamage
					else falloff ^ bounce.hop
				table.insert(jumps, { center(bodies[bounce.from]), center(bodies[bounce.to]) })
				task.delay(stats.windup + bounce.hop * Config.RICOCHET.gap, impact, bodies[bounce.to], share)
			end
		end
		readyAt = time + DefenseService.cooldown(tower, stats)
		tower:SetAttribute(ATTR.Target, center(target))
		tower:SetAttribute(ATTR.Chain, DefenseRules.encodeChain(jumps))
		tower:SetAttribute(ATTR.FiredAt, time)
		if stats.windup > 0 then
			task.delay(stats.windup, land, hits)
		else
			land(hits)
		end
	end)

	return function()
		alive = false
		connection:Disconnect()
		upgraded:Disconnect()
		specialized:Disconnect()
	end
end
