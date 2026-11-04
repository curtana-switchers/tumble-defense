--!strict
-- Route ghosts: in the build phase (not in the test range), see-through ordinary enemies (not bosses, Ranged or Casters) walk each route new enemies take (the Enemies folder's WalkRoutes) from its
-- spawn to the Core on a loop, one every Config.ROUTE_GHOST_SPACING studs, so players see where enemies will
-- go. They fade in at the spawn and out at the Core, and start over when the routes change. Local only; the
-- Route ghosts setting (PlayerSettings) turns them off.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local EnemyAnimator = require(script.Parent.Parent.EnemyAnimator)
local EnemyLook = require(script.Parent.Parent.EnemyLook)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local Types = require(ReplicatedStorage.Shared.Types)

-- The ordinary enemy kinds (no bosses, Ranged or Casters), in a fixed order.
local KINDS: { Types.EnemyKind } = {}
for kind, stats in Config.ENEMIES do
	if not stats.boss and not stats.bow and not stats.spells then
		table.insert(KINDS, kind :: Types.EnemyKind)
	end
end
table.sort(KINDS)
local TURN_RATE = 10
local NO_ATTRIBUTES: { [string]: unknown } = {}

type Ghost = {
	look: EnemyLook.Look,
	animator: EnemyAnimator.Animator,
	radius: number,
	path: Types.EnemyPath,
	offset: number,
	walked: number,
	facing: Vector3?,
	last: number?,
	parts: { BasePart },
	fade: number,
}

local RouteGhosts = {}

function RouteGhosts.start()
	local state = ReplicatedStorage:WaitForChild(MatchRules.STATE_FOLDER)
	local enemyFolder = ReplicatedStorage:WaitForChild(EnemyRules.FOLDER)
	local folder = Instance.new("Folder")
	folder.Name = "RouteGhosts"
	folder.Parent = workspace

	local ghosts: { Ghost } = {}
	local startedAt = 0
	local connection: RBXScriptConnection? = nil

	local function setFade(ghost: Ghost, fade: number)
		if math.abs(fade - ghost.fade) < 0.02 then
			return
		end
		ghost.fade = fade
		local transparency = 1 - (1 - Config.ROUTE_GHOST_TRANSPARENCY) * fade
		for _, part in ghost.parts do
			part.Transparency = transparency
		end
	end

	local function newGhost(path: Types.EnemyPath, offset: number): Ghost
		local kind: Types.EnemyKind = KINDS[math.random(#KINDS)]
		local stats = (Config.ENEMIES :: any)[kind] :: Types.EnemyStats
		local look = EnemyLook.build("RouteGhost", kind, stats)
		local parts = {}
		for _, part in look.model:GetDescendants() do
			if part:IsA("BasePart") and part ~= look.root then
				part.Color = if part.Name == "Pupil" then Color3.new(0.2, 0.25, 0.35) else Config.ROUTE_GHOST_COLOR
				part.CastShadow = false
				table.insert(parts, part)
			end
		end
		local ghost: Ghost = {
			look = look,
			animator = EnemyAnimator.new(look, kind, stats),
			radius = stats.size / 2,
			path = path,
			offset = offset,
			walked = 0,
			facing = nil,
			last = nil,
			parts = parts,
			fade = -1,
		}
		setFade(ghost, 0)
		look.model.Parent = folder
		return ghost
	end

	local function clear()
		for _, ghost in ghosts do
			ghost.look.model:Destroy()
		end
		table.clear(ghosts)
	end

	local function build()
		clear()
		startedAt = os.clock()
		-- Only the routes new ordinary enemies walk: not the smash routes or older enemies' routes.
		local attributes = enemyFolder:GetAttributes()
		local routes = EnemyRules.readField(attributes).routes
		for _, r in EnemyRules.walkRoutes(attributes) do
			local path = routes[r]
			if path and path.length > 0 then
				local count = math.max(1, math.floor(path.length / Config.ROUTE_GHOST_SPACING))
				for i = 0, count - 1 do
					table.insert(ghosts, newGhost(path, path.length * i / count))
				end
			end
		end
	end

	local function step(dt: number)
		local now = os.clock()
		for _, ghost in ghosts do
			local length = ghost.path.length
			local distance = ((now - startedAt) * Config.ROUTE_GHOST_SPEED + ghost.offset) % length
			local position, direction = EnemyRules.sample(ghost.path, distance)
			if ghost.last and distance < ghost.last then
				ghost.facing = nil -- back at the spawn
			else
				ghost.walked += distance - (ghost.last or distance)
			end
			ghost.last = distance
			ghost.facing = if ghost.facing
				then ghost.facing:Lerp(direction, 1 - math.exp(-TURN_RATE * dt)).Unit
				else direction
			local look = ghost.facing or direction
			ghost.look.root.CFrame = CFrame.lookAt(
				position + Vector3.new(0, ghost.radius, 0),
				position + Vector3.new(0, ghost.radius, 0) + look
			)
			local fadeLength = math.min(Config.ROUTE_GHOST_FADE, length / 2)
			setFade(ghost, math.clamp(math.min(distance, length - distance) / fadeLength, 0, 1))
			ghost.animator.step(dt, {
				walked = ghost.walked,
				moving = true,
				knocked = false,
				attributes = NO_ATTRIBUTES,
				time = now,
			})
		end
	end

	local function update()
		-- The test range's dummies already walk every lane.
		local building = state:GetAttribute(MatchRules.ATTR.Phase) == "Build"
			and state:GetAttribute(MatchRules.ATTR.Range) ~= true
			and PlayerSettings.get("RouteGhosts") == "On"
		if building and not connection then
			build()
			connection = RunService.RenderStepped:Connect(step)
		elseif not building and connection then
			connection:Disconnect()
			connection = nil
			clear()
		end
	end

	state:GetAttributeChangedSignal(MatchRules.ATTR.Phase):Connect(update)
	PlayerSettings.on("RouteGhosts", update)
	-- The server sets every route's attributes before bumping RoutesVersion.
	enemyFolder:GetAttributeChangedSignal(EnemyRules.ATTR.RoutesVersion):Connect(function()
		if connection then
			build()
		end
	end)
	update()
end

return RouteGhosts
