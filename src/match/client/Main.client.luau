--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Siblings may still be copying into PlayerScripts when Main starts.
script.Parent:WaitForChild("Controllers"):WaitForChild("MatchHud")
script.Parent.Controllers:WaitForChild("EndScreen")
script.Parent:WaitForChild("Components"):WaitForChild("Enemy")

local Binder = require(ReplicatedStorage.Shared.Binder)
local EndScreen = require(script.Parent.Controllers.EndScreen)
local MatchHud = require(script.Parent.Controllers.MatchHud)
local Version = require(ReplicatedStorage.Shared.Version)

MatchHud.start()
EndScreen.start()
Binder.bindFolder(script.Parent.Components)

print(`[Client] Hello {Players.LocalPlayer.Name}, match version {Version}`)
