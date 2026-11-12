--!strict
-- The test tools of a test build (Config.TEST_BUILD), at the bottom of Settings: its tools (TestTools runs them, TestPanel shows them) and
-- the player attribute that marks a tester.
local Config = require(script.Parent.Config)

local TestRules = {}

export type Tool = { id: string, text: string }

-- True on a tester (TestTools sets it).
TestRules.ATTR = "Tester"
-- Cheat mode, match place only: on a tester, false = off, true = on (only the server sets it). Nil elsewhere.
TestRules.CHEATS = "Cheats"
-- The tool that flips it.
TestRules.CHEAT = "Cheat"

-- True while `player` has cheat mode on: any weapon or trap in any slot, swaps free and anywhere in a build phase,
-- the Testing menu with enemy spawns and threads. Loadouts changed under it aren't saved.
function TestRules.cheating(player: Player): boolean
	return Config.TEST_BUILD and player:GetAttribute(TestRules.CHEATS) == true
end

-- Each tool, in panel order. Amounts are in AMOUNT.
TestRules.TOOLS = table.freeze({
	-- Temporary until the tutorial is settled (user 2026-11-07): straight to the first full run.
	{ id = "SkipTutorial", text = "Skip tutorial (to level 10, with rewards)" },
	{ id = "AccountXp", text = "+1,000 account XP (1 level below 10)" },
	{ id = "Cogs", text = "+500 Cogs" },
	{ id = "FormXp", text = "+1,500 XP to every form" },
	{ id = "Win", text = "Count a win (achievements, goals)" },
	{ id = "DailyDone", text = "Finish today's daily goals" },
	{ id = "NextDay", text = "Next day (this server's clock)" },
	{ id = "SeasonXp", text = "+1,500 season XP (one tier)" },
	{ id = "NextWeek", text = "Next week (new weekly goals)" },
} :: { Tool })
-- The match place's tools (shown with the cheat box): win the match being played, now.
TestRules.MATCH_TOOLS = table.freeze({
	{ id = "WinMatch", text = "Win this match now (end screen, rewards, next stage)" },
} :: { Tool })
-- True for an id in MATCH_TOOLS.
function TestRules.matchTool(id: string): boolean
	for _, tool in TestRules.MATCH_TOOLS do
		if tool.id == id then
			return true
		end
	end
	return false
end
TestRules.AMOUNT = table.freeze({ accountXp = 1000, cogs = 500, formXp = 1500, seasonXp = 1500 })
-- The wipe tool's id, and how long its button must be held, in seconds.
TestRules.WIPE = "Wipe"
TestRules.HOLD = 3

return TestRules
