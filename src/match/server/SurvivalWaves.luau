--!strict
-- Survival waves per map (Config.SURVIVAL_MAPS). Clearing the last one wins. Server-only, so clients can't
-- read what's coming.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)

local waves: { [string]: { Types.Wave } } = {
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
			{ kind = "GoblinArcher", count = 2, interval = 3, delay = 5 },
			{ kind = "Orc", count = 1, interval = 0, delay = 10, elite = true },
		},
		{
			{ kind = "Ogre", count = 3, interval = 4, armor = { "Helmet", "Chestplate" } },
			{ kind = "Orc", count = 10, interval = 0.8, delay = 2 },
			{ kind = "Goblin", count = 6, interval = 0.5, delay = 6 },
			{ kind = "Goblin", count = 6, interval = 0.8, delay = 9, armor = { "Shield", "Helmet", "Chestplate" } },
			{ kind = "Ogre", count = 1, interval = 0, delay = 1, aura = "Swift" },
			{ kind = "Orc", count = 2, interval = 5, delay = 4, armor = { "Helmet" }, aura = "Jamming" },
			{ kind = "GoblinArcher", count = 3, interval = 2.5, delay = 5 },
			{ kind = "OrcShaman", count = 1, interval = 4, delay = 8 },
			{ kind = "Ogre", count = 1, interval = 0, delay = 12, elite = true },
		},
		{
			{ kind = "Goblin", count = 14, interval = 0.5 },
			{ kind = "Orc", count = 8, interval = 1, delay = 3, armor = { "Helmet" } },
			{ kind = "Goblin", count = 4, interval = 1.5, delay = 5, aura = "Swift" },
			{ kind = "Orc", count = 1, interval = 0, delay = 6, aura = "Mending" },
			{ kind = "Ogre", count = 2, interval = 4, delay = 8, armor = { "Shield", "Helmet" } },
			{ kind = "GoblinArcher", count = 4, interval = 2, delay = 4 },
			{ kind = "OrcShaman", count = 1, interval = 4, delay = 7 },
			{ kind = "Goblin", count = 2, interval = 3, delay = 6, elite = true },
		},
		{
			{ kind = "Orc", count = 12, interval = 0.8, armor = { "Shield" } },
			{ kind = "Ogre", count = 3, interval = 3, delay = 4, armor = { "Helmet", "Chestplate" } },
			{ kind = "Goblin", count = 10, interval = 0.5, delay = 7, armor = { "Helmet" } },
			{ kind = "Orc", count = 2, interval = 4, delay = 5, aura = "Jamming" },
			{ kind = "Ogre", count = 1, interval = 0, delay = 10, aura = "Swift" },
			{ kind = "Orc", count = 1, interval = 0, delay = 8, aura = "Warding" },
			{ kind = "GoblinArcher", count = 4, interval = 2, delay = 6, armor = { "Helmet" } },
			{ kind = "OrcShaman", count = 2, interval = 4, delay = 6 },
			{ kind = "Orc", count = 2, interval = 5, delay = 8, armor = { "Helmet" }, elite = true },
		},
		{
			{ kind = "Goblin", count = 12, interval = 0.4, armor = { "Shield", "Helmet" } },
			{ kind = "Orc", count = 12, interval = 0.7, delay = 2, armor = { "Helmet", "Chestplate" } },
			{ kind = "Ogre", count = 4, interval = 3, delay = 6, armor = { "Helmet" } },
			{ kind = "Orc", count = 3, interval = 3, delay = 3, aura = "Swift" },
			{ kind = "Ogre", count = 1, interval = 0, delay = 9, armor = { "Helmet" }, aura = "Jamming" },
			{ kind = "Orc", count = 1, interval = 0, delay = 6, aura = "Gloom" },
			{ kind = "GoblinArcher", count = 5, interval = 1.5, delay = 4 },
			{ kind = "OrcShaman", count = 2, interval = 4, delay = 5 },
			{ kind = "Ogre", count = 1, interval = 0, delay = 10, elite = true },
			{ kind = "GoblinArcher", count = 1, interval = 0, delay = 7, elite = true },
		},
		{
			{ kind = "Ogre", count = 5, interval = 2.5, armor = { "Shield", "Helmet", "Chestplate" } },
			{ kind = "Orc", count = 14, interval = 0.6, delay = 2, armor = { "Shield", "Helmet" } },
			{ kind = "Goblin", count = 16, interval = 0.35, delay = 5 },
			{ kind = "Goblin", count = 4, interval = 2, delay = 6, aura = "Swift" },
			{ kind = "Orc", count = 3, interval = 4, delay = 4, armor = { "Helmet" }, aura = "Jamming" },
			{ kind = "Ogre", count = 1, interval = 0, delay = 8, aura = "Mending" },
			{ kind = "Orc", count = 1, interval = 0, delay = 10, aura = "Warding" },
			{ kind = "GoblinArcher", count = 6, interval = 1.5, delay = 5, armor = { "Helmet" } },
			{ kind = "OrcShaman", count = 3, interval = 4, delay = 4 },
			{ kind = "Orc", count = 2, interval = 4, delay = 6, armor = { "Shield" }, elite = true },
			{ kind = "OrcShaman", count = 1, interval = 0, delay = 9, elite = true },
		},
		{
			{ kind = "Goblin", count = 20, interval = 0.3, armor = { "Helmet" } },
			{ kind = "Orc", count = 16, interval = 0.5, delay = 2, armor = { "Shield", "Helmet", "Chestplate" } },
			{ kind = "Ogre", count = 6, interval = 2, delay = 5, armor = { "Shield", "Helmet", "Chestplate" } },
			{ kind = "Ogre", count = 2, interval = 6, delay = 3, aura = "Swift" },
			{ kind = "Orc", count = 4, interval = 3, delay = 4, armor = { "Helmet" }, aura = "Jamming" },
			{ kind = "Goblin", count = 6, interval = 1, delay = 12, aura = "Swift" },
			{ kind = "Orc", count = 2, interval = 6, delay = 6, aura = "Gloom" },
			{ kind = "Ogre", count = 1, interval = 0, delay = 9, armor = { "Helmet" }, aura = "Warding" },
			{ kind = "GoblinArcher", count = 8, interval = 1.2, delay = 4, armor = { "Shield" } },
			{ kind = "OrcShaman", count = 3, interval = 4, delay = 4 },
			{ kind = "Ogre", count = 2, interval = 6, delay = 8, armor = { "Helmet", "Chestplate" }, elite = true },
			{ kind = "Orc", count = 2, interval = 3, delay = 5, aura = "Swift", elite = true },
		},
	},
}
-- Castle Keep: Tinker's Keep's waves for now, split between its two gatehouses (tuned at its playtest).
waves.CastleKeep = waves.TinkersKeep

return waves
