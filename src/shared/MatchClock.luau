--!strict
-- The fight's clock (M7 guidance kit): server time, except while a slow motion moment (`slow`, server) runs it
-- slower. Everything in the fight reads it instead of workspace:GetServerTimeNow(): enemies, bosses, defenses,
-- summons, auras, surfaces and wave spawns on the server, and their looks on clients (positions, windups, effects).
-- Players stay on real time (their weapons, buffs, movement): the hero in bullet time. Menus and phase timers stay
-- on real time too. Times from it and from real time never mix: a value set from one is read with the same one.
-- It is real time until the first slow motion; after one it lags real time by what the moment took out.
-- The state is one string attribute on the match state folder, "realAt gameAt scale", so clients read it
-- whole: game time = gameAt + (real time - realAt) x scale.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MatchRules = require(script.Parent.MatchRules)

local MatchClock = {}

MatchClock.ATTR = "Clock"
-- The slowest a moment may run.
MatchClock.MIN_SCALE = 0.05

local realAt, gameAt, scale = 0, 0, 1
local folder: Instance? = nil
local listeners: { (scale: number) -> () } = {}

local function apply(value: unknown)
	local parts = if type(value) == "string" then string.split(value, " ") else {}
	local before = scale
	realAt = tonumber(parts[1]) or 0
	gameAt = tonumber(parts[2]) or 0
	scale = tonumber(parts[3]) or 1
	if scale ~= before then
		for _, listener in listeners do
			task.spawn(listener, scale)
		end
	end
end

-- Finds the match state folder once it's there and follows its attribute (the server follows it too, so every
-- copy of this module agrees with whichever wrote it).
local function watch(): Instance?
	if folder then
		return folder
	end
	local found = ReplicatedStorage:FindFirstChild(MatchRules.STATE_FOLDER)
	if not found then
		return nil
	end
	folder = found
	apply(found:GetAttribute(MatchClock.ATTR))
	found:GetAttributeChangedSignal(MatchClock.ATTR):Connect(function()
		apply(found:GetAttribute(MatchClock.ATTR))
	end)
	return found
end

-- The fight's time at real (server) time `real`.
function MatchClock.at(real: number): number
	watch()
	return gameAt + (real - realAt) * scale
end

function MatchClock.now(): number
	return MatchClock.at(workspace:GetServerTimeNow())
end

-- How fast the fight's time runs now: 1, or under it in a slow motion moment.
function MatchClock.scale(): number
	watch()
	return scale
end

-- Calls `listener(scale)` whenever the scale changes.
function MatchClock.onScale(listener: (scale: number) -> ())
	watch()
	table.insert(listeners, listener)
end

-- task.delay on the fight's clock: `callback(...)` once `seconds` of fight time have passed.
function MatchClock.delay(seconds: number, callback: (...any) -> (), ...: any): thread
	local due = MatchClock.now() + seconds
	local args = table.pack(...)
	local function check()
		local left = due - MatchClock.now()
		if left > 1e-3 then
			-- In a slow moment, look again often: it may end before `left` fight seconds pass at its scale.
			local current = math.max(MatchClock.scale(), MatchClock.MIN_SCALE)
			task.delay(if current < 1 then math.min(left / current, 0.1) else left, check)
		else
			callback(table.unpack(args, 1, args.n))
		end
	end
	return task.delay(seconds, check)
end

-- Server: runs the fight at `slowScale` for `seconds` of real time, then back to full speed. A new moment replaces
-- one still running.
local token = 0
function MatchClock.slow(slowScale: number, seconds: number)
	assert(RunService:IsServer(), "MatchClock.slow is server only")
	local state = watch()
	if not state then
		return
	end
	local function set(newScale: number)
		local real = workspace:GetServerTimeNow()
		local value = string.format("%.4f %.4f %.4f", real, MatchClock.at(real), newScale)
		state:SetAttribute(MatchClock.ATTR, value)
		apply(value)
	end
	token += 1
	local mine = token
	set(math.clamp(slowScale, MatchClock.MIN_SCALE, 1))
	task.delay(seconds, function()
		if token == mine then
			set(1)
		end
	end)
end

return MatchClock
