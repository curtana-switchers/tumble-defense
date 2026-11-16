--!strict
-- Route ghosts: in the build phase (not in the test range), see-through enemies walk each route new enemies take
-- (the Enemies folder's WalkRoutes) from its spawn to the Core on a loop, one every Config.ROUTE_GHOST_SPACING studs,
-- so players see where enemies will go. They are the coming wave's enemies (MatchState NextEnemies: kinds, armor,
-- Elites' size; user 2026-11-15), mixed by how many of each it sends; without that, random ordinary kinds. Flyers'
-- air lanes (AirRoutes) get see-through flyers up at their flying height, in their own colour
-- (Config.ROUTE_GHOST_AIR_COLOR), further apart, only when the wave sends flyers. They fade in at the spawn and out at the Core, and start over when
-- the routes change. Local only; the Route ghosts setting (PlayerSettings) turns them off.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local ArmorLook = require(script.Parent.Parent.ArmorLook)
local EnemyAnimator = require(script.Parent.Parent.EnemyAnimator)
local EnemyLook = require(ReplicatedStorage.Shared.EnemyLook)
local EnemyRules = require(ReplicatedStorage.Shared.EnemyRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)
local Types = require(ReplicatedStorage.Shared.Types)

-- The ordinary enemy kinds (no bosses, Ranged, Casters or flyers) and the flyers, in a fixed order: the random
-- ghosts when the coming wave isn't known.
local KINDS: { Types.EnemyKind } = {}
local FLYERS: { Types.EnemyKind } = {}
for kind, stats in Config.ENEMIES do
	if stats.flying then
		table.insert(FLYERS, kind :: Types.EnemyKind)
	elseif not stats.boss and not stats.bow and not stats.spells then
		table.insert(KINDS, kind :: Types.EnemyKind)
	end
end
table.sort(KINDS)
table.sort(FLYERS)
local TURN_RATE = 10
local NO_ATTRIBUTES: { [string]: unknown } = {}
local AIRBORNE: { [string]: unknown } = { [EnemyRules.ATTR.Airborne] = true }

type Ghost = {
	-- What it looks like (lookKey).
	key: string,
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
	-- Up on an air lane.
	air: boolean,
}

local RouteGhosts = {}

-- A look's reuse key: kind, armor and Elite.
local function lookKey(wears: MatchRules.NextEnemy): string
	return `{wears.kind}{if #wears.armor > 0 then "+" .. table.concat(wears.armor, "+") else ""}{if wears.elite
		then "!"
		else ""}`
end

local function randomLook(kinds: { Types.EnemyKind }): MatchRules.NextEnemy
	return { kind = kinds[math.random(#kinds)], count = 1, armor = {}, elite = false }
end

-- The ground (`air` false) or flying looks of `wave`, one entry per enemy, interleaved so each look is spread
-- through the list by its count (a wave of 6 Goblins and 2 Orcs reads G G G O G G G O, not 6 then 2).
local function mix(wave: { MatchRules.NextEnemy }, air: boolean): { MatchRules.NextEnemy }
	local placed: { { at: number, wears: MatchRules.NextEnemy } } = {}
	for index, wears in wave do
		local stats = (Config.ENEMIES :: any)[wears.kind] :: Types.EnemyStats
		if (stats.flying == true) ~= air or stats.boss then
			continue
		end
		for i = 1, wears.count do
			table.insert(placed, { at = (i - 0.5) / wears.count + index * 1e-4, wears = wears })
		end
	end
	table.sort(placed, function(a, b)
		return a.at < b.at
	end)
	local list = {}
	for _, item in placed do
		table.insert(list, item.wears)
	end
	return list
end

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

	local function newGhost(path: Types.EnemyPath, offset: number, air: boolean, wears: MatchRules.NextEnemy): Ghost
		local kind: Types.EnemyKind = wears.kind
		local kindStats = (Config.ENEMIES :: any)[kind] :: Types.EnemyStats
		local stats = if wears.elite then EnemyRules.elite(kindStats) else kindStats
		local look = EnemyLook.build("RouteGhost", kind, stats)
		ArmorLook.build(look, wears.armor)
		local parts = {}
		local color = if air then Config.ROUTE_GHOST_AIR_COLOR else Config.ROUTE_GHOST_COLOR
		for _, part in look.model:GetDescendants() do
			if part:IsA("BasePart") and part ~= look.root then
				part.Color = if part.Name == "Pupil" then Color3.new(0.2, 0.25, 0.35) else color
				part.CastShadow = false
				table.insert(parts, part)
			end
		end
		local ghost: Ghost = {
			key = lookKey(wears),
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
			air = air,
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

	-- Rebuilds the ghosts for the current routes and coming wave, reusing the ones already standing with the same
	-- look (building a ghost's model is the slow part, and routes change on every blocking placement or sale).
	local function build()
		local spare: { [string]: { Ghost } } = {}
		for _, ghost in ghosts do
			spare[ghost.key] = spare[ghost.key] or {}
			table.insert(spare[ghost.key], ghost)
		end
		table.clear(ghosts)
		local wave = MatchRules.decodeNextEnemies(state:GetAttribute(MatchRules.ATTR.NextEnemies))
		local mixes = { [false] = mix(wave, false), [true] = mix(wave, true) }
		local known = #wave > 0
		local function ghostFor(path: Types.EnemyPath, offset: number, air: boolean, turn: number): Ghost
			local list = mixes[air]
			local wears = if known then list[(turn - 1) % #list + 1] else randomLook(if air then FLYERS else KINDS)
			local ghost = table.remove(spare[lookKey(wears)] or {})
			if not ghost then
				return newGhost(path, offset, air, wears)
			end
			ghost.path, ghost.offset, ghost.walked, ghost.facing, ghost.last = path, offset, 0, nil, nil
			setFade(ghost, 0)
			return ghost
		end
		startedAt = os.clock()
		-- Only the routes new ordinary enemies walk: not the smash routes or older enemies' routes.
		local attributes = enemyFolder:GetAttributes()
		local routes = EnemyRules.readField(attributes).routes
		for _, air in { false, true } do
			if (known and #mixes[air] == 0) or (not known and air and #FLYERS == 0) then
				continue
			end
			local turn = 0
			local spacing = if air then Config.ROUTE_GHOST_AIR_SPACING else Config.ROUTE_GHOST_SPACING
			for _, r in EnemyRules.walkRoutes(attributes, air) do
				local path = routes[r]
				if path and path.length > 0 then
					local count = math.max(1, math.floor(path.length / spacing))
					for i = 0, count - 1 do
						turn += 1
						table.insert(ghosts, ghostFor(path, path.length * i / count, air, turn))
					end
				end
			end
		end
		for _, list in spare do
			for _, ghost in list do
				ghost.look.model:Destroy()
			end
		end
	end

	-- The Stone Walls flyers climb over, decoded again only when the attribute changes.
	local overflyText: unknown = nil
	local overfly: { Types.Overfly } = {}
	local function step(dt: number)
		local now = os.clock()
		local text = enemyFolder:GetAttribute(EnemyRules.ATTR.Overfly)
		if text ~= overflyText then
			overflyText, overfly = text, EnemyRules.decodeOverfly(text)
		end
		for _, ghost in ghosts do
			local length = ghost.path.length
			local distance = ((now - startedAt) * Config.ROUTE_GHOST_SPEED + ghost.offset) % length
			local position, direction = EnemyRules.sample(ghost.path, distance)
			if ghost.air then
				position = EnemyRules.lift(position, nil, nil, now, overfly)
			end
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
				attributes = if ghost.air then AIRBORNE else NO_ATTRIBUTES,
				time = now,
			})
		end
	end

	local function update()
		-- The test range's dummies already walk every lane.
		local building = MatchRules.isBuildTime(state:GetAttribute(MatchRules.ATTR.Phase))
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
	state:GetAttributeChangedSignal(MatchRules.ATTR.NextEnemies):Connect(function()
		if connection then
			build()
		end
	end)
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
