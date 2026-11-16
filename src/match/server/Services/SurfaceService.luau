--!strict
-- Owns floor-cell surfaces (SurfaceRules): places them, ends them when they run out, gives enemies standing on
-- them their statuses every Config.SURFACE_TICK, and runs surface combos when an element hits a cell or a
-- surface is put on another. Every enemy hit (EnemyService.onHit) also hits the cell under that enemy.
-- Cells replicate as one attribute each, set only when they change (see SurfaceRules).
-- In Studio, ServerStorage.DebugPlaceSurface (BindableEvent: position, radius, kind) places a surface and
-- ServerStorage.DebugHitSurface (position, radius, element) hits cells, for tests.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local EnemyService = require(script.Parent.EnemyService)
local MatchClock = require(ReplicatedStorage.Shared.MatchClock)
local SurfaceRules = require(ReplicatedStorage.Shared.SurfaceRules)
local Types = require(ReplicatedStorage.Shared.Types)

-- `credit`: who its statuses count for in the match stats (the defense that left it, or set off its combo).
type Slot = { cell: Types.Cell, kind: Types.SurfaceKind, expires: number, credit: Types.Credit? }

local SurfaceService = {}

local folder = Instance.new("Folder")
folder.Name = SurfaceRules.FOLDER

local floors: { Types.Floor } = {}
local slots: { [string]: Slot } = {}
local nextTick = 0
-- Bumped by clear, so spreads still under way stop.
local generation = 0
-- Told each surface put down with a credit, and the combo that made it if one did (Codex finds).
local madeListener: ((credit: Types.Credit, kind: Types.SurfaceKind, combo: Types.SurfaceCombo?) -> ())? = nil

-- Tells madeListener once per surface or combo in `told` (one place or hit covers many cells).
local function tellMade(credit: Types.Credit?, told: { [any]: Types.SurfaceKind })
	local listener = madeListener
	if not listener or not credit then
		return
	end
	for what, kind in told do
		listener(credit, kind, if type(what) == "table" then what else nil)
	end
end

local function now(): number
	return MatchClock.now()
end

-- `duration`: how long it lasts, when not its kind's Config.SURFACES duration.
local function set(cell: Types.Cell, kind: Types.SurfaceKind?, time: number, credit: Types.Credit?, duration: number?)
	local key = SurfaceRules.key(cell)
	if kind then
		local expires = time + (duration or Config.SURFACES[kind].duration)
		slots[key] = { cell = cell, kind = kind, expires = expires, credit = credit }
		folder:SetAttribute(SurfaceRules.attr(cell), SurfaceRules.encode(kind, expires))
	else
		slots[key] = nil
		folder:SetAttribute(SurfaceRules.attr(cell), nil)
	end
end

-- Turns `cell` into `combo.becomes` for `credit`; a spreading combo carries on to connected cells of the same
-- surface.
local function runCombo(cell: Types.Cell, combo: Types.SurfaceCombo, time: number, credit: Types.Credit?)
	set(cell, combo.becomes, time, credit)
	if not combo.spread then
		return
	end
	local started = generation
	local frontier = { cell }
	task.spawn(function()
		while #frontier > 0 do
			task.wait(Config.SURFACE_SPREAD_DELAY)
			if generation ~= started then
				return
			end
			local nextFrontier = {}
			for _, from in frontier do
				for _, neighbor in SurfaceRules.neighbors(floors, from) do
					local slot = slots[SurfaceRules.key(neighbor)]
					if slot and slot.kind == combo.surface then
						set(neighbor, combo.becomes, now(), credit)
						table.insert(nextFrontier, neighbor)
					end
				end
			end
			frontier = nextFrontier
		end
	end)
end

-- Puts `kind` on every cell within `radius` studs of `position`. A cell that already has a surface runs a
-- matching combo (Config.SURFACE_COMBOS, `placed`) instead, or else gets the new surface for `duration` seconds
-- (its kind's when nil). Either counts for `credit`.
function SurfaceService.place(
	position: Vector3,
	radius: number,
	kind: Types.SurfaceKind,
	credit: Types.Credit?,
	duration: number?
)
	if not Config.SURFACES[kind] then
		return
	end
	local time = now()
	local told: { [any]: Types.SurfaceKind } = {}
	for _, cell in SurfaceRules.cellsNear(floors, position, radius) do
		local slot = slots[SurfaceRules.key(cell)]
		local combo = if slot then SurfaceRules.combo(slot.kind, nil, kind) else nil
		if combo then
			runCombo(cell, combo, time, credit)
			told[combo] = combo.becomes
		else
			set(cell, kind, time, credit, duration)
			told[kind] = kind
		end
	end
	tellMade(credit, told)
end

-- Hits every cell within `radius` studs of `position` with `element`, running matching surface combos for
-- `credit`.
function SurfaceService.hit(position: Vector3, radius: number, element: Types.Element, credit: Types.Credit?)
	local time = now()
	local told: { [any]: Types.SurfaceKind } = {}
	for _, cell in SurfaceRules.cellsNear(floors, position, radius) do
		local slot = slots[SurfaceRules.key(cell)]
		local combo = if slot then SurfaceRules.combo(slot.kind, element, nil) else nil
		if combo then
			runCombo(cell, combo, time, credit)
			told[combo] = combo.becomes
		end
	end
	tellMade(credit, told)
end

-- The surface on the cell under `position`, if any.
function SurfaceService.getAt(position: Vector3): Types.SurfaceKind?
	local cell = SurfaceRules.cellAt(floors, position)
	local slot = if cell then slots[SurfaceRules.key(cell)] else nil
	return if slot then slot.kind else nil
end

function SurfaceService.clear()
	generation += 1
	for _, slot in slots do
		set(slot.cell, nil, 0)
	end
end

-- Ends run-out surfaces and gives each enemy on a surface its statuses.
local function tick(time: number)
	for _, slot in slots do
		if time >= slot.expires then
			set(slot.cell, nil, time)
		end
	end
	for _, body in EnemyService.bodies(time) do
		if body.flying then
			continue -- up over the floor
		end
		local cell = SurfaceRules.cellAt(floors, body.position)
		local slot = if cell then slots[SurfaceRules.key(cell)] else nil
		if slot then
			for _, status in Config.SURFACES[slot.kind].statuses do
				EnemyService.applyStatus(body.instance, status, slot.credit)
			end
		end
	end
end

-- Sets the one listener told each surface put down with a credit (once per place or hit), with the surface combo
-- that made it if one did.
function SurfaceService.onMade(
	listener: ((credit: Types.Credit, kind: Types.SurfaceKind, combo: Types.SurfaceCombo?) -> ())?
)
	madeListener = listener
end

-- Uses `arenaFloors` (every upward GridSurface) as the cell grid. Call once, after EnemyService.start.
function SurfaceService.start(arenaFloors: { Types.Floor })
	floors = arenaFloors
	for i, floor in floors do
		folder:SetAttribute(SurfaceRules.floorAttr(i), floor.cframe)
		folder:SetAttribute(SurfaceRules.floorSizeAttr(i), floor.size)
	end
	folder.Parent = ReplicatedStorage

	EnemyService.onHit(function(position, element, credit)
		SurfaceService.hit(position, 0, element, credit)
	end)
	RunService.Heartbeat:Connect(function()
		local time = now()
		if time >= nextTick then
			nextTick = time + Config.SURFACE_TICK
			tick(time)
		end
	end)

	if RunService:IsStudio() then
		local debugPlace = Instance.new("BindableEvent")
		debugPlace.Name = "DebugPlaceSurface"
		debugPlace.Event:Connect(function(position: unknown, radius: unknown, kind: unknown)
			if typeof(position) == "Vector3" and typeof(radius) == "number" and typeof(kind) == "string" then
				SurfaceService.place(position, radius, kind)
			end
		end)
		debugPlace.Parent = ServerStorage
		local debugHit = Instance.new("BindableEvent")
		debugHit.Name = "DebugHitSurface"
		debugHit.Event:Connect(function(position: unknown, radius: unknown, element: unknown)
			if
				typeof(position) == "Vector3"
				and typeof(radius) == "number"
				and typeof(element) == "string"
				and (Config.ELEMENT_COLORS :: any)[element]
			then
				SurfaceService.hit(position, radius, element :: Types.Element)
			end
		end)
		debugHit.Parent = ServerStorage
	end
end

return SurfaceService
