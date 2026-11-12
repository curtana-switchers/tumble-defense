--!strict
-- The hub's walking goblins (LobbyGoblinRules): the sweepers (SweeperRules) and the bounce corner's (CourseRules),
-- both built by LobbyLife. On start it builds the hub's walk grid for knocks (the hub floor and the wings' floors,
-- every collidable part of the lobby standing in the way) and publishes it. Every frame it has a player punt a
-- goblin when their root comes within bumpReach of it anywhere along its path since the last frame, led by its
-- velocity x ping plus replication lag (where their client sees it), so every contact kicks (user 2026-11-11): a match knock forward, along the player's run (or the way they face when still: user 2026-11-11, no juggling it back over them), hard if their last run
-- was lost. A punted sweeper's clock stands still for the knock and starts where it rejoins its arc, which moves to
-- where it landed when that arc is clear of the hub's counters and toys; a bounce-corner goblin walks back to its
-- start spot and wanders there until its turn (CourseRules.resumeAt, CourseRules.waiting). Positions come from attributes and server time,
-- so no client says what was bumped; goblins are spread apart as clients show them (LobbyGoblinRules.spread). In Studio a player's PuntHardTest attribute forces hard punts.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local CourseRules = require(ReplicatedStorage.Shared.CourseRules)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local FlowField = require(ReplicatedStorage.Shared.FlowField)
local LobbyGoblinRules = require(ReplicatedStorage.Shared.LobbyGoblinRules)
local LobbyLife = require(script.Parent.Parent.LobbyLife)
local Profiles = require(ServerScriptService.Common.Profiles)
local SweeperRules = require(ReplicatedStorage.Shared.SweeperRules)
local Types = require(ReplicatedStorage.Shared.Types)

-- Spots checked along a moved arc, and the box a sweeper needs there (over the floor, under head height).
local ARC_SAMPLES = 12
local CLEAR_SIZE = Vector3.new(3, 4, 3)
local CLEAR_Y = 3

local GoblinService = {}

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Include
overlap.RespectCanCollide = true

-- True when a sweeper can walk all of `path` without meeting anything solid in `lobby`.
local function arcClear(path: SweeperRules.Path, lobby: Instance): boolean
	if path.radius < Config.LOBBY_LIFE.puntedMinRadius then
		return false
	end
	overlap.FilterDescendantsInstances = { lobby }
	for i = 0, ARC_SAMPLES do
		local a = math.rad(path.from + (path.to - path.from) * i / ARC_SAMPLES)
		local at = Vector3.new(path.radius * math.sin(a), CLEAR_Y, -path.radius * math.cos(a))
		if #workspace:GetPartBoundsInBox(CFrame.new(at), CLEAR_SIZE, overlap) > 0 then
			return false
		end
	end
	return true
end

-- The hub's walk grid: the round hub floor (as the square round it; the hub wall closes the corners) and every
-- wing's Floor, with every other collidable part of `lobby` as a solid.
local function walkGrid(lobby: Instance): FlowField.Grid
	local floors: { Types.Floor } = {}
	local isFloor: { [Instance]: true } = {}
	local hub = lobby:FindFirstChild("Floor")
	if hub and hub:IsA("BasePart") then
		-- A disc: its axis (X) points up.
		local top = hub.Position.Y + hub.Size.X / 2
		local width = math.max(hub.Size.Y, hub.Size.Z)
		table.insert(floors, {
			cframe = CFrame.new(hub.Position.X, top - 0.5, hub.Position.Z),
			size = Vector3.new(width, 1, width),
		})
		isFloor[hub] = true
	end
	for _, part in lobby:GetDescendants() do
		if part.Name == "Floor" and part ~= hub and part:IsA("BasePart") and part.CFrame.UpVector.Y > 0.99 then
			table.insert(floors, { cframe = part.CFrame, size = part.Size })
			isFloor[part] = true
		end
	end
	local solids: { Types.Box } = {}
	for _, part in lobby:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and not isFloor[part] then
			table.insert(solids, { cframe = part.CFrame, size = part.Size })
		end
	end
	return FlowField.newGrid(floors, solids)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- A goblin's state for bump checks: where it stands now (ground point, may be in the air), the way it faces, and
-- whether it was only just punted.
type Goblin = {
	model: Model,
	radius: number,
	-- Where it is at `now`, and its plan while knocked.
	locate: (now: number) -> (Vector3, Vector3, boolean),
	-- Punts it along `dir` at `now` from ground point `from`.
	punt: (now: number, from: Vector3, dir: Vector3, hard: boolean) -> (),
}

local function setKnock(model: Model, knock: Types.Knock)
	local ATTR = EnemyRules.ATTR
	model:SetAttribute(ATTR.KnockOrigin, knock.origin)
	model:SetAttribute(ATTR.KnockVelocity, knock.velocity)
	model:SetAttribute(ATTR.KnockRejoinMax, knock.rejoinMax)
	model:SetAttribute(ATTR.KnockSpeed, knock.speed)
	-- Last: clients replan on it.
	model:SetAttribute(ATTR.KnockAt, knock.at)
end

local function sweeper(model: Model, field: Types.EnemyField, lobby: Instance): Goblin
	local ATTR = SweeperRules.ATTR
	local L = Config.LOBBY_LIFE
	local plan: Types.KnockPlan? = nil
	local function arc(): SweeperRules.Path
		return {
			radius = model:GetAttribute(ATTR.Radius) :: number,
			from = model:GetAttribute(ATTR.From) :: number,
			to = model:GetAttribute(ATTR.To) :: number,
		}
	end
	local function clock(now: number): number
		return SweeperRules.tau(
			model:GetAttribute(ATTR.WalkFrom) :: number,
			model:GetAttribute(ATTR.WalkTau) :: number,
			now
		)
	end
	local function locate(now: number): (Vector3, Vector3, boolean)
		local path = arc()
		plan = LobbyGoblinRules.plan(field, model:GetAttributes(), SweeperRules.path(path), LobbyLife.RADIUS, plan)
		if plan and now < plan.endsAt then
			local at, facing = EnemyRules.planAt(field, plan, now)
			return at, facing, now - plan.knock.at < L.juggleGap
		end
		local at, facing = SweeperRules.walk(path, clock(now))
		return at, facing, false
	end
	local function punt(now: number, from: Vector3, dir: Vector3, hard: boolean)
		local path = arc()
		-- The clock stood still while knocked.
		local knocked = plan ~= nil and now < plan.endsAt
		local tau = if knocked then model:GetAttribute(ATTR.WalkTau) :: number else clock(now)
		local forward = SweeperRules.forward(path, tau)
		local line = SweeperRules.path(path)
		local knock: Types.Knock = {
			origin = from,
			velocity = LobbyGoblinRules.launch(dir, hard),
			at = now,
			rejoinMax = line.length,
			speed = L.returnSpeed,
		}
		local first = EnemyRules.plan(field, line, knock, LobbyLife.RADIUS)
		-- Sweeps on from where it stops when it can.
		local moved = SweeperRules.moved(path, tau, first.returnPath[1])
		local newPlan = first
		if arcClear(moved, lobby) then
			path, line = moved, SweeperRules.path(moved)
			newPlan = EnemyRules.plan(field, line, knock, LobbyLife.RADIUS)
		end
		model:SetAttribute(ATTR.Radius, path.radius)
		model:SetAttribute(ATTR.From, path.from)
		model:SetAttribute(ATTR.To, path.to)
		model:SetAttribute(ATTR.WalkTau, SweeperRules.tauAt(path, line, newPlan.rejoinDistance, forward))
		model:SetAttribute(ATTR.WalkFrom, newPlan.endsAt)
		setKnock(model, knock)
		plan = newPlan
	end
	return { model = model, radius = LobbyLife.RADIUS, locate = locate, punt = punt }
end

local function courseGoblin(model: Model, field: Types.EnemyField, frame: CFrame): Goblin
	local L = Config.LOBBY_LIFE
	local index = model:GetAttribute("Index") :: number
	local spot = CourseRules.homeOf(index)
	local home = frame:PointToWorldSpace(Vector3.new(spot.X, 0, -spot.Y))
	local line = LobbyGoblinRules.spot(home)
	local plan: Types.KnockPlan? = nil
	local function locate(now: number): (Vector3, Vector3, boolean)
		plan = LobbyGoblinRules.plan(field, model:GetAttributes(), line, L.courseRadius, plan)
		if plan and now < plan.endsAt then
			local at, facing = EnemyRules.planAt(field, plan, now)
			return at, facing, now - plan.knock.at < L.juggleGap
		end
		local resumeAt = model:GetAttribute(LobbyGoblinRules.ATTR.ResumeAt) :: number? or 0
		local pose = if plan and now < resumeAt
			then CourseRules.waiting(index, now, plan.endsAt, resumeAt, plan.knock.at)
			else CourseRules.pose(CourseRules.timeOf(index, now))
		local at = frame:PointToWorldSpace(Vector3.new(pose.at.X, pose.height, -pose.at.Y))
		local facing = frame:VectorToWorldSpace(Vector3.new(pose.facing.X, 0, -pose.facing.Y))
		return at, facing, false
	end
	local function punt(now: number, from: Vector3, dir: Vector3, hard: boolean)
		local knock: Types.Knock = {
			origin = from,
			velocity = LobbyGoblinRules.launch(dir, hard),
			at = now,
			rejoinMax = line.length,
			speed = L.returnSpeed,
		}
		local newPlan = EnemyRules.plan(field, line, knock, L.courseRadius)
		model:SetAttribute(LobbyGoblinRules.ATTR.ResumeAt, CourseRules.resumeAt(index, newPlan.endsAt))
		setKnock(model, knock)
		plan = newPlan
	end
	return { model = model, radius = L.courseRadius, locate = locate, punt = punt }
end

function GoblinService.start()
	local L = Config.LOBBY_LIFE
	local lobby = workspace:WaitForChild("Lobby")
	local grid = walkGrid(lobby)
	local folder = Instance.new("Folder")
	folder.Name = LobbyGoblinRules.FOLDER
	local attributes = FlowField.encode(grid, {}, {})
	for name, value in attributes do
		folder:SetAttribute(name, value)
	end
	folder.Parent = ReplicatedStorage
	-- Planned from the published grid, as clients do, so both get the same knocks.
	local walls = EnemyRules.readWalls(attributes)
	assert(walls, "GoblinService: the lobby walk grid didn't encode")
	local field = LobbyGoblinRules.field(walls)

	local goblins: { Goblin } = {}
	for _, model in LobbyLife.sweepers do
		table.insert(goblins, sweeper(model, field, lobby))
	end
	local frame = LobbyLife.courseFrame
	if frame then
		for _, model in LobbyLife.courseGoblins do
			table.insert(goblins, courseGoblin(model, field, frame))
		end
	end
	for _, goblin in goblins do
		goblin.model:SetAttribute(EnemyRules.ATTR.KnockAt, 0)
	end

	-- Each player's led root at the last check: this frame's check covers the path from there.
	local lastRoot: { [Player]: Vector3 } = {}
	Players.PlayerRemoving:Connect(function(player)
		lastRoot[player] = nil
	end)
	RunService.Heartbeat:Connect(function()
		local now = workspace:GetServerTimeNow()
		-- Each player's path since the last check (ending where their client sees them) and the way a kick sends a goblin.
		local sweeps: { { player: Player, from: Vector3, to: Vector3, forward: Vector3 } } = {}
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if not root or not root:IsA("BasePart") then
				lastRoot[player] = nil
				continue
			end
			local velocity = root.AssemblyLinearVelocity
			local to = root.Position + velocity * math.min(player:GetNetworkPing() + L.bumpLag, L.bumpLead)
			local from = lastRoot[player] or to
			-- A respawn or teleport isn't a path.
			if (to - from).Magnitude > 20 then
				from = to
			end
			lastRoot[player] = to
			local run, look = flat(velocity), flat(root.CFrame.LookVector)
			table.insert(sweeps, {
				player = player,
				from = from,
				to = to,
				forward = if run.Magnitude > 2
					then run.Unit
					elseif look.Magnitude > 0.1 then look.Unit
					else Vector3.new(0, 0, -1),
			})
		end
		if #sweeps == 0 then
			return
		end
		-- Where each stands, spread apart as clients show them (GoblinCrowd).
		local spots: { { at: Vector3, facing: Vector3, resting: boolean } } = {}
		local points, radii = {}, {}
		for i, goblin in goblins do
			local at, facing, resting = goblin.locate(now)
			spots[i] = { at = at, facing = facing, resting = resting }
			points[i], radii[i] = at, goblin.radius
		end
		local offsets = LobbyGoblinRules.spread(points, radii)
		for i, goblin in goblins do
			local spot = spots[i]
			if spot.resting then
				continue
			end
			local at = spot.at + offsets[i]
			local middle = at + Vector3.new(0, LobbyLife.STAND * goblin.radius, 0)
			for _, sweep in sweeps do
				local player = sweep.player
				-- The nearest point of the path to its middle (flat).
				local path = flat(sweep.to - sweep.from)
				local length = path.Magnitude
				local nearest = sweep.to
				if length > 1e-3 then
					local t = math.clamp(flat(middle - sweep.from):Dot(path) / (length * length), 0, 1)
					nearest = sweep.from + (sweep.to - sweep.from) * t
				end
				local offset = middle - nearest
				local across = flat(offset)
				if across.Magnitude > L.bumpReach or math.abs(offset.Y) > L.bumpHeight then
					continue
				end
				local dir = sweep.forward
				local data = Profiles.get(player)
				local lost = data and data.lastRun.result == "Lost"
				local hard = lost == true or RunService:IsStudio() and player:GetAttribute("PuntHardTest") == true
				goblin.model:SetAttribute(LobbyGoblinRules.ATTR.PuntBy, player.UserId)
				goblin.model:SetAttribute(LobbyGoblinRules.ATTR.PuntHard, hard)
				goblin.punt(now, at, dir, hard)
				break
			end
		end
	end)
end

return GoblinService
