--!strict
-- Cheat mode (user 2026-11-18): testers (the experience's owner, Config.TESTERS, everyone in Studio) turn it on in
-- Settings (TestPanel) in either place; TestTools runs it. While it is on they play on a throwaway copy of their
-- profile (Profiles.useCopy) that is never saved, so nothing done with cheats on counts; turning it off sends them
-- back to the lobby on their real profile, as it was. A match a tester cheated in counts for no one (CHEATED).
local RunService = game:GetService("RunService")

local Config = require(script.Parent.Config)

local TestRules = {}

export type Tool = { id: string, text: string }

-- True on a tester (TestTools sets it).
TestRules.ATTR = "Tester"
-- On a tester: true while cheat mode is on (only the server sets it), false while it's off. Nil for everyone else.
TestRules.CHEATS = "Cheats"
-- On a tester with cheat mode on: its mode (MODES).
TestRules.MODE = "CheatMode"
-- Workspace attribute (match place): true once a tester had cheat mode on in this match. Everyone in it plays on a
-- throwaway copy from then on, and its result reaches no leaderboard.
TestRules.CHEATED = "Cheated"

-- Cheat mode's copies. Full: the player's own profile with every form, map and stage, cosmetic and title owned.
-- Fresh: a brand-new profile (settings kept), to try a first session.
export type Mode = "Full" | "Fresh"
TestRules.MODES = table.freeze({ "Full", "Fresh" } :: { Mode })
TestRules.MODE_TEXT = table.freeze({ Full = "Everything", Fresh = "New player" } :: { [string]: string })
-- The tool ids that turn cheat mode on in a mode (`Cheat<mode>`), and the one that turns it off.
function TestRules.modeId(mode: string): string
	return `Cheat{mode}`
end
TestRules.OFF = "CheatOff"

-- True when `player` is a tester. Server: it decides; clients read ATTR.
function TestRules.isTester(player: Player): boolean
	return RunService:IsStudio()
		or game.CreatorType == Enum.CreatorType.User and player.UserId == game.CreatorId
		or table.find(Config.TESTERS, player.UserId) ~= nil
end

-- True while `player` has cheat mode on. It opens the TESTING menu (SandboxMenu) in any match, with enemy spawns,
-- threads, Dares, the Cheats tab (FLAGS, COINS) and the Cosmetics tab (RequestCheatCosmetic: wear any cosmetic or
-- title), and the tools (TOOLS) in Settings.
function TestRules.cheating(player: Player): boolean
	return player:GetAttribute(TestRules.CHEATS) == true
end

-- The Cheats tab's switches, each off until turned on and off again with cheat mode. Each is the tool id
-- `Cheat<flag>` and the player attribute of the same name (only the server sets it).
-- Slots: every loadout slot open. Swaps: swaps free, and anywhere in a build phase (the free loadout menu on C), the
-- Challenges' too. Pool: every weapon and trap in the pool, locked ones too.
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

-- Each tool, in panel order, working on the throwaway copy (cheat mode only). Amounts are in AMOUNT.
TestRules.TOOLS = table.freeze({
	{ id = "SkipTutorial", text = "Skip tutorial (to level 10, with rewards)" },
	{ id = "AccountXp", text = "+1,000 account XP (1 level below 10)" },
	{ id = "Cogs", text = "+500 Cogs" },
	{ id = "FormXp", text = "+1,500 XP to every form" },
	{ id = "Win", text = "Count a win (achievements, goals)" },
	{ id = "DailyDone", text = "Finish today's daily goals" },
	-- The server's clock moves for everyone on it: only alone on the server (or in Studio).
	{ id = "NextDay", text = "Next day (this server's clock; alone only)" },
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

return TestRules
