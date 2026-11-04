--!strict
-- Lobby place: parties on the mode pads go to the match place.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local AccountLevel = require(ServerScriptService.Common.AccountLevel)
local Achievements = require(ServerScriptService.Common.Achievements)
local DailyGoals = require(ServerScriptService.Common.DailyGoals)
local Binder = require(ReplicatedStorage.Shared.Binder)
local FormLevels = require(ServerScriptService.Common.FormLevels)
local LifetimeStats = require(ServerScriptService.Common.LifetimeStats)
local LoadoutService = require(script.Parent.Services.LoadoutService)
local Marketplace = require(ServerScriptService.Common.Marketplace)
local Profiles = require(ServerScriptService.Common.Profiles)
local QueueService = require(script.Parent.Services.QueueService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local Seen = require(ServerScriptService.Common.Seen)
local Settings = require(ServerScriptService.Common.Settings)
local Titles = require(ServerScriptService.Common.Titles)
local Unlocks = require(ServerScriptService.Common.Unlocks)
local Version = require(ReplicatedStorage.Shared.Version)

RemoteService.start()
Profiles.start()
FormLevels.start(false)
AccountLevel.start()
Titles.start()
Settings.start()
Achievements.start()
DailyGoals.start()
LifetimeStats.start(true)
Unlocks.start(true)
Seen.start()
Marketplace.start()
LoadoutService.start()
QueueService.start()

local components = script.Parent:FindFirstChild("Components")
if components then
	Binder.bindFolder(components)
end

print(`[Server] Tumble Defense lobby {Version} started`)
