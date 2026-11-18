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
local DailyBoxRules = require(ReplicatedStorage.Shared.DailyBoxRules)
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
local SeeOnly = require(ReplicatedStorage.Shared.SeeOnly)
local Seen = require(ServerScriptService.Common.Seen)
local Onboarding = require(ServerScriptService.Common.Onboarding)
local ShopFunnel = require(ServerScriptService.Common.ShopFunnel)
local Settings = require(ServerScriptService.Common.Settings)
local BugReports = require(ServerScriptService.Common.BugReports)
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
-- number) the stage, TestChallenge (true or "Weekly", or "Daily") this week's Weekly or today's Daily Challenge
-- (STUDIO_STATE).
local testMap = workspace:GetAttribute("TestMap")
local studioMap = if RunService:IsStudio() and MapRules.isSurvival(testMap)
	then testMap :: string
	else Config.SURVIVAL_MAP
local testStage = workspace:GetAttribute("TestStage")
local studioStage: number? = if RunService:IsStudio() and MatchRules.isStage(testStage)
	then testStage :: number
	else nil
local setup: Types.MatchSetup = { mode = "Survival", map = studioMap, party = nil, stage = studioStage }
-- Studio: Workspace TestChallenge (true or "Weekly", or "Daily") plays this week's Weekly or today's Daily Challenge
-- (its map and stage, not TestMap's); TestChallengePeriod (a number) plays that week or day instead.
local testChallenge = workspace:GetAttribute("TestChallenge")
if RunService:IsStudio() and (testChallenge == true or ChallengeRules.isKind(testChallenge)) then
	local kind: Types.ChallengeKind = if testChallenge == "Daily" then "Daily" else "Weekly"
	local period = workspace:GetAttribute("TestChallengePeriod")
	setup.challenge = {
		kind = kind,
		period = if type(period) == "number" then period else (ChallengeRules.period(kind, os.time())),
	}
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
-- Cheat mode's throwaway copies (TestTools), picked as each profile loads. A cheater spoils a match, but not the
-- Practice Yard: a public server that pays nothing, which would stay spoiled for everyone visiting it later.
TestTools.pickCopies(setup.mode ~= "Practice")
Profiles.start()
-- The daily box's pieces, for the Codex's Odds page (the box itself is the lobby's, Common.DailyBox).
Profiles.onLoaded(function(player, data)
	player:SetAttribute(
		DailyBoxRules.ATTR.Pieces,
		DailyBoxRules.encodePieces(DailyBoxRules.cleanPieces(data.boxPieces))
	)
end)
Settings.start()
BugReports.start("Match")
-- The loadout button's pulse until it is first used (BadgeRules LoadoutButton).
Seen.start()
Onboarding.start(false)
ShopFunnel.start(false)
Marketplace.start()
Emotes.start()
-- Maps built in code (MapBuilders), each replacing any copy a project file once synced in. Their dressing is
-- see-only (MapKit.ghost), which needs its collision groups first.
SeeOnly.register()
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
-- Cheat mode's coins button tops the player's coins up to the sandbox's. The match tools (TestRules.MATCH_TOOLS)
-- act on this match.
TestTools.start(function(player)
	EconomyService.give(player, math.max(Config.SANDBOX_COINS - EconomyService.get(player), 0), "Cheat")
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
	stageText ..= `, {ChallengeRules.title(setup.challenge.kind)} {setup.challenge.period}`
end
local kind = MatchRules.kindOf(setup)
if kind then
	stageText ..= `, {kind}`
end
print(`[Server] Tumble Defense match {Version} started ({setup.mode} on {setup.map}{stageText})`)
