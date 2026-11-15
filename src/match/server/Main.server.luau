--!strict
-- Match place: runs exactly one match, then sends everyone back to the lobby.
-- A live server the lobby reserved takes its setup from the lobby's note of it (Teleport.notedSetup), never from
-- its players; one without its note sends whoever lands there to the lobby. Any other live server (public, which
-- Teleport.toPractice fills) runs the Practice Yard (mode "Practice"), open to everyone, never ending.
-- Started in Studio, it runs a test match open to everyone (or the test range, see below).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local Binder = require(ReplicatedStorage.Shared.Binder)
local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local Config = require(ReplicatedStorage.Shared.Config)
local EndlessRules = require(ReplicatedStorage.Shared.EndlessRules)
local Emotes = require(ServerScriptService.Common.Emotes)
local EconomyService = require(script.Parent.Services.EconomyService)
local MapService = require(script.Parent.Services.MapService)
local PlayerService = require(script.Parent.Services.PlayerService)
local LivePrices = require(ServerScriptService.Common.LivePrices)
local Marketplace = require(ServerScriptService.Common.Marketplace)
local Profiles = require(ServerScriptService.Common.Profiles)
local MatchService = require(script.Parent.Services.MatchService)
local RemoteService = require(ServerScriptService.Common.RemoteService)
local MapBuilders = require(script.Parent.MapBuilders)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local MatchRules = require(ReplicatedStorage.Shared.MatchRules)
local Teleport = require(ServerScriptService.Common.Teleport)
local Settings = require(ServerScriptService.Common.Settings)
local TestTools = require(ServerScriptService.Common.TestTools)
local Types = require(ReplicatedStorage.Shared.Types)
local Version = require(ReplicatedStorage.Shared.Version)

-- A player who can't get back to the lobby has nowhere to go on this server. One whose teleport to another match
-- failed (the end screen's next stage or tutorial) goes to the lobby instead.
Teleport.onFailed(function(player, toLobby)
	if toLobby then
		player:Kick("Couldn't get back to the lobby. Please rejoin Tumble Defense.")
	else
		Teleport.toLobby({ player })
	end
end)

-- No match runs here: everyone who lands goes to the lobby.
local function turnAway(why: string)
	warn(`[Server] Tumble Defense match {Version}: {why}, sending players to the lobby`)
	local function bounce(player: Player)
		Teleport.toLobby({ player })
	end
	Players.PlayerAdded:Connect(bounce)
	for _, player in Players:GetPlayers() do
		task.spawn(bounce, player)
	end
end

-- A public (unreserved) server is a Practice Yard (Teleport.toPractice): Roblox fills an open one or starts one.
local practice = not RunService:IsStudio() and not Teleport.isReservedMatch()

-- Studio: a TestMap attribute (a Survival map id) on Workspace picks the map, TestRange (true) runs the test range
-- instead, TestPractice (true, over TestRange) the Practice Yard, TestTutorial (true) the tutorial match, TestStage (a Config.STAGES
-- number) the stage, TestChallenge (true) this week's Weekly Challenge, TestEndless (a leg number) that Endless leg
-- of a run with seed 1 (STUDIO_STATE).
local testMap = workspace:GetAttribute("TestMap")
local studioMap = if RunService:IsStudio() and MapRules.isSurvival(testMap)
	then testMap :: string
	else Config.SURVIVAL_MAP
local testStage = workspace:GetAttribute("TestStage")
local studioStage: number? = if RunService:IsStudio() and MatchRules.isStage(testStage)
	then testStage :: number
	else nil
local setup: Types.MatchSetup = { mode = "Survival", map = studioMap, party = nil, stage = studioStage }
-- Studio: Workspace TestChallenge (true) plays this week's Weekly Challenge (its map and stage, not TestMap's).
if RunService:IsStudio() and workspace:GetAttribute("TestChallenge") == true then
	setup.challenge = ChallengeRules.week(os.time())
end
-- Studio: Workspace TestEndless (a leg number) plays that leg of an Endless run through every campaign map (its map
-- and stage, not TestMap's).
local testEndless = workspace:GetAttribute("TestEndless")
if RunService:IsStudio() and type(testEndless) == "number" and testEndless >= 1 then
	local every = {}
	for _, info in MapRules.campaign() do
		table.insert(every, info.id)
	end
	local run = EndlessRules.new(1, every)
	run.leg = math.floor(testEndless)
	setup.endless = run
end
-- Studio: Workspace TestCompetitive (true) makes the run Competitive (MatchRules.kindOf).
if RunService:IsStudio() and workspace:GetAttribute("TestCompetitive") == true then
	setup.competitive = true
end
if practice or RunService:IsStudio() and workspace:GetAttribute("TestPractice") == true then
	setup = { mode = "Practice", map = Config.PRACTICE_MAP, party = nil }
elseif RunService:IsStudio() and workspace:GetAttribute("TestRange") == true then
	setup = { mode = "Range", map = Config.RANGE_MAP, party = nil }
elseif RunService:IsStudio() and workspace:GetAttribute("TestTutorial") == true then
	setup = { mode = "Tutorial", map = Config.TUTORIAL_MATCH.map, party = nil }
end
if Teleport.isReservedMatch() then
	local noted = Teleport.notedSetup()
	if not noted then
		turnAway("no setup note for this server")
		return
	end
	setup = noted
end

LivePrices.start()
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
MapService.start()
MatchService.start(setup)
PlayerService.onHurt(Emotes.stop)
-- Turning cheat mode on tops the player's coins up to the sandbox's, so anything can be placed. The match tools
-- (TestRules.MATCH_TOOLS) act on this match.
TestTools.start(function(player, on)
	if on then
		EconomyService.give(player, math.max(Config.SANDBOX_COINS - EconomyService.get(player), 0), "Cheat")
	end
end, function(player, tool)
	if tool == "WinMatch" then
		MatchService.testEnd(player, "Won")
	end
end)

local components = script.Parent:FindFirstChild("Components")
if components then
	Binder.bindFolder(components)
end

-- Only a Survival run has a stage.
local stageText = if setup.mode == "Survival" then `, stage {setup.stage or Config.DEFAULT_STAGE}` else ""
if setup.challenge then
	stageText ..= `, Weekly Challenge week {setup.challenge}`
end
if setup.endless then
	stageText ..= `, Endless leg {setup.endless.leg}`
end
local kind = MatchRules.kindOf(setup)
if kind then
	stageText ..= `, {kind}`
end
print(`[Server] Tumble Defense match {Version} started ({setup.mode} on {setup.map}{stageText})`)
