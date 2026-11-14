--!strict
-- Creates every remote and runs client intents through the validation order in ROBLOX.md:
-- type and range (checkers), then cooldown (rate limit), then permission (the handler itself).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local RateLimiter = require(ReplicatedStorage.Shared.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Remotes)
local Types = require(ReplicatedStorage.Shared.Types)
local Validate = require(ReplicatedStorage.Shared.Validate)

-- Arguments arrive already type and range checked, so handlers may cast them.
export type Handler = (player: Player, ...unknown) -> ()

local RemoteService = {}

local events: { [string]: RemoteEvent } = {}
local limiters: { RateLimiter.RateLimiter } = {}

local function getEvent(name: string): RemoteEvent
	local event = events[name]
	assert(event, `Remote {name} is not in Remotes.NAMES, or RemoteService has not started`)
	return event
end

function RemoteService.start()
	local folder = Instance.new("Folder")
	folder.Name = Remotes.FOLDER_NAME
	for _, name in Remotes.NAMES do
		if not Config.TEST_BUILD and table.find(Remotes.TEST_ONLY, name) then
			continue
		end
		local event = Instance.new("RemoteEvent")
		event.Name = name
		event.Parent = folder
		events[name] = event
	end
	folder.Parent = ReplicatedStorage

	Players.PlayerRemoving:Connect(function(player)
		for _, limiter in limiters do
			limiter.forget(player)
		end
	end)
end

-- Whether `player` may send remote `name` now (its first argument `first`, already checked): the tutorial's input
-- locks (TutorialService.allows); nil lets everything through.
export type Gate = (player: Player, name: string, first: unknown) -> boolean
local gate: Gate? = nil

-- Sets the gate every remote passes after its checks and rate limit (nil for none).
function RemoteService.setGate(given: Gate?)
	gate = given
end

-- Wraps `handler` so it only runs for valid, non-spammed calls the gate lets through. Failures are dropped silently.
function RemoteService.guard(name: string, checkers: { Types.Checker }, handler: Handler): Handler
	local limiter = RateLimiter.new(Config.REMOTE_RATE_LIMITS[name] or Config.REMOTE_RATE_LIMIT_DEFAULT)
	table.insert(limiters, limiter)
	return function(player: Player, ...: unknown)
		if not Validate.args(checkers, ...) then
			return
		end
		if not limiter.allow(player, os.clock()) then
			return
		end
		local open = gate
		if open and not open(player, name, (...)) then
			return
		end
		handler(player, ...)
	end
end

-- Listens for a client intent. `checkers` has one entry per argument.
function RemoteService.listen(name: string, checkers: { Types.Checker }, handler: Handler)
	getEvent(name).OnServerEvent:Connect(RemoteService.guard(name, checkers, handler))
end

function RemoteService.fireClient(name: string, player: Player, ...: unknown)
	getEvent(name):FireClient(player, ...)
end

function RemoteService.fireAllClients(name: string, ...: unknown)
	getEvent(name):FireAllClients(...)
end

return RemoteService
