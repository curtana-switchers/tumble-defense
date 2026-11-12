--!strict
-- Match place: runs exactly one match, then sends everyone back to the lobby.
-- A live server the lobby reserved takes its setup from the first arrival's teleport data, and each player
-- joins with their own (Teleport.arrivalSetup). Any other live server sends whoever lands there to the lobby.
-- Started in Studio, it runs a test match open to everyone (or the test range, see below).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Binder = require(ReplicatedStorage.Shared.Binder)
local Config = require(ReplicatedStorage.Shared.Config)
local Emotes = require(ServerScriptService.Common.Emotes)
local EconomyService = require(script.Parent.Services.EconomyService)
local MapService = require(script.Parent.Services.MapService)
local PlayerService = require(script.Parent.Services.PlayerService)
local Marketplace = require(ServerScriptService.Common.Marketplace)
local Profiles = require(ServerScriptService.Common.Profiles)
local MatchService = require(script.Parent.Services.MatchService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local MapBuilders = require(script.Parent.MapBuilders)
local LevelPicks = require(ServerScriptService.Common.LevelPicks)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Teleport = require(ServerScriptService.Common.Teleport)
local Settings = require(ServerScriptService.Common.Settings)
local TestTools = require(ServerScriptService.Common.TestTools)
local Types = require(ReplicatedStorage.Shared.Types)
local Version = require(ReplicatedStorage.Shared.Version)

-- A player who can't get back to the lobby has nowhere to go on this server. One whose teleport to another match
-- failed (the end screen's harder retry or tutorial) goes to the lobby instead.
Teleport.onFailed(function(player, toLobby)
	if toLobby then
		player:Kick("Couldn't get back to the lobby. Please rejoin Tumble Defense.")
	else
		Teleport.toLobby({ player })
	end
end)

if not RunService:IsStudio() and not Teleport.isReservedMatch() then
	print(`[Server] Tumble Defense match {Version}: not a reserved server, sending players to the lobby`)
	local function bounce(player: Player)
		Teleport.toLobby({ player })
	end
	Players.PlayerAdded:Connect(bounce)
	for _, player in Players:GetPlayers() do
		task.spawn(bounce, player)
	end
	return
end

-- Studio: a TestMap attribute (a Survival map id) on Workspace picks the map, TestRange (true) runs the test range
-- instead, TestTutorial (true) the tutorial match, TestTraining (true) training, TestDifficulty (a Config.DIFFICULTIES
-- id) the difficulty (STUDIO_STATE).
local testMap = workspace:GetAttribute("TestMap")
local studioMap = if RunService:IsStudio() and MapRules.isSurvival(testMap)
	then testMap :: string
	else Config.SURVIVAL_MAP
local testDifficulty = workspace:GetAttribute("TestDifficulty")
local studioDifficulty: Types.Difficulty? = if RunService:IsStudio() and typeof(testDifficulty) == "string"
	then MatchRules.difficulty(testDifficulty).id
	else nil
local setup: Types.MatchSetup = { mode = "Survival", map = studioMap, party = nil, difficulty = studioDifficulty }
local ownSetup: ((Player) -> Types.MatchSetup?)? = nil
if RunService:IsStudio() and workspace:GetAttribute("TestRange") == true then
	setup = { mode = "Range", map = Config.RANGE_MAP, party = nil }
elseif RunService:IsStudio() and workspace:GetAttribute("TestTutorial") == true then
	setup = { mode = "Tutorial", map = Config.TUTORIAL_MATCH.map, party = nil }
elseif RunService:IsStudio() and workspace:GetAttribute("TestTraining") == true then
	setup = { mode = "Training", map = Config.RANGE_MAP, party = nil }
end
if Teleport.isReservedMatch() then
	local first = Players:GetPlayers()[1] or Players.PlayerAdded:Wait()
	-- Bad data from the first arrival keeps the default setup; MatchService then turns that player away.
	setup = Teleport.arrivalSetup(first) or setup
	-- A range or training match only with the lobby's own note of it: edited teleport data gets a Survival match.
	if setup.mode ~= "Survival" and Teleport.notedMode() ~= setup.mode then
		local survival = table.clone(setup)
		survival.mode, survival.map = "Survival", Config.SURVIVAL_MAP
		setup = survival
	end
	ownSetup = Teleport.arrivalSetup
end

RemoteService.start()
Profiles.start()
Settings.start()
Marketplace.start()
Emotes.start()
-- Maps built in code (MapBuilders), each replacing any copy a project file once synced in.
local maps = ServerStorage:WaitForChild("Maps")
for id, build in MapBuilders do
	local stale = maps:FindFirstChild(id)
	if stale then
		stale:Destroy()
	end
	build().Parent = maps
end
MapService.start(require(script.Parent.SurvivalWaves))
MatchService.start(setup, ownSetup)
-- The tutorial levels a new player up mid-match, so its level pick is taken here (RequestLevelPick).
if setup.mode == "Tutorial" then
	LevelPicks.start(true)
end
PlayerService.onHurt(Emotes.stop)
-- Turning cheat mode on tops the player's coins up to the sandbox's, so anything can be placed.
TestTools.start(function(player, on)
	if on then
		EconomyService.give(player, math.max(Config.SANDBOX_COINS - EconomyService.get(player), 0), "Cheat")
	end
end)

local components = script.Parent:FindFirstChild("Components")
if components then
	Binder.bindFolder(components)
end

-- Only a Survival run has a difficulty.
local difficultyText = if setup.mode == "Survival" then ", " .. (setup.difficulty or Config.DEFAULT_DIFFICULTY) else ""
print(`[Server] Tumble Defense match {Version} started ({setup.mode} on {setup.map}{difficultyText})`)
