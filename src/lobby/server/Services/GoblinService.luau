--!strict
-- The hub's walking goblins (LobbyGoblinRules): the sweepers (SweeperRules) and the bounce corner's (CourseRules),
-- both built by LobbyLife. On start it builds the hub's walk grid for knocks (the hub floor and the wings' floors,
-- every collidable part of the lobby standing in the way) and publishes it. Every frame it has a player punt a
-- goblin when their root comes within bumpReach of it anywhere along its path since the last frame, led by its
-- velocity x ping plus replication lag (where their client sees it), so every contact kicks (user 2026-11-11): a match knock forward, along the player's run (or the way they face when still: user 2026-11-11, no juggling it back over them), hard if their last run
-- was lost or it's a running jump kick (user 2026-11-12: runKickSpeed or faster with their feet off the ground, reaching
-- runKickHeight; a jump that reaches the server within ping + runKickGrace of a light kick kicks it on, hard). A punted sweeper's clock stands still for the knock and starts where it rejoins its arc, which moves to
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

-- How wide (studs) a tall solid must be to count as a wall a kicked goblin slams into, and how far over the hub
-- floor it must start (a window over a low wall does; a beam or sign overhead doesn't).
local WALL_WIDE = 3
local WALL_LOW = 5
-- How near (studs) a low solid must come to a wall to count as part of it.
local TOUCH_GAP = 0.4
local TOUCH_TALL = 3
-- Classifying cells: the band over the floor where a solid blocks a cell (FlowField's walk band), the sampling
-- step through a part (studs), and the four neighbours of a cell.
local BODY_LOW = 1
local BODY_HIGH = 6
local SAMPLE = 0.5
local NEIGHBOURS = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
-- How far past bumpReach (studs) a kicked goblin must get from its kicker to count as clear of them.
local REARM_CLEAR = 1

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
-- wing's Floor, with every other collidable part of `lobby` as a solid. Also the prop cells: closed by a solid
-- that isn't a wall, for a kicked goblin to bounce off instead of slamming. A wall is upright, WALL_WIDE across,
-- starts within WALL_LOW of the hub floor and reaches Config.LOBBY_LIFE.wallTop over it; it walls its cells from
-- the floor up (a window over a low wall walls the low wall's cells), and so does a solid touching one (a sill).
-- Cells go by what really stands in them: a floor cell nothing stands in opens, and a closed cell off the
-- floors takes its nearest such cell's kind.
local function walkGrid(lobby: Instance): (FlowField.Grid, { number })
	local floors: { Types.Floor } = {}
	local isFloor: { [Instance]: true } = {}
	local hub = lobby:FindFirstChild("Floor")
	local floorTop = 0
	if hub and hub:IsA("BasePart") then
		-- A disc: its axis (X) points up.
		local top = hub.Position.Y + hub.Size.X / 2
		floorTop = top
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
	local walls: { Types.Box } = {}
	local wallParts: { Instance } = {}
	local props: { { part: BasePart, top: number } } = {}
	local wallTop = floorTop + Config.LOBBY_LIFE.wallTop
	for _, part in lobby:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide and not isFloor[part] then
			table.insert(solids, { cframe = part.CFrame, size = part.Size })
			local cf, size = part.CFrame, part.Size
			local tall = math.abs(cf.RightVector.Y) * size.X
				+ math.abs(cf.UpVector.Y) * size.Y
				+ math.abs(cf.LookVector.Y) * size.Z
			local top, bottom = part.Position.Y + tall / 2, part.Position.Y - tall / 2
			-- Upright, at least WALL_WIDE across (not a post, rod or leaning leg) and starting low (not a beam overhead).
			if
				top >= wallTop
				and bottom <= floorTop + WALL_LOW
				and cf.UpVector.Y > 0.99
				and math.max(size.X, size.Z) >= WALL_WIDE
			then
				-- Stretched down to the floor.
				local down = math.max(0, bottom - floorTop)
				table.insert(walls, {
					cframe = cf * CFrame.new(0, -down / 2, 0),
					size = size + Vector3.new(0, down, 0),
				})
				table.insert(wallParts, part)
			else
				table.insert(props, { part = part, top = top })
			end
		end
	end
	-- A solid TOUCH_TALL or more over the floor touching a wall (a window sill, a bar under a window) is part of it;
	-- a step (a map pad) isn't.
	local touch = OverlapParams.new()
	touch.FilterType = Enum.RaycastFilterType.Include
	touch.FilterDescendantsInstances = wallParts
	local propBoxes: { Types.Box } = {}
	for _, prop in props do
		local part = prop.part
		local box = { cframe = part.CFrame, size = part.Size }
		if
			prop.top >= floorTop + TOUCH_TALL
			and #workspace:GetPartBoundsInBox(part.CFrame, part.Size + Vector3.one * TOUCH_GAP, touch) > 0
		then
			table.insert(walls, box)
		else
			table.insert(propBoxes, box)
		end
	end
	local grid = FlowField.newGrid(floors, solids)
	-- The closed cells each box really stands in (sampled through its shape at body height: the grid closes
	-- cells by bounding boxes, which a rotated prop spills well past). A cell a wall stands in is a wall's.
	local low, high = floorTop + BODY_LOW, floorTop + BODY_HIGH
	local function mark(box: Types.Box, into: { [number]: true })
		local cf, size = box.cframe, box.size
		local reach = math.abs(cf.RightVector.Y) * size.X
			+ math.abs(cf.UpVector.Y) * size.Y
			+ math.abs(cf.LookVector.Y) * size.Z
		if cf.Position.Y + reach / 2 < low or cf.Position.Y - reach / 2 > high then
			return
		end
		local nx, ny, nz =
			math.ceil(size.X / SAMPLE) + 1, math.ceil(size.Y / SAMPLE) + 1, math.ceil(size.Z / SAMPLE) + 1
		for ix = 0, nx - 1 do
			for iy = 0, ny - 1 do
				for iz = 0, nz - 1 do
					local offset = Vector3.new(
						(ix / math.max(nx - 1, 1) - 0.5) * size.X,
						(iy / math.max(ny - 1, 1) - 0.5) * size.Y,
						(iz / math.max(nz - 1, 1) - 0.5) * size.Z
					)
					local point = cf:PointToWorldSpace(offset)
					if point.Y >= low and point.Y <= high then
						local i = FlowField.cellAt(grid, point)
						if i and not grid.open[i] then
							into[i] = true
						end
					end
				end
			end
		end
	end
	local class: { [number]: "Wall" | "Prop" } = {}
	local wallSeen: { [number]: true } = {}
	for _, box in walls do
		mark(box, wallSeen)
	end
	local propSeen: { [number]: true } = {}
	for _, box in propBoxes do
		mark(box, propSeen)
	end
	-- A floor cell closed only by a rotated part's bounding box (the bowling lane's spills across the hub) opens
	-- again: nothing is there to bounce off or walk round.
	for i in grid.height do
		if not grid.open[i] and not wallSeen[i] and not propSeen[i] then
			grid.open[i] = true
		end
	end
	-- Spread to the closed cells nothing really stands in (spill, the floor's edge): each takes its nearest
	-- marked cell's kind, walls first.
	local queue: { number } = {}
	for i in wallSeen do
		class[i] = "Wall"
		table.insert(queue, i)
	end
	for i in propSeen do
		if not class[i] then
			class[i] = "Prop"
			table.insert(queue, i)
		end
	end
	local columns, rows = grid.columns, grid.rows
	local head = 1
	while head <= #queue do
		local i = queue[head]
		head += 1
		local column, row = (i - 1) % columns + 1, (i - 1) // columns + 1
		for _, step in NEIGHBOURS do
			local c, w = column + step[1], row + step[2]
			if c >= 1 and w >= 1 and c <= columns and w <= rows then
				local j = c + (w - 1) * columns
				if not grid.open[j] and not class[j] then
					class[j] = class[i]
					table.insert(queue, j)
				end
			end
		end
	end
	local propCells: { number } = {}
	for i, kind in class do
		if kind == "Prop" then
			table.insert(propCells, i)
		end
	end
	table.sort(propCells)
	return grid, propCells
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local airRay = RaycastParams.new()
airRay.FilterType = Enum.RaycastFilterType.Exclude

-- True when `character`'s feet are more than Config.LOBBY_LIFE.airGap over whatever is under its root led to `at`
-- (where its client sees it: a jump just started has lifted there, not yet on the server). Never led downward, so
-- a fall about to land still counts. From the replicated root, so no client says it jumped.
local function airborne(character: Model, root: BasePart, at: Vector3): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return false
	end
	local standing = humanoid.HipHeight + root.Size.Y / 2
	local reach = standing + Config.LOBBY_LIFE.airGap
	-- Not the goblins: a jump over one is still a jump.
	local skip: { Instance } = { character }
	for _, model in LobbyLife.sweepers do
		table.insert(skip, model)
	end
	for _, model in LobbyLife.courseGoblins do
		table.insert(skip, model)
	end
	airRay.FilterDescendantsInstances = skip
	local from = Vector3.new(at.X, math.max(at.Y, root.Position.Y), at.Z)
	return workspace:Raycast(from, Vector3.new(0, -reach, 0), airRay) == nil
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
	local grid, propCells = walkGrid(lobby)
	local folder = Instance.new("Folder")
	folder.Name = LobbyGoblinRules.FOLDER
	local attributes = FlowField.encode(grid, {}, {})
	attributes[LobbyGoblinRules.PROP_CELLS] = FlowField.encodeCells(propCells)
	for name, value in attributes do
		folder:SetAttribute(name, value)
	end
	folder.Parent = ReplicatedStorage
	-- Planned from the published grid, as clients do, so both get the same knocks.
	local walls = EnemyRules.readWalls(attributes)
	assert(walls, "GoblinService: the lobby walk grid didn't encode")
	local field = LobbyGoblinRules.field(walls, attributes)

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
	-- Each goblin's last kick: who, when, and whether it has since got clear of them.
	local lastKick: { [Goblin]: { player: Player, at: number, clear: boolean } } = {}
	-- A running kicker's light kick, kept a moment in case their jump shows up.
	local pending: { [Goblin]: { player: Player, at: number, dir: Vector3 } } = {}
	local function puntBy(goblin: Goblin, at: number, from: Vector3, dir: Vector3, player: Player, hard: boolean)
		goblin.model:SetAttribute(LobbyGoblinRules.ATTR.PuntBy, player.UserId)
		goblin.model:SetAttribute(LobbyGoblinRules.ATTR.PuntHard, hard)
		goblin.punt(at, from, dir, hard)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRoot[player] = nil
		for goblin, held in pending do
			if held.player == player then
				pending[goblin] = nil
			end
		end
		for goblin, kick in lastKick do
			if kick.player == player then
				lastKick[goblin] = nil
			end
		end
	end)
	RunService.Heartbeat:Connect(function()
		local now = workspace:GetServerTimeNow()
		-- Each player's path since the last check (ending where their client sees them) and the way a kick sends a goblin.
		local sweeps: { { player: Player, from: Vector3, to: Vector3, running: boolean, airborne: boolean, forward: Vector3 } } =
			{}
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
				running = run.Magnitude >= L.runKickSpeed,
				airborne = airborne(character :: Model, root, to),
				forward = if run.Magnitude > 2
					then run.Unit
					elseif look.Magnitude > 0.1 then look.Unit
					else Vector3.new(0, 0, -1),
			})
		end
		if #sweeps == 0 then
			return
		end
		-- A running kicker's jump reaches the server a while after their client kicked in the air: a light kick
		-- they turn out to have jumped for within ping + runKickGrace is kicked on, hard, from where it is now.
		for goblin, held in pending do
			if now - held.at > held.player:GetNetworkPing() + L.runKickGrace then
				pending[goblin] = nil
				continue
			end
			for _, sweep in sweeps do
				if sweep.player == held.player and sweep.airborne then
					pending[goblin] = nil
					puntBy(goblin, now, (goblin.locate(now)), held.dir, held.player, true)
					break
				end
			end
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
				local height = if sweep.running and sweep.airborne then L.runKickHeight else L.bumpHeight
				local touching = across.Magnitude <= L.bumpReach and math.abs(offset.Y) <= height
				-- Its last kicker kicks it again only once it has got clear of them (rearmMin on), or after
				-- rearmMax: no kicking it over and over while it's pinned against them or bouncing straight back.
				local last = lastKick[goblin]
				if last and last.player == player then
					local since = now - last.at
					if not touching and across.Magnitude > L.bumpReach + REARM_CLEAR then
						last.clear = true
					end
					if since < L.rearmMax and not (last.clear and since >= L.rearmMin) then
						continue
					end
				end
				if not touching then
					continue
				end
				lastKick[goblin] = { player = player, at = now, clear = false }
				local dir = sweep.forward
				local data = Profiles.get(player)
				local lost = data and data.lastRun.result == "Lost"
				local hard = lost == true
					or sweep.running and sweep.airborne
					or RunService:IsStudio() and player:GetAttribute("PuntHardTest") == true
				pending[goblin] = nil
				if sweep.running and not hard then
					pending[goblin] = { player = player, at = now, dir = dir }
				end
				puntBy(goblin, now, at, dir, player, hard)
				break
			end
		end
	end)
end

return GoblinService
