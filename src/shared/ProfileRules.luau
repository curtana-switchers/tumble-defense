--!strict
-- Names of the player attributes the server's saved profiles (Common.Profiles) set.
local ProfileRules = {}

ProfileRules.ATTR = table.freeze({
	-- True once the player's saved profile has loaded on this server.
	Loaded = "ProfileLoaded",
	-- True while the player plays on a throwaway copy (Profiles.useCopy: cheat mode, or a match a tester cheated
	-- in): nothing they do is saved, and analytics, badges, leaderboards and Robux purchases skip them.
	Unsaved = "ProfileUnsaved",
})

return ProfileRules
