--!strict
-- Lobby place: mode pads hand parties off to the match place.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Binder = require(ReplicatedStorage.Shared.Binder)
local QueueService = require(script.Parent.Services.QueueService)
local Version = require(ReplicatedStorage.Shared.Version)

QueueService.start()

local components = script.Parent:FindFirstChild("Components")
if components then
	Binder.bindFolder(components)
end

print(`[Server] Tumble Defense lobby {Version} started`)
