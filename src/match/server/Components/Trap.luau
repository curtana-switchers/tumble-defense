--!strict
-- A trap fires once any enemy touches its zone (DefenseRules), then waits out its cooldown. Its hit lands after
-- the windup on every enemy in the zone by then (or its `targets` nearest the middle, large ones first with
-- `prefersLarge`; DefenseService.strike), and
-- leaves its surface under the zone. FiredAt tells clients to animate it. A Block with `damage` (Thorn Hedge) is a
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
local EnemyService = require(script.Parent.Parent.Services.EnemyService)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)

local ATTR = BuildRules.ATTR

local function inZone(zone: Types.Zone): { EnemyService.EnemyBody }
	local found = {}
	for _, body in EnemyService.snapshot() do
		if DefenseRules.contains(zone, body.position, body.radius) then
			table.insert(found, body)
		end
	end
	return found
end

-- The enemies in `zone` a hit lands on: all of them, or the `stats.targets` nearest its middle (large ones
-- first with `stats.prefersLarge`).
local function struck(zone: Types.Zone, stats: Types.DefenseStats): { EnemyService.EnemyBody }
	local found = inZone(zone)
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
		warn(`[Trap] {instance:GetFullName()} is not a placed defense`)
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
	local trap = instance
	local body = instance.PrimaryPart.CFrame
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

	local connection = RunService.Heartbeat:Connect(function()
		local time = workspace:GetServerTimeNow()
		if time < nextCheck or time < firedAt + cooldown * Config.JUGGLE_REARM or DefenseService.off(trap, time) then
			return
		end
		nextCheck = time + Config.DEFENSE_TICK
		local found = inZone(zone)
		if #found == 0 or (time < readyAt and not juggling(found)) then
			return
		end
		cooldown = DefenseService.cooldown(trap, stats)
		readyAt, firedAt = time + cooldown, time
		trap:SetAttribute(ATTR.FiredAt, time)
		task.delay(stats.windup, function()
			-- A Daze during the windup cancels the strike.
			if not alive or DefenseService.off(trap, workspace:GetServerTimeNow()) then
				return
			end
			for _, enemy in struck(zone, stats) do
				DefenseService.strike(trap, stats, body, zone, enemy)
			end
			DefenseService.leave(trap, stats, zone.cframe.Position)
		end)
	end)

	return function()
		alive = false
		connection:Disconnect()
		upgraded:Disconnect()
		specialized:Disconnect()
	end
end
