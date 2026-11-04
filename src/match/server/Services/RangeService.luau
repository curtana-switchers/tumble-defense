--!strict
-- The test range (mode "Range"; DESIGN: Test range): each EnemySpawn is a lane (RangeRules). A lane can hold a
-- dummy (RequestRangeDummy) that walks it on a loop (EnemyService.setLooping) and, after it dies, comes back
-- Config.RANGE_RESPAWN later; its time to kill (first damage, to HP or armor, or knock, until death) goes to the lane's
-- Ttk attribute. A boss sent down a lane walks it once. Lanes and their dummies reach clients as RangeRules
-- attributes on MatchState, with each lane's readout (damage, DPS, kills and times to kill, crowd control) since
-- the last RequestRangeReset; each player's weapon readout (damage their weapon hits dealt to any enemy here,
-- from EnemyService.onDamage) goes on the Player. A lane's EnemySpawn (SandboxMap) can fill it on arrival (Fill),
-- stand its dummies where they spawn (Still: EnemyService.standAt) and hold several at once (Count, Gap studs
-- apart along it); each comes back on its own. The map's TestSpots are published for Go to (RequestSandboxGoTo).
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
local PlayerService = require(script.Parent.PlayerService)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local StatusRules = require(ReplicatedStorage.Shared.StatusRules)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

local TICK = 0.1
-- The most dummies one lane may hold (its spawn's Count).
local MAX_COUNT = 12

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

-- One of a lane's dummies.
type Slot = {
	-- The dummy out now, its HP plus armor when it spawned, and when it was first hurt or knocked (0 = not yet).
	instance: Folder?,
	full: number,
	hitAt: number,
	-- When its HP hit 0 (0 = not yet): a defeated enemy lingers a moment before it is removed.
	diedAt: number,
	-- When the next dummy may spawn.
	respawnAt: number,
	connection: RBXScriptConnection?,
}

type Lane = {
	dummy: RangeRules.Dummy?,
	stats: Stats,
	-- Its dummies stand where they spawn, slot k `gap` * (k - 1) studs along the lane.
	still: boolean,
	gap: number,
	slots: { Slot },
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

local function newSlot(): Slot
	return { full = 0, hitAt = 0, diedAt = 0, respawnAt = 0 }
end

-- Writes lane `index`'s readout attributes.
local function show(index: number, lane: Lane, time: number)
	local stats = lane.stats
	local engaged = stats.engaged
	for _, slot in lane.slots do
		engaged += if slot.instance and slot.hitAt > 0 then time - slot.hitAt else 0
	end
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
	for _, slot in lane.slots do
		if slot.connection then
			slot.connection:Disconnect()
			slot.connection = nil
		end
		if slot.instance then
			EnemyService.despawn(slot.instance)
			slot.instance = nil
		end
		slot.respawnAt = 0
	end
end

-- Empties lane `index`'s readout and time to kill; its next dummies come at once.
local function restart(index: number, lane: Lane)
	drop(lane)
	lane.stats = newStats()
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
		for _, slot in lane.slots do
			if slot.instance == instance then
				lane.stats.damage += dealt
			end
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

-- Spawns slot `at` of lane `index`'s dummies.
local function spawn(index: number, lane: Lane, at: number, dummy: RangeRules.Dummy)
	local slot = lane.slots[at]
	EnemyService.setSpawnTurn(index)
	local instance = EnemyService.spawn(dummy.kind, dummy.armor, dummy.aura, nil, nil, dummy.elite)
	if lane.still then
		EnemyService.standAt(instance, lane.gap * (at - 1))
	end
	slot.instance, slot.hitAt, slot.diedAt = instance, 0, 0
	slot.full = toughness(instance, dummy)
	-- Each status's stacks last seen, so only added stacks count.
	local stacks: { [string]: number } = {}
	slot.connection = instance.AttributeChanged:Connect(function(name)
		if name == EnemyRules.ATTR.Hp and instance:GetAttribute(name) == 0 and slot.diedAt == 0 then
			slot.diedAt = now()
		end
		-- Set on a knock, cleared when it ends.
		local knocked = name == EnemyRules.ATTR.KnockAt and instance:GetAttribute(name) ~= nil
		if slot.hitAt == 0 and (knocked or toughness(instance, dummy) < slot.full) then
			slot.hitAt = now()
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
		local stats = lane.stats
		for at, slot in lane.slots do
			local instance = slot.instance
			if instance and instance.Parent == nil then
				-- Died (or fell in the pit).
				if slot.hitAt > 0 then
					local ttk = (if slot.diedAt > 0 then slot.diedAt else time) - slot.hitAt
					state:SetAttribute(RangeRules.laneAttr(index, "Ttk"), ttk)
					state:SetAttribute(RangeRules.laneAttr(index, "TtkAt"), time)
					stats.kills += 1
					stats.ttkSum += ttk
					stats.engaged += ttk
				end
				if slot.connection then
					slot.connection:Disconnect()
					slot.connection = nil
				end
				slot.instance = nil
				slot.respawnAt = time + Config.RANGE_RESPAWN
			elseif not instance and time >= slot.respawnAt then
				spawn(index, lane, at, dummy)
			elseif instance then
				local held, knocked, slowed = EnemyService.crowdControl(instance)
				stats.stun += if held then elapsed else 0
				stats.knocked += if knocked then elapsed else 0
				stats.slow += if slowed then elapsed else 0
			end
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
	local markers = MapService.getSpawnMarkers(arena)
	for index, point in MapService.getSpawns(arena) do
		local marker = markers[index]
		local count, gap, sign = marker:GetAttribute("Count"), marker:GetAttribute("Gap"), marker:GetAttribute("Sign")
		local slots = {}
		for at = 1, if typeof(count) == "number" then math.clamp(math.floor(count), 1, MAX_COUNT) else 1 do
			slots[at] = newSlot()
		end
		lanes[index] = {
			stats = newStats(),
			still = marker:GetAttribute("Still") == true,
			gap = if typeof(gap) == "number" then gap else 0,
			slots = slots,
		}
		state:SetAttribute(RangeRules.laneAttr(index, "At"), point)
		if typeof(sign) == "Vector3" then
			state:SetAttribute(RangeRules.laneAttr(index, "Sign"), point + sign)
		end
		show(index, lanes[index], now())
	end
	state:SetAttribute(RangeRules.ATTR.Lanes, #lanes)

	-- The stations, in their order, for Go to.
	local spots = MapService.getTagged(arena, RangeRules.SPOT_TAG)
	table.sort(spots, function(a, b)
		return (a:GetAttribute("Order") :: number? or 0) < (b:GetAttribute("Order") :: number? or 0)
	end)
	for index, spot in spots do
		-- Standing on the spot, facing the way it faces.
		local at = spot.CFrame * CFrame.new(0, 3 - spot.Size.Y / 2, 0)
		state:SetAttribute(RangeRules.spotAttr(index, "Station"), spot:GetAttribute("Station"))
		state:SetAttribute(RangeRules.spotAttr(index, "Icon"), spot:GetAttribute("Icon"))
		state:SetAttribute(RangeRules.spotAttr(index, "At"), at)
	end
	state:SetAttribute(RangeRules.ATTR.Spots, #spots)
	RemoteService.listen("RequestSandboxGoTo", { Validate.integer(1, math.max(#spots, 1)) }, function(player, spot)
		local at = state:GetAttribute(RangeRules.spotAttr(spot :: number, "At"))
		if inRange(player) and typeof(at) == "CFrame" then
			PlayerService.teleport(player, at)
		end
	end)

	local ids = RangeRules.spawnIds()
	local what = table.clone(ids.kinds)
	table.insert(what, "")
	table.move(ids.bosses, 1, #ids.bosses, #what + 1, what)
	local armorIds, auraIds = ids.armor, ids.auras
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
		local pieces = RangeRules.armorSet(armor :: { Types.ArmorId })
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
			local pieces = if typeof(armor) == "table" then RangeRules.armorSet(armor :: { Types.ArmorId }) else {}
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
	-- Lanes the map fills on arrival.
	for index, marker in markers do
		local fill = marker:GetAttribute("Fill")
		local stats = if typeof(fill) == "string" then (Config.ENEMIES :: any)[fill] :: Types.EnemyStats? else nil
		if stats and not stats.boss then
			set(index, { kind = fill :: Types.EnemyKind, armor = {}, aura = nil, elite = false })
		end
	end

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
