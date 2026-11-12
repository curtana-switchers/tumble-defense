--!strict
-- Checkpoints (Config.CHECKPOINT): gates across a lane, from the map's `Checkpoint` markers. Each is a Model
-- tagged CheckpointGate in the arena (the marker inside it; clients draw the gate, CheckpointGate component) with
-- MatchRules.ATTR CheckpointHp/CheckpointMaxHp/CheckpointBroken. Routes go through its cells at no extra cost
-- (RouteService breakable cost 0), so every enemy whose route crosses it stops there and hits it (EnemyService
-- walls; a smashing boss smashes it), until it breaks: then it unblocks and stays down for the rest of the run.
-- DefenseService hands the gates to EnemyService beside its own walls. `scale` sets their max HP for the team
-- size (keeping each one's HP share), `standing` counts the ones up (each pays Config.CHECKPOINT.holdCoins at a
-- wave's clear), and `mark`/`restore` put them back as they were at a wave's start (a bought buy-in retries it).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BuildRules = require(ReplicatedStorage.Shared.BuildRules)
local Config = require(ReplicatedStorage.Shared.Config)
local FlowField = require(ReplicatedStorage.Shared.FlowField)
local MapService = require(script.Parent.MapService)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local RouteService = require(script.Parent.RouteService)
local Types = require(ReplicatedStorage.Shared.Types)

local ATTR = MatchRules.ATTR
local TAG = "CheckpointGate"

type Gate = { model: Model, body: Types.DefenseBody, cells: { number }, hp: number, maxHp: number, broken: boolean }

local CheckpointService = {}

local gates: { [Model]: Gate } = {}
local order: { Gate } = {}
-- Each gate's HP at the marked wave start.
local marked: { [Model]: number } = {}

local function show(gate: Gate)
	gate.model:SetAttribute(ATTR.CheckpointHp, gate.hp)
	gate.model:SetAttribute(ATTR.CheckpointMaxHp, gate.maxHp)
	gate.model:SetAttribute(ATTR.CheckpointBroken, if gate.broken then true else nil)
end

-- Builds a gate at every Checkpoint marker in `arena`. Call once, after RouteService.start.
function CheckpointService.start(arena: Instance)
	for i, marker in MapService.getTagged(arena, "Checkpoint") do
		local model = Instance.new("Model")
		model.Name = `Checkpoint{i}`
		local parent = marker.Parent
		marker.Parent = model
		model.PrimaryPart = marker
		local box = { cframe = marker.CFrame, size = marker.Size }
		local cells = RouteService.cellsIn(box)
		if #cells == 0 then
			warn(`[CheckpointService] {marker:GetFullName()} covers no walk cells`)
		end
		model:SetAttribute(BuildRules.ATTR.Cells, FlowField.encodeCells(cells))
		model.Parent = parent
		local gate: Gate = {
			model = model,
			body = { instance = model, cframe = marker.CFrame, size = marker.Size },
			cells = cells,
			hp = Config.CHECKPOINT.hp,
			maxHp = Config.CHECKPOINT.hp,
			broken = false,
		}
		gates[model] = gate
		table.insert(order, gate)
		show(gate)
		CollectionService:AddTag(model, TAG)
	end
	if #order > 0 then
		RouteService.batch(function()
			for _, gate in order do
				RouteService.block(gate.model, gate.cells, 0)
			end
		end)
	end
end

-- True when `model` is a checkpoint gate.
function CheckpointService.owns(model: Model): boolean
	return gates[model] ~= nil
end

-- Adds every standing gate's body to `list` (a new list).
function CheckpointService.withGates(list: { Types.DefenseBody }): { Types.DefenseBody }
	if #order == 0 then
		return list
	end
	local result = table.clone(list)
	for _, gate in order do
		if not gate.broken then
			table.insert(result, gate.body)
		end
	end
	return result
end

-- Takes `damage` off a standing gate; at 0 it breaks for good and routes walk through.
function CheckpointService.hurt(model: Model, damage: number)
	local gate = gates[model]
	if not gate or gate.broken or damage <= 0 then
		return
	end
	gate.hp = math.max(0, gate.hp - damage)
	if gate.hp <= 0 then
		gate.broken = true
		RouteService.unblock(model)
		print(`[CheckpointService] {model.Name} broke`)
	end
	show(gate)
end

-- Sets every gate's max HP to Config.CHECKPOINT.hp times `scale` (WaveRules.countScale), keeping each one's HP share.
function CheckpointService.scale(scale: number)
	local maxHp = math.floor(Config.CHECKPOINT.hp * scale + 0.5)
	for _, gate in order do
		if gate.maxHp ~= maxHp then
			gate.hp = if gate.broken then 0 else math.max(1, math.floor(gate.hp * maxHp / gate.maxHp + 0.5))
			gate.maxHp = maxHp
			show(gate)
		end
	end
end

-- How many gates stand.
function CheckpointService.standing(): number
	local count = 0
	for _, gate in order do
		if not gate.broken then
			count += 1
		end
	end
	return count
end

-- How many gates there are.
function CheckpointService.count(): number
	return #order
end

-- Notes every gate's HP (a wave's start).
function CheckpointService.mark()
	for _, gate in order do
		marked[gate.model] = gate.hp
	end
end

-- Puts every gate back to its marked HP, standing again if it was then.
function CheckpointService.restore()
	RouteService.batch(function()
		for _, gate in order do
			local hp = marked[gate.model]
			if hp and hp > 0 then
				if gate.broken then
					gate.broken = false
					RouteService.block(gate.model, gate.cells, 0)
				end
				gate.hp = math.min(hp, gate.maxHp)
				show(gate)
			end
		end
	end)
end

return CheckpointService
