--!strict
-- Pure boss rules (Config.BOSSES; DESIGN: Bosses): which waves send the run's boss, its Mini's stats and each
-- size's attacks. Server and clients both use `stats`, so the body they size, pose and hit is the same.
-- Testable through MCP.
local Config = require(script.Parent.Config)
local Types = require(script.Parent.Types)

local BossRules = {}

BossRules.EVERY = 10
BossRules.MINI_BEFORE = 2

-- The boss wave `wave` of `count` sends, if any. A full run: the Full boss leads every EVERY-th wave (10, 20,
-- 30, ...) and its Mini the wave MINI_BEFORE before (8, 18, 28, ...). A short run given `sizes` (the sizes it allows):
-- the Full boss leads the last wave and its Mini the halfway one (with at least 4 waves, so the two stay apart).
function BossRules.waveBoss(wave: number, count: number, sizes: { Types.BossSize }?): Types.BossSize?
	local size: Types.BossSize? = nil
	if not sizes then
		local step = wave % BossRules.EVERY
		size = if step == 0 then "Full" elseif step == BossRules.EVERY - BossRules.MINI_BEFORE then "Mini" else nil
	elseif wave == count then
		size = "Full"
	elseif count >= 4 and wave == math.floor(count / 2) then
		size = "Mini"
	end
	if size and sizes and not table.find(sizes, size) then
		return nil
	end
	return size
end

-- A boss picked at random from Config.BOSS_ORDER (`roll` in [0, 1), default math.random()).
function BossRules.pick(roll: number?): Types.BossId
	local order = Config.BOSS_ORDER
	return order[math.floor((roll or math.random()) * #order) + 1] or order[1]
end

-- Which EVERY-wave block `wave` is in: 1 for waves 1-10, 2 for 11-20, ...
function BossRules.block(wave: number): number
	return math.max(1, math.ceil(wave / BossRules.EVERY))
end

-- The boss of block `block` (BossRules.block): Config.BOSS_ORDER in order, then `random()` (default BossRules.pick)
-- for each block past its end.
function BossRules.forBlock(block: number, random: (() -> Types.BossId)?): Types.BossId
	local fixed: Types.BossId? = Config.BOSS_ORDER[block]
	return fixed or if random then random() else BossRules.pick()
end

-- The stats of boss enemy `kind` (either phase) in `size`: the Mini is smaller, weaker, pays and hits the Core
-- for less, doesn't smash through Barricades and, in its first phase, is colored apart.
function BossRules.stats(kind: Types.EnemyKind, size: Types.BossSize): Types.EnemyStats
	local stats = Config.ENEMIES[kind]
	local boss = stats.boss and Config.BOSSES[stats.boss]
	if size == "Full" or not boss then
		return stats
	end
	local mini = boss.mini
	local result = table.clone(stats)
	result.maxHp = math.floor(stats.maxHp * mini.hp + 0.5)
	result.size *= mini.size
	result.reward = math.floor(stats.reward * mini.coins + 0.5)
	result.coreDamage = math.max(1, math.floor(stats.coreDamage * mini.coreDamage + 0.5))
	if kind == boss.kind then
		result.color = mini.color
	end
	result.smash = nil
	return result
end

-- The attacks a boss of `size` uses, in the order it prefers them; `dismounted` = in its second phase.
function BossRules.attacks(boss: Types.BossId, size: Types.BossSize, dismounted: boolean?): { Types.BossAttack }
	local stats = Config.BOSSES[boss]
	local dismount = stats.dismount
	if dismounted and dismount then
		return if size == "Mini" then dismount.miniAttacks else dismount.attacks
	end
	return if size == "Mini" then stats.mini.attacks else stats.attacks
end

-- The enemy kind a boss of `kind` comes back as when it falls (its dismount), if any.
function BossRules.nextPhase(kind: Types.EnemyKind): Types.EnemyKind?
	local id: Types.BossId? = Config.ENEMIES[kind].boss
	local dismount = id and Config.BOSSES[id].dismount
	return if dismount and dismount.kind ~= kind then dismount.kind else nil
end

-- Where a Mortar Barrage's shells land: one on each of `players` (ground points, nearest `from` first) within
-- the attack's `range`, up to `count`; the rest 3/4 to all of `spread` studs around them in turn (clear of the
-- aimed one's ring, so a player only takes one shell for standing still). `random` (default
-- math.random) gives numbers in [0, 1). Empty when no player is in range.
function BossRules.mortarTargets(
	players: { Vector3 },
	from: Vector3,
	stats: Types.BossAttackStats,
	random: (() -> number)?
): { Vector3 }
	local roll: () -> number = random or function()
		return math.random()
	end
	local near = {}
	for _, player in players do
		if Vector3.new(player.X - from.X, 0, player.Z - from.Z).Magnitude <= (stats.range or 0) then
			table.insert(near, player)
		end
	end
	table.sort(near, function(a, b)
		return (a - from).Magnitude < (b - from).Magnitude
	end)
	local targets = {}
	local count = stats.count or 1
	for i = 1, math.min(#near, count) do
		targets[i] = near[i]
	end
	local k = 0
	while #near > 0 and #targets < count do
		k += 1
		local around = near[(k - 1) % #near + 1]
		local angle = roll() * 2 * math.pi
		local gap = (0.75 + 0.25 * roll()) * (stats.spread or 0)
		table.insert(targets, around + Vector3.new(math.cos(angle), 0, math.sin(angle)) * gap)
	end
	return targets
end

-- Its name, as the HUD and its label show it.
function BossRules.displayName(boss: Types.BossId, size: Types.BossSize): string
	local stats = Config.BOSSES[boss]
	return if size == "Mini" then stats.mini.displayName else stats.displayName
end

-- How many of the Summon's HP shares (`at`, highest first) a drop from `before` to `after` (shares of max HP)
-- passes.
function BossRules.summonsDue(before: number, after: number, at: { number }): number
	local due = 0
	for _, share in at do
		if before > share and after <= share then
			due += 1
		end
	end
	return due
end

-- The far end of a Log Roll lane from `from` toward `target` (ground points), `range` studs long; nil when the
-- target is right on top of it.
function BossRules.laneEnd(from: Vector3, target: Vector3, range: number): Vector3?
	local flat = Vector3.new(target.X - from.X, 0, target.Z - from.Z)
	if flat.Magnitude < 1e-3 then
		return nil
	end
	return from + flat.Unit * range
end

-- How far along a lane from `from` to `to` the point nearest `point` is, and how far from the lane it is
-- (flat, studs).
function BossRules.alongLane(from: Vector3, to: Vector3, point: Vector3): (number, number)
	local lane = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local length = lane.Magnitude
	local offset = Vector3.new(point.X - from.X, 0, point.Z - from.Z)
	if length < 1e-3 then
		return 0, offset.Magnitude
	end
	local along = math.clamp(offset:Dot(lane / length), 0, length)
	return along, (offset - lane / length * along).Magnitude
end

-- A boulder's height above the straight line between its throw and landing, `t` (0..1) of the way: an arc
-- peaking at `peak` studs.
function BossRules.arc(t: number, peak: number): number
	return 4 * peak * t * (1 - t)
end

return BossRules
