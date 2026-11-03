--!strict
-- The test range (mode "Range"; DESIGN: Test range): each EnemySpawn is a lane (RangeRules). A lane can hold a
-- dummy (RequestRangeDummy) that walks it on a loop (EnemyService.setLooping) and, after it dies, comes back
-- Config.RANGE_RESPAWN later; its time to kill (first damage, to HP or armor, or knock, until death) goes to the lane's
-- Ttk attribute. A boss sent down a lane walks it once. Lanes and their dummies reach clients as RangeRules
-- attributes on MatchState, with each lane's readout (damage, DPS, kills and times to kill, crowd control) since
-- the last RequestRangeReset; each player's weapon readout (damage their weapon hits dealt to any enemy here,
-- from EnemyService.onDamage) goes on the Player. The last lane is the weapon range, run like the others.
-- In Studio, ServerStorage.DebugRangeDummy (BindableEvent: lane or 0 for every lane, kind or "" to empty it,
-- armor pieces) sets lane dummies and ServerStorage.DebugRangeReset clears every lane's readout, for tests
-- (tests/TtkLive.luau).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local ArmorRules = require(ReplicatedStorage.Shared.ArmorRules)
local BossService = require(script.Parent.BossService)
local Config = require(ReplicatedStorage.Shared.Config)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local EnemyService = require(script.Parent.EnemyService)
local MapService = require(script.Parent.MapService)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local StatusRules = require(ReplicatedStorage.Shared.StatusRules)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

local TICK = 0.1

-- A lane's readout since the last reset (RangeRules.FIELDS).
type Stats = {
	damage: number,
	-- Seconds from first hit to death of the dummies that died.
	engaged: number,
	kills: number,
	ttkSum: number,
	stun: number,
	knocked: number,
	slow: number,
	knocks: number,
	statuses: { [string]: number },
}

-- One player's readout for one weapon (RangeRules.activeTime).
type WeaponStats = { damage: number, hits: number, active: number, lastAt: number }

type Lane = {
	dummy: RangeRules.Dummy?,
	stats: Stats,
	-- The dummy walking now, its HP plus armor when it spawned, and when it was first hurt or knocked (0 = not yet).
	instance: Folder?,
	full: number,
	hitAt: number,
	-- When its HP hit 0 (0 = not yet): a defeated enemy lingers a moment before it is removed.
	diedAt: number,
	-- When the next dummy may spawn.
	respawnAt: number,
	connection: RBXScriptConnection?,
}

local RangeService = {}

local lanes: { Lane } = {}
local state: Folder
local weaponStats: { [Player]: { [Types.WeaponId]: WeaponStats } } = {}
local lastStep = 0
-- The match ended (`stop`): no more respawns.
local ended = false
-- Status attribute names to their display names.
local statusAttrs: { [string]: string } = {}
for status, stats in Config.STATUSES do
	statusAttrs[StatusRules.attr(status)] = stats.displayName
end

local function now(): number
	return workspace:GetServerTimeNow()
end

-- `instance`'s HP plus what its armor has left.
local function toughness(instance: Folder, dummy: RangeRules.Dummy): number
	local total = instance:GetAttribute(EnemyRules.ATTR.Hp) :: number? or 0
	for _, piece in dummy.armor do
		total += instance:GetAttribute(ArmorRules.attr(piece)) :: number? or 0
	end
	return total
end

local function newStats(): Stats
	return {
		damage = 0,
		engaged = 0,
		kills = 0,
		ttkSum = 0,
		stun = 0,
		knocked = 0,
		slow = 0,
		knocks = 0,
		statuses = {},
	}
end

-- Tenths, so attributes only change (and replicate) when the shown number does.
local function tenths(value: number): number
	return math.round(value * 10) / 10
end

-- Writes lane `index`'s readout attributes.
local function show(index: number, lane: Lane, time: number)
	local stats = lane.stats
	local engaged = stats.engaged + if lane.instance and lane.hitAt > 0 then time - lane.hitAt else 0
	local values: { [string]: number | string | nil } = {
		Kills = stats.kills,
		TtkAvg = if stats.kills > 0 then tenths(stats.ttkSum / stats.kills) else nil,
		Damage = math.round(stats.damage),
		Dps = tenths(RangeRules.dps(stats.damage, engaged)),
		Stun = tenths(stats.stun),
		Knocked = tenths(stats.knocked),
		Slow = tenths(stats.slow),
		Knocks = stats.knocks,
		Statuses = RangeRules.statusText(stats.statuses),
	}
	for _, field in { "Kills", "TtkAvg", "Damage", "Dps", "Stun", "Knocked", "Slow", "Knocks", "Statuses" } do
		state:SetAttribute(RangeRules.laneAttr(index, field), values[field])
	end
end

local function drop(lane: Lane)
	if lane.connection then
		lane.connection:Disconnect()
		lane.connection = nil
	end
	if lane.instance then
		EnemyService.despawn(lane.instance)
		lane.instance = nil
	end
end

-- Empties lane `index`'s readout and time to kill; its next dummy comes at once.
local function restart(index: number, lane: Lane)
	drop(lane)
	lane.stats, lane.respawnAt = newStats(), 0
	state:SetAttribute(RangeRules.laneAttr(index, "Ttk"), nil)
	state:SetAttribute(RangeRules.laneAttr(index, "TtkAt"), nil)
	show(index, lane, now())
end

local function set(index: number, dummy: RangeRules.Dummy?)
	local lane = lanes[index]
	lane.dummy = dummy
	state:SetAttribute(RangeRules.laneAttr(index, "Dummy"), if dummy then RangeRules.label(dummy) else nil)
	restart(index, lane)
end

-- Sets lane `index`'s dummy, or every lane's for 0 (emptying every lane also drops the strays).
local function setLanes(index: number, dummy: RangeRules.Dummy?)
	if index ~= 0 then
		set(index, dummy)
		return
	end
	for i in lanes do
		set(i, dummy)
	end
	if not dummy then
		EnemyService.clear()
	end
end

-- Clears every lane's readout; walking dummies start over, so no time to kill is cut short.
local function resetLanes()
	for index, lane in lanes do
		restart(index, lane)
	end
end

-- Clears `player`'s weapon readout.
local function resetWeapons(player: Player)
	for weapon in weaponStats[player] or {} :: { [Types.WeaponId]: WeaponStats } do
		for _, field in RangeRules.WEAPON_FIELDS do
			player:SetAttribute(RangeRules.weaponAttr(weapon, field), nil)
		end
	end
	weaponStats[player] = nil
end

-- Counts damage to a lane's dummy, and a player's weapon hit on any enemy.
local function onDamage(instance: Folder, dealt: number, credit: Types.Credit?)
	for _, lane in lanes do
		if lane.instance == instance then
			lane.stats.damage += dealt
			break
		end
	end
	-- The weapon that dealt it (a status it left too), not the one held now.
	local source = credit and credit.player
	local weapon = if credit and not credit.defense and Config.WEAPONS[credit.form] then credit.form else nil
	if not source or not weapon then
		return
	end
	local time = now()
	local byWeapon = weaponStats[source] or {}
	weaponStats[source] = byWeapon
	local interval = Config.WEAPONS[weapon].interval
	local entry = byWeapon[weapon]
	if entry then
		entry.active = RangeRules.activeTime(entry.active, time - entry.lastAt, interval)
	else
		entry = { damage = 0, hits = 0, active = interval, lastAt = time }
		byWeapon[weapon] = entry
	end
	entry.damage += dealt
	entry.hits += 1
	entry.lastAt = time
	source:SetAttribute(RangeRules.weaponAttr(weapon, "Damage"), math.round(entry.damage))
	source:SetAttribute(RangeRules.weaponAttr(weapon, "Hits"), entry.hits)
	source:SetAttribute(RangeRules.weaponAttr(weapon, "Dps"), tenths(RangeRules.dps(entry.damage, entry.active)))
end

local function spawn(index: number, lane: Lane, dummy: RangeRules.Dummy)
	EnemyService.setSpawnTurn(index)
	local instance = EnemyService.spawn(dummy.kind, dummy.armor, dummy.aura, nil, nil, dummy.elite)
	lane.instance, lane.hitAt, lane.diedAt = instance, 0, 0
	lane.full = toughness(instance, dummy)
	-- Each status's stacks last seen, so only added stacks count.
	local stacks: { [string]: number } = {}
	lane.connection = instance.AttributeChanged:Connect(function(name)
		if name == EnemyRules.ATTR.Hp and instance:GetAttribute(name) == 0 and lane.diedAt == 0 then
			lane.diedAt = now()
		end
		-- Set on a knock, cleared when it ends.
		local knocked = name == EnemyRules.ATTR.KnockAt and instance:GetAttribute(name) ~= nil
		if lane.hitAt == 0 and (knocked or toughness(instance, dummy) < lane.full) then
			lane.hitAt = now()
		end
		if knocked then
			lane.stats.knocks += 1
		end
		local status = statusAttrs[name]
		if status then
			local count = instance:GetAttribute(name) :: number? or 0
			local added = count - (stacks[name] or 0)
			stacks[name] = count
			if added > 0 then
				lane.stats.statuses[status] = (lane.stats.statuses[status] or 0) + added
			end
		end
	end)
end

local function step()
	if ended then
		return
	end
	local time = now()
	local elapsed = if lastStep > 0 then time - lastStep else 0
	lastStep = time
	for index, lane in lanes do
		local dummy = lane.dummy
		if not dummy then
			continue
		end
		local instance = lane.instance
		local stats = lane.stats
		if instance and instance.Parent == nil then
			-- Died (or fell in the pit).
			if lane.hitAt > 0 then
				local ttk = (if lane.diedAt > 0 then lane.diedAt else time) - lane.hitAt
				state:SetAttribute(RangeRules.laneAttr(index, "Ttk"), ttk)
				state:SetAttribute(RangeRules.laneAttr(index, "TtkAt"), time)
				stats.kills += 1
				stats.ttkSum += ttk
				stats.engaged += ttk
			end
			if lane.connection then
				lane.connection:Disconnect()
				lane.connection = nil
			end
			lane.instance = nil
			lane.respawnAt = time + Config.RANGE_RESPAWN
		elseif not instance and time >= lane.respawnAt then
			spawn(index, lane, dummy)
		elseif instance then
			local held, knocked, slowed = EnemyService.crowdControl(instance)
			stats.stun += if held then elapsed else 0
			stats.knocked += if knocked then elapsed else 0
			stats.slow += if slowed then elapsed else 0
		end
		show(index, lane, time)
	end
end

-- Runs the range's lanes on `arena`'s spawns; RequestRangeDummy and RequestRangeReset are taken from players
-- `inRange` says are in it. Call once, after EnemyService and RouteService start.
-- The match ended: lanes stop respawning their dummies.
function RangeService.stop()
	ended = true
end

function RangeService.start(stateFolder: Folder, arena: Model, inRange: (player: Player) -> boolean)
	state = stateFolder
	EnemyService.setLooping(true)
	for index, point in MapService.getSpawns(arena) do
		lanes[index] = { stats = newStats(), full = 0, hitAt = 0, diedAt = 0, respawnAt = 0 }
		state:SetAttribute(RangeRules.laneAttr(index, "At"), point)
		show(index, lanes[index], now())
	end
	state:SetAttribute(RangeRules.ATTR.Lanes, #lanes)

	local kinds, armorIds, auraIds = {}, {}, { "" }
	for kind, stats in Config.ENEMIES do
		if not stats.boss then
			table.insert(kinds, kind)
		end
	end
	local what = table.clone(kinds)
	table.insert(what, "")
	for id in Config.BOSSES do
		table.insert(what, id)
	end
	for id in Config.ARMOR do
		table.insert(armorIds, id)
	end
	for id in Config.AURAS do
		table.insert(auraIds, id)
	end
	RemoteService.listen("RequestRangeDummy", {
		Validate.integer(0, #lanes),
		Validate.oneOf(what),
		Validate.array(Validate.oneOf(armorIds), #armorIds),
		Validate.oneOf(auraIds),
		Validate.boolean(),
		Validate.oneOf({ "Mini", "Full" }),
	}, function(player, lane, kind, armor, aura, elite, size)
		if not inRange(player) then
			return
		end
		local index = lane :: number
		if (Config.BOSSES :: any)[kind] then
			EnemyService.setSpawnTurn(math.max(index, 1))
			BossService.spawn(kind :: Types.BossId, size :: Types.BossSize)
			return
		end
		-- Without duplicates, outermost first.
		local pieces: { Types.ArmorId } = {}
		for _, piece in ArmorRules.new(armor :: { Types.ArmorId }, 1) do
			table.insert(pieces, piece.id)
		end
		local dummy: RangeRules.Dummy? = if kind == ""
			then nil
			else {
				kind = kind :: Types.EnemyKind,
				armor = pieces,
				aura = if aura ~= "" then aura :: Types.AuraId else nil,
				elite = elite :: boolean,
			}
		setLanes(index, dummy)
	end)
	-- Clears every lane's readout (walking dummies start over, so no time to kill is cut short) and the caller's
	-- weapon readout.
	RemoteService.listen("RequestRangeReset", {}, function(player)
		if not inRange(player) then
			return
		end
		resetLanes()
		resetWeapons(player)
	end)
	EnemyService.onDamage(onDamage)
	if RunService:IsStudio() then
		local debugDummy = Instance.new("BindableEvent")
		debugDummy.Name = "DebugRangeDummy"
		debugDummy.Event:Connect(function(lane: unknown, kind: unknown, armor: unknown)
			if typeof(lane) ~= "number" or not lanes[lane] and lane ~= 0 or typeof(kind) ~= "string" then
				return
			end
			local pieces: { Types.ArmorId } = {}
			if typeof(armor) == "table" then
				for _, piece in ArmorRules.new(armor :: { Types.ArmorId }, 1) do
					table.insert(pieces, piece.id)
				end
			end
			local known = (Config.ENEMIES :: any)[kind] and not Config.ENEMIES[kind :: Types.EnemyKind].boss
			setLanes(
				lane,
				if known then { kind = kind :: Types.EnemyKind, armor = pieces, aura = nil, elite = false } else nil
			)
		end)
		debugDummy.Parent = ServerStorage
		local debugReset = Instance.new("BindableEvent")
		debugReset.Name = "DebugRangeReset"
		debugReset.Event:Connect(resetLanes)
		debugReset.Parent = ServerStorage
	end
	Players.PlayerRemoving:Connect(function(player)
		weaponStats[player] = nil
	end)

	task.spawn(function()
		while true do
			xpcall(step, function(message)
				warn(`[RangeService] step failed: {message}`, debug.traceback())
			end)
			task.wait(TICK)
		end
	end)
end

return RangeService
