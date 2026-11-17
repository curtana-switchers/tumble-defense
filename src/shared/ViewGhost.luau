--!strict
-- Structure ghosting (user 2026-11-15): in the match the camera keeps its zoom instead of pulling in at walls
-- (CameraController), and whatever stands between the camera and the player, or between the camera and the
-- crosshair's target, fades see-through: map parts and their see-only dressing (SeeOnly), Stone Walls, Canopies,
-- wall and ceiling traps. Only the
-- ground stops the camera. Fading is this client's LocalTransparencyModifier, so the server and other players
-- see nothing; the parts stay solid for every raycast, except the ones from the camera, which go through faded
-- parts (`cast`) so you aim and place on what you see behind them.
-- A small model (a defense, a prop) fades whole when any of its parts blocks; a big one only that part.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SeeOnly = require(ReplicatedStorage.Shared.SeeOnly)

local ViewGhost = {}

-- LocalTransparencyModifier at full fade, and how fast it eases there and back (higher is faster).
local FADE = 0.8
local FADE_RATE = 14
-- A hit whose surface faces up at least this much (Normal.Y) is ground: the camera stops there.
ViewGhost.GROUND_NORMAL = 0.7
-- Models with at most this many parts fade whole.
local WHOLE_MODEL_PARTS = 40
-- The most parts one line steps through, and how far past a hit it steps. Tinker's Keep's dressed cliffs put up
-- to 9 on a max-zoom line (2026-11-16 sweep: 0.5% of lines over 6).
local LINE_TRIES = 10
local STEP = 0.05
-- The crosshair line reaches this far past the player's depth.
local AIM_SLACK = 1
-- `cast` at an invisible part: how far inside it the look behind starts, and how far it looks for a faded part.
local INSIDE = 0.01
local COVER = 0.5

-- Each fading part: its current modifier and whether a line blocks it this frame.
local fading: { [BasePart]: { value: number, wanted: boolean } } = {}
-- The parts faded (or fading in) this frame: camera rays pass them.
local ghosted: { [BasePart]: true } = {}
-- Models found too big to fade whole.
local bigModels: { [Model]: true } = setmetatable({}, { __mode = "k" }) :: any

local lineParams = RaycastParams.new()
lineParams.FilterType = Enum.RaycastFilterType.Exclude
lineParams.IgnoreWater = true
-- Hits see-only dressing too (SeeOnly), which every other ray passes.
lineParams.CollisionGroup = SeeOnly.LINE_GROUP

local function partsOf(part: BasePart): { BasePart }
	local model = part:FindFirstAncestorOfClass("Model")
	if not model or model == workspace then
		return { part }
	end
	if bigModels[model] then
		return { part }
	end
	-- Read each time: a defense swaps its parts as it upgrades.
	local parts: { BasePart } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			table.insert(parts, item)
			if #parts > WHOLE_MODEL_PARTS then
				bigModels[model] = true
				return { part }
			end
		end
	end
	return parts
end

local function want(part: BasePart)
	for _, each in partsOf(part) do
		local entry = fading[each]
		if entry then
			entry.wanted = true
		elseif each.LocalTransparencyModifier == 0 and each.Transparency < 0.95 then
			-- Only parts nothing else hides (muzzles, bolts and the tutorial set theirs to 1).
			fading[each] = { value = 0, wanted = true }
		end
	end
end

-- True for parts a line steps over without fading: characters, invisible parts.
local function passes(part: BasePart): boolean
	if part.Transparency >= 0.95 then
		return true
	end
	local model = part:FindFirstAncestorOfClass("Model")
	return model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil
end

-- Fades what blocks the line from `from` along `offset`. `stop(hit)` ends it at a hit that is the target (the
-- crosshair's ground); terrain always ends it (it can't fade).
local function fadeLine(from: Vector3, offset: Vector3, skip: { Instance }, stop: ((RaycastResult) -> boolean)?)
	local length = offset.Magnitude
	if length < 1e-3 then
		return
	end
	local direction = offset / length
	local origin, left = from, length
	for _ = 1, LINE_TRIES do
		lineParams.FilterDescendantsInstances = skip
		local hit = workspace:Raycast(origin, direction * left, lineParams)
		if not hit or hit.Instance:IsA("Terrain") or (stop and stop(hit)) then
			return
		end
		local part = hit.Instance :: BasePart
		if not passes(part) then
			want(part)
		end
		table.insert(skip, part)
		left -= (hit.Position - origin).Magnitude
		origin = hit.Position
		if left <= STEP then
			return
		end
	end
end

local function characters(): { Instance }
	local skip: { Instance } = {}
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(skip, player.Character)
		end
	end
	return skip
end

-- Fades what stands between `camera` and the player (`head`, `feet`), and on the crosshair line up to the
-- player's depth. Call once a frame after the camera is placed; without `head` and `feet` (dead, or ghosting
-- off) everything fades back.
function ViewGhost.update(camera: Camera, head: Vector3?, feet: Vector3?, dt: number)
	for _, entry in fading do
		entry.wanted = false
	end
	if head and feet then
		local eye = camera.CFrame.Position
		-- From the player outward: a roof over the player is hit from below, so it fades too.
		fadeLine(head, eye - head, characters())
		fadeLine(feet, eye - feet, characters())
		local center = camera.ViewportSize / 2
		local ray = camera:ViewportPointToRay(center.X, center.Y)
		local direction = ray.Direction.Unit
		local depth = (head - eye):Dot(direction) + AIM_SLACK
		if depth > 0 then
			-- Ground below the player's head is what the crosshair points at, not in the way.
			fadeLine(eye, direction * depth, characters(), function(hit)
				return hit.Normal.Y >= ViewGhost.GROUND_NORMAL and hit.Position.Y < head.Y
			end)
		end
	end

	table.clear(ghosted)
	local ease = 1 - math.exp(-FADE_RATE * dt)
	for part, entry in fading do
		-- The property is single precision, so it reads back a little off what was written.
		if math.abs(part.LocalTransparencyModifier - entry.value) > 1e-3 or not part:IsDescendantOf(workspace) then
			-- Something else took the part over, or it's gone.
			fading[part] = nil
			continue
		end
		entry.value += ((if entry.wanted then FADE else 0) - entry.value) * ease
		if not entry.wanted and entry.value < 0.01 then
			entry.value = 0
			fading[part] = nil
		elseif entry.wanted then
			ghosted[part] = true
		end
		part.LocalTransparencyModifier = entry.value
	end
end

-- True while `part` is faded (or fading in).
function ViewGhost.isGhosted(part: Instance): boolean
	return ghosted[part :: BasePart] == true
end

-- Whether `cast` goes through `hit`: a faded part, or an invisible one just over a faded part (a wall's build grid
-- stands LIFT proud of its face; the lines never fade invisible parts).
local function goesThrough(hit: RaycastResult, direction: Vector3, params: RaycastParams): boolean
	local part = hit.Instance :: BasePart
	if ghosted[part] then
		return true
	elseif part.Transparency < 0.95 then
		return false
	end
	-- From just inside the invisible part, which a ray started in never hits.
	local behind = workspace:Raycast(hit.Position + direction * INSIDE, direction * COVER, params)
	return behind ~= nil and ghosted[behind.Instance :: BasePart] == true
end

-- workspace:Raycast from the camera that goes through faded parts.
function ViewGhost.cast(origin: Vector3, offset: Vector3, params: RaycastParams): RaycastResult?
	local length = offset.Magnitude
	if length < 1e-3 then
		return nil
	end
	local direction = offset / length
	local from, left = origin, length
	for _ = 1, LINE_TRIES do
		local hit = workspace:Raycast(from, direction * left, params)
		if not hit or not goesThrough(hit, direction, params) then
			return hit
		end
		local stepped = (hit.Position - from).Magnitude + STEP
		left -= stepped
		from += direction * stepped
		if left <= 0 then
			return nil
		end
	end
	return nil
end

return ViewGhost
