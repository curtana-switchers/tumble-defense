--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Binder = require(ReplicatedStorage.Shared.Binder)
local RemoteService = require(script.Parent.Services.RemoteService)
local Version = require(ReplicatedStorage.Shared.Version)

RemoteService.start()

local components = script.Parent:FindFirstChild("Components")
if components then
	Binder.bindFolder(components)
end

print(`[Server] Tumble Defense {Version} started`)
