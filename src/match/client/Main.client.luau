--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Siblings may still be copying into PlayerScripts when Main starts.
script.Parent:WaitForChild("Controllers"):WaitForChild("MatchHud")

local MatchHud = require(script.Parent.Controllers.MatchHud)
local Version = require(ReplicatedStorage.Shared.Version)

MatchHud.start()

print(`[Client] Hello {Players.LocalPlayer.Name}, match version {Version}`)
