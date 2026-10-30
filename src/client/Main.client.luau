--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Binder = require(ReplicatedStorage.Shared.Binder)
local Version = require(ReplicatedStorage.Shared.Version)

local components = script.Parent:FindFirstChild("Components")
if components then
	Binder.bindFolder(components)
end

print(`[Client] Hello {Players.LocalPlayer.Name}, version {Version}`)
