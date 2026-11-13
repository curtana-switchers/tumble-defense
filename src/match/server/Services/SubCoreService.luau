--!strict
-- Sub-cores (Config.SUB_CORE; hard maps, user 2026-11-12): from the map's `SubCore` markers, each a box round its
-- crypt with attribute Holds (how many of the map's last lanes it keeps shut). Each is a Model tagged SubCore in the
-- arena (the marker inside it; clients draw its seal and HP bar, SubCore component) with MatchRules.ATTR SubCoreHp,
-- SubCoreMaxHp and SubCoreFallen. It is a Lure with a box (EnemyService.addLure): melee enemies passing within
-- their reach plus Config.SUB_CORE.reach stop and batter it until it falls. A standing one keeps its lanes shut
-- (`holds`, `held`, MatchRules.openLanes); a fallen one frees them from the next wave (`freed`, where MatchService
-- sends its extra enemies). `scale`, `mark` and `restore` work as CheckpointService's.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local EnemyService = require(script.Parent.EnemyService)
local MapService = require(script.Parent.MapService)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = MatchRules.ATTR
local TAG = "SubCore"

type SubCore = { model: Model, lure: Types.Lure, holds: number, hp: number, maxHp: number }

local SubCoreService = {}

local order: { SubCore } = {}
-- Each sub-core's HP at the marked wave start.
local marked: { [Model]: number } = {}
local fellListeners: { (model: Model) -> () } = {}

local function show(core: SubCore)
	core.model:SetAttribute(ATTR.SubCoreHp, core.hp)
	core.model:SetAttribute(ATTR.SubCoreMaxHp, core.maxHp)
	core.model:SetAttribute(ATTR.SubCoreFallen, if core.lure.dead then true else nil)
end

local function hurt(core: SubCore, damage: number)
	if core.lure.dead or damage <= 0 then
		return
	end
	core.hp = math.max(0, core.hp - damage)
	if core.hp <= 0 then
		core.lure.dead = true
		print(`[SubCoreService] {core.model.Name} fell`)
		for _, listener in fellListeners do
			task.spawn(listener, core.model)
		end
	end
	show(core)
end

-- Builds a sub-core at every SubCore marker in `arena`. Call once, after EnemyService.start.
function SubCoreService.start(arena: Instance)
	for i, marker in MapService.getTagged(arena, "SubCore") do
		local model = Instance.new("Model")
		model.Name = `SubCore{i}`
		local parent = marker.Parent
		marker.Parent = model
		model.PrimaryPart = marker
		local holds = marker:GetAttribute("Holds")
		local half = Vector3.new(marker.Size.X / 2, 0, marker.Size.Z / 2)
		local core: SubCore
		core = {
			model = model,
			holds = if typeof(holds) == "number" then math.max(0, math.floor(holds)) else 0,
			hp = Config.SUB_CORE.hp,
			maxHp = Config.SUB_CORE.hp,
			lure = {
				position = marker.Position - Vector3.new(0, marker.Size.Y / 2, 0),
				radius = math.min(half.X, half.Z),
				box = half,
				reach = Config.SUB_CORE.reach,
				decoy = false,
				stops = true,
				dead = false,
				hit = function(damage: number)
					hurt(core, damage)
				end,
			},
		}
		model.Parent = parent
		table.insert(order, core)
		show(core)
		EnemyService.addLure(core.lure)
		CollectionService:AddTag(model, TAG)
	end
end

-- Calls `listener` with a sub-core's Model when it falls.
function SubCoreService.onFell(listener: (model: Model) -> ())
	table.insert(fellListeners, listener)
end

-- How many of the map's last lanes belong to sub-cores, standing or fallen.
function SubCoreService.holds(): number
	local count = 0
	for _, core in order do
		count += core.holds
	end
	return count
end

-- How many of the map's last lanes standing sub-cores keep shut.
function SubCoreService.held(): number
	local count = 0
	for _, core in order do
		if not core.lure.dead then
			count += core.holds
		end
	end
	return count
end

-- The spawn indices (of `total`) fallen sub-cores have freed: the ones past the lanes still held shut.
function SubCoreService.freed(total: number): { number }
	local all = SubCoreService.holds()
	local result = {}
	for index = math.max(1, total - all + 1), total - SubCoreService.held() do
		table.insert(result, index)
	end
	return result
end

-- How many sub-cores stand.
function SubCoreService.standing(): number
	local count = 0
	for _, core in order do
		if not core.lure.dead then
			count += 1
		end
	end
	return count
end

-- Sets every sub-core's max HP to Config.SUB_CORE.hp times `scale` (WaveRules.countScale), keeping its HP share.
function SubCoreService.scale(scale: number)
	local maxHp = math.floor(Config.SUB_CORE.hp * scale + 0.5)
	for _, core in order do
		if core.maxHp ~= maxHp then
			core.hp = if core.lure.dead then 0 else math.max(1, math.floor(core.hp * maxHp / core.maxHp + 0.5))
			core.maxHp = maxHp
			show(core)
		end
	end
end

-- Notes every sub-core's HP (a wave's start).
function SubCoreService.mark()
	for _, core in order do
		marked[core.model] = core.hp
	end
end

-- Puts every sub-core back to its marked HP, standing again if it was then.
function SubCoreService.restore()
	for _, core in order do
		local hp = marked[core.model]
		if hp and hp > 0 then
			core.lure.dead = false
			core.hp = math.min(hp, core.maxHp)
			show(core)
		end
	end
end

return SubCoreService
