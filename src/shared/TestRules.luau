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

-- True while `player` has cheat mode on. By itself it grants nothing (user 2026-11-15): it opens the TESTING menu
-- (SandboxMenu) in any match, with enemy spawns, threads, Dares, the Cheats tab (FLAGS, COINS) and the Cosmetics
-- tab (RequestCheatCosmetic: wear any cosmetic or title this session).
function TestRules.cheating(player: Player): boolean
	return Config.TEST_BUILD and player:GetAttribute(TestRules.CHEATS) == true
end

-- The Cheats tab's switches, each off until turned on and off again with cheat mode. Each is the tool id
-- `Cheat<flag>` and the player attribute of the same name (only the server sets it).
-- Slots: every loadout slot open. Swaps: swaps free, and anywhere in a build phase (the free loadout menu on C), the
-- Challenges' too. Pool: every weapon and trap in the pool, locked ones too. A loadout changed with Slots or
-- Pool on isn't saved for the rest of the match.
export type Flag = "Slots" | "Swaps" | "Pool"
TestRules.FLAGS = table.freeze({ "Slots", "Swaps", "Pool" } :: { Flag })
TestRules.FLAG_TEXT = table.freeze({
	Slots = "Open slots · every loadout slot",
	Swaps = "Free swaps · 0 coins, anywhere in a build phase (C)",
	Pool = "Every form · locked weapons and traps in the pool",
} :: { [string]: string })
function TestRules.flagId(flag: string): string
	return `Cheat{flag}`
end
-- True while `player` has cheat mode and its `flag` on.
function TestRules.cheat(player: Player, flag: Flag): boolean
	return TestRules.cheating(player) and player:GetAttribute(TestRules.flagId(flag)) == true
end
-- The Cheats tab's button: tops the player's coins up to Config.SANDBOX_COINS.
TestRules.COINS = "CheatCoins"
-- RequestCheatCosmetic's argument: a CosmeticId, THEME .. a Config.COSMETIC_THEMES id (every piece of it),
-- TITLE .. a TitleId, or "" (back to what the player owns and wears).
TestRules.THEME = "Theme:"
TestRules.TITLE = "Title:"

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
	{ id = "PassXp", text = "+1,500 pass XP (one tier)" },
	{ id = "BoxRoll", text = "+1 earned daily box roll (up to the cap)" },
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
TestRules.AMOUNT = table.freeze({ accountXp = 1000, cogs = 500, formXp = 1500, passXp = 1500 })
-- The wipe tool's id, and how long its button must be held, in seconds.
TestRules.WIPE = "Wipe"
TestRules.HOLD = 3

return TestRules
