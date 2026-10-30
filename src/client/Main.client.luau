--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Siblings may still be copying into PlayerScripts when Main starts.
script.Parent:WaitForChild("Controllers"):WaitForChild("MatchHud")
local components = script.Parent:WaitForChild("Components")

local Binder = require(ReplicatedStorage.Shared.Binder)
local MatchHud = require(script.Parent.Controllers.MatchHud)
local Version = require(ReplicatedStorage.Shared.Version)

Binder.bindFolder(components)

MatchHud.start()

print(`[Client] Hello {Players.LocalPlayer.Name}, version {Version}`)
