--!strict
-- Pure rules for the Summoning family: the attributes on a gnome (a Folder tagged TAG in ReplicatedStorage[FOLDER],
-- drawn by Components/Gnome), where a batch stands round its Hut and how a gnome walks.
local SummonRules = {}

SummonRules.TAG = "Gnome"
SummonRules.FOLDER = "Gnomes"
SummonRules.ATTR = table.freeze({
	Contract = "Contract",
	-- Its feet, every SUMMON.tick while it moves.
	Position = "Position",
	Hp = "Hp",
	MaxHp = "MaxHp",
	-- Server time of its last attack, and where that attack went (set first).
	AimAt = "AimAt",
	AttackAt = "AttackAt",
	-- Brawlers: server time of its last bonk (an attack that also knocked enemies back).
	BonkAt = "BonkAt",
	-- Lucky Charm: server time its last blessing ends (on a blessed gnome), and of its last blessing cast (on the
	-- Jinxer), with the blessing's reach (studs) on the Jinxer from its spawn.
	CharmUntil = "CharmUntil",
	CharmAt = "CharmAt",
	CharmRadius = "CharmRadius",
	-- Scatter Shot: its pebbles' shatter reach (studs, from its spawn). Sharp Stones: server time of its last
	-- sharp pebble (set before AttackAt).
	Scatter = "Scatter",
	CritAt = "CritAt",
	-- Iron Caps: the share of each blow its armor takes off (unset without it).
	Armor = "Armor",
	-- War Drums: how many other gnomes boost it now, 0 to 4 (unset without the thread).
	Beat = "Beat",
})

-- Where gnome `index` of `count` stands: evenly round `center`, `radius` studs out.
function SummonRules.spot(center: Vector3, index: number, count: number, radius: number): Vector3
	local angle = (index - 1) / math.max(count, 1) * 2 * math.pi
	return center + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
end

-- `from` moved at most `distance` studs over the floor plane toward `to`, stopping `stopAt` studs short of it.
function SummonRules.step(from: Vector3, to: Vector3, distance: number, stopAt: number): Vector3
	local offset = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	local gap = offset.Magnitude
	if gap <= stopAt or gap < 1e-3 then
		return from
	end
	return from + offset.Unit * math.min(distance, gap - stopAt)
end

return SummonRules
