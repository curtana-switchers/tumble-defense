--!strict
-- Cheap motion in low detail (Detail.low), local to this client: what full detail moves every frame (trap cogs and
-- idle life, TrapIdle; the Core's big cog, Components/Core) moves here through one shared stepper instead: only the
-- Config.LOW_MOTION_MODELS nearest models within LOW_MOTION_RANGE studs of the camera (on screen or close), each
-- stepped LOW_MOTION_RATE times a second, staggered over frames, and nothing at all while the smoothed frame rate is
-- under LOW_MOTION_FPS (they freeze where they are). `due` gates per-frame code the same way (a weapon's cog), and
-- `calm` says whether the frame rate allows motion now (WaveClear). In full detail it steps nothing: the owners move
-- their parts themselves.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Detail = require(ReplicatedStorage.Shared.Detail)

local LowMotion = {}

local ON_SCREEN_NEAR = 15 -- studs: picked this close even just off screen
local SMOOTHING = 0.1 -- share of each frame's time folded into the average

type Entry = { part: BasePart, step: (now: number) -> (), rest: (() -> ())?, active: boolean }

local entries: { [Entry]: boolean } = {}
local chosen: { Entry } = {}
local cursor = 0
local budget = 0
local nextPick = 0
local smoothDt = 1 / 60
-- os.clock of each `due` key's last yes.
local lastDue: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any

local function rest(entry: Entry)
	if entry.active then
		entry.active = false
		if entry.rest then
			entry.rest()
		end
	end
end

-- Whether the frame rate is high enough for low-detail motion.
function LowMotion.calm(): boolean
	return smoothDt <= 1 / Config.LOW_MOTION_FPS
end

-- Whether something at `position` is within reach of the camera for low-detail motion.
function LowMotion.near(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	if not camera then
		return false
	end
	return (camera.CFrame.Position - position).Magnitude <= Config.LOW_MOTION_RANGE
end

local function pick()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local near: { { entry: Entry, away: number } } = {}
	for entry in entries do
		if not entry.part.Parent then
			continue
		end
		local position = entry.part.Position
		local away = (position - eye).Magnitude
		if away > Config.LOW_MOTION_RANGE then
			continue
		end
		local _, onScreen = camera:WorldToViewportPoint(position)
		if onScreen or away < ON_SCREEN_NEAR then
			table.insert(near, { entry = entry, away = away })
		end
	end
	table.sort(near, function(a, b)
		return a.away < b.away
	end)
	local kept: { [Entry]: boolean } = {}
	local list = {}
	for index = 1, math.min(#near, Config.LOW_MOTION_MODELS) do
		kept[near[index].entry] = true
		table.insert(list, near[index].entry)
	end
	for _, entry in chosen do
		if not kept[entry] then
			rest(entry)
		end
	end
	chosen = list
end

local function frame(dt: number)
	smoothDt += (math.min(dt, 0.5) - smoothDt) * SMOOTHING
	if not Detail.low() then
		for _, entry in chosen do
			rest(entry)
		end
		chosen = {}
		return
	end
	if not LowMotion.calm() then
		return
	end
	local now = os.clock()
	if now >= nextPick then
		nextPick = now + 1 / Config.LOW_MOTION_RATE
		pick()
	end
	local count = #chosen
	if count == 0 then
		budget = 0
		return
	end
	-- Each chosen entry gets LOW_MOTION_RATE steps a second, a few per frame.
	budget = math.min(budget + count * dt * Config.LOW_MOTION_RATE, count)
	while budget >= 1 do
		budget -= 1
		cursor = cursor % count + 1
		local entry = chosen[cursor]
		if entry.part.Parent then
			entry.active = true
			entry.step(now)
		end
	end
end

-- Moves `part`'s model in low detail: `step(now)` (os.clock) poses it while it's among the nearest,
-- `settle` (optional) puts it back when it drops out (or low detail ends). Returns its removal.
function LowMotion.add(part: BasePart, step: (now: number) -> (), settle: (() -> ())?): () -> ()
	local entry: Entry = { part = part, step = step, rest = settle, active = false }
	entries[entry] = true
	return function()
		entries[entry] = nil
		local index = table.find(chosen, entry)
		if index then
			table.remove(chosen, index)
		end
	end
end

-- For code that runs every frame: true in full detail; in low detail at most LOW_MOTION_RATE times a second per
-- `key`, only near the camera (`position`) and while the frame rate allows.
function LowMotion.due(key: any, position: Vector3): boolean
	if not Detail.low() then
		return true
	end
	if not LowMotion.calm() or not LowMotion.near(position) then
		return false
	end
	local now = os.clock()
	if now - (lastDue[key] or -math.huge) < 1 / Config.LOW_MOTION_RATE then
		return false
	end
	lastDue[key] = now
	return true
end

if RunService:IsClient() then
	RunService.Heartbeat:Connect(frame)
end

return LowMotion
