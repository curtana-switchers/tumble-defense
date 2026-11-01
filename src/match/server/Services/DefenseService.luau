--!strict
-- Placing, upgrading and selling defenses on the arena's grids (BuildRules), in the build phase only. Only traps in
-- the player's loadout can be placed (LoadoutService). Placing
-- and upgrading (UpgradeRules: Tier and Zone change) spend coins (EconomyService); selling refunds part
-- of all that was spent. Upgrades and sales are for the owner or, once they left, anyone. Blocking defenses
-- (`blocks`) reroute enemies (RouteService) and are refused where they would seal every route.
-- Grids reach clients as ReplicatedStorage[BuildRules.FOLDER] attributes; placed defenses are Models in
-- Workspace[BuildRules.DEFENSES_FOLDER] with BuildRules.ATTR, tagged DefenseRules.TAG and their kind, which
-- binds their behavior (Components/Trap, Components/Tower; hits go through `strike`, surfaces left behind through
-- `leave`). A defense's Specs (its owner's Specializations for its form, PerkService) change its stats in
-- the components (PerkRules.specialize). Every change to a defense's cooldown or power is a defense modifier by source (`modify`,
-- ModifierRules), read through `cooldown`, `off` and `strike`. Defenses have no HP: enemies that attack defenses
-- find them through `bodies` and Daze the one they hit (`daze`, EnemyService.setDefenses), a "Dazed" modifier that
-- switches it off for Config.DEFENSE_DAZE_TIME (DazedUntil for clients). Every Config.AURA_TICK the Jamming auras
-- over each defense (EnemyService.cooldownAt) set its "Jamming" cooldown modifier (Jam for clients).
-- In Studio, ServerStorage.DebugDazeDefense (BindableEvent: defense Model) Dazes one and
-- ServerStorage.DebugModifyDefense (defense, source, cooldown, power, seconds) adds a modifier, for tests.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DefenseModel = require(ReplicatedStorage.Shared.DefenseModel)
local DefenseRules = require(ReplicatedStorage.Shared.DefenseRules)
local EconomyService = require(script.Parent.EconomyService)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local EnemyService = require(script.Parent.EnemyService)
local LoadoutService = require(script.Parent.LoadoutService)
local ModifierRules = require(ReplicatedStorage.Shared.ModifierRules)
local PerkRules = require(ReplicatedStorage.Shared.PerkRules)
local PerkService = require(script.Parent.PerkService)
local PlayerService = require(script.Parent.PlayerService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local RouteService = require(script.Parent.RouteService)
local SurfaceService = require(script.Parent.SurfaceService)
local Types = require(ReplicatedStorage.Shared.Types)
local UpgradeRules = require(ReplicatedStorage.Shared.UpgradeRules)
local Validate = require(ReplicatedStorage.Shared.Validate)

local ATTR = BuildRules.ATTR

local DefenseService = {}

local folder = Instance.new("Folder")
folder.Name = BuildRules.DEFENSES_FOLDER

local grids: { Types.Grid } = {}
local groundY = 0
-- Cell key -> the defense covering it.
local occupied: { [string]: Model } = {}
-- Every standing defense's body, and the same as a list (built on use, cleared when `placed` changes).
local placed: { [Model]: Types.DefenseBody } = {}
local placedList: { Types.DefenseBody }? = nil
-- Each standing defense's modifiers by source.
local modifiers: { [Model]: { [string]: ModifierRules.DefenseModifier } } = {}

local function cellsOf(defense: Model): { string }
	local stats = Config.DEFENSES[defense:GetAttribute(ATTR.Defense) :: string]
	return BuildRules.cellKeys(
		defense:GetAttribute(ATTR.Grid) :: number,
		defense:GetAttribute(ATTR.X) :: number,
		defense:GetAttribute(ATTR.Z) :: number,
		stats.size
	)
end

-- Places `id` for `player` if it is in their loadout, fits and they can pay. Returns the new defense, or nil.
function DefenseService.place(
	player: Player,
	id: Types.DefenseId,
	gridIndex: number,
	x: number,
	z: number,
	rotation: number
): Model?
	local stats = Config.DEFENSES[id]
	local position = PlayerService.position(player)
	if not stats or not position or not LoadoutService.hasTrap(player, id) then
		return nil
	end
	local problem = BuildRules.canPlace(grids, occupied, stats, gridIndex, x, z, EconomyService.get(player), position)
	local grid = grids[gridIndex]
	local cframe, size = BuildRules.bodyOf(grid, stats, x, z, rotation)
	if not problem and stats.blocks and RouteService.seals({ cframe = cframe, size = size }) then
		problem = "Seals"
	end
	if
		problem
		or not EconomyService.spend(player, stats.cost, Enum.AnalyticsEconomyTransactionType.Gameplay, `Place:{id}`)
	then
		return nil
	end
	local zone = DefenseRules.zone(grid, stats, x, z, rotation, groundY)
	local defense = DefenseModel.build(stats, cframe, size)
	defense:SetAttribute(ATTR.Defense, id)
	defense:SetAttribute(ATTR.Owner, player.UserId)
	defense:SetAttribute(ATTR.Grid, gridIndex)
	defense:SetAttribute(ATTR.X, x)
	defense:SetAttribute(ATTR.Z, z)
	defense:SetAttribute(ATTR.Rotation, rotation)
	defense:SetAttribute(ATTR.Spent, stats.cost)
	defense:SetAttribute(ATTR.Tier, 0)
	defense:SetAttribute(PerkRules.ATTR.Specs, PerkService.specs(player, id))
	defense:SetAttribute(ATTR.Zone, zone.cframe)
	defense:SetAttribute(ATTR.ZoneSize, zone.size)
	defense:SetAttribute(ATTR.ZoneRound, zone.round)
	for _, key in cellsOf(defense) do
		occupied[key] = defense
	end
	placed[defense] = { instance = defense, cframe = cframe, size = size }
	placedList = nil
	modifiers[defense] = {}
	defense:AddTag(DefenseRules.TAG)
	defense:AddTag(stats.kind)
	defense.Parent = folder
	if stats.blocks then
		RouteService.block(defense, { cframe = cframe, size = size })
	end
	return defense
end

-- Frees a defense's cells and destroys it.
local function remove(defense: Model)
	for _, key in cellsOf(defense) do
		occupied[key] = nil
	end
	placed[defense] = nil
	placedList = nil
	modifiers[defense] = nil
	RouteService.unblock(defense)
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

-- Dazes a standing defense: it doesn't fire for Config.DEFENSE_DAZE_TIME from now (a new Daze restarts it).
function DefenseService.daze(defense: Model)
	if placed[defense] then
		local untilTime = workspace:GetServerTimeNow() + Config.DEFENSE_DAZE_TIME
		DefenseService.modify(defense, "Dazed", { off = true, untilTime = untilTime })
		defense:SetAttribute(ATTR.DazedUntil, untilTime)
	end
end

-- True while a modifier switches `defense` off at server time `time` (Dazed).
function DefenseService.off(defense: Model, time: number): boolean
	local _, _, off = ModifierRules.defense(modifiers[defense] or {}, time)
	return off
end

-- Every standing defense's body. Shared, read only.
function DefenseService.bodies(): { Types.DefenseBody }
	if placedList then
		return placedList
	end
	local list = {}
	for _, body in placed do
		table.insert(list, body)
	end
	placedList = list
	return list
end

-- `stats.cooldown` for `defense` right now, times its modifiers' cooldown multipliers (Jamming lengthens it).
function DefenseService.cooldown(defense: Model, stats: Types.DefenseStats): number
	local cooldown = ModifierRules.defense(modifiers[defense] or {}, workspace:GetServerTimeNow())
	return stats.cooldown * cooldown
end

-- One hit from `defense` on an enemy: `stats.damage` of its element (times its modifiers' power and raised by its
-- Juggle, EnemyRules.juggleBonus),
-- a stack of `stats.status`, then a launch (DefenseRules.pushVelocity) from a defense whose body has `body` and
-- whose zone is `zone`.
function DefenseService.strike(
	defense: Model,
	stats: Types.DefenseStats,
	body: CFrame,
	zone: Types.Zone,
	enemy: EnemyService.EnemyBody
)
	local _, power = ModifierRules.defense(modifiers[defense] or {}, workspace:GetServerTimeNow())
	local multiplier = power * EnemyRules.juggleBonus(EnemyService.juggle(enemy.instance, defense))
	if EnemyService.hit(enemy.instance, stats.damage * multiplier, stats.element) then
		return
	end
	if stats.status then
		EnemyService.applyStatus(enemy.instance, stats.status)
	end
	local velocity = DefenseRules.pushVelocity(stats, body, zone, enemy.position)
	if velocity.Magnitude > 0 then
		EnemyService.knock(enemy.instance, velocity)
	end
end

-- Leaves `stats.leaves` (if any) on the floor cells within `stats.leavesRadius` of the floor under `position`.
function DefenseService.leave(stats: Types.DefenseStats, position: Vector3)
	if stats.leaves then
		SurfaceService.place(Vector3.new(position.X, groundY, position.Z), stats.leavesRadius or 0, stats.leaves)
	end
end

-- True when `player` may upgrade or sell `defense`: it stands and is theirs, or its owner left.
local function mayManage(player: Player, defense: Model): boolean
	local owner = defense:GetAttribute(ATTR.Owner)
	return placed[defense] ~= nil and (owner == player.UserId or not Players:GetPlayerByUserId(owner :: number))
end

-- Buys `defense`'s next tier for `player`. Its zone follows its new reach. True when upgraded.
function DefenseService.upgrade(player: Player, defense: Model): boolean
	if not mayManage(player, defense) then
		return false
	end
	local id = defense:GetAttribute(ATTR.Defense) :: string
	local tier = UpgradeRules.tier(defense:GetAttribute(ATTR.Tier))
	local nextTier = UpgradeRules.nextTier(id, tier)
	local stats = UpgradeRules.stats(id, tier + 1)
	if
		not nextTier
		or not stats
		or not EconomyService.spend(
			player,
			nextTier.cost,
			Enum.AnalyticsEconomyTransactionType.Gameplay,
			`Upgrade:{id}:{tier + 1}`
		)
	then
		return false
	end
	local zone = DefenseRules.zone(
		grids[defense:GetAttribute(ATTR.Grid) :: number],
		stats,
		defense:GetAttribute(ATTR.X) :: number,
		defense:GetAttribute(ATTR.Z) :: number,
		defense:GetAttribute(ATTR.Rotation) :: number,
		groundY
	)
	defense:SetAttribute(ATTR.Spent, (defense:GetAttribute(ATTR.Spent) :: number) + nextTier.cost)
	defense:SetAttribute(ATTR.Zone, zone.cframe)
	defense:SetAttribute(ATTR.ZoneSize, zone.size)
	-- Last: Trap, Tower and clients reload stats and zone when it changes.
	defense:SetAttribute(ATTR.Tier, tier + 1)
	return true
end

-- Sells `defense` for `player` (its owner, or anyone once the owner left). True when sold.
function DefenseService.sell(player: Player, defense: Model): boolean
	if not mayManage(player, defense) then
		return false
	end
	EconomyService.give(
		player,
		BuildRules.refund(defense:GetAttribute(ATTR.Spent) :: number),
		`Sell:{defense:GetAttribute(ATTR.Defense)}`
	)
	remove(defense)
	return true
end

-- Removes every defense (the match ended).
function DefenseService.clear()
	table.clear(occupied)
	table.clear(placed)
	table.clear(modifiers)
	placedList = nil
	folder:ClearAllChildren()
	RouteService.clear()
end

-- Uses `arenaGrids` for placement, except cells inside the `noBuild` boxes, over a floor at `floorY`
-- (EnemyRules.groundY). `canBuild(player)` says whether that player may build right now (build phase, in the
-- match), `canManage(player)` whether they may upgrade and sell (build or combat phase); outside the build phase
-- only defenses in reach (BuildRules.inReach). Call once.
function DefenseService.start(
	arenaGrids: { Types.Grid },
	noBuild: { Types.Box },
	floorY: number,
	canBuild: (player: Player) -> boolean,
	canManage: (player: Player) -> boolean
)
	grids = arenaGrids
	groundY = floorY
	BuildRules.block(grids, noBuild)
	local state = Instance.new("Folder")
	state.Name = BuildRules.FOLDER
	for index, grid in grids do
		state:SetAttribute(BuildRules.gridAttr(index), grid.cframe)
		state:SetAttribute(BuildRules.gridSizeAttr(index), grid.size)
	end
	for index, box in noBuild do
		state:SetAttribute(BuildRules.noBuildAttr(index), box.cframe)
		state:SetAttribute(BuildRules.noBuildSizeAttr(index), box.size)
	end
	state.Parent = ReplicatedStorage
	folder.Parent = workspace
	EnemyService.setDefenses(DefenseService.bodies, DefenseService.daze)
	-- A new Specialization reaches every one of the player's defenses of that form (PerkRules.ATTR.Specs).
	PerkService.onSpecs(function(player, form)
		local specs = PerkService.specs(player, form)
		for defense in placed do
			if defense:GetAttribute(ATTR.Owner) == player.UserId and defense:GetAttribute(ATTR.Defense) == form then
				defense:SetAttribute(PerkRules.ATTR.Specs, specs)
			end
		end
	end)

	local nextJamTick = 0
	RunService.Heartbeat:Connect(function()
		local time = workspace:GetServerTimeNow()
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

	RemoteService.listen("RequestPlaceDefense", {
		Validate.oneOf(BuildRules.IDS),
		Validate.integer(1, BuildRules.MAX_GRIDS),
		Validate.integer(0, BuildRules.MAX_CELLS),
		Validate.integer(0, BuildRules.MAX_CELLS),
		Validate.integer(0, 3),
	}, function(player, id, gridIndex, x, z, rotation)
		if canBuild(player) then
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
						untilTime = if seconds then workspace:GetServerTimeNow() + seconds :: number else nil,
					})
				end
			end
		)
		debugModify.Parent = ServerStorage
	end
end

return DefenseService
