--!strict
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Siblings may still be copying into PlayerScripts when Main starts.
local components = script.Parent:WaitForChild("Components")
script.Parent:WaitForChild("LobbyHud")
script.Parent:WaitForChild("PartyCard")
script.Parent:WaitForChild("UnlockMenu")
script.Parent:WaitForChild("PickMenu")
script.Parent:WaitForChild("AchievementMenu")
script.Parent:WaitForChild("DailyMenu")
script.Parent:WaitForChild("StatsMenu")

local AchievementToasts = require(ReplicatedStorage.Shared.AchievementToasts)
local Binder = require(ReplicatedStorage.Shared.Binder)
local DailyToasts = require(ReplicatedStorage.Shared.DailyToasts)
local LobbyHud = require(script.Parent.LobbyHud)
local LoadoutMenu = require(ReplicatedStorage.Shared.LoadoutMenu)
local PartyCard = require(script.Parent.PartyCard)
local IconTips = require(ReplicatedStorage.Shared.IconTips)
local SettingsMenu = require(ReplicatedStorage.Shared.SettingsMenu)
local TitleTags = require(ReplicatedStorage.Shared.TitleTags)
local Version = require(ReplicatedStorage.Shared.Version)

LoadoutMenu.start({
	swapCost = function()
		return 0
	end,
	freeHint = "Free · taken into your next match",
	onClose = function()
		LoadoutMenu.setOpen(false)
	end,
	onLocked = function(id)
		LobbyHud.openUnlock(id)
	end,
})
LobbyHud.start()
PartyCard.start(LobbyHud.setHidden)
AchievementToasts.start()
DailyToasts.start()
TitleTags.start()
SettingsMenu.start()
IconTips.start()
Binder.bindFolder(components)

print(`[Client] Hello {Players.LocalPlayer.Name}, lobby version {Version}`)
