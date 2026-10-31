--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Siblings may still be copying into PlayerScripts when Main starts.
local components = script.Parent:WaitForChild("Components")

local Binder = require(ReplicatedStorage.Shared.Binder)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local Version = require(ReplicatedStorage.Shared.Version)

LoadoutMenu.start({
	swapCost = function()
		return 0
	end,
	freeHint = "Free · taken into your next match",
	closeText = "Close",
	onClose = function()
		LoadoutMenu.setOpen(false)
	end,
})
Binder.bindFolder(components)

print(`[Client] Hello {Players.LocalPlayer.Name}, lobby version {Version}`)
