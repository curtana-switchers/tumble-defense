--!strict
-- Survival waves per map (Config.SURVIVAL_MAPS). Clearing the last one wins. Server-only, so clients can't
-- read what's coming.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

return {
	TinkersKeep = {
		{ { kind = "Orc", count = 4, interval = 1.5 } },
		{
			{ kind = "Goblin", count = 6, interval = 0.8 },
			{ kind = "Orc", count = 4, interval = 1.5, delay = 3 },
		},
		{
			{ kind = "Orc", count = 6, interval = 1.2 },
			{ kind = "Goblin", count = 6, interval = 0.8, delay = 4 },
			{ kind = "Orc", count = 2, interval = 2, delay = 6, armor = { "Helmet" } },
			{ kind = "Ogre", count = 1, interval = 0, delay = 8 },
		},
		{
			{ kind = "Goblin", count = 10, interval = 0.6 },
			{ kind = "Orc", count = 6, interval = 1 },
			{ kind = "Orc", count = 3, interval = 2, delay = 4, armor = { "Shield", "Helmet" } },
			{ kind = "Ogre", count = 2, interval = 5, delay = 6, armor = { "Helmet" } },
			{ kind = "Orc", count = 1, interval = 0, delay = 3, aura = "Swift" },
			{ kind = "Orc", count = 1, interval = 0, delay = 8, aura = "Jamming" },
		},
		{
			{ kind = "Ogre", count = 3, interval = 4, armor = { "Helmet", "Chestplate" } },
			{ kind = "Orc", count = 10, interval = 0.8, delay = 2 },
			{ kind = "Goblin", count = 6, interval = 0.5, delay = 6 },
			{ kind = "Goblin", count = 6, interval = 0.8, delay = 9, armor = { "Shield", "Helmet", "Chestplate" } },
			{ kind = "Ogre", count = 1, interval = 0, delay = 1, aura = "Swift" },
			{ kind = "Orc", count = 2, interval = 5, delay = 4, armor = { "Helmet" }, aura = "Jamming" },
		},
	},
} :: { [string]: { Types.Wave } }
