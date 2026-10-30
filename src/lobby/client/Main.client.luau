--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Siblings may still be copying into PlayerScripts when Main starts.
local components = script.Parent:WaitForChild("Components")

local Binder = require(ReplicatedStorage.Shared.Binder)
local Version = require(ReplicatedStorage.Shared.Version)
local WeaponPicker = require(ReplicatedStorage.Shared.WeaponPicker)

Binder.bindFolder(components)
WeaponPicker.start(function()
	return true
end, "Taken into your next match")

print(`[Client] Hello {Players.LocalPlayer.Name}, lobby version {Version}`)
