--!strict
-- The test range (mode "Range"; DESIGN: Test range): each EnemySpawn is a lane (RangeRules). A lane can hold a
-- dummy (RequestRangeDummy) that walks it on a loop (EnemyService.setLooping) and, after it dies, comes back
-- Config.RANGE_RESPAWN later; its time to kill (first damage, to HP or armor, or knock, until death) goes to the lane's
-- Ttk attribute. A boss sent down a lane walks it once. Lanes and their dummies reach clients as RangeRules
-- attributes on MatchState.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ArmorRules = require(ReplicatedStorage.Shared.ArmorRules)
local BossService = require(script.Parent.BossService)
local Config = require(ReplicatedStorage.Shared.Config)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local EnemyService = require(script.Parent.EnemyService)
local MapService = require(script.Parent.MapService)
local RangeRules = require(ReplicatedStorage.Shared.RangeRules)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

local TICK = 0.1

type Lane = {
	dummy: RangeRules.Dummy?,
	-- The dummy walking now, its HP plus armor when it spawned, and when it was first hurt or knocked (0 = not yet).
	instance: Folder?,
	full: number,
	hitAt: number,
	-- When the next dummy may spawn.
	respawnAt: number,
	connection: RBXScriptConnection?,
}

local RangeService = {}

local lanes: { Lane } = {}
local state: Folder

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

local function set(index: number, dummy: RangeRules.Dummy?)
	local lane = lanes[index]
	drop(lane)
	lane.dummy, lane.respawnAt = dummy, 0
	state:SetAttribute(RangeRules.laneAttr(index, "Dummy"), if dummy then RangeRules.label(dummy) else nil)
	state:SetAttribute(RangeRules.laneAttr(index, "Ttk"), nil)
	state:SetAttribute(RangeRules.laneAttr(index, "TtkAt"), nil)
end

local function spawn(index: number, lane: Lane, dummy: RangeRules.Dummy)
	EnemyService.setSpawnTurn(index)
	local instance = EnemyService.spawn(dummy.kind, dummy.armor, dummy.aura, nil, nil, dummy.elite)
	lane.instance, lane.hitAt = instance, 0
	lane.full = toughness(instance, dummy)
	lane.connection = instance.AttributeChanged:Connect(function(name)
		local knocked = name == EnemyRules.ATTR.KnockAt
		if lane.hitAt == 0 and (knocked or toughness(instance, dummy) < lane.full) then
			lane.hitAt = now()
		end
	end)
end

local function step()
	local time = now()
	for index, lane in lanes do
		local dummy = lane.dummy
		if not dummy then
			continue
		end
		local instance = lane.instance
		if instance and instance.Parent == nil then
			-- Died (or fell in the pit).
			if lane.hitAt > 0 then
				state:SetAttribute(RangeRules.laneAttr(index, "Ttk"), time - lane.hitAt)
				state:SetAttribute(RangeRules.laneAttr(index, "TtkAt"), time)
			end
			if lane.connection then
				lane.connection:Disconnect()
				lane.connection = nil
			end
			lane.instance = nil
			lane.respawnAt = time + Config.RANGE_RESPAWN
		elseif not instance and time >= lane.respawnAt then
			spawn(index, lane, dummy)
		end
	end
end

-- Runs the range's lanes on `arena`'s spawns; RequestRangeDummy is taken from players `inRange` says are in
-- it. Call once, after EnemyService and RouteService start.
function RangeService.start(stateFolder: Folder, arena: Model, inRange: (player: Player) -> boolean)
	state = stateFolder
	EnemyService.setLooping(true)
	for index, point in MapService.getSpawns(arena) do
		lanes[index] = { full = 0, hitAt = 0, respawnAt = 0 }
		state:SetAttribute(RangeRules.laneAttr(index, "At"), point)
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
		if index == 0 then
			for i in lanes do
				set(i, dummy)
			end
			if not dummy then
				EnemyService.clear()
			end
		else
			set(index, dummy)
		end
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
