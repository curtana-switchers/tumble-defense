--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Binder = require(ReplicatedStorage.Shared.Binder)
local MapService = require(script.Parent.Services.MapService)
local MatchService = require(script.Parent.Services.MatchService)
local RemoteService = require(script.Parent.Services.RemoteService)
local Version = require(ReplicatedStorage.Shared.Version)

RemoteService.start()
MapService.start()
MatchService.start()

local components = script.Parent:FindFirstChild("Components")
if components then
	Binder.bindFolder(components)
end

print(`[Server] Tumble Defense {Version} started`)
