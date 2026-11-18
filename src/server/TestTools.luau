--!strict
-- Cheat mode (TestRules, user 2026-11-18), in both places, for testers only (TestRules.isTester; each gets the player
-- attribute TestRules.ATTR). Turning it on (a mode: Full or Fresh) saves the mode in the real profile's `cheats`
-- and puts the tester on a throwaway copy of their profile (Profiles.useCopy, `copyFor`), so nothing done with cheats
-- on is saved or counted. Turning it off clears `cheats` and sends them to the lobby, where their real profile loads
-- as it was (Studio, or a failed teleport: back on the real profile in place). A tester joining with `cheats` set is
-- put on a copy as their profile loads (`pickCopies`). New player's copy is saved in the real profile's `cheatCopy`
-- as they leave a place, so the next place goes on with it.
-- In a match, a cheating tester makes the match count for no one (`spoil`): the Workspace attribute
-- TestRules.CHEATED, and everyone in it, or joining it later, plays on a copy of their own profile.
-- While on, the tools (TestRules.TOOLS, at the bottom of Settings: TestPanel) work on the copy; in the match place
-- also the TESTING menu's Cheats tab (TestRules.FLAGS), its coins button, session cosmetics (RequestCheatCosmetic)
-- and TestRules.MATCH_TOOLS.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AccountLevel = require(script.Parent.AccountLevel)
local Achievements = require(script.Parent.Achievements)
local Config = require(ReplicatedStorage.Shared.Config)
local CosmeticRules = require(ReplicatedStorage.Shared.CosmeticRules)
local Cosmetics = require(script.Parent.Cosmetics)
local DailyBoxRules = require(ReplicatedStorage.Shared.DailyBoxRules)
local DailyGoals = require(script.Parent.DailyGoals)
local EmblemRules = require(ReplicatedStorage.Shared.EmblemRules)
local FormLevels = require(script.Parent.FormLevels)
local MapRules = require(ReplicatedStorage.Shared.MapRules)
local Profiles = require(script.Parent.Profiles)
local ProfileSchema = require(script.Parent.ProfileSchema)
local RemoteService = require(script.Parent.RemoteService)
local Teleport = require(script.Parent.Teleport)
local TestRules = require(ReplicatedStorage.Shared.TestRules)
local TitleRules = require(ReplicatedStorage.Shared.TitleRules)
local Titles = require(script.Parent.Titles)
local TumblePass = require(script.Parent.TumblePass)
local TutorialFlag = require(script.Parent.TutorialFlag)
local UnlockRules = require(ReplicatedStorage.Shared.UnlockRules)
local Validate = require(ReplicatedStorage.Shared.Validate)

type Data = ProfileSchema.Data

local AMOUNT = TestRules.AMOUNT

local TestTools = {}

-- True where a cheater spoils the match (`pickCopies`): the match place, but not the Practice Yard.
local isMatch = false

local function deepCopy<T>(value: T): T
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value :: any do
		copy[deepCopy(key)] = deepCopy(item)
	end
	return copy :: any
end

local function isMode(mode: unknown): boolean
	return type(mode) == "string" and table.find(TestRules.MODES, mode :: any) ~= nil
end

-- A throwaway copy of `real` for cheat mode `mode` (TestRules.MODES).
function TestTools.copyFor(real: Data, mode: string): Data
	if mode == "Fresh" then
		-- The copy saved as they left the last place (`cheatCopy`), so a new player's first sessions carry across
		-- places; else a new one.
		local saved = deepCopy(real.cheatCopy) :: { [string]: any }
		if type(saved.version) == "number" and ProfileSchema.migrate(saved) then
			for key, value in ProfileSchema.template() :: { [string]: any } do
				if saved[key] == nil then
					saved[key] = value
				end
			end
			saved.cheatCopy = {}
			saved.cheats = mode
			return saved :: any
		end
		local fresh = ProfileSchema.template()
		fresh.settings = table.clone(real.settings)
		fresh.cheats = mode
		return fresh
	end
	local copy = deepCopy(real)
	-- Every form, map (every stage cleared, solo too), cosmetic and title, the tutorial played; Unlock Everything adds the passes'
	-- worth (the Tumble Pass's paid tiers).
	copy.unlocks = table.clone(UnlockRules.LOCKED) :: { string }
	local owned = {}
	for _, info in MapRules.campaign() do
		table.insert(owned, info.id)
		copy.maps[info.id] = { cleared = #Config.STAGES, solo = #Config.STAGES }
	end
	copy.ownedMaps = EmblemRules.cleanOwned(owned)
	copy.cosmetics = table.clone(CosmeticRules.IDS) :: { string }
	copy.titles = table.clone(TitleRules.IDS) :: { string }
	copy.everything = true
	-- The tutorial counts as played: the lobby doesn't send them to it.
	copy.tutorial = math.max(copy.tutorial, TutorialFlag.OFFERED)
	return copy
end

-- Makes this match count for no one: everyone in it moves to a copy of their own profile (a cheating tester has one).
local function spoil()
	if workspace:GetAttribute(TestRules.CHEATED) == true then
		return
	end
	workspace:SetAttribute(TestRules.CHEATED, true)
	print("[TestTools] a tester cheated: this match counts for no one")
	for _, other in Players:GetPlayers() do
		local real = Profiles.real(other)
		if real and not Profiles.onCopy(other) then
			Profiles.useCopy(other, deepCopy(real))
		end
	end
end

-- Sets the copy each loading player gets: a tester's cheat mode, or, in a spoiled match, a plain copy for anyone.
-- `match`: a cheater spoils this server's match. Call once per place, before Profiles.start.
function TestTools.pickCopies(match: boolean)
	isMatch = match
	Profiles.onLoad(function(player, real)
		if real.cheats ~= "" and not (TestRules.isTester(player) and isMode(real.cheats)) then
			-- No longer a tester (or a mode since removed): cheat mode ends.
			real.cheats = ""
		end
		if real.cheats ~= "Fresh" then
			real.cheatCopy = {}
		end
		if real.cheats ~= "" then
			if isMatch then
				task.defer(spoil)
			end
			return TestTools.copyFor(real, real.cheats)
		elseif isMatch and workspace:GetAttribute(TestRules.CHEATED) == true then
			return deepCopy(real)
		end
		return nil
	end)
end

local function run(player: Player, tool: string)
	if tool == "SkipTutorial" then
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
		-- Others on throwaway copies count as teammates, so the helper bonus can be tried with two testers; never
		-- anyone whose progress is saved.
		local team = {}
		for _, other in Players:GetPlayers() do
			if Profiles.onCopy(other) then
				table.insert(team, other)
			end
		end
		DailyGoals.finish(player, team)
	elseif tool == "NextDay" then
		-- Only copies (and Studio) read the shifted clock (DailyGoals.today).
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

-- Turns `player`'s cheat mode on in `mode`, or switches it: a new copy in place.
local function turnOn(player: Player, mode: string)
	local real = Profiles.real(player)
	if not real then
		return
	end
	real.cheats = mode
	-- Picked in Settings, New player starts over.
	real.cheatCopy = {}
	-- Before the copy's callbacks run: anything they hand out is already the copy's.
	player:SetAttribute(TestRules.MODE, mode)
	player:SetAttribute(TestRules.CHEATS, true)
	Profiles.useCopy(player, TestTools.copyFor(real, mode))
	if isMatch then
		spoil()
	end
end

-- Ends cheat mode's switches and session cosmetics.
local function clearSwitches(player: Player)
	for _, flag in TestRules.FLAGS do
		player:SetAttribute(TestRules.flagId(flag), nil)
	end
	Cosmetics.try(player, nil)
	Titles.try(player, nil)
end

-- Turns `player`'s cheat mode off: their real profile, from the lobby.
local function turnOff(player: Player)
	local real = Profiles.real(player)
	if not real or real.cheats == "" then
		return
	end
	real.cheats = ""
	real.cheatCopy = {}
	clearSwitches(player)
	player:SetAttribute(TestRules.CHEATS, false)
	player:SetAttribute(TestRules.MODE, nil)
	if Teleport.toLobby({ player }) then
		return
	end
	-- Studio or a failed teleport. A spoiled match keeps them on a copy.
	if not (isMatch and workspace:GetAttribute(TestRules.CHEATED) == true) then
		Profiles.dropCopy(player)
	end
end

-- Call once per place, after the progress modules (AccountLevel, Achievements, DailyGoals, FormLevels, TumblePass)
-- and Cosmetics and Titles start, and after `pickCopies`. `onCoins` (the match place only) runs the coins button
-- and offers the Cheats tab's switches and session cosmetics. `onMatchTool` (the match place only) runs
-- TestRules.MATCH_TOOLS.
function TestTools.start(onCoins: ((player: Player) -> ())?, onMatchTool: ((player: Player, tool: string) -> ())?)
	local ids = { TestRules.OFF, TestRules.COINS }
	for _, mode in TestRules.MODES do
		table.insert(ids, TestRules.modeId(mode))
	end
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
	local modeOf: { [string]: string } = {}
	for _, mode in TestRules.MODES do
		modeOf[TestRules.modeId(mode)] = mode
	end
	RemoteService.listen("RequestTestTool", { Validate.oneOf(ids) }, function(player, value)
		local tool = value :: string
		if not TestRules.isTester(player) then
			return
		end
		if modeOf[tool] then
			if player:GetAttribute(TestRules.MODE) ~= modeOf[tool] then
				turnOn(player, modeOf[tool])
			end
			return
		elseif tool == TestRules.OFF then
			turnOff(player)
			return
		elseif not TestRules.cheating(player) then
			-- Everything else works on the throwaway copy only.
			return
		end
		if TestRules.matchTool(tool) then
			if onMatchTool then
				onMatchTool(player, tool)
			end
		elseif tool == TestRules.COINS then
			if onCoins then
				onCoins(player)
			end
		elseif flagIds[tool] then
			if onCoins then
				player:SetAttribute(tool, if player:GetAttribute(tool) then nil else true)
			end
		else
			run(player, tool)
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
		if TestRules.isTester(player) then
			-- Before ATTR: the panel builds once, on ATTR. Cheat mode follows the real profile once it loads.
			player:SetAttribute(TestRules.CHEATS, false)
			player:SetAttribute(TestRules.ATTR, true)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Profiles.onLoaded(function(player)
		local real = Profiles.real(player)
		if real and real.cheats ~= "" and TestRules.isTester(player) then
			player:SetAttribute(TestRules.MODE, real.cheats)
			player:SetAttribute(TestRules.CHEATS, true)
		end
	end)
	-- New player's copy goes with them to the next place (`copyFor`).
	Profiles.onLeaving(function(player, data)
		local real = Profiles.real(player)
		if real and real.cheats == "Fresh" and Profiles.onCopy(player) then
			local snapshot = deepCopy(data) :: { [string]: any }
			snapshot.cheatCopy = nil
			real.cheatCopy = snapshot
		end
	end)
	-- Turned off, then the teleport to the lobby failed after it started: back on the real profile in place, as
	-- turnOff does when it can't start (the match place also kicks: Main).
	Teleport.onFailed(function(player, toLobby)
		local real = Profiles.real(player)
		local spoiled = isMatch and workspace:GetAttribute(TestRules.CHEATED) == true
		if toLobby and real and real.cheats == "" and Profiles.onCopy(player) and not spoiled then
			Profiles.dropCopy(player)
		end
	end)
end

return TestTools
