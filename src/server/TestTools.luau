--!strict
-- Test builds only (Config.TEST_BUILD): runs the Test panel's tools (TestRules, shared TestPanel) for testers,
-- so a published build can be tested on a phone: skipping the tutorial (straight to account level 10 with every
-- level's rewards), account XP, Cogs, form XP, a win, today's daily goals, the next
-- day, Tumble Pass XP, an earned daily box roll, winning the match being played (match place, not the range), cheat mode (match place: the
-- TESTING menu's Cheats and Cosmetics tabs) and wiping your own progress (Profiles.wipe; the panel asks for a hold first). Testers are the
-- experience's owner, Config.TESTERS, and everyone in Studio; each gets the player attribute TestRules.ATTR. The tools
-- sit at the bottom of the Settings menu (TestPanel). The release build runs none of this and has no
-- RequestTestTool remote.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AccountLevel = require(script.Parent.AccountLevel)
local Achievements = require(script.Parent.Achievements)
local Config = require(ReplicatedStorage.Shared.Config)
local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local Cosmetics = require(script.Parent.Cosmetics)
local DailyBoxRules = require(ReplicatedStorage.Shared.DailyBoxRules)
local DailyGoals = require(script.Parent.DailyGoals)
local FormLevels = require(script.Parent.FormLevels)
local Profiles = require(script.Parent.Profiles)
local RemoteService = require(script.Parent.RemoteService)
local TestRules = require(ReplicatedStorage.Shared.TestRules)
local TitleRules = require(ReplicatedStorage.Shared.TitleRules)
local Titles = require(script.Parent.Titles)
local TumblePass = require(script.Parent.TumblePass)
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
	elseif tool == "DailyDone" then
		-- Everyone else on the server counts as a teammate, so the helper bonus can be tried with two players.
		DailyGoals.finish(player, Players:GetPlayers())
	elseif tool == "NextDay" then
		DailyGoals.shiftDays(1)
	elseif tool == "PassXp" then
		TumblePass.addXp(player, AMOUNT.passXp)
	elseif tool == "BoxRoll" then
		local data = Profiles.get(player)
		if data then
			data.dailyBox = DailyBoxRules.clean(data.dailyBox)
			DailyBoxRules.bank(data.dailyBox)
			player:SetAttribute(DailyBoxRules.ATTR.State, DailyBoxRules.encodeState(data.dailyBox))
		end
	end
end

-- Call once per place, after the progress modules (AccountLevel, Achievements, DailyGoals, FormLevels, TumblePass)
-- and Cosmetics and Titles start. `onCoins` (the match place only) offers cheat mode (TestRules.CHEATS): its
-- switches (TestRules.FLAGS), session cosmetics (RequestCheatCosmetic) and the coins button, which it runs.
-- `onMatchTool` (the match place only) runs TestRules.MATCH_TOOLS.
function TestTools.start(onCoins: ((player: Player) -> ())?, onMatchTool: ((player: Player, tool: string) -> ())?)
	if not Config.TEST_BUILD then
		return
	end
	local ids = { TestRules.WIPE, TestRules.CHEAT, TestRules.COINS }
	local flagIds: { [string]: true } = {}
	for _, flag in TestRules.FLAGS do
		table.insert(ids, TestRules.flagId(flag))
		flagIds[TestRules.flagId(flag)] = true
	end
	for _, tool in TestRules.TOOLS do
		table.insert(ids, tool.id)
	end
	for _, tool in TestRules.MATCH_TOOLS do
		table.insert(ids, tool.id)
	end
	-- Turning cheat mode off ends everything it turned on.
	local function cheatsOff(player: Player)
		for _, flag in TestRules.FLAGS do
			player:SetAttribute(TestRules.flagId(flag), nil)
		end
		Cosmetics.try(player, nil)
		Titles.try(player, nil)
	end
	RemoteService.listen("RequestTestTool", { Validate.oneOf(ids) }, function(player, tool)
		if not isTester(player) then
			return
		end
		if TestRules.matchTool(tool :: string) then
			if onMatchTool then
				onMatchTool(player, tool :: string)
			end
		elseif tool == TestRules.CHEAT then
			if onCoins then
				local on = not TestRules.cheating(player)
				player:SetAttribute(TestRules.CHEATS, on)
				if not on then
					cheatsOff(player)
				end
			end
		elseif tool == TestRules.COINS then
			if onCoins and TestRules.cheating(player) then
				onCoins(player)
			end
		elseif flagIds[tool :: string] then
			if TestRules.cheating(player) then
				player:SetAttribute(tool :: string, if player:GetAttribute(tool :: string) then nil else true)
			end
		else
			run(player, tool :: string)
		end
	end)
	if onCoins then
		local options = table.clone(CosmeticRules.IDS)
		table.insert(options, "")
		for theme in Config.COSMETIC_THEMES do
			table.insert(options, TestRules.THEME .. theme)
		end
		for _, title in TitleRules.IDS do
			table.insert(options, TestRules.TITLE .. title)
		end
		RemoteService.listen("RequestCheatCosmetic", { Validate.oneOf(options) }, function(player, value)
			local what = value :: string
			if not TestRules.cheating(player) then
				return
			end
			if what == "" then
				Cosmetics.try(player, nil)
				Titles.try(player, nil)
			elseif string.sub(what, 1, #TestRules.TITLE) == TestRules.TITLE then
				Titles.try(player, string.sub(what, #TestRules.TITLE + 1))
			elseif string.sub(what, 1, #TestRules.THEME) == TestRules.THEME then
				local theme = string.sub(what, #TestRules.THEME + 1)
				local pieces = {}
				for _, id in CosmeticRules.IDS do
					if Config.COSMETICS[id].theme == theme then
						table.insert(pieces, id)
					end
				end
				Cosmetics.try(player, pieces)
			else
				Cosmetics.try(player, { what })
			end
		end)
	end
	local function onPlayerAdded(player: Player)
		if isTester(player) then
			-- Before ATTR: the panel builds once, on ATTR.
			if onCoins then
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
