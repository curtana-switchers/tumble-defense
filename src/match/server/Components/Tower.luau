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
-- Ricochet (`bounces`): instead the shot is a ball flying from it straight through its target, worked out as it
-- fires (DefenseRules.ricochetLegs, off the arena's walls and the Barricades): every enemy it passes through takes a
-- hit at that leg's share (`bounceFalloff` per bounce), once per leg, knocked along its flight; a hopping ball
-- (`ballHop`, Boulder Cannon) follows the floor instead (DefenseRules.ballTracks): it drops off ledges and into pits,
-- where it's gone, and passes over enemies shorter than it is high. At each wall bounce `splash` bursts and `magnet` pulls;
-- after the last, `split` fragments fan out. Chain carries the legs to clients.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local DefenseService = require(script.Parent.Parent.Services.DefenseService)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local EnemyService = require(script.Parent.Parent.Services.EnemyService)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)

local ATTR = BuildRules.ATTR
-- A rolling ball's wall check (castOver): studs per step, and how far over the floor it looks, just over the
-- highest step it climbs (FlowField.MAX_STEP).
local CAST_STEP = 2
local CAST_CLEAR = 2.1
-- Studs off its body's top a tower sees from, clear of the wall or floor it stands on.
local SIGHT_OFF = 0.5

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
	-- Its tier's stats with its owner's threads (PerkRules.specialize).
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
	-- Its stats and zone, reloaded on an upgrade or a new thread.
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
	-- Where it sees from (DefenseService.mayHit): just off its top, out of the wall for one on a wall.
	local eye = body.Position + body.UpVector * (instance.PrimaryPart.Size.Y / 2 + SIGHT_OFF)
	local mode: Types.TargetMode = stats.target or "First"
	local alive = true
	local nextCheck, readyAt = 0, 0

	-- True when it may hit `enemy` from `from` (its eye by default): no wall between, and its own Practice Yard lane.
	local function sees(enemy: EnemyService.EnemyBody, from: Vector3?): boolean
		return DefenseService.mayHit(tower, from or eye, center(enemy))
	end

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
			-- The chain stops at a wall.
			if not sees(bodies[hop[1]], center(bodies[hop[2]])) then
				break
			end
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
				EnemyService.knock(enemy.instance, DefenseRules.pull(enemy.position, point, speed), credit, true)
			end
		end
	end

	-- Ricochet balls in flight: their legs, when each starts (seconds after `at`), each leg's share of a hit, the
	-- enemies each leg has hit, how far along (seconds) it was last step, its speed, the wall bounces that have
	-- burst so far and how many legs end at a wall bounce.
	type Ball = {
		legs: { { Vector3 } },
		starts: { number },
		shares: { number },
		hit: { { [Folder]: boolean } },
		tracks: { DefenseRules.Track }?,
		at: number,
		last: number,
		speed: number,
		burst: number,
		bounces: number,
	}
	local balls: { Ball } = {}

	-- The wall a ball meets first between `from` and `to`: the arena's, or a standing Barricade's.
	local function cast(from: Vector3, to: Vector3): (Vector3?, Vector3?)
		local hit, normal = EnemyService.castWall(from, to)
		local best = if hit then (hit - from).Magnitude / math.max((to - from).Magnitude, 1e-3) else math.huge
		for _, blocker in DefenseService.blockers() do
			local share, face = DefenseRules.boxHit(from, to, blocker.cframe, blocker.size)
			if share and share < best then
				best, hit, normal = share, from:Lerp(to, share), face
			end
		end
		return hit, normal
	end

	-- `cast` for a ball rolling along the floor (`ballHop`): in short steps, each a little over the floor under it
	-- (the last floor over a pit or gap), so it climbs ramps and walkable steps and goes off ledges, but meets the
	-- higher walls.
	local function castOver(from: Vector3, to: Vector3): (Vector3?, Vector3?)
		local ground = DefenseRules.arenaBallGround()
		local radius = Config.RICOCHET.ballSize * stats.size / 2
		local offset = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
		local length = offset.Magnitude
		if length < 1e-3 then
			return nil, nil
		end
		local heading = offset / length
		local y, along = from.Y, 0
		while along < length do
			local step = math.min(CAST_STEP, length - along)
			local point = from + heading * along
			local floor = ground(point, y)
			if floor then
				y = floor + radius
			end
			local a = Vector3.new(point.X, y - radius + CAST_CLEAR, point.Z)
			local hit, normal = cast(a, a + heading * step)
			if hit then
				return Vector3.new(hit.X, from.Y, hit.Z), normal
			end
			along += step
		end
		return nil, nil
	end

	-- A wall bounce: Spray Shot bursts and Magnet Core pulls round `point`.
	local function bounceAt(point: Vector3, share: number)
		if not alive or DefenseService.off(tower, MatchClock.now()) then
			return
		end
		local splash = stats.splash
		if splash then
			local burst = DefenseRules.scaled(stats, share)
			for _, enemy in EnemyService.snapshot() do
				local offset = enemy.position - point
				if Vector3.new(offset.X, 0, offset.Z).Magnitude - enemy.radius <= splash then
					DefenseService.strike(tower, burst, body, zone, enemy)
				end
			end
		end
		pullTo(point)
	end

	-- Moves `ball` on to `time`, hitting every enemy its legs passed through since its last step. False once done.
	local function stepBall(ball: Ball, time: number): boolean
		local now = time - ball.at
		local radius = Config.RICOCHET.ballSize * stats.size / 2
		local done = true
		local bodies: { EnemyService.EnemyBody }? = nil
		for i, leg in ball.legs do
			local length = DefenseRules.legLength(leg)
			local from, to = ball.starts[i], ball.starts[i] + length / ball.speed
			if now < to then
				done = false
			end
			if ball.last < to and now > from and length > 1e-3 then
				local heading = Vector3.new(leg[2].X - leg[1].X, 0, leg[2].Z - leg[1].Z) / length
				local a = math.max(0, (ball.last - from) * ball.speed)
				local b = math.min(length, (now - from) * ball.speed)
				local p, q = leg[1] + heading * a, leg[1] + heading * b
				local list = bodies or EnemyService.snapshot()
				bodies = list
				local track = ball.tracks and ball.tracks[i]
				local push = DefenseRules.scaled(stats, ball.shares[i])
				if push.push ~= "None" then
					push.push = "Facing"
				end
				local facing = CFrame.lookAt(p, p + heading)
				for _, enemy in list do
					local feet = Vector3.new(enemy.position.X, p.Y, enemy.position.Z)
					-- A rolling or hopping ball passes over enemies shorter than its lift, and misses ones on
					-- another floor.
					local y = if track then DefenseRules.trackY(track, (feet - leg[1]):Dot(heading)) else nil
					if
						not ball.hit[i][enemy.instance]
						and EnemyRules.segmentGap(p, q, feet) <= enemy.radius + radius
						and (not y or (y - radius <= enemy.position.Y + enemy.radius * 2 and y + radius >= enemy.position.Y - 0.5))
						and not DefenseService.off(tower, time)
					then
						ball.hit[i][enemy.instance] = true
						DefenseService.strike(tower, push, facing, zone, enemy)
					end
				end
			end
			-- The wall at the end of a leg that bounces.
			if i <= ball.bounces and i > ball.burst and now >= to then
				ball.burst = i
				bounceAt(leg[2], ball.shares[i])
			end
		end
		ball.last = now
		return not done
	end

	-- A Ricochet shot at `target`, setting off from the tower as the windup ends; returns its legs for clients.
	local function launch(target: EnemyService.EnemyBody, time: number): { { Vector3 } }
		local aim = center(target)
		local from = Vector3.new(body.Position.X, aim.Y, body.Position.Z)
		-- Led to where the target will be when the ball gets there (windup, then the flight), so a ball fired across
		-- a corridor still meets a quick Goblin; twice, as the lead changes the flight.
		local speed = stats.ballSpeed or Config.RICOCHET.speed
		for _ = 1, 2 do
			local ahead = EnemyService.predict(target.instance, stats.windup + (aim - from).Magnitude / speed)
			if ahead then
				aim = ahead + Vector3.new(0, target.radius, 0)
			end
		end
		local direction = aim - from
		if Vector3.new(direction.X, 0, direction.Z).Magnitude < 1e-3 then
			direction = body.LookVector
		end
		local radius = Config.RICOCHET.ballSize * stats.size / 2
		local hopping = stats.ballHop ~= nil
		local legs, heading, walled = DefenseRules.ricochetLegs(
			from,
			direction,
			stats.bounces or 0,
			Config.RICOCHET.reach,
			radius,
			if hopping then castOver else cast
		)
		-- A hopping ball leaves the barrel straight at its target's feet (the first leg's line, from the tower's
		-- height: DefenseRules.ballTracks), then rolls and hops on along the floor. Into a pit, it's gone.
		if hopping then
			local first = legs[1]
			local reach = math.max(Vector3.new(aim.X - from.X, 0, aim.Z - from.Z).Magnitude, 1)
			local slope = (target.position.Y + radius - body.Position.Y) / reach
			local length = DefenseRules.legLength(first)
			first[1] = Vector3.new(first[1].X, body.Position.Y, first[1].Z)
			first[2] = Vector3.new(first[2].X, body.Position.Y + slope * length, first[2].Z)
			for k, track in DefenseRules.ballTracks(legs, stats, DefenseRules.arenaBallGround()) do
				if track.pitted then
					local leg = legs[k]
					leg[2] = leg[1] + (leg[2] - leg[1]) * (track.length / math.max(DefenseRules.legLength(leg), 1e-3))
					for _ = k + 1, #legs do
						table.remove(legs)
					end
					walled = false
					break
				end
			end
		end
		local falloff = stats.bounceFalloff or 1
		local shares, hit = {}, {}
		for i in legs do
			shares[i] = falloff ^ (i - 1)
			hit[i] = {}
		end
		-- Every leg but the last ends at a bounce; the last too when it ended at a wall.
		local bounces = if walled then #legs else #legs - 1
		-- A ball that fades in the open, not at a wall, doesn't split.
		if (stats.split or 0) > 0 and walled then
			local share = shares[#legs] * Config.RICOCHET.splitDamage
			local fragments = DefenseRules.splitLegs(
				legs[#legs][2],
				heading,
				stats.split or 0,
				Config.RICOCHET.splitSpread,
				Config.RICOCHET.splitReach,
				radius,
				cast
			)
			for _, fragment in fragments do
				table.insert(legs, fragment)
				table.insert(shares, share)
				table.insert(hit, {})
			end
		end
		table.insert(balls, {
			tracks = if hopping then DefenseRules.ballTracks(legs, stats, DefenseRules.arenaBallGround()) else nil,
			legs = legs,
			starts = DefenseRules.legStarts(legs, speed),
			shares = shares,
			hit = hit,
			at = time + stats.windup,
			last = 0,
			speed = speed,
			burst = 0,
			bounces = bounces,
		})
		return legs
	end

	-- Hits `hits` where they are now, plus anyone within `splash` of the first; leaves the surface under it.
	-- A Daze during the windup cancels the shot.
	local function land(hits: { EnemyService.EnemyBody })
		if not alive or DefenseService.off(tower, MatchClock.now()) then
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
				if not struck[enemy.instance] and gap <= splash and sees(enemy, first + Vector3.new(0, 1, 0)) then
					struck[enemy.instance] = true
					DefenseService.strike(tower, stats, body, zone, enemy)
				end
			end
		end
		DefenseService.leave(tower, stats, first)
		pullTo(first, hits[1].instance)
	end

	local connection = RunService.Heartbeat:Connect(function()
		local time = MatchClock.now()
		for i = #balls, 1, -1 do
			if time >= balls[i].at and not stepBall(balls[i], time) then
				table.remove(balls, i)
			end
		end
		if time < nextCheck or time < readyAt or DefenseService.off(tower, time) then
			return
		end
		nextCheck = time + Config.DEFENSE_TICK
		local bodies = EnemyService.snapshot()
		local inRange: { EnemyService.EnemyBody } = {}
		local candidates: { DefenseRules.Candidate } = {}
		for _, enemy in bodies do
			if DefenseRules.contains(zone, enemy.position, enemy.radius) and sees(enemy) then
				table.insert(inRange, enemy)
				table.insert(candidates, candidate(enemy, stats.prey))
			end
		end
		local picks = DefenseRules.pickTargets(candidates, mode, body.Position, stats.volley or 1)
		if #picks == 0 then
			return
		end
		local target = inRange[picks[1]]
		-- Ricochet: the ball does its own hitting as it flies.
		if (stats.bounces or 0) > 0 then
			readyAt = time + DefenseService.cooldown(tower, stats)
			tower:SetAttribute(ATTR.Target, center(target))
			tower:SetAttribute(ATTR.Chain, DefenseRules.encodeChain(launch(target, time)))
			tower:SetAttribute(ATTR.FiredAt, time)
			return
		end
		local hits, jumps = chainFrom(bodies, target)
		for i = 2, #picks do
			local enemy = inRange[picks[i]]
			table.insert(hits, enemy)
			table.insert(jumps, { body.Position, center(enemy) })
		end
		if (stats.pierce or 0) > 0 then
			local all, index = {}, {}
			for i, enemy in bodies do
				all[i] = candidate(enemy)
				index[enemy.instance] = i
			end
			for _, pick in picks do
				local shot = inRange[pick]
				for _, behind in DefenseRules.pierce(all, index[shot.instance], body.Position, stats.pierce or 0) do
					if not sees(bodies[behind]) then
						continue
					end
					table.insert(hits, bodies[behind])
					table.insert(jumps, { center(shot), center(bodies[behind]) })
				end
			end
		end
		readyAt = time + DefenseService.cooldown(tower, stats)
		tower:SetAttribute(ATTR.Target, center(target))
		tower:SetAttribute(ATTR.Chain, DefenseRules.encodeChain(jumps))
		tower:SetAttribute(ATTR.FiredAt, time)
		if stats.windup > 0 then
			MatchClock.delay(stats.windup, land, hits)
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
