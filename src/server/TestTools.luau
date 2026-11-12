--!strict
-- Test builds only (Config.TEST_BUILD): runs the Test panel's tools (TestRules, shared TestPanel) for testers,
-- so a published build can be tested on a phone: skipping the tutorial (straight to account level 10 with every
-- level's rewards; the level picks wait in the lobby), account XP, Cogs, form XP, a win, today's daily goals, the next
-- day, season XP, the next week, winning the match being played (match place, not the range), and wiping your own progress (Profiles.wipe; the panel asks for a hold first). Testers are the
-- experience's owner, Config.TESTERS, and everyone in Studio; each gets the player attribute TestRules.ATTR. The tools
-- sit at the bottom of the Settings menu (TestPanel). The release build runs none of this and has no
-- RequestTestTool remote.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AccountLevel = require(script.Parent.AccountLevel)
local Achievements = require(script.Parent.Achievements)
local Config = require(ReplicatedStorage.Shared.Config)
local DailyGoals = require(script.Parent.DailyGoals)
local FormLevels = require(script.Parent.FormLevels)
local Profiles = require(script.Parent.Profiles)
local RemoteService = require(script.Parent.RemoteService)
local SeasonPass = require(script.Parent.SeasonPass)
local TestRules = require(ReplicatedStorage.Shared.TestRules)
local Validate = require(ReplicatedStorage.Shared.Validate)

local AMOUNT = TestRules.AMOUNT

local TestTools = {}

local function isTester(player: Player): boolean
	return RunService:IsStudio()
		or game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
		or table.find(Config.TESTERS, player.UserId) ~= nil
end

local function run(player: Player, tool: string)
	if tool == TestRules.WIPE then
		Profiles.wipe(player)
	elseif tool == "SkipTutorial" then
		AccountLevel.reach(player, Config.ACCOUNT_LEVEL.earlyLevels)
	elseif tool == "AccountXp" then
		AccountLevel.bank(player, AMOUNT.accountXp, 0, true)
	elseif tool == "Cogs" then
		AccountLevel.grantCogs(player, AMOUNT.cogs, "TestTools")
	elseif tool == "FormXp" then
		local gains = {}
		for id in Config.WEAPONS do
			gains[id] = AMOUNT.formXp
		end
		for id in Config.DEFENSES do
			gains[id] = AMOUNT.formXp
		end
		FormLevels.bank(player, gains)
		Achievements.check(player)
	elseif tool == "Win" then
		Achievements.record(player, { wins = 1 })
		DailyGoals.record(player, { wins = 1 })
		SeasonPass.record(player, { wins = 1 })
	elseif tool == "DailyDone" then
		-- Everyone else on the server counts as a teammate, so the helper bonus can be tried with two players.
		DailyGoals.finish(player, Players:GetPlayers())
	elseif tool == "NextDay" then
		DailyGoals.shiftDays(1)
	elseif tool == "SeasonXp" then
		SeasonPass.addXp(player, AMOUNT.seasonXp)
	elseif tool == "NextWeek" then
		SeasonPass.shiftWeeks(1)
	end
end

-- Call once per place, after the progress modules (AccountLevel, Achievements, DailyGoals, FormLevels, SeasonPass)
-- start. `onCheat` (the match place only) offers cheat mode (TestRules.CHEATS) and hears each tester's flip;
-- `onMatchTool` (the match place only) runs TestRules.MATCH_TOOLS.
function TestTools.start(
	onCheat: ((player: Player, on: boolean) -> ())?,
	onMatchTool: ((player: Player, tool: string) -> ())?
)
	if not Config.TEST_BUILD then
		return
	end
	local ids = { TestRules.WIPE, TestRules.CHEAT }
	for _, tool in TestRules.TOOLS do
		table.insert(ids, tool.id)
	end
	for _, tool in TestRules.MATCH_TOOLS do
		table.insert(ids, tool.id)
	end
	RemoteService.listen("RequestTestTool", { Validate.oneOf(ids) }, function(player, tool)
		if not isTester(player) then
			return
		end
		if TestRules.matchTool(tool :: string) then
			if onMatchTool then
				onMatchTool(player, tool :: string)
			end
		elseif tool ~= TestRules.CHEAT then
			run(player, tool :: string)
		elseif onCheat then
			local on = not TestRules.cheating(player)
			player:SetAttribute(TestRules.CHEATS, on)
			onCheat(player, on)
		end
	end)
	local function onPlayerAdded(player: Player)
		if isTester(player) then
			-- Before ATTR: the panel builds once, on ATTR.
			if onCheat then
				player:SetAttribute(TestRules.CHEATS, false)
			end
			player:SetAttribute(TestRules.ATTR, true)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
end

return TestTools
