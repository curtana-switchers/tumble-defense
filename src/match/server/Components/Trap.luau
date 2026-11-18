--!strict
-- A trap fires once any enemy touches its zone (DefenseRules; checked every Config.DEFENSE_TICK, or every frame
-- when `quick`), then waits out its cooldown. Its hit lands after
-- the windup on every enemy in the zone by then (or its `targets` nearest the middle, large ones first with
-- `prefersLarge`; DefenseService.strike; a `grip` claw picks them as it fires and hits those still in reach), and
-- leaves its surface under the zone. A `contact` trap (Spike Tiles, Tar Pit, Hot Coals) instead hits each enemy on it
-- on its own, as soon as it steps on and again every cooldown while it stays, and leaves its surface at most once
-- per cooldown; with `heat` (Hot Coals) each hit in a row on an enemy that stays on is stronger. One with `returns` (Chakram Launcher) hits whoever is in its zone again, its windup after the first
-- hit. FiredAt tells clients to animate it. One with `boltEvery` (Storm Cloud) strikes lightning on its
-- `boltEvery`th firing (or the next one with a Wet enemy in its zone): Config.BOLT_DELAY after the hit, `boltDamage`
-- of Shock on the Wet enemy there with the most HP, so Shock reactions apply; Target and BoltAt tell clients. A Block with `damage` (Thorn Hedge) is a
-- trap too: its zone is a thin ring round its body, so it pricks every enemy touching it, and it is off while Broken.
-- It re-arms after Config.JUGGLE_REARM of its cooldown for an enemy another defense is juggling, so enemies can
-- bounce back and forth between traps. Its modifiers (DefenseService) scale its cooldown (Jamming) and power; while
-- one switches it off (Dazed) it doesn't fire. An upgrade (Tier) reloads its stats and zone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local DefenseService = require(script.Parent.Parent.Services.DefenseService)
local FlowField = require(ReplicatedStorage.Shared.FlowField)
local EnemyService = require(script.Parent.Parent.Services.EnemyService)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)

local ATTR = BuildRules.ATTR
-- Studs off a claw's face its sight starts (DefenseStats.grip), clear of the wall it hangs on.
local SIGHT_OFF = 0.5

-- The enemies in `trap`'s `zone` it may hit from `sightFrom` (DefenseService.mayHit: no arena wall between, and in
-- the Practice Yard only its own lane), but airborne flyers with `skipsFlyers` (DefenseStats).
local function inZone(
	trap: Model,
	zone: Types.Zone,
	sightFrom: Vector3,
	skipsFlyers: boolean?
): { EnemyService.EnemyBody }
	local found = {}
	for _, body in EnemyService.snapshot() do
		-- Seen at its middle or its top: across a step's riser (FlowField.MAX_STEP) one of them clears it.
		if
			not (skipsFlyers and body.flying)
			and DefenseRules.contains(zone, body.position, body.radius)
			and (
				DefenseService.mayHit(trap, sightFrom, body.position + Vector3.new(0, body.radius, 0))
				or DefenseService.mayHit(trap, sightFrom, body.position + Vector3.new(0, 2 * body.radius, 0))
			)
		then
			table.insert(found, body)
		end
	end
	return found
end

-- The enemies in `zone` a hit lands on: all of them, or the `stats.targets` nearest its middle (large ones
-- first with `stats.prefersLarge`).
local function struck(
	trap: Model,
	zone: Types.Zone,
	stats: Types.DefenseStats,
	sightFrom: Vector3
): { EnemyService.EnemyBody }
	local found = inZone(trap, zone, sightFrom, stats.skipsFlyers)
	local targets = stats.targets
	if not targets or #found <= targets then
		return found
	end
	local positions, large = {}, {}
	for i, enemy in found do
		positions[i] = enemy.position
		large[i] = stats.prefersLarge == true and DefenseRules.isLarge(enemy.radius)
	end
	local picked = {}
	for _, i in DefenseRules.nearest(positions, zone.cframe.Position, targets, large) do
		table.insert(picked, found[i])
	end
	return picked
end

-- The stats a lightning bolt from a trap with `stats` hits with: `boltDamage` of plain Shock, no push.
local function boltOf(stats: Types.DefenseStats): Types.DefenseStats
	local bolt = table.clone(stats)
	bolt.element = "Shock"
	bolt.damage = stats.boltDamage or 0
	bolt.status, bolt.largeStatuses, bolt.extraStatus, bolt.stacks = nil, nil, nil, nil
	bolt.smallDamage, bolt.leaves = nil, nil
	bolt.knockback, bolt.lift, bolt.push = 0, 0, "None"
	return bolt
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
		warn(`[Trap] {instance:GetFullName()} is not a placed defense`)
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
	local trap = instance
	local body = instance.PrimaryPart.CFrame
	-- Where it sees enemies from (DefenseService.mayHit): a claw from just off its face, the rest from their zone's
	-- middle (it follows the zone on an upgrade).
	local clawEye = if foundStats.grip
		then body.Position + body.UpVector * (instance.PrimaryPart.Size.Y / 2 + SIGHT_OFF)
		else nil
	-- The zone's middle raised a step (FlowField.MAX_STEP): a floor zone's middle is 1 stud up, under a step's riser.
	local function eye(): Vector3
		return clawEye or zone.cframe.Position + Vector3.yAxis * FlowField.MAX_STEP
	end
	local alive = true
	local nextCheck, readyAt, firedAt = 0, 0, -math.huge
	-- The cooldown it last fired with (DefenseService.cooldown).
	local cooldown = stats.cooldown

	-- True when an enemy in `found` is mid-juggle from another defense.
	local function juggling(found: { EnemyService.EnemyBody }): boolean
		for _, enemy in found do
			if EnemyService.juggledByOther(enemy.instance, trap) then
				return true
			end
		end
		return false
	end

	-- Firings since its last lightning bolt.
	local charge = 0

	-- Strikes the Wet enemy in its zone with the most HP, if any. True when it struck.
	local function bolt(): boolean
		local best: EnemyService.EnemyBody? = nil
		for _, enemy in inZone(trap, zone, eye()) do
			if EnemyService.hasStatus(enemy.instance, "Wet") and (not best or enemy.hp > best.hp) then
				best = enemy
			end
		end
		if not best then
			return false
		end
		trap:SetAttribute(ATTR.Target, best.position + Vector3.new(0, best.radius, 0))
		trap:SetAttribute(ATTR.BoltAt, MatchClock.now())
		DefenseService.strike(trap, boltOf(stats), body, zone, best)
		return true
	end

	-- Counts a firing toward the next bolt and strikes once it is due (Config.BOLT_DELAY after the hit).
	local function charged()
		if not stats.boltEvery then
			return
		end
		charge += 1
		if charge < stats.boltEvery then
			return
		end
		MatchClock.delay(Config.BOLT_DELAY, function()
			if alive and not DefenseService.off(trap, MatchClock.now()) and bolt() then
				charge = 0
			end
		end)
	end

	-- Contact traps: when each enemy was last hit, and (with `heat`) its hits in a row since it stepped on.
	local hitAt: { [Folder]: number } = {}
	local streak: { [Folder]: number } = {}

	-- Its stats for the `hits`th hit in a row on one enemy, and true at full heat.
	local function heated(hits: number): (Types.DefenseStats, boolean)
		local heat, most = stats.heat, stats.heatMax
		if not heat or not most then
			return stats, false
		end
		local scale = math.min(1 + heat * (hits - 1), most)
		if scale == 1 then
			return stats, false
		end
		local hot = table.clone(stats)
		hot.damage *= scale
		return hot, scale >= most
	end

	-- A contact trap's tick: hits the enemies in `found` whose own cooldown is up (re-armed early mid-juggle).
	local function touch(found: { EnemyService.EnemyBody }, time: number)
		cooldown = DefenseService.cooldown(trap, stats)
		local on: { [Folder]: boolean } = {}
		for _, enemy in found do
			on[enemy.instance] = true
		end
		for enemy in streak do
			if not on[enemy] then
				streak[enemy] = nil
				-- Hot Feet: it walks off leaving burning footprints.
				if stats.hotFeet then
					DefenseService.footprints(trap, enemy, stats.hotFeet)
				end
			end
		end
		for enemy, last in hitAt do
			if time >= last + cooldown then
				hitAt[enemy] = nil
			end
		end
		local due: { Folder } = {}
		for _, enemy in found do
			local last = hitAt[enemy.instance]
			local rearmed = last
				and time >= last + cooldown * Config.JUGGLE_REARM
				and EnemyService.juggledByOther(enemy.instance, trap)
			if not last or rearmed then
				hitAt[enemy.instance] = time
				table.insert(due, enemy.instance)
			end
		end
		if #due == 0 then
			return
		end
		local spill = time >= readyAt
		if spill then
			readyAt = time + cooldown
		end
		firedAt = time
		trap:SetAttribute(ATTR.FiredAt, time)
		MatchClock.delay(stats.windup, function()
			if not alive or DefenseService.off(trap, MatchClock.now()) then
				return
			end
			local still = {}
			for _, enemy in inZone(trap, zone, eye()) do
				still[enemy.instance] = enemy
			end
			for _, target in due do
				local enemy = still[target]
				if enemy then
					local hits = (streak[target] or 0) + 1
					streak[target] = hits
					local hot, full = heated(hits)
					DefenseService.strike(trap, hot, body, zone, enemy)
					if full and stats.wildfire then
						DefenseService.wildfire(trap, enemy, stats.wildfire)
					end
				elseif hitAt[target] then
					-- Stepped off during the windup: hit it as soon as it's back.
					hitAt[target] = nil
				end
			end
			if spill then
				DefenseService.leave(trap, stats, zone.cframe.Position)
			end
		end)
	end

	local connection = RunService.Heartbeat:Connect(function()
		local time = MatchClock.now()
		local rearming = not stats.contact and time < firedAt + cooldown * Config.JUGGLE_REARM
		if time < nextCheck or rearming or DefenseService.off(trap, time) then
			return
		end
		nextCheck = if stats.quick then 0 else time + Config.DEFENSE_TICK
		local found = inZone(trap, zone, eye(), stats.skipsFlyers)
		if stats.contact then
			touch(found, time)
			return
		end
		if #found == 0 or (time < readyAt and not juggling(found)) then
			return
		end
		cooldown = DefenseService.cooldown(trap, stats)
		readyAt, firedAt = time + cooldown, time
		-- A claw picks whom it grabs as it fires and reaches for the first where it will be (Target, Grip).
		local grabbing = if stats.grip then struck(trap, zone, stats, eye()) else nil
		local first = grabbing and grabbing[1]
		if first then
			trap:SetAttribute(ATTR.Target, EnemyService.predict(first.instance, stats.windup) or first.position)
			trap:SetAttribute(ATTR.Grip, first.boss or (DefenseRules.isLarge(first.radius) and not stats.dragsLarge))
		end
		trap:SetAttribute(ATTR.FiredAt, time)
		MatchClock.delay(stats.windup, function()
			-- A Daze during the windup cancels the strike.
			if not alive or DefenseService.off(trap, MatchClock.now()) then
				return
			end
			local hits: { EnemyService.EnemyBody } = if grabbing then {} else struck(trap, zone, stats, eye())
			if grabbing then
				-- The ones it reached for, if still in reach.
				local reached = {}
				for _, enemy in inZone(trap, zone, eye(), stats.skipsFlyers) do
					reached[enemy.instance] = enemy
				end
				for _, enemy in grabbing do
					local now = reached[enemy.instance]
					if now then
						table.insert(hits, now)
					end
				end
			end
			local pulled: { Folder } = {}
			for _, enemy in hits do
				DefenseService.strike(trap, stats, body, zone, enemy)
				if stats.crunch and EnemyService.isKnocked(enemy.instance) then
					table.insert(pulled, enemy.instance)
				end
			end
			DefenseService.crunch(trap, stats, zone, pulled)
			DefenseService.leave(trap, stats, zone.cframe.Position)
			charged()
			-- Hover Blade: the blade stops at its flight's end and cuts around it before it comes back.
			local hover = stats.hover
			if hover then
				local point = (zone.cframe * CFrame.new(0, zone.size.Y / 2, 0)).Position
				for tick = 1, hover.ticks do
					MatchClock.delay(hover.seconds * tick / hover.ticks, function()
						if alive and not DefenseService.off(trap, MatchClock.now()) then
							DefenseService.hoverCut(trap, stats, body, zone, point)
						end
					end)
				end
			end
			if stats.returns then
				MatchClock.delay(stats.windup + (if hover then hover.seconds else 0), function()
					if not alive or DefenseService.off(trap, MatchClock.now()) then
						return
					end
					for _, enemy in struck(trap, zone, stats, eye()) do
						DefenseService.strike(trap, stats, body, zone, enemy)
					end
				end)
			end
		end)
	end)

	return function()
		alive = false
		connection:Disconnect()
		upgraded:Disconnect()
		specialized:Disconnect()
	end
end
