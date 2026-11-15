--!strict
-- Endless (DESIGN: Endless; Config.ENDLESS; user 2026-11-13). Pure logic. A run goes from campaign map to campaign map,
-- one leg per map on its own match server, until the team loses. A run visits the maps its leader owns and has
-- cleared on the last stage when it starts (`maps`, carried in the run). The route is a loop of those maps by group
-- (Config.MAP_GROUPS: easy first), each group's maps in an order shuffled from the run's seed and the loop's number,
-- so a run's legs are known from its seed alone. Each leg climbs a stage; past the last, enemy HP climbs instead.
-- Its boards rank waves cleared, solo and team apart (`boardKey`). Lists are sorted before shuffling (never table
-- order).
local Config = require(script.Parent.Config)
local EmblemRules = require(script.Parent.EmblemRules)
local MapRules = require(script.Parent.MapRules)
local PerkRules = require(script.Parent.PerkRules)
local Types = require(script.Parent.Types)
local Validate = require(script.Parent.Validate)

local ENDLESS = Config.ENDLESS

local EndlessRules = {}

-- MatchState attributes: the leg an Endless match plays (nil off Endless), the waves the legs before cleared, and,
-- once this leg is cleared, the next leg's map (the end screen's "Next: ..." while the team travels). Offer: true
-- after a won last-stage run whose leader has Endless open (the end screen's Endless button, RequestEndChoice).
EndlessRules.ATTR = table.freeze({
	Leg = "EndlessLeg",
	Waves = "EndlessWaves",
	Next = "EndlessNext",
	Offer = "EndlessOffer",
})

-- The most legs a run may note (well past any team's reach; keeps the numbers sane).
local MAX_LEG = 1000
local MAX_PLAYERS = Config.SURVIVAL_MAX_PLAYERS
local BUFF_KINDS = { "Speed", "Damage", "Resistance", "Regen" }

-- The campaign maps in `maps`, of each group, in Config.MAP_GROUPS order, each list sorted by id.
local function groups(maps: { string }): { { string } }
	local lists: { { string } } = {}
	for index, group in Config.MAP_GROUPS do
		local ids = {}
		for _, info in MapRules.campaign() do
			if info.group == group and table.find(maps, info.id) then
				table.insert(ids, info.id)
			end
		end
		table.sort(ids)
		lists[index] = ids
	end
	return lists
end

-- The maps a run led by a player with `progress` and bought maps `owned` visits (user 2026-11-14: Endless is its own
-- progression): every campaign map they own and have cleared on the last stage, in campaign order.
function EndlessRules.maps(progress: EmblemRules.Progress, owned: { string }): { string }
	local maps = {}
	for _, info in MapRules.campaign() do
		if EmblemRules.isOpen(owned, info.id) and EmblemRules.entry(progress, info.id).cleared >= #Config.STAGES then
			table.insert(maps, info.id)
		end
	end
	return maps
end

-- Whether a player with `progress` and `owned` opens Endless: at least one map for it (EndlessRules.maps).
function EndlessRules.isOpen(progress: EmblemRules.Progress, owned: { string }): boolean
	return #EndlessRules.maps(progress, owned) > 0
end

-- Loop `loop` (from 0) of run `seed`'s route through `maps`: each once, by group, each group shuffled.
function EndlessRules.route(seed: number, loop: number, maps: { string }): { string }
	local route = {}
	for index, ids in groups(maps) do
		local random = Random.new(seed * 31 + loop * 104729 + index * 7919)
		for i = #ids, 2, -1 do
			local j = random:NextInteger(1, i)
			ids[i], ids[j] = ids[j], ids[i]
		end
		table.move(ids, 1, #ids, #route + 1, route)
	end
	return route
end

-- Leg `leg` (from 1) of `run` (its seed and maps): its map, stage and extra enemy HP (1 up to the last stage).
function EndlessRules.leg(run: { seed: number, maps: { string } }, leg: number): Types.EndlessLeg
	local count = #EndlessRules.route(run.seed, 0, run.maps)
	assert(count > 0, "No map for Endless")
	local loop, at = (leg - 1) // count, (leg - 1) % count + 1
	local climb = ENDLESS.firstStage + (leg - 1) * ENDLESS.stageStep
	local last = #Config.STAGES
	return {
		leg = leg,
		map = EndlessRules.route(run.seed, loop, run.maps)[at],
		stage = math.clamp(climb, 1, last),
		hp = 1 + ENDLESS.overHp * math.max(0, climb - last),
	}
end

-- A new run's first leg, from `seed`, through `maps` (EndlessRules.maps of its leader).
function EndlessRules.new(seed: number, maps: { string }): Types.EndlessRun
	return {
		seed = seed,
		maps = table.clone(maps),
		leg = 1,
		waves = 0,
		score = 0,
		team = false,
		dares = {},
		carry = {},
	}
end

-- The Endless board's key, `team` or solo (an on-demand board, Common.Leaderboards).
function EndlessRules.boardKey(team: boolean): string
	return `Endless_{if team then "Team" else "Solo"}`
end

local isPerk = Validate.oneOf(PerkRules.IDS)
local isPerkList = Validate.array(isPerk, 64)
local isRun = Validate.struct({
	seed = Validate.integer(0, 2 ^ 31),
	-- Optional: a note from a server of the build before 0.8.2.0 has none (every campaign map then).
	maps = Validate.optional(Validate.array(Validate.string(64), 64)),
	leg = Validate.integer(1, MAX_LEG),
	waves = Validate.integer(0, MAX_LEG * 64),
	score = Validate.integer(0, 2 ^ 40),
	-- Optional: a note from a server of the build before 0.6.19.0 has none.
	team = Validate.optional(Validate.boolean()),
	dares = isPerkList,
	carry = Validate.map(
		Validate.string(20),
		Validate.struct({
			coins = Validate.integer(0, 2 ^ 31),
			perks = Validate.struct({
				threads = isPerkList,
				specs = Validate.map(Validate.string(40), isPerkList, 64),
				boons = isPerkList,
			}),
			buffs = Validate.array(
				Validate.struct({
					source = Validate.string(60),
					kind = Validate.oneOf(BUFF_KINDS),
					value = Validate.number(-10, 10),
				}),
				32
			),
			boots = Validate.boolean(),
			autoRepair = Validate.optional(Validate.boolean()),
		}),
		MAX_PLAYERS
	),
})

-- `data` as a fresh EndlessRun, or nil unless it is one a match server could have noted.
function EndlessRules.parse(data: unknown): Types.EndlessRun?
	if not isRun(data) then
		return nil
	end
	local raw = data :: Types.EndlessRun
	local carry: { [string]: Types.EndlessCarry } = {}
	for key, own in raw.carry do
		local specs: { [string]: { Types.PerkId } } = {}
		for form, perks in own.perks.specs do
			specs[form] = table.clone(perks)
		end
		local buffs = {}
		for i, buff in own.buffs do
			buffs[i] = table.clone(buff)
		end
		carry[key] = {
			coins = own.coins,
			perks = { threads = table.clone(own.perks.threads), specs = specs, boons = table.clone(own.perks.boons) },
			buffs = buffs,
			boots = own.boots,
			autoRepair = own.autoRepair,
		}
	end
	-- Known campaign maps only; none left (an old note, or maps a newer build added) plays every campaign map.
	local maps = {}
	for _, info in MapRules.campaign() do
		if raw.maps == nil or table.find(raw.maps, info.id) then
			table.insert(maps, info.id)
		end
	end
	if #maps == 0 then
		for _, info in MapRules.campaign() do
			table.insert(maps, info.id)
		end
	end
	return {
		seed = raw.seed,
		maps = maps,
		leg = raw.leg,
		waves = raw.waves,
		score = raw.score,
		team = raw.team == true,
		dares = table.clone(raw.dares),
		carry = carry,
	}
end

return EndlessRules
