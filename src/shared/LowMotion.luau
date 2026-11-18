--!strict
-- Decorative motion on this client (cogs, trap idle life, map and lobby spinners, scenery), in one of three modes
-- (`mode`): "Off" when the player's Moving parts setting is Off (PlayerSettings Motion: nothing decorative moves);
-- else "Low" in low detail (Detail.low); else "Full", where owners move their parts every frame themselves.
-- In Low one shared stepper moves every added model that's on screen (or close) within its reach of the camera
-- (Config.LOW_MOTION_RANGE unless given), each at most LOW_MOTION_RATE times a second and all of them together at most
-- LOW_MOTION_STEPS times a second, spread over frames, so a crowded view moves each a little less often; nothing at
-- all while the smoothed frame rate is under LOW_MOTION_FPS (they freeze where they are). `due` gates per-frame
-- code by place (a weapon's cog), `every` by time alone (scenery), and `calm` says whether the frame rate allows
-- motion now (WaveClear).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Detail = require(ReplicatedStorage.Shared.Detail)
local PlayerSettings = require(ReplicatedStorage.Shared.PlayerSettings)

local LowMotion = {}

export type Mode = "Full" | "Low" | "Off"

local ON_SCREEN_NEAR = 15 -- studs: picked this close even just off screen
local SCREEN_MARGIN = 0.15 -- share of the view's size a model's centre may sit past its edge (big models poke in)
local PICK_EVERY = 0.25 -- seconds between looks for what's in view
local SMOOTHING = 0.1 -- share of each frame's time folded into the average

type Entry = {
	-- Where it is: a part that may move, or a fixed place.
	part: BasePart?,
	at: Vector3,
	step: (now: number) -> (),
	rest: (() -> ())?,
	reach: number,
	active: boolean,
}

local entries: { [Entry]: boolean } = {}
local chosen: { Entry } = {}
local cursor = 0
local budget = 0
local nextPick = 0
local smoothDt = 1 / 60
local off = false
-- os.clock of each `due` or `every` key's last yes.
local lastDue: { [any]: number } = setmetatable({}, { __mode = "k" }) :: any

PlayerSettings.on("Motion", function(option)
	off = option == "Off"
end)

-- Which motion this client draws now.
function LowMotion.mode(): Mode
	if off then
		return "Off"
	end
	return if Detail.low() then "Low" else "Full"
end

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

local function inView(camera: Camera, position: Vector3, away: number): boolean
	if away < ON_SCREEN_NEAR then
		return true
	end
	local point = camera:WorldToViewportPoint(position)
	if point.Z <= 0 then
		return false
	end
	local size = camera.ViewportSize
	local x, y = size.X * SCREEN_MARGIN, size.Y * SCREEN_MARGIN
	return point.X >= -x and point.X <= size.X + x and point.Y >= -y and point.Y <= size.Y + y
end

local function pick()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local kept: { [Entry]: boolean } = {}
	local list = {}
	for entry in entries do
		local part = entry.part
		if part and not part.Parent then
			continue
		end
		local position = if part then part.Position else entry.at
		local away = (position - eye).Magnitude
		if away <= entry.reach and inView(camera, position, away) then
			kept[entry] = true
			table.insert(list, entry)
		end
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
	if LowMotion.mode() ~= "Low" then
		for _, entry in chosen do
			rest(entry)
		end
		chosen = {}
		budget = 0
		return
	end
	if not LowMotion.calm() then
		return
	end
	local now = os.clock()
	if now >= nextPick then
		nextPick = now + PICK_EVERY
		pick()
	end
	local count = #chosen
	if count == 0 then
		budget = 0
		return
	end
	local rate = math.min(count * Config.LOW_MOTION_RATE, Config.LOW_MOTION_STEPS)
	budget = math.min(budget + rate * dt, count)
	while budget >= 1 do
		budget -= 1
		cursor = cursor % count + 1
		local entry = chosen[cursor]
		local part = entry.part
		if not part or part.Parent then
			entry.active = true
			entry.step(now)
		end
	end
end

-- Moves a model in low detail: `step(now)` (os.clock) poses it while `where` (its part, or a fixed place) is in view
-- within `reach` studs (Config.LOW_MOTION_RANGE when nil), `settle` (optional) puts it back when it leaves the view
-- (or low detail ends). Returns its removal.
function LowMotion.add(
	where: BasePart | Vector3,
	step: (now: number) -> (),
	settle: (() -> ())?,
	reach: number?
): () -> ()
	local entry: Entry = {
		part = if typeof(where) == "Vector3" then nil else where,
		at = if typeof(where) == "Vector3" then where else Vector3.zero,
		step = step,
		rest = settle,
		reach = reach or Config.LOW_MOTION_RANGE,
		active = false,
	}
	entries[entry] = true
	return function()
		entries[entry] = nil
		local index = table.find(chosen, entry)
		if index then
			table.remove(chosen, index)
		end
	end
end

-- For code that runs every frame: true in full detail; never when Off; in low detail at most LOW_MOTION_RATE times
-- a second per `key`, only near the camera (`position`) and while the frame rate allows.
function LowMotion.due(key: any, position: Vector3): boolean
	local mode = LowMotion.mode()
	if mode ~= "Low" then
		return mode == "Full"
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

-- For place-free motion run every frame (scenery): the seconds since `key` last moved (`dt` in full detail, about
-- LOW_MOTION_RATE times a second in low detail while the frame rate allows), or nil when it shouldn't move now.
function LowMotion.every(key: any, dt: number): number?
	local mode = LowMotion.mode()
	if mode == "Off" then
		lastDue[key] = nil
		return nil
	end
	local now = os.clock()
	local last = lastDue[key]
	if mode == "Full" then
		lastDue[key] = now
		return dt
	end
	if not LowMotion.calm() then
		lastDue[key] = nil
		return nil
	end
	if not last then
		lastDue[key] = now
		return dt
	end
	if now - last < 1 / Config.LOW_MOTION_RATE then
		return nil
	end
	lastDue[key] = now
	return math.min(now - last, 0.5)
end

if RunService:IsClient() then
	RunService.Heartbeat:Connect(frame)
end

return LowMotion
