--!strict
-- The Weekly Challenge (DESIGN: Weekly Challenge; Config.CHALLENGE). Pure logic. Each UTC week (from Monday,
-- `week`) `roll` makes that week's run from its number alone, so every server agrees without saving it:
-- the campaign maps in turn, then from a Random seeded by the week a stage, a weapon, the traps and the Dares. Lists
-- are sorted before drawing (never table order). Adding a map or form changes the weeks after it lands, and the
-- current one too: ship such changes near a Monday. Its boards rank a run's score per week, solo and team apart
-- (`boardKey`).
local Config = require(script.Parent.Config)
local LoadoutRules = require(script.Parent.LoadoutRules)
local MapRules = require(script.Parent.MapRules)
local Types = require(script.Parent.Types)
local WeaponRules = require(script.Parent.WeaponRules)

local CHALLENGE = Config.CHALLENGE

local ChallengeRules = {}

-- MatchState attribute: the week a Weekly Challenge run plays (nil off one).
ChallengeRules.ATTR = "Challenge"
-- Player attribute: the last week whose bonus they were paid (lobby and match, from the profile).
ChallengeRules.CLAIMED_ATTR = "ChallengeClaimed"

local SURFACES: { Types.GridSurface } = { "Floor", "Wall", "Ceiling" }

-- Every Dare, by name.
local dareIds: { Types.PerkId } = {}
for id, stats in Config.PERKS do
	if stats.kind == "Dare" then
		table.insert(dareIds, id)
	end
end
table.sort(dareIds)

-- Weapons a week may hand out: all but the bare fists, in picker order.
local weaponIds: { Types.WeaponId } = {}
for _, id in WeaponRules.IDS do
	if id ~= Config.DEFAULT_WEAPON then
		table.insert(weaponIds, id)
	end
end

assert(CHALLENGE.stages.from >= 1 and CHALLENGE.stages.to <= #Config.STAGES, "Config.CHALLENGE.stages out of range")
assert(CHALLENGE.stages.from <= CHALLENGE.stages.to, "Config.CHALLENGE.stages runs backwards")
assert(CHALLENGE.traps >= 4 and CHALLENGE.traps <= Config.LOADOUT_SLOTS, "Config.CHALLENGE.traps: 4 to the slots")
assert(CHALLENGE.dares <= #dareIds, "Config.CHALLENGE.dares: more than there are Dares")
assert(#weaponIds > 0, "No weapon for the Weekly Challenge")

local DAY = 86400
local WEEK = 7 * DAY
-- Unix time 0 was a Thursday: weeks start 3 days later, on Mondays.
local MONDAY = 3 * DAY

-- The UTC week (from Monday) of unix time `time`, and seconds until the next starts.
function ChallengeRules.week(time: number): (number, number)
	local shifted = time + MONDAY
	return shifted // WEEK, WEEK - shifted % WEEK
end

-- A random entry of `list` that `allowed` takes and `taken` doesn't hold, or nil.
local function draw<T>(list: { T }, random: Random, taken: { T }, allowed: ((T) -> boolean)?): T?
	local free = {}
	for _, item in list do
		if not table.find(taken, item) and (allowed == nil or allowed(item)) then
			table.insert(free, item)
		end
	end
	return if #free > 0 then free[random:NextInteger(1, #free)] else nil
end

-- Week `week`'s run. Its traps are in build menu order.
function ChallengeRules.roll(week: number): Types.ChallengeWeek
	local maps = MapRules.campaign()
	assert(#maps > 0, "No campaign map for the Weekly Challenge")
	local random = Random.new(week * 7919 + 101)
	local map = maps[week % #maps + 1].id
	local stage = random:NextInteger(CHALLENGE.stages.from, CHALLENGE.stages.to)
	local weapon = weaponIds[random:NextInteger(1, #weaponIds)]
	local pool = LoadoutRules.SANDBOX_TRAPS
	local traps: { Types.DefenseId } = {}
	local function add(allowed: ((Types.DefenseId) -> boolean)?)
		local id = draw(pool, random, traps, allowed)
		if id then
			table.insert(traps, id)
		end
	end
	-- A Tower, then a trap for each surface, so every week can build on floors, walls and ceilings.
	add(function(id)
		return Config.DEFENSES[id].kind == "Tower"
	end)
	for _, surface in SURFACES do
		add(function(id)
			return table.find(Config.DEFENSES[id].surfaces, surface) ~= nil
		end)
	end
	while #traps < CHALLENGE.traps and #traps < #pool do
		add()
	end
	table.sort(traps, function(a, b)
		return Config.DEFENSES[a].order < Config.DEFENSES[b].order
	end)
	local dares: { Types.PerkId } = {}
	while #dares < CHALLENGE.dares do
		table.insert(dares, draw(dareIds, random, dares) :: Types.PerkId)
	end
	return { week = week, map = map, stage = stage, weapon = weapon, traps = traps, dares = dares }
end

-- The stage's own Dares, then the week's.
function ChallengeRules.allDares(info: Types.ChallengeWeek): { Types.PerkId }
	local stageDares = Config.STAGES[info.stage].dares
	local all = table.clone(stageDares) :: { Types.PerkId }
	table.move(info.dares, 1, #info.dares, #all + 1, all)
	return all
end

-- Dares as players read them, each once with its stacks: "Ironclad ×2, Shieldwall, Glowing".
function ChallengeRules.dareText(dares: { Types.PerkId }): string
	local order: { Types.PerkId } = {}
	local counts: { [string]: number } = {}
	for _, perk in dares do
		if not counts[perk] then
			table.insert(order, perk)
		end
		counts[perk] = (counts[perk] or 0) + 1
	end
	local parts = {}
	for _, perk in order do
		local name = Config.PERKS[perk].displayName
		table.insert(parts, if counts[perk] > 1 then `{name} ×{counts[perk]}` else name)
	end
	return table.concat(parts, ", ")
end

-- The key of week `week`'s board (`team`: parties of 2 or more, else solo): its attribute on the lobby's
-- LeaderboardRules.FOLDER, and its store's name after "Leaderboard_".
function ChallengeRules.boardKey(week: number, team: boolean): string
	return `Challenge_W{week}_{if team then "Team" else "Solo"}`
end

-- Time left as players read it: "3d 4h", "5h 12m", "9m".
function ChallengeRules.timeLeft(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local days, hours, minutes = seconds // 86400, seconds % 86400 // 3600, seconds % 3600 // 60
	if days > 0 then
		return `{days}d {hours}h`
	elseif hours > 0 then
		return `{hours}h {minutes}m`
	end
	return `{math.max(minutes, 1)}m`
end

-- Whether a player whose bonus was last paid in week `claimed` is paid it for a win in week `week`.
function ChallengeRules.bonusDue(claimed: number?, week: number): boolean
	return (claimed or 0) ~= week
end

return ChallengeRules
