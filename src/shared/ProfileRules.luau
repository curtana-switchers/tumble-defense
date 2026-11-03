--!strict
-- Names of the player attributes the server's saved profiles (Common.Profiles) set.
local ProfileRules = {}

ProfileRules.ATTR = table.freeze({
	-- True once the player's saved profile has loaded on this server.
	Loaded = "ProfileLoaded",
})

return ProfileRules
