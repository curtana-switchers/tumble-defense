--!strict
-- Placing, upgrading and selling defenses on the arena's grids (BuildRules), in the build and combat phases; a placed one takes Config.BUILD_TIME to build and a sold one Config.SELL_TIME to come down, doing nothing meanwhile. Only traps in
-- the player's loadout, and ones that are `always` there (Barricade), can be placed (LoadoutService); `line` ones also
-- as a whole line (RequestPlaceLine, BuildRules.line). Placing
-- and upgrading (UpgradeRules: Tier and Zone change) spend coins (EconomyService); selling refunds part
-- of all that was spent, less its repair cost, or all of it in the build phase it was placed in (Fresh, until
-- `settle`). Anyone may upgrade or repair any; a sale is for the owner or, once they left, anyone, and every teammate
-- who paid for upgrades on it gets their share back (BuildRules.refundShares; ATTR.Paid). Blocking defenses (`blocks`) reroute enemies (RouteService); closed ones (not `smashable`) are refused
-- where they would seal every route.
-- Mounts (`mount`: Stone Wall, Canopy) give traps wall or ceiling grids where the map has none: placing one adds
-- its face grids (BuildRules.mountFaces, ATTR.Grids), selling it drops them and sells the traps standing
-- on it with it, each for its owner. It takes damage like any defense; while it is broken its grids are shut and the defenses on it are off
-- (ATTR.Unmounted) until it is repaired.
-- Grids reach clients as ReplicatedStorage[BuildRules.FOLDER] attributes, mount grids as they come and go; placed defenses are Models in
-- Workspace[BuildRules.DEFENSES_FOLDER] with BuildRules.ATTR, tagged DefenseRules.TAG and their kind, which
-- binds their behavior (Components/Trap, Components/Tower; a Block with `damage` is also a Trap, pricking enemies
-- that touch it; hits go through `strike`, surfaces left behind through
-- `leave`). A defense's Specs (its owner's threads for its form, PerkService) change its stats in
-- the components (PerkRules.specialize) and here, its zone and max HP too. `nearTrap` finds working traps
-- (Finisher's Momentum). Every change to a defense's cooldown or power is a defense modifier by source (`modify`,
-- or `modifyAll` for every defense: Overclock; ModifierRules), read through `cooldown`, `off` and `strike`. Enemies that attack defenses find them through `targets` (never blocking ones)
-- (EnemyService.setDefenses) and `attacked` handles the hit: most are Dazed (`daze`), a "Dazed" modifier that
-- switches it off for Config.DEFENSE_DAZE_TIME (DazedUntil for clients); a `smashable` one (Thorn Hedge) takes the
-- damage. Durability: every defense has HP (UpgradeRules), also lost to explosions (`blast`: boss attacks) and a
-- smashing boss's blows (`smash`, at any of the `blockers` its route goes through). At 0 it
-- falls over (Broken): off, no body, no route block, no upgrades, until a repair (`repair`, RequestRepairDefense:
-- paid up front, HP climbs back over BuildRules.repairTime; a broken one stands up when it ends, unless a closed
-- one would now seal every route, which refunds it; `repairAll` fixes all of a player's own at once, the Repair All
-- product, or for nothing with the shop's Repair Kit). A Barricade Bundle (`giveFreeBarricades`) makes a player's
-- next Barricades free (ShopRules.ATTR.FreeBarricades). When a build phase starts, `restore` raises standing ones
-- to Config.DEFENSE_RESTORE of their max HP.
-- Breakable blocking ones that stand are `walls`, which stop walking enemies. Every Config.AURA_TICK the Jamming auras
-- over each defense (EnemyService.cooldownAt) set its "Jamming" cooldown modifier (Jam for clients).
-- In Studio, ServerStorage.DebugDazeDefense (BindableEvent: defense Model) Dazes one and
-- ServerStorage.DebugModifyDefense (defense, source, cooldown, power, seconds) adds a modifier and
-- ServerStorage.DebugPlaceDefense (player, id, grid, x, z, rotation) places one anywhere it fits, free, and
-- ServerStorage.DebugDamageDefense (defense, amount) takes HP off one and ServerStorage.DebugClearDefenses removes them
-- all, for tests.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local CheckpointService = require(script.Parent.CheckpointService)
local Config = require(ReplicatedStorage.Shared.Config)
local Cosmetics = require(ServerScriptService.Common.Cosmetics)
local DefenseModel = require(ReplicatedStorage.Shared.DefenseModel)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local EconomyService = require(script.Parent.EconomyService)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local EnemyService = require(script.Parent.EnemyService)
local FlowField = require(ReplicatedStorage.Shared.FlowField)
local FormLevels = require(ServerScriptService.Common.FormLevels)
local LoadoutService = require(script.Parent.LoadoutService)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local ModifierRules = require(ReplicatedStorage.Shared.ModifierRules)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local PerkService = require(script.Parent.PerkService)
local PlayerService = require(script.Parent.PlayerService)
local PracticeRules = require(ReplicatedStorage.Shared.PracticeRules)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local RouteService = require(script.Parent.RouteService)
local StatsService = require(script.Parent.StatsService)
local SurfaceService = require(script.Parent.SurfaceService)
local Types = require(ReplicatedStorage.Shared.Types)
local ShopRules = require(ReplicatedStorage.Shared.ShopRules)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)
local Validate = require(ReplicatedStorage.Shared.Validate)
local WeaponService = require(ServerScriptService.Common.WeaponService)

local ATTR = BuildRules.ATTR

local DefenseService = {}

local folder = Instance.new("Folder")
folder.Name = BuildRules.DEFENSES_FOLDER

local grids: { Types.Grid } = {}
-- The floor top at or under a point (RouteService.groundAt).
local groundAt: (point: Vector3) -> number = function(_point: Vector3)
	return 0
end
-- Cell key -> the defense covering it.
local occupied: { [string]: Model } = {}
-- Every standing defense's body, and the same as a list (built on use, cleared when `placed` changes).
local placed: { [Model]: Types.DefenseBody } = {}
-- Defenses still building (Config.BUILD_TIME): they stand but do nothing.
local building: { [Model]: boolean } = {}
-- Sold defenses coming down (Config.SELL_TIME): they still stand and block, but do nothing.
local selling: { [Model]: true } = {}
-- Whether the match is in its build phase for a player (`start`'s canBuild).
local inBuildPhase: (player: Player) -> boolean = function(_player)
	return true
end
local placedList: { Types.DefenseBody }? = nil
-- The ones enemies may hit in reach (`targets`), cleared with placedList.
local targetList: { Types.DefenseBody }? = nil
-- Each standing defense's modifiers by source.
local modifiers: { [Model]: { [string]: ModifierRules.DefenseModifier } } = {}
-- Each defense's stats credit (DefenseService.credit), made on first use.
local credits: { [Model]: Types.Credit } = setmetatable({}, { __mode = "k" }) :: any
-- How many enemies each `statusCycle` defense has hit so far.
local statusTurns: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
-- Modifiers on every defense, by source (`modifyAll`, Overclock): defenses placed later get them too.
local teamModifiers: { [string]: ModifierRules.DefenseModifier } = {}
-- Defenses with `hp` that have fallen over, and the standing breakable blocking ones as a list (built on use,
-- cleared when either changes).
local broken: { [Model]: true } = {}
-- Defenses that struck an enemy since the last `settle` (a wave's start), for the game tips (TipService).
local struck: { [Model]: true } = setmetatable({}, { __mode = "k" }) :: any
-- Defenses standing at the last `settle`: one placed after it (in the Perk phase) hasn't fought a wave yet.
local fought: { [Model]: true } = setmetatable({}, { __mode = "k" }) :: any
local wallList: { Types.DefenseBody }? = nil
-- Every standing blocking one as a list (`blockers`), cleared with wallList.
local blockerList: { Types.DefenseBody }? = nil
-- Repairs under way: who paid what, when it ends, HP per second and the fraction of a point not yet added.
-- `missing`: the HP it had to climb back.
type Repair = { player: Player, cost: number, missing: number, endsAt: number, rate: number, carry: number }
local repairs: { [Model]: Repair } = {}
-- UserId -> Barricades that player may still place for nothing (kept through a rejoin).
local freeBarricades: { [number]: number } = {}
-- Barricades placed for nothing (a Barricade Bundle): undoing one (a Fresh sale) gives it back.
local gifted: { [Model]: true } = {}
-- Defenses built under `limitTo` (the Practice Yard): the area their owner built them in, which they hit nothing outside.
local laneOf: { [Model]: Types.Box } = setmetatable({}, { __mode = "k" }) :: any
-- Mounts (stats.mount): the grids each one's faces give (after the arena's own, 1..arenaGridCount), and each such
-- grid's mount. A sold mount's indices are freed and reused (gridCount: the highest used). `buildState` carries the
-- grids to clients; `noBuildBoxes` keep their cells inside NoBuild markers blocked.
local mountGrids: { [Model]: { number } } = {}
local gridMount: { [number]: Model } = {}
local freeGrids: { number } = {}
local arenaGridCount = 0
local gridCount = 0
local buildState: Folder? = nil
local noBuildBoxes: { Types.Box } = {}
-- The map parts mounts can't stand in (BuildRules.hitsMap).
local mapSolids: Types.SolidIndex = BuildRules.mapSolids({})

-- Publishes grid `index` to clients (BuildRules.gridAttr...), or clears it when there is none.
local function publishGrid(index: number)
	local state = buildState
	if not state then
		return
	end
	local grid = grids[index]
	state:SetAttribute(BuildRules.gridAttr(index), grid and grid.cframe)
	state:SetAttribute(BuildRules.gridSizeAttr(index), grid and grid.size)
	state:SetAttribute(BuildRules.gridBlockedAttr(index), grid and BuildRules.encodeBlocked(grid))
	state:SetAttribute(BuildRules.gridHolesAttr(index), grid and BuildRules.encodeBlocked(grid, true))
	state:SetAttribute(BuildRules.gridTopAttr(index), if grid and grid.top then true else nil)
end

-- Blocks a mount's grid cells: all of them while it is `shut` (broken or being sold), else just NoBuild ones.
local function shutMount(mount: Model, shut: boolean)
	local indices: { number } = mountGrids[mount] or {}
	for _, index in indices do
		local grid = grids[index]
		if grid then
			grid.blocked = nil
			BuildRules.block({ grid }, noBuildBoxes)
			if shut then
				local blocked: { [string]: true } = {}
				local columns, rows = BuildRules.cellCount(grid)
				for x = 0, columns - 1 do
					for z = 0, rows - 1 do
						blocked[`{x}_{z}`] = true
					end
				end
				grid.blocked = blocked
			end
			publishGrid(index)
		end
	end
end

-- The mount `defense` stands on, if any.
local function mountOf(defense: Model): Model?
	local index = defense:GetAttribute(ATTR.Grid)
	return if typeof(index) == "number" then gridMount[index] else nil
end

-- The defenses standing on `mount`'s faces.
local function trapsOn(mount: Model): { Model }
	local traps = {}
	for defense in placed do
		if mountOf(defense) == mount then
			table.insert(traps, defense)
		end
	end
	return traps
end

-- Switches the defenses on `mount`'s faces off while it is broken (`down`), and back on.
local function unmount(mount: Model, down: boolean)
	for defense in placed do
		if mountOf(defense) == mount then
			defense:SetAttribute(ATTR.Unmounted, if down then true else nil)
			local list = modifiers[defense]
			local source = "Unmounted"
			if list and down then
				list[source] = { off = true }
			elseif list then
				list[source] = nil
			end
		end
	end
end

-- Flyers climb over every Stone Wall (EnemyService.setOverfly): their bodies, after one comes or goes.
local function updateOverfly()
	local walls: { Types.Overfly } = {}
	for mount in mountGrids do
		local id = mount:GetAttribute(ATTR.Defense)
		local stats = if typeof(id) == "string" then Config.DEFENSES[id] else nil
		local body = placed[mount]
		if stats and stats.mount == "Wall" and body then
			table.insert(walls, {
				cframe = body.cframe * CFrame.new(0, body.size.Y / 2, 0),
				size = body.size,
			})
		end
	end
	EnemyService.setOverfly(walls)
end

-- Gives a newly placed mount its grids (`place` checked there are indices free).
local function addMountGrids(mount: Model, stats: Types.DefenseStats, cframe: CFrame, size: Vector3)
	local faces = BuildRules.mountFaces(stats, cframe, size)
	local indices: { number } = {}
	for _, face in faces do
		local reused = table.remove(freeGrids)
		if not reused then
			gridCount += 1
		end
		local index: number = reused or gridCount
		local grid = BuildRules.newGrid(face.cframe, face.size)
		-- A Stone Wall's roof (Config.WALL_TOP_FAMILIES).
		grid.top = if stats.mount == "Wall" and grid.surface == "Floor" then true else nil
		BuildRules.block({ grid }, noBuildBoxes)
		grids[index] = grid
		gridMount[index] = mount
		table.insert(indices, index)
		publishGrid(index)
	end
	mountGrids[mount] = indices
	mount:SetAttribute(ATTR.Grids, BuildRules.encodeGrids(indices))
	updateOverfly()
end

-- Frees a mount's grids for reuse.
local function dropMountGrids(mount: Model)
	local indices: { number } = mountGrids[mount] or {}
	for _, index in indices do
		grids[index] = nil
		gridMount[index] = nil
		table.insert(freeGrids, index)
		publishGrid(index)
	end
	if mountGrids[mount] then
		mountGrids[mount] = nil
		updateOverfly()
	end
end

local function showFree(player: Player)
	local count = freeBarricades[player.UserId]
	player:SetAttribute(ShopRules.ATTR.FreeBarricades, if count and count > 0 then count else nil)
end

-- Whether `player` places `id` for nothing now (a Barricade Bundle).
local function freeFor(player: Player, id: Types.DefenseId): boolean
	return id == "Barricade" and (freeBarricades[player.UserId] or 0) > 0
end

-- Lets `player` place `count` more Barricades for nothing.
function DefenseService.giveFreeBarricades(player: Player, count: number)
	freeBarricades[player.UserId] = (freeBarricades[player.UserId] or 0) + count
	showFree(player)
end

-- Shows `player` the free Barricades they still have (on joining or rejoining).
function DefenseService.showFree(player: Player)
	showFree(player)
end

-- Its stats at `tier` (default its own) with its Specs (`specs`, default its own).
local function statsOf(defense: Model, tier: number?, specs: unknown?): Types.DefenseStats?
	local stats = UpgradeRules.stats(
		defense:GetAttribute(ATTR.Defense) :: string,
		tier or UpgradeRules.tier(defense:GetAttribute(ATTR.Tier))
	)
	local ids = PerkRules.decodeIds(if specs ~= nil then specs else defense:GetAttribute(PerkRules.ATTR.Specs))
	return stats and PerkRules.specialize(stats, ids)
end

-- Sets its zone for `stats` (reach) and moves its max HP to `stats.hp` from `before`, keeping the HP it lost.
local function refit(defense: Model, stats: Types.DefenseStats, before: Types.DefenseStats?)
	local zone = DefenseRules.zone(
		grids[defense:GetAttribute(ATTR.Grid) :: number],
		stats,
		defense:GetAttribute(ATTR.X) :: number,
		defense:GetAttribute(ATTR.Z) :: number,
		defense:GetAttribute(ATTR.Rotation) :: number,
		groundAt
	)
	defense:SetAttribute(ATTR.Zone, zone.cframe)
	defense:SetAttribute(ATTR.ZoneSize, zone.size)
	if stats.hp and before and before.hp then
		defense:SetAttribute(ATTR.MaxHp, stats.hp)
		if not broken[defense] then
			local hp = (defense:GetAttribute(ATTR.Hp) :: number) + stats.hp - before.hp
			defense:SetAttribute(ATTR.Hp, math.max(1, hp))
		end
	end
end

-- Blocks enemy routes with a blocking defense's cells: closed, or breakable when it has HP.
local function block(defense: Model, stats: Types.DefenseStats)
	local cells = FlowField.decodeCells(defense:GetAttribute(ATTR.Cells))
	RouteService.block(defense, cells, if stats.smashable then Config.HEDGE_ROUTE_COST else nil)
	wallList, blockerList = nil, nil
end

local function cellsOf(defense: Model): { string }
	local stats = Config.DEFENSES[defense:GetAttribute(ATTR.Defense) :: string]
	return BuildRules.keysOf(
		stats,
		defense:GetAttribute(ATTR.Grid) :: number,
		defense:GetAttribute(ATTR.X) :: number,
		defense:GetAttribute(ATTR.Z) :: number
	)
end

-- Where a player may build (`limitTo`; nil = anywhere).
local areaOf: ((player: Player) -> Types.Box?)? = nil

-- Limits each player's building to `area(player)` (the Practice Yard: their own lane; nil = anywhere).
function DefenseService.limitTo(area: (player: Player) -> Types.Box?)
	areaOf = area
end

-- True when `defense` may hit an enemy whose middle is at `point`, seen from `from`: no arena wall between them
-- (user 2026-11-17: nothing hits through walls) and, built under `limitTo`, inside the area it was built in.
function DefenseService.mayHit(defense: Model, from: Vector3, point: Vector3): boolean
	local lane = laneOf[defense]
	if lane and not PracticeRules.inside(lane, point) then
		return false
	end
	return EnemyService.castWall(from, point) == nil
end

-- Places `id` for `player` if it is in their loadout, fits and they can pay. Returns the new defense, or nil.
-- `free` (Studio tests only) skips the loadout, reach and cost.
function DefenseService.place(
	player: Player,
	id: Types.DefenseId,
	gridIndex: number,
	x: number,
	z: number,
	rotation: number,
	free: boolean?
): Model?
	local specs = PerkService.specs(player, id)
	local tier = 0
	local base = UpgradeRules.stats(id, tier)
	local stats = base and PerkRules.specialize(base, PerkRules.decodeIds(specs))
	local position = PlayerService.position(player)
	if not stats or not (position or free) or not (free or stats.always or LoadoutService.hasTrap(player, id)) then
		return nil
	end
	local gift = not free and freeFor(player, id)
	local problem = BuildRules.canPlace(
		grids,
		occupied,
		stats,
		gridIndex,
		x,
		z,
		if free or gift then math.huge else EconomyService.get(player),
		if free then nil else position,
		if free or not areaOf then nil else areaOf(player)
	)
	local grid = grids[gridIndex]
	if problem or not grid then
		return nil
	end
	rotation = BuildRules.placedRotation(grid, stats, rotation)
	local cframe, size = BuildRules.bodyOf(grid, stats, x, z, rotation)
	local bodies = {}
	for _, body in placed do
		table.insert(bodies, { cframe = body.cframe, size = body.size })
	end
	if BuildRules.hitsBody(cframe, size, bodies) then
		return nil
	end
	local cells = if stats.blocks then RouteService.cellsIn({ cframe = cframe, size = size }) else {}
	if stats.blocks and not stats.smashable and RouteService.seals(cells) then
		problem = "Seals"
	end
	local roots = {}
	for _, target in PlayerService.targets() do
		table.insert(roots, target.position)
	end
	-- Combat building: nor on an enemy (its ground point, raised to where a player's root would be).
	if stats.kind == "Block" then
		for _, body in EnemyService.bodies(MatchClock.now()) do
			table.insert(roots, body.position + Vector3.new(0, Config.PLAYER_BODY_BELOW, 0))
		end
	end
	if BuildRules.holdsPlayer(stats, cframe, size, roots) then
		problem = "PlayerInside"
	end
	if BuildRules.hitsMap(grid, stats, x, z, rotation, mapSolids) then
		problem = "MapInWay"
	end
	-- A mount needs free grid indices for its faces.
	if stats.mount and #BuildRules.mountFaces(stats, cframe, size) - #freeGrids > BuildRules.MAX_GRIDS - gridCount then
		problem = "Blocked"
	end
	if
		problem
		or not (
			free
			or gift
			or EconomyService.spend(player, stats.cost, Enum.AnalyticsEconomyTransactionType.Gameplay, `Place:{id}`)
		)
	then
		return nil
	end
	if gift then
		freeBarricades[player.UserId] -= 1
		showFree(player)
	end
	local zone = DefenseRules.zone(grid, stats, x, z, rotation, groundAt)
	local defense = DefenseModel.build(id, stats, cframe, size, zone, Cosmetics.skin(player, id))
	if gift then
		gifted[defense] = true
	end
	local lane = if areaOf and not free then areaOf(player) else nil
	if lane then
		laneOf[defense] = lane
	end
	defense:SetAttribute(ATTR.Defense, id)
	defense:SetAttribute(ATTR.Owner, player.UserId)
	StatsService.form(player.UserId, id, "placed")
	defense:SetAttribute(ATTR.Grid, gridIndex)
	defense:SetAttribute(ATTR.X, x)
	defense:SetAttribute(ATTR.Z, z)
	defense:SetAttribute(ATTR.Rotation, rotation)
	defense:SetAttribute(ATTR.Spent, if gift then 0 else stats.cost)
	-- Combat-built ones never sell for all they cost.
	defense:SetAttribute(ATTR.Fresh, if free or not inBuildPhase(player) then nil else true)
	defense:SetAttribute(ATTR.Tier, tier)
	defense:SetAttribute(PerkRules.ATTR.Specs, specs)
	defense:SetAttribute(ATTR.Zone, zone.cframe)
	defense:SetAttribute(ATTR.ZoneSize, zone.size)
	defense:SetAttribute(ATTR.ZoneRound, zone.round)
	defense:SetAttribute(ATTR.Hp, stats.hp)
	defense:SetAttribute(ATTR.MaxHp, stats.hp)
	if stats.blocks then
		defense:SetAttribute(ATTR.Cells, FlowField.encodeCells(cells))
	end
	for _, key in cellsOf(defense) do
		occupied[key] = defense
	end
	placed[defense] = {
		instance = defense,
		cframe = cframe,
		size = size,
		floorTrap = stats.kind == "Trap" and grid.surface == "Floor",
	}
	placedList, targetList = nil, nil
	modifiers[defense] = table.clone(teamModifiers)
	defense:AddTag(DefenseRules.TAG)
	defense:AddTag(stats.kind)
	if stats.kind == "Block" and stats.damage > 0 then
		defense:AddTag("Trap")
	end
	defense.Parent = folder
	if stats.blocks then
		block(defense, stats)
	end
	if stats.mount then
		addMountGrids(defense, stats, cframe, size)
	end
	if not free then
		building[defense] = true
		defense:SetAttribute(ATTR.BuildEnd, MatchClock.now() + Config.BUILD_TIME)
		MatchClock.delay(Config.BUILD_TIME, function()
			if building[defense] then
				building[defense] = nil
				defense:SetAttribute(ATTR.BuildEnd, nil)
			end
		end)
	end
	return defense
end

-- Places a line of `id` (a `line` defense) from its footprint at (x1, z1) toward the one at (x2, z2) for `player`
-- (BuildRules.line, edge to edge), skipping pieces that don't fit and stopping once they can't pay. Returns how
-- many were placed.
function DefenseService.placeLine(
	player: Player,
	id: Types.DefenseId,
	gridIndex: number,
	x1: number,
	z1: number,
	x2: number,
	z2: number
): number
	local stats = Config.DEFENSES[id]
	if not stats or not stats.line then
		return 0
	end
	local cells, rotation = BuildRules.line(x1, z1, x2, z2, Config.LINE_MAX, stats.size)
	local count = 0
	RouteService.batch(function()
		for _, cell in cells do
			if EconomyService.get(player) < stats.cost and not freeFor(player, id) then
				break
			elseif DefenseService.place(player, id, gridIndex, cell[1], cell[2], rotation) then
				count += 1
			end
		end
	end)
	return count
end

-- A placed defense's stats at its tier with its Specs.
function DefenseService.statsOf(defense: Model): Types.DefenseStats?
	return statsOf(defense)
end

-- Frees a defense's cells and destroys it.
local function remove(defense: Model)
	for _, key in cellsOf(defense) do
		occupied[key] = nil
	end
	placed[defense] = nil
	building[defense] = nil
	selling[defense] = nil
	placedList, targetList = nil, nil
	modifiers[defense] = nil
	broken[defense] = nil
	repairs[defense] = nil
	gifted[defense] = nil
	credits[defense] = nil
	statusTurns[defense] = nil
	wallList, blockerList = nil, nil
	RouteService.unblock(defense)
	dropMountGrids(defense)
	defense:Destroy()
end

-- Sets `source`'s modifier on a standing defense, replacing that source's previous one (nil removes it).
function DefenseService.modify(defense: Model, source: string, modifier: ModifierRules.DefenseModifier?)
	local list = modifiers[defense]
	if list and modifier then
		list[source] = modifier
	elseif list then
		list[source] = nil
	end
end

-- Sets `source`'s modifier on every defense, standing and placed later (nil removes it).
function DefenseService.modifyAll(source: string, modifier: ModifierRules.DefenseModifier?)
	if modifier then
		teamModifiers[source] = modifier
	else
		teamModifiers[source] = nil
	end
	for defense in modifiers do
		DefenseService.modify(defense, source, modifier)
	end
end

-- Dazes a standing defense: it doesn't fire for Config.DEFENSE_DAZE_TIME from now (a new Daze restarts it).
function DefenseService.daze(defense: Model)
	if placed[defense] then
		local untilTime = MatchClock.now() + Config.DEFENSE_DAZE_TIME
		DefenseService.modify(defense, "Dazed", { off = true, untilTime = untilTime })
		defense:SetAttribute(ATTR.DazedUntil, untilTime)
	end
end

-- True while `defense` is building or being sold, Broken or a modifier switches it off at server time `time` (Dazed).
function DefenseService.off(defense: Model, time: number): boolean
	local _, _, off = ModifierRules.defense(modifiers[defense] or {}, time)
	return off or broken[defense] == true or building[defense] == true or selling[defense] == true
end

-- The build grids (mount grids included). Shared, read only.
function DefenseService.grids(): { Types.Grid }
	return grids
end

-- Every standing defense's body (not fallen ones). Shared, read only.
function DefenseService.bodies(): { Types.DefenseBody }
	if placedList then
		return placedList
	end
	local list = {}
	for defense, body in placed do
		if not broken[defense] then
			table.insert(list, body)
		end
	end
	placedList = list
	return list
end

-- Every standing defense enemies may hit in reach (Ogres, aura carriers): all but blocking ones, which are only
-- attacked when a route breaks through them (`walls`). Shared, read only.
function DefenseService.targets(): { Types.DefenseBody }
	if targetList then
		return targetList
	end
	local list = {}
	for _, body in DefenseService.bodies() do
		local stats = statsOf(body.instance)
		if stats and not stats.blocks and not stats.mount then
			table.insert(list, body)
		end
	end
	targetList = list
	return list
end

-- Every standing breakable blocking defense's body (HP blockers: the Thorn Hedge). Shared, read only.
function DefenseService.walls(): { Types.DefenseBody }
	if wallList then
		return wallList
	end
	local list = {}
	for defense, body in placed do
		local stats = statsOf(defense)
		if stats and stats.blocks and stats.smashable and not broken[defense] then
			table.insert(list, body)
		end
	end
	wallList = list
	return list
end

-- Takes `damage` HP off a standing defense; at 0 it falls over (Broken) and stops blocking routes.
local function hurt(defense: Model, damage: number)
	if not placed[defense] or broken[defense] or damage <= 0 then
		return
	end
	local hp = math.max(0, (defense:GetAttribute(ATTR.Hp) :: number? or 0) - damage)
	defense:SetAttribute(ATTR.Hp, hp)
	if hp <= 0 then
		broken[defense] = true
		placedList, targetList, wallList, blockerList = nil, nil, nil, nil
		defense:SetAttribute(ATTR.Broken, true)
		RouteService.unblock(defense)
		if mountGrids[defense] then
			shutMount(defense, true)
			unmount(defense, true)
		end
	end
end

-- Gives a standing, damaged defense back `points` HP, up to its max (Healing Flower, AuraService). True if it took any.
function DefenseService.mend(defense: Model, points: number): boolean
	if not placed[defense] or broken[defense] or points <= 0 then
		return false
	end
	local hp = defense:GetAttribute(ATTR.Hp) :: number? or 0
	local maxHp = defense:GetAttribute(ATTR.MaxHp) :: number? or 0
	if hp >= maxHp then
		return false
	end
	defense:SetAttribute(ATTR.Hp, math.min(maxHp, hp + points))
	return true
end

-- An enemy's attack on a standing defense: `damage` off a `smashable` one, else a Daze.
function DefenseService.attacked(defense: Model, damage: number)
	local stats = statsOf(defense)
	if not placed[defense] or broken[defense] or not stats then
		return
	elseif not stats.smashable then
		DefenseService.daze(defense)
		return
	end
	hurt(defense, damage)
end

-- A smashing boss's blow on a standing defense in its way: `damage` off it, blocking or not.
function DefenseService.smash(defense: Model, damage: number)
	hurt(defense, damage)
end

-- Every standing blocking defense's body (Barricades too), which a smashing boss stops at. Shared, read only.
function DefenseService.blockers(): { Types.DefenseBody }
	if blockerList then
		return blockerList
	end
	local list = {}
	for defense, body in placed do
		local stats = statsOf(defense)
		if stats and stats.blocks and not broken[defense] then
			table.insert(list, body)
		end
	end
	blockerList = list
	return list
end

-- An explosion at `position`: every standing defense whose body is within `radius` studs loses `damage` HP, down
-- to `edge` of it at the rim. Defenses in `hit` are spared, and the ones it reaches are added (a rolling log
-- hurts each once).
function DefenseService.blast(position: Vector3, radius: number, damage: number, edge: number, hit: { [Model]: true }?)
	for defense, body in placed do
		if hit and hit[defense] then
			continue
		end
		local here = body.cframe:PointToObjectSpace(position)
		local half = body.size / 2
		local nearest = Vector3.new(
			math.clamp(here.X, -half.X, half.X),
			math.clamp(here.Y, -half.Y, half.Y),
			math.clamp(here.Z, -half.Z, half.Z)
		)
		local gap = (here - nearest).Magnitude
		if gap <= radius then
			if hit then
				hit[defense] = true
			end
			hurt(defense, math.floor(damage * (1 - (1 - edge) * gap / radius) + 0.5))
		end
	end
end

-- A build phase starts: every standing defense below Config.DEFENSE_RESTORE of its max HP is raised to it. Broken
-- ones stay down until repaired.
function DefenseService.restore()
	for defense in placed do
		local stats = statsOf(defense)
		if stats and stats.hp and not broken[defense] then
			local floor = math.ceil(stats.hp * Config.DEFENSE_RESTORE)
			defense:SetAttribute(ATTR.Hp, math.max(defense:GetAttribute(ATTR.Hp) :: number? or 0, floor))
		end
	end
end

-- A wave starts: defenses placed in the build phase before it no longer sell for all they cost.
function DefenseService.settle()
	table.clear(fought)
	for defense in placed do
		defense:SetAttribute(ATTR.Fresh, nil)
		fought[defense] = true
	end
	table.clear(struck)
end

-- `player`'s standing defenses that hit enemies (traps, damaging Blocks and towers; not Broken or being sold) and
-- stood at the last `settle`, each with whether it struck since then.
function DefenseService.fightersOf(player: Player): { [Model]: boolean }
	local list = {}
	for defense in placed do
		local mine = defense:GetAttribute(ATTR.Owner) == player.UserId
		local fights = defense:HasTag("Trap") or defense:HasTag("Tower")
		if mine and fights and fought[defense] and not broken[defense] and not selling[defense] then
			list[defense] = struck[defense] == true
		end
	end
	return list
end

-- How many of `player`'s defenses are Broken.
function DefenseService.brokenOf(player: Player): number
	local count = 0
	for defense in broken do
		if placed[defense] and defense:GetAttribute(ATTR.Owner) == player.UserId then
			count += 1
		end
	end
	return count
end

-- Ends `defense`'s repair and stands a broken one back up, unless a closed blocking one would now seal every
-- route: then it stays down at 0 HP and its repairer gets the coins back.
local function finishRepair(defense: Model, repair: Repair)
	repairs[defense] = nil
	defense:SetAttribute(ATTR.RepairStart, nil)
	defense:SetAttribute(ATTR.RepairEnd, nil)
	local stats = statsOf(defense)
	if not stats or not broken[defense] then
		return
	end
	local cells = FlowField.decodeCells(defense:GetAttribute(ATTR.Cells))
	if stats.blocks and not stats.smashable and RouteService.seals(cells) then
		defense:SetAttribute(ATTR.Hp, 0)
		EconomyService.refund(repair.player, repair.cost, `RepairRefund:{defense:GetAttribute(ATTR.Defense)}`)
		return
	end
	broken[defense] = nil
	placedList, targetList, wallList, blockerList = nil, nil, nil, nil
	defense:SetAttribute(ATTR.Broken, nil)
	if stats.blocks then
		block(defense, stats)
	end
	if mountGrids[defense] then
		shutMount(defense, selling[defense] == true)
		unmount(defense, false)
	end
end

-- Adds `seconds` of each repair under way to its defense's HP in whole points (the rest of the missing HP on its
-- last step), finishing the ones that are due.
local function stepRepairs(seconds: number, time: number)
	for defense, repair in repairs do
		local maxHp = defense:GetAttribute(ATTR.MaxHp) :: number? or 0
		local hp = defense:GetAttribute(ATTR.Hp) :: number? or 0
		local done = time >= repair.endsAt
		repair.carry += repair.rate * seconds
		local gain = if done then math.ceil(repair.carry) else math.floor(repair.carry)
		repair.carry -= gain
		if gain > 0 and hp < maxHp then
			defense:SetAttribute(ATTR.Hp, math.min(maxHp, hp + gain))
		end
		if done then
			finishRepair(defense, repair)
		end
	end
end

-- `stats.cooldown` for `defense` right now, times its modifiers' cooldown multipliers (Jamming lengthens it).
function DefenseService.cooldown(defense: Model, stats: Types.DefenseStats): number
	local cooldown = ModifierRules.defense(modifiers[defense] or {}, MatchClock.now())
	return stats.cooldown * cooldown
end

-- Studs along its lane Snapback looks to find which way an enemy walks (the lane, not its speed: the Snare's root
-- has already stopped it).
local SNAP_LOOK = 2

-- One hit from `defense` on an enemy: `stats.damage` of its element (times its modifiers' power, its owner's level
-- of its form (FormLevels), its Killbox Mark
-- (used up) and raised by its Juggle, EnemyRules.juggleBonus; `stats.smallDamage` of it on smaller than large
-- enemies; past armor with `stats.piercesArmor`), a stack of
-- `stats.status` (of each of `stats.largeStatuses` on large enemies) and of `stats.extraStatus`, `stats.stacks`
-- more of each (the element's status too; `stats.statusLength` scales their duration), then a launch (DefenseRules.pushVelocity) from a defense whose body
-- has `body` and whose zone is `zone`.
function DefenseService.strike(
	defense: Model,
	stats: Types.DefenseStats,
	body: CFrame,
	zone: Types.Zone,
	enemy: EnemyService.EnemyBody
)
	struck[defense] = true
	local large = DefenseRules.isLarge(enemy.radius)
	local _, power = ModifierRules.defense(modifiers[defense] or {}, MatchClock.now())
	local credit = DefenseService.credit(defense)
	local multiplier = power
		* EnemyRules.juggleBonus(EnemyService.juggle(enemy.instance, defense, credit))
		* FormLevels.damage(credit.userId, credit.form)
	if not large then
		multiplier *= stats.smallDamage or 1
	end
	multiplier *= PerkRules.preyDamage(stats.prey, enemy.tags)
	if stats.bonuses then
		multiplier *= PerkRules.bonusFor(stats.bonuses, {
			hpShare = enemy.hp / enemy.maxHp,
			has = function(status: Types.StatusId): boolean
				return EnemyService.hasStatus(enemy.instance, status)
			end,
			knocked = EnemyService.isKnocked(enemy.instance),
			large = large,
		})
	end
	if stats.damage > 0 then
		multiplier *= EnemyService.takeKillbox(enemy.instance)
	end
	local dealt = stats.damage * multiplier
	local wasFrozen = stats.shardBurst ~= nil and EnemyService.hasStatus(enemy.instance, "Frozen")
	if EnemyService.hit(enemy.instance, dealt, stats.element, stats.piercesArmor, credit) then
		-- A thread's kill blast: part of the hit to whoever stands around it.
		local blast = stats.killBlast
		if blast then
			RemoteService.fireAllClients("ThreadBlast", enemy.position, blast.radius, stats.element)
			local count = 0
			for _, other in EnemyService.snapshot() do
				local offset = other.position - enemy.position
				local gap = Vector3.new(offset.X, 0, offset.Z).Magnitude - other.radius
				if other.instance ~= enemy.instance and gap <= blast.radius and count < Config.THREAD_BLAST_MAX then
					count += 1
					EnemyService.hit(other.instance, dealt * blast.share, stats.element, stats.piercesArmor, credit)
				end
			end
		end
		return
	end
	-- Overgrowth: large enemies but bosses get its own status.
	local largeStatuses = if large and not (stats.rootsLarge and not enemy.boss) then stats.largeStatuses else nil
	local statuses: { Types.StatusId } =
		table.clone(if largeStatuses then largeStatuses elseif stats.status then { stats.status } else {})
	local cycle = stats.statusCycle
	if cycle then
		local turn = statusTurns[defense] or 0
		statusTurns[defense] = turn + 1
		table.insert(statuses, cycle[turn % #cycle + 1])
	end
	if stats.extraStatus then
		table.insert(statuses, stats.extraStatus)
	end
	for _, status in statuses do
		EnemyService.applyStatus(enemy.instance, status, credit, stats.statusLength)
	end
	local extra = stats.stacks or 0
	if extra > 0 then
		local elementStatus = Config.ELEMENT_STATUS[stats.element]
		if elementStatus then
			table.insert(statuses, elementStatus)
		end
		for _, status in statuses do
			for _ = 1, extra do
				EnemyService.applyStatus(enemy.instance, status, credit, stats.statusLength)
			end
		end
	end
	-- Pinned, Skewer: smaller than large enemies are held for `pin` seconds.
	if stats.pin and not large then
		EnemyService.applyStatus(enemy.instance, "Rooted", credit, stats.pin / Config.STATUSES.Rooted.duration)
	end
	if stats.shardBurst and not wasFrozen and EnemyService.hasStatus(enemy.instance, "Frozen") then
		DefenseService.shardBurst(defense, enemy, stats.shardBurst)
	end
	if stats.grip then
		DefenseService.grab(stats, body, enemy, credit)
		return
	end
	if stats.snapback then
		DefenseService.snapback(enemy, stats.snapback, credit)
		return
	end
	local velocity = DefenseRules.pushVelocity(stats, body, zone, enemy.position)
	if velocity.Magnitude > 0 then
		local more: EnemyService.KnockExtra? = nil
		local crash = stats.crash
		if stats.wallSlam or crash then
			more = {
				slam = stats.wallSlam,
				landed = if crash
					then function(at: Vector3)
						DefenseService.crash(
							defense,
							stats.damage * crash.damage * power,
							crash.radius,
							enemy.instance,
							at
						)
					end
					else nil,
			}
		end
		EnemyService.knock(enemy.instance, velocity, credit, stats.push == "Inward", nil, nil, more)
	end
end

-- Crash Landing (DefenseStats.crash): `knocked` comes down at `at` on the other grounded enemies within `radius`
-- studs, hitting each for `damage` (times its owner's level of the form) as Heavy and Staggering it.
function DefenseService.crash(defense: Model, damage: number, radius: number, knocked: Folder, at: Vector3)
	local credit = DefenseService.credit(defense)
	local dealt = damage * FormLevels.damage(credit.userId, credit.form)
	local count = 0
	for _, other in EnemyService.snapshot() do
		local offset = other.position - at
		local gap = Vector3.new(offset.X, 0, offset.Z).Magnitude - other.radius
		if other.instance ~= knocked and not other.flying and gap <= radius and count < Config.THREAD_BLAST_MAX then
			count += 1
			if not EnemyService.hit(other.instance, dealt, "Heavy", false, credit) then
				EnemyService.applyStatus(other.instance, "Staggered", credit)
			end
		end
	end
	RemoteService.fireAllClients("ThreadBlast", at, radius, "Heavy")
end

-- Snapback (DefenseStats.snapback): yanks `enemy` up to `studs` back the way it was walking (against its route).
function DefenseService.snapback(enemy: EnemyService.EnemyBody, studs: number, credit: Types.Credit)
	local ahead = EnemyService.pathAhead(enemy.instance, SNAP_LOOK, SNAP_LOOK)
	local first, last = ahead[1], ahead[#ahead]
	local forward = if first and last then Vector3.new(last.X - first.X, 0, last.Z - first.Z) else Vector3.zero
	if forward.Magnitude < 1e-3 then
		return
	end
	local to = enemy.position - forward.Unit * studs
	EnemyService.knock(enemy.instance, DefenseRules.skidTo(enemy.position, to, Config.KNOCK_MAX_SPEED), credit, true)
end

-- Shard Burst (DefenseStats.shardBurst): `enemy` just froze, so `shards.stacks` of Chilled go on up to
-- Config.THREAD_BLAST_MAX others within `shards.radius` studs of it.
function DefenseService.shardBurst(defense: Model, enemy: EnemyService.EnemyBody, shards: Types.PerkShards)
	local credit = DefenseService.credit(defense)
	local count = 0
	for _, other in EnemyService.snapshot() do
		local offset = other.position - enemy.position
		local gap = Vector3.new(offset.X, 0, offset.Z).Magnitude - other.radius
		if other.instance ~= enemy.instance and gap <= shards.radius and count < Config.THREAD_BLAST_MAX then
			count += 1
			for _ = 1, shards.stacks do
				EnemyService.applyStatus(other.instance, "Chilled", credit)
			end
		end
	end
	RemoteService.fireAllClients("ThreadBlast", enemy.position, shards.radius, "Ice")
end

-- Hot Feet (DefenseStats.hotFeet): `enemy` stepped off `defense`, so it leaves Lava under it every `feet.every`
-- seconds for `feet.seconds`, each print lasting `feet.lasts`.
function DefenseService.footprints(defense: Model, enemy: Folder, feet: Types.PerkFootprints)
	local credit = DefenseService.credit(defense)
	local prints = math.max(1, math.floor(feet.seconds / feet.every + 0.5))
	for index = 1, prints do
		MatchClock.delay(feet.every * index, function()
			local at = EnemyService.getPosition(enemy)
			if at then
				SurfaceService.place(Vector3.new(at.X, groundAt(at), at.Z), 0, "Lava", credit, feet.lasts)
			end
		end)
	end
end

-- Hover Blade (DefenseStats.hover): a hit of `share` of `stats.damage` on every enemy within `hover.radius` studs
-- of `point` (its flight's end), as `stats` hits but without its statuses or push.
function DefenseService.hoverCut(
	defense: Model,
	stats: Types.DefenseStats,
	body: CFrame,
	zone: Types.Zone,
	point: Vector3
)
	local hover = stats.hover
	if not hover then
		return
	end
	local cut = table.clone(stats)
	cut.damage *= hover.share
	cut.status, cut.largeStatuses, cut.extraStatus, cut.stacks, cut.statusCycle = nil, nil, nil, nil, nil
	cut.knockback, cut.lift, cut.push, cut.leaves, cut.hover = 0, 0, "None", nil, nil
	for _, enemy in EnemyService.snapshot() do
		local offset = enemy.position - point
		local gap = Vector3.new(offset.X, 0, offset.Z).Magnitude - enemy.radius
		if
			not enemy.flying
			and gap <= hover.radius
			and DefenseService.mayHit(defense, point, enemy.position + Vector3.new(0, enemy.radius, 0))
		then
			DefenseService.strike(defense, cut, body, zone, enemy)
		end
	end
end

-- Studs an Iron Claw drags an enemy's body to short of its wall.
local DRAG_GAP = 0.5

-- An Iron Claw's grab (DefenseStats.grip) on `enemy`, from a claw whose body has `body`: dragged to the wall's foot in
-- front of it; a large one (unless `stats.dragsLarge`) and any boss held for `stats.grip` seconds instead, then
-- dragged `stats.nudge` studs toward it and let go.
function DefenseService.grab(
	stats: Types.DefenseStats,
	body: CFrame,
	enemy: EnemyService.EnemyBody,
	credit: Types.Credit
)
	local out = Vector3.new(body.UpVector.X, 0, body.UpVector.Z)
	out = if out.Magnitude > 1e-3 then out.Unit else Vector3.zero
	local function dragTo(from: Vector3, most: number)
		local stop = body.Position + out * (enemy.radius + DRAG_GAP)
		local offset = Vector3.new(stop.X - from.X, 0, stop.Z - from.Z)
		if offset.Magnitude < DRAG_GAP then
			return
		end
		local to = from + offset.Unit * math.min(offset.Magnitude, most)
		local velocity = DefenseRules.skidTo(from, to, Config.KNOCK_MAX_SPEED)
		EnemyService.knock(enemy.instance, velocity, credit, true, nil, true)
	end
	local large = DefenseRules.isLarge(enemy.radius)
	if enemy.boss or (large and not stats.dragsLarge) then
		local held = EnemyService.grip(enemy.instance, stats.grip or 0)
		local nudge = stats.nudge or 0
		if enemy.boss or nudge <= 0 then
			return
		end
		MatchClock.delay(held, function()
			local at = EnemyService.getPosition(enemy.instance)
			if at then
				dragTo(at, nudge)
			end
		end)
		return
	end
	dragTo(enemy.position, math.huge)
end

-- A pull's crunch (DefenseStats.crunch): Config.CRUNCH.delay after `defense` pulled `pulled` (two or more) toward
-- its zone's middle, each one still knocked takes `crunch` of its damage (times its modifiers' power and its owner's
-- form level) per other one, at most Config.CRUNCH.max others, as Physical, and is Staggered.
function DefenseService.crunch(defense: Model, stats: Types.DefenseStats, zone: Types.Zone, pulled: { Folder })
	local share = stats.crunch
	if not share or #pulled < 2 then
		return
	end
	local credit = DefenseService.credit(defense)
	local _, power = ModifierRules.defense(modifiers[defense] or {}, MatchClock.now())
	local dealt = stats.damage
		* share
		* math.min(#pulled - 1, Config.CRUNCH.max)
		* power
		* FormLevels.damage(credit.userId, credit.form)
	MatchClock.delay(Config.CRUNCH.delay, function()
		if not defense.Parent then
			return
		end
		RemoteService.fireAllClients("ThreadBlast", zone.cframe.Position, Config.CRUNCH.radius, "Heavy")
		for _, instance in pulled do
			if instance.Parent and not EnemyService.hit(instance, dealt, "Physical", false, credit) then
				EnemyService.applyStatus(instance, "Staggered", credit)
			end
		end
	end)
end

-- Wildfire (DefenseStats.wildfire): Burning on up to Config.THREAD_BLAST_MAX other enemies within `radius` studs
-- of `enemy`, shown as a blast when it reaches any.
function DefenseService.wildfire(defense: Model, enemy: EnemyService.EnemyBody, radius: number)
	local credit = DefenseService.credit(defense)
	local count = 0
	for _, other in EnemyService.snapshot() do
		local offset = other.position - enemy.position
		local gap = Vector3.new(offset.X, 0, offset.Z).Magnitude - other.radius
		if other.instance ~= enemy.instance and gap <= radius and count < Config.THREAD_BLAST_MAX then
			count += 1
			EnemyService.applyStatus(other.instance, "Burning", credit)
		end
	end
	if count > 0 then
		RemoteService.fireAllClients("ThreadBlast", enemy.position, radius, "Fire")
	end
end

-- Who `defense`'s hits count for in the match stats: its owner, its form, itself.
function DefenseService.credit(defense: Model): Types.Credit
	local credit = credits[defense]
	if not credit then
		local owner = defense:GetAttribute(ATTR.Owner)
		credit = {
			userId = if typeof(owner) == "number" then owner else 0,
			form = tostring(defense:GetAttribute(ATTR.Defense)),
			defense = defense,
		}
		credits[defense] = credit
	end
	return credit
end

-- Reach assists (Config.REACH_ASSIST): the credits of the standing defenses of those forms with `position` within
-- their reach (at least the config's radius) past their sides.
function DefenseService.reachHelpers(position: Vector3): { Types.Credit }
	local forms = Config.REACH_ASSIST.forms
	local helpers = {}
	for _, body in DefenseService.bodies() do
		local form = body.instance:GetAttribute(ATTR.Defense)
		if typeof(form) == "string" and table.find(forms, form) then
			local stats = statsOf(body.instance)
			local reach = math.max(if stats then stats.reach else 0, Config.REACH_ASSIST.radius)
			local flat = body.cframe.Position - position
			if Vector3.new(flat.X, 0, flat.Z).Magnitude <= reach + math.max(body.size.X, body.size.Z) / 2 then
				table.insert(helpers, DefenseService.credit(body.instance))
			end
		end
	end
	return helpers
end

-- True when a standing trap that is on (not Dazed or Broken) has its body within `radius` studs of `position`.
function DefenseService.nearTrap(position: Vector3, radius: number): boolean
	local time = MatchClock.now()
	for defense, body in placed do
		local flat = body.cframe.Position - position
		local near = Vector3.new(flat.X, 0, flat.Z).Magnitude <= radius + math.max(body.size.X, body.size.Z) / 2
		if near and defense:HasTag("Trap") and not DefenseService.off(defense, time) then
			return true
		end
	end
	return false
end

-- Leaves `defense`'s `stats.leaves` (if any) on the floor cells within `stats.leavesRadius` of the floor under
-- `position`.
function DefenseService.leave(defense: Model, stats: Types.DefenseStats, position: Vector3)
	if stats.leaves then
		local ground = Vector3.new(position.X, groundAt(position), position.Z)
		SurfaceService.place(
			ground,
			stats.leavesRadius or 0,
			stats.leaves,
			DefenseService.credit(defense),
			stats.leavesFor
		)
	end
end

-- True when `player` may sell `defense`: it stands and is theirs, or its owner left.
local function maySell(player: Player, defense: Model): boolean
	local owner = defense:GetAttribute(ATTR.Owner)
	return placed[defense] ~= nil
		and not selling[defense]
		and (owner == player.UserId or not Players:GetPlayerByUserId(owner :: number))
end

-- Buys `defense`'s next tier for `player`. Its zone follows its new reach, and it comes out at full HP, free: the
-- part of a repair under way still to climb goes back to whoever paid it. True when upgraded.
-- `free` (the tutorial's staged kill box) costs nothing.
function DefenseService.upgrade(player: Player, defense: Model, free: boolean?): boolean
	if not placed[defense] or selling[defense] then
		return false
	end
	local id = defense:GetAttribute(ATTR.Defense) :: string
	local tier = UpgradeRules.tier(defense:GetAttribute(ATTR.Tier))
	local nextTier = UpgradeRules.nextTier(id, tier)
	local stats = statsOf(defense, tier + 1)
	if
		broken[defense]
		or not nextTier
		or not stats
		or not (
			free
			or EconomyService.spend(
				player,
				nextTier.cost,
				Enum.AnalyticsEconomyTransactionType.Gameplay,
				`Upgrade:{id}:{tier + 1}`
			)
		)
	then
		return false
	end
	local repair = repairs[defense]
	if repair then
		if repair.missing > 0 then
			local hp = defense:GetAttribute(ATTR.Hp) :: number? or 0
			local max = defense:GetAttribute(ATTR.MaxHp) :: number? or 0
			local left = math.clamp((max - hp) / repair.missing, 0, 1)
			EconomyService.refund(repair.player, math.floor(repair.cost * left), `RepairRefund:{id}`)
		end
		finishRepair(defense, repair)
	end
	defense:SetAttribute(ATTR.Spent, (defense:GetAttribute(ATTR.Spent) :: number) + if free then 0 else nextTier.cost)
	-- A teammate's coins: they get their share back on a sale.
	if defense:GetAttribute(ATTR.Owner) ~= player.UserId then
		local paid = BuildRules.decodePaid(defense:GetAttribute(ATTR.Paid))
		paid[player.UserId] = (paid[player.UserId] or 0) + nextTier.cost
		defense:SetAttribute(ATTR.Paid, BuildRules.encodePaid(paid))
	end
	refit(defense, stats, statsOf(defense, tier))
	local maxHp = defense:GetAttribute(ATTR.MaxHp)
	if typeof(maxHp) == "number" then
		defense:SetAttribute(ATTR.Hp, maxHp)
	end
	-- Last: Trap, Tower and clients reload stats and zone when it changes.
	defense:SetAttribute(ATTR.Tier, tier + 1)
	return true
end

-- Sells `defense` for `player` (its owner, or anyone once the owner left; their stats count it as earned, not
-- a refund); for all it cost while Fresh. The share of a repair still to climb goes back to whoever paid it. Teammates who paid for upgrades get their share of the refund; a share whose payer left goes to
-- the seller. The sale takes Config.SELL_TIME: the defense stops working at once, still stands (and blocks) while
-- it comes down, and pays out and goes at the end; a seller who left by then forfeits their part. True when started.
-- `wasFresh`: whether it was Fresh when the sale started (a wave starting meanwhile doesn't lower the refund).
local function finishSale(player: Player, defense: Model, wasFresh: boolean)
	local id = defense:GetAttribute(ATTR.Defense)
	local hp = defense:GetAttribute(ATTR.Hp) :: number? or 0
	local maxHp = defense:GetAttribute(ATTR.MaxHp) :: number? or 0
	local repair = repairs[defense]
	if repair and repair.missing > 0 then
		local left = math.clamp((maxHp - hp) / repair.missing, 0, 1)
		EconomyService.refund(repair.player, math.floor(repair.cost * left), `RepairRefund:{id}`)
	end
	local owned = defense:GetAttribute(ATTR.Owner) == player.UserId
	local spent = defense:GetAttribute(ATTR.Spent) :: number
	-- Fresh pays back all it cost only to its owner: a teammate salvaging a departed player's defense gets its
	-- sell value, not their payment.
	local fresh = wasFresh and owned
	local refund = BuildRules.refund(spent, hp, maxHp, fresh)
	if fresh and gifted[defense] then
		DefenseService.giveFreeBarricades(player, 1)
	end
	local shares, rest = BuildRules.refundShares(refund, spent, BuildRules.decodePaid(defense:GetAttribute(ATTR.Paid)))
	for userId, share in shares do
		local payer = Players:GetPlayerByUserId(userId)
		if payer and payer ~= player then
			EconomyService.give(payer, share, `UpgradeShare:{id}`)
		else
			rest += share
		end
	end
	if rest > 0 and player.Parent then
		EconomyService.give(player, rest, if owned then `Sell:{id}` else `Salvage:{id}`)
	end
	local credit = DefenseService.credit(defense)
	StatsService.form(credit.userId, credit.form, "sold")
	remove(defense)
end

function DefenseService.sell(player: Player, defense: Model): boolean
	if not maySell(player, defense) then
		return false
	end
	local endsAt = MatchClock.now() + Config.SELL_TIME
	-- A mount goes with the traps on its faces (user 2026-11-13: a teammate's trap no longer pins it): each is sold
	-- with it by the usual rules, for its own owner, or for the mount's seller when that owner left. BuildController
	-- asks first.
	local riders: { { trap: Model, seller: Player, fresh: boolean } } = {}
	if mountGrids[defense] then
		for _, trap in trapsOn(defense) do
			if not selling[trap] then
				local owner = trap:GetAttribute(ATTR.Owner)
				local seller = if typeof(owner) == "number" then Players:GetPlayerByUserId(owner) else nil
				selling[trap] = true
				trap:SetAttribute(ATTR.SellEnd, endsAt)
				table.insert(
					riders,
					{ trap = trap, seller = seller or player, fresh = trap:GetAttribute(ATTR.Fresh) == true }
				)
			end
		end
		shutMount(defense, true)
	end
	selling[defense] = true
	local fresh = defense:GetAttribute(ATTR.Fresh) == true
	defense:SetAttribute(ATTR.SellEnd, endsAt)
	MatchClock.delay(Config.SELL_TIME, function()
		-- The traps first: none may stand on a face that is gone.
		for _, rider in riders do
			if selling[rider.trap] and placed[rider.trap] then
				finishSale(rider.seller, rider.trap, rider.fresh)
			end
		end
		if selling[defense] and placed[defense] then
			finishSale(player, defense, fresh)
		end
	end)
	return true
end

-- Starts repairing `defense` (anyone's) for `player`, paid up front (BuildRules.repairCost): its HP climbs back to full over
-- BuildRules.repairTime. Refused when it is whole or already repairing, or when it is a broken closed blocking one
-- that would seal every route standing again. True when started.
function DefenseService.repair(player: Player, defense: Model, free: boolean?): boolean
	if not placed[defense] or repairs[defense] or selling[defense] then
		return false
	end
	local stats = statsOf(defense)
	local hp = defense:GetAttribute(ATTR.Hp) :: number? or 0
	local maxHp = defense:GetAttribute(ATTR.MaxHp) :: number? or 0
	if not stats or hp >= maxHp then
		return false
	end
	local cells = FlowField.decodeCells(defense:GetAttribute(ATTR.Cells))
	if broken[defense] and stats.blocks and not stats.smashable and RouteService.seals(cells) then
		return false
	end
	local id = defense:GetAttribute(ATTR.Defense) :: string
	local cost = if free then 0 else BuildRules.repairCost(defense:GetAttribute(ATTR.Spent) :: number, hp, maxHp)
	if
		cost > 0
		and not EconomyService.spend(player, cost, Enum.AnalyticsEconomyTransactionType.Gameplay, `Repair:{id}`)
	then
		return false
	end
	local time = MatchClock.now()
	local seconds = BuildRules.repairTime(hp, maxHp)
	repairs[defense] = {
		player = player,
		cost = cost,
		missing = maxHp - hp,
		endsAt = time + seconds,
		rate = if seconds > 0 then (maxHp - hp) / seconds else 0,
		carry = 0,
	}
	defense:SetAttribute(ATTR.RepairStart, time)
	defense:SetAttribute(ATTR.RepairEnd, time + seconds)
	return true
end

-- `player`'s own defenses (with `team`: anyone's, a departed player's too) that a repair could start on now (damaged
-- or broken, not repairing or being sold, not a broken closed blocking one that would seal every route standing),
-- each with its repair cost, cheapest first.
local function repairable(player: Player, team: boolean?): { { defense: Model, cost: number } }
	local list = {}
	for defense in placed do
		local stats = statsOf(defense)
		local hp = defense:GetAttribute(ATTR.Hp) :: number? or 0
		local maxHp = defense:GetAttribute(ATTR.MaxHp) :: number? or 0
		local own = team or defense:GetAttribute(ATTR.Owner) == player.UserId
		if not own or repairs[defense] or selling[defense] or not stats or hp >= maxHp then
			continue
		end
		if broken[defense] and stats.blocks and not stats.smashable then
			if RouteService.seals(FlowField.decodeCells(defense:GetAttribute(ATTR.Cells))) then
				continue
			end
		end
		local cost = BuildRules.repairCost(defense:GetAttribute(ATTR.Spent) :: number, hp, maxHp)
		table.insert(list, { defense = defense, cost = cost })
	end
	table.sort(list, function(a, b)
		return a.cost < b.cost
	end)
	return list
end

-- Whether Repair All for `player` finishes `repair` on `defense`: one they paid for on their own (with `team`: any).
local function repairsFor(player: Player, defense: Model, repair: Repair, team: boolean?): boolean
	-- By UserId: a repair paid before a rejoin belongs to the old Player object.
	return team == true or (repair.player.UserId == player.UserId and defense:GetAttribute(ATTR.Owner) == player.UserId)
end

-- How many of `player`'s own defenses Repair All would fix (repairs they already paid for included) and the coins
-- it would cost. With `team`: of everyone's defenses (the Team Repair Kit).
function DefenseService.repairAllCost(player: Player, team: boolean?): (number, number)
	local count, cost = 0, 0
	for _, entry in repairable(player, team) do
		count += 1
		cost += entry.cost
	end
	for defense, repair in repairs do
		if repairsFor(player, defense, repair, team) then
			count += 1
		end
	end
	return count, cost
end

-- Repair All (a product): starts a repair on each of `player`'s own defenses they can pay for, cheapest first
-- (coins still paid; none with `free`, the Repair Kit), then finishes every repair they paid for on their own at
-- once. With `team`: every defense, whoever owns it or paid for its repair. Returns how many it fixed.
function DefenseService.repairAll(player: Player, free: boolean?, team: boolean?): number
	for _, entry in repairable(player, team) do
		DefenseService.repair(player, entry.defense, free)
	end
	local fixed = 0
	for defense, repair in table.clone(repairs) do
		if repairsFor(player, defense, repair, team) then
			defense:SetAttribute(ATTR.Hp, defense:GetAttribute(ATTR.MaxHp))
			finishRepair(defense, repair)
			fixed += 1
		end
	end
	return fixed
end

-- Whether `player` owns a defense upgraded at least once (the tutorial's lesson, TutorialService).
function DefenseService.upgradedBy(player: Player): boolean
	for defense in placed do
		if
			defense:GetAttribute(ATTR.Owner) == player.UserId
			and UpgradeRules.tier(defense:GetAttribute(ATTR.Tier)) > 0
		then
			return true
		end
	end
	return false
end

-- The defense forms `player` has placed, each once.
function DefenseService.formsOf(player: Player): { Types.DefenseId }
	local forms = {}
	for defense in placed do
		local form = defense:GetAttribute(ATTR.Defense) :: string
		if defense:GetAttribute(ATTR.Owner) == player.UserId and not table.find(forms, form) then
			table.insert(forms, form)
		end
	end
	return forms
end

-- The contracts `player`'s placed Gnome Huts are on, each once (a Hut still picking has none yet).
function DefenseService.contractsOf(player: Player): { Types.ContractId }
	local contracts: { Types.ContractId } = {}
	for defense in placed do
		local contract = defense:GetAttribute(ATTR.Contract)
		if
			defense:GetAttribute(ATTR.Owner) == player.UserId
			and typeof(contract) == "string"
			and Config.CONTRACTS[contract]
			and not table.find(contracts, contract)
		then
			table.insert(contracts, contract :: Types.ContractId)
		end
	end
	return contracts
end

-- The defense standing on cell (x, z) of grid `gridIndex`, or nil.
function DefenseService.at(gridIndex: number, x: number, z: number): Model?
	return occupied[BuildRules.cellKeys(gridIndex, x, z, 1)[1]]
end

-- Removes every defense `userId` owns at once, no refund (the Practice Yard's lane reset, or its owner leaving;
-- the Testing Range's Clear lane only those `where` keeps): traps before the mounts they could stand on.
function DefenseService.removeOwned(userId: number, where: ((defense: Model) -> boolean)?)
	local mounts = {}
	for defense in placed do
		if defense:GetAttribute(ATTR.Owner) == userId and (not where or where(defense)) then
			if mountGrids[defense] then
				table.insert(mounts, defense)
			else
				remove(defense)
			end
		end
	end
	for _, mount in mounts do
		for _, trap in trapsOn(mount) do
			remove(trap)
		end
		remove(mount)
	end
end

-- Takes `defense` down at once, no refund (the tutorial's rewind unbuilding its staged kill box).
function DefenseService.unbuild(defense: Model)
	if placed[defense] then
		for _, trap in trapsOn(defense) do
			remove(trap)
		end
		remove(defense)
	end
end

-- Removes every defense (the match ended).
function DefenseService.clear()
	table.clear(occupied)
	table.clear(placed)
	table.clear(building)
	table.clear(modifiers)
	table.clear(teamModifiers)
	table.clear(broken)
	table.clear(repairs)
	table.clear(credits)
	table.clear(statusTurns)
	placedList, targetList, wallList, blockerList = nil, nil, nil, nil
	for mount in mountGrids do
		dropMountGrids(mount)
	end
	folder:ClearAllChildren()
	RouteService.clear()
end

-- Whether `player` may hold the repair or upgrade key to sweep over defenses. The one place a future product or game
-- pass plugs in (user decides later, PENDING.md): it only adds a convenience over RequestRepairDefense and
-- RequestUpgradeDefense, which stay open to everyone.
function DefenseService.holdAccess(_player: Player): boolean
	return Config.HOLD_MANAGE.access == "Free"
end

-- Uses `arenaGrids` for placement, except cells inside the `noBuild` boxes, with mounts kept out of the map parts
-- `solids` (MapService.getMountBlockers), over the floors `floorAt` gives (the
-- top at or under a point, RouteService.groundAt). `canBuild(player)` says whether that player may build right now (build phase, in the
-- match), `canManage(player)` whether they may upgrade and sell (build or combat phase); outside the build phase
-- only defenses in reach (BuildRules.inReach). Call once.
function DefenseService.start(
	arenaGrids: { Types.Grid },
	noBuild: { Types.Box },
	decor: { Types.Box },
	solids: { BasePart },
	floorAt: (point: Vector3) -> number,
	canBuild: (player: Player) -> boolean,
	canManage: (player: Player) -> boolean
)
	grids = BuildRules.merge(arenaGrids)
	arenaGridCount = #grids
	gridCount = arenaGridCount
	noBuildBoxes = noBuild
	mapSolids = BuildRules.mapSolids(solids)
	groundAt = floorAt
	BuildRules.block(grids, noBuild)
	BuildRules.blockDecor(grids, decor)
	local state = Instance.new("Folder")
	buildState = state
	state.Name = BuildRules.FOLDER
	for index, grid in grids do
		state:SetAttribute(BuildRules.gridAttr(index), grid.cframe)
		state:SetAttribute(BuildRules.gridSizeAttr(index), grid.size)
		state:SetAttribute(BuildRules.gridBlockedAttr(index), BuildRules.encodeBlocked(grid))
		state:SetAttribute(BuildRules.gridHolesAttr(index), BuildRules.encodeBlocked(grid, true))
	end
	for index, box in noBuild do
		state:SetAttribute(BuildRules.noBuildAttr(index), box.cframe)
		state:SetAttribute(BuildRules.noBuildSizeAttr(index), box.size)
	end
	state.Parent = ReplicatedStorage
	folder.Parent = workspace
	-- Checkpoint gates (CheckpointService) are walls too: every enemy whose route crosses one stops and hits it.
	EnemyService.setDefenses(DefenseService.targets, function()
		return CheckpointService.withGates(DefenseService.walls())
	end, function()
		return CheckpointService.withGates(DefenseService.blockers())
	end, function(defense, damage)
		if CheckpointService.owns(defense) then
			CheckpointService.hurt(defense, damage)
		else
			DefenseService.attacked(defense, damage)
		end
	end, function(defense, damage)
		if CheckpointService.owns(defense) then
			CheckpointService.hurt(defense, damage)
		else
			DefenseService.smash(defense, damage)
		end
	end, DefenseService.daze)
	WeaponService.setNearTrap(DefenseService.nearTrap)
	-- A new thread reaches every one of the player's defenses of that form (PerkRules.ATTR.Specs).
	-- Its zone and max HP follow first, so Trap and Tower reload both on the Specs change.
	PerkService.onSpecs(function(player, form)
		local specs = PerkService.specs(player, form)
		for defense in placed do
			if defense:GetAttribute(ATTR.Owner) == player.UserId and defense:GetAttribute(ATTR.Defense) == form then
				-- "" = none now (cheat mode removes them); nil would mean its current Specs.
				local stats = statsOf(defense, nil, specs or "")
				if stats then
					refit(defense, stats, statsOf(defense))
				end
				defense:SetAttribute(PerkRules.ATTR.Specs, specs)
			end
		end
	end)

	local nextJamTick = 0
	RunService.Heartbeat:Connect(function(seconds)
		local time = MatchClock.now()
		stepRepairs(seconds, time)
		if time < nextJamTick then
			return
		end
		nextJamTick = time + Config.AURA_TICK
		for defense, body in placed do
			local jam = EnemyService.cooldownAt(body.cframe.Position)
			DefenseService.modify(defense, "Jamming", if jam > 1 then { cooldown = jam } else nil)
			defense:SetAttribute(ATTR.Jam, if jam > 1 then jam else nil)
		end
	end)

	inBuildPhase = canBuild
	local function shareHoldAccess(player: Player)
		player:SetAttribute(ATTR.HoldManage, DefenseService.holdAccess(player))
	end
	Players.PlayerAdded:Connect(shareHoldAccess)
	for _, player in Players:GetPlayers() do
		shareHoldAccess(player)
	end
	RemoteService.listen("RequestPlaceDefense", {
		Validate.oneOf(BuildRules.IDS),
		Validate.integer(1, BuildRules.MAX_GRIDS),
		Validate.integer(0, BuildRules.MAX_CELLS),
		Validate.integer(0, BuildRules.MAX_CELLS),
		Validate.integer(0, 3),
	}, function(player, id, gridIndex, x, z, rotation)
		if canManage(player) then
			DefenseService.place(
				player,
				id :: string,
				gridIndex :: number,
				x :: number,
				z :: number,
				rotation :: number
			)
		end
	end)

	RemoteService.listen("RequestPlaceLine", {
		Validate.oneOf(BuildRules.IDS),
		Validate.integer(1, BuildRules.MAX_GRIDS),
		Validate.integer(0, BuildRules.MAX_CELLS),
		Validate.integer(0, BuildRules.MAX_CELLS),
		Validate.integer(0, BuildRules.MAX_CELLS),
		Validate.integer(0, BuildRules.MAX_CELLS),
	}, function(player, id, gridIndex, x1, z1, x2, z2)
		if canManage(player) then
			DefenseService.placeLine(
				player,
				id :: string,
				gridIndex :: number,
				x1 :: number,
				z1 :: number,
				x2 :: number,
				z2 :: number
			)
		end
	end)

	local function mayReach(player: Player, defense: Model): boolean
		if not canManage(player) then
			return false
		elseif canBuild(player) then
			return true
		end
		local position = PlayerService.position(player)
		local body = placed[defense]
		return position ~= nil and body ~= nil and BuildRules.inReach(body.cframe.Position, position)
	end

	RemoteService.listen("RequestUpgradeDefense", { Validate.instance("Model", folder) }, function(player, defense)
		if mayReach(player, defense :: Model) then
			DefenseService.upgrade(player, defense :: Model)
		end
	end)

	RemoteService.listen("RequestSellDefense", { Validate.instance("Model", folder) }, function(player, defense)
		if mayReach(player, defense :: Model) then
			DefenseService.sell(player, defense :: Model)
		end
	end)

	RemoteService.listen("RequestRepairDefense", { Validate.instance("Model", folder) }, function(player, defense)
		if mayReach(player, defense :: Model) then
			DefenseService.repair(player, defense :: Model)
		end
	end)

	if RunService:IsStudio() then
		local debugDaze = Instance.new("BindableEvent")
		debugDaze.Name = "DebugDazeDefense"
		debugDaze.Event:Connect(function(defense: unknown)
			if typeof(defense) == "Instance" and defense:IsA("Model") then
				DefenseService.daze(defense)
			end
		end)
		debugDaze.Parent = ServerStorage

		local debugModify = Instance.new("BindableEvent")
		debugModify.Name = "DebugModifyDefense"
		debugModify.Event:Connect(
			function(defense: unknown, source: unknown, cooldown: unknown, power: unknown, seconds: unknown)
				if
					typeof(defense) == "Instance"
					and defense:IsA("Model")
					and typeof(source) == "string"
					and (cooldown == nil or typeof(cooldown) == "number")
					and (power == nil or typeof(power) == "number")
					and (seconds == nil or typeof(seconds) == "number")
				then
					DefenseService.modify(defense, source, {
						cooldown = cooldown :: number?,
						power = power :: number?,
						untilTime = if seconds then MatchClock.now() + seconds :: number else nil,
					})
				end
			end
		)
		debugModify.Parent = ServerStorage

		local debugPlace = Instance.new("BindableEvent")
		debugPlace.Name = "DebugPlaceDefense"
		debugPlace.Event:Connect(
			function(player: unknown, id: unknown, gridIndex: unknown, x: unknown, z: unknown, rotation: unknown)
				if
					typeof(player) == "Instance"
					and player:IsA("Player")
					and typeof(id) == "string"
					and Config.DEFENSES[id]
					and typeof(gridIndex) == "number"
					and typeof(x) == "number"
					and typeof(z) == "number"
				then
					DefenseService.place(
						player,
						id,
						gridIndex,
						x,
						z,
						if typeof(rotation) == "number" then rotation else 0,
						true
					)
				end
			end
		)
		debugPlace.Parent = ServerStorage

		local debugClear = Instance.new("BindableEvent")
		debugClear.Name = "DebugClearDefenses"
		debugClear.Event:Connect(DefenseService.clear)
		debugClear.Parent = ServerStorage

		local debugDamage = Instance.new("BindableEvent")
		debugDamage.Name = "DebugDamageDefense"
		debugDamage.Event:Connect(function(defense: unknown, amount: unknown)
			if typeof(defense) == "Instance" and defense:IsA("Model") and typeof(amount) == "number" then
				hurt(defense, amount)
			end
		end)
		debugDamage.Parent = ServerStorage
	end
end

return DefenseService
