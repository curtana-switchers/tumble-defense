--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Siblings may still be copying into PlayerScripts when Main starts.
script.Parent:WaitForChild("Controllers"):WaitForChild("MatchHud")
script.Parent:WaitForChild("Components"):WaitForChild("Enemy")

local Binder = require(ReplicatedStorage.Shared.Binder)
local MatchHud = require(script.Parent.Controllers.MatchHud)
local Version = require(ReplicatedStorage.Shared.Version)

MatchHud.start()
Binder.bindFolder(script.Parent.Components)

print(`[Client] Hello {Players.LocalPlayer.Name}, match version {Version}`)
