--!strict
-- Survival waves per map (Config.SURVIVAL_MAPS). A run plays the first ones its difficulty's rounds ask for
-- (MatchRules.waveCount: 10 / 20 / 30, at most all of them) and clearing the last of those wins; a campaign map
-- has 30, the test map 10. Every 10th wave's boss and its Mini 2 before come on top (BossRules.waveBoss), so those
-- waves send a lighter escort. Flyers join from wave Config.FLYING.fromWave (end of file). Server-only, so clients
-- can't read what's coming.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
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
-- Castle Keep (0.5.9.0, numbers provisional until its playtest): 30 waves split between its two gatehouses. 1-10
-- bring everything in about as the tutorial runs do (Goblins and Orcs, Ogres, helmets, archers and the rest of the
-- armor, Swift and Jamming, Shamans and Elites, the other auras); 11-20 armor up and bring casters and archers in
-- numbers; 21-30 send big mixed hosts, fully armored, with several Elites. 8/18/28 and 10/20/30 are boss waves.
waves.CastleKeep = {
	-- 1-10
	{ { kind = "Goblin", count = 6, interval = 1 }, { kind = "Orc", count = 2, interval = 2, delay = 4 } },
	{
		{ kind = "Orc", count = 6, interval = 1.2 },
		{ kind = "Goblin", count = 6, interval = 0.8, delay = 3 },
	},
	{
		{ kind = "Goblin", count = 8, interval = 0.7 },
		{ kind = "Orc", count = 6, interval = 1, delay = 2 },
		{ kind = "Ogre", count = 1, interval = 0, delay = 7 },
		{ kind = "Orc", count = 2, interval = 2, delay = 5, armor = { "Helmet" } },
	},
	{
		{ kind = "Orc", count = 8, interval = 0.9 },
		{ kind = "Goblin", count = 8, interval = 0.6, delay = 3, armor = { "Helmet" } },
		{ kind = "Ogre", count = 2, interval = 5, delay = 5 },
		{ kind = "GoblinArcher", count = 2, interval = 3, delay = 4 },
		{ kind = "Orc", count = 2, interval = 4, delay = 6, armor = { "Shield", "Helmet" } },
	},
	{
		{ kind = "Goblin", count = 12, interval = 0.5 },
		{ kind = "Orc", count = 8, interval = 0.9, delay = 2, armor = { "Helmet" } },
		{ kind = "Ogre", count = 2, interval = 4, delay = 6, armor = { "Helmet", "Chestplate" } },
		{ kind = "GoblinArcher", count = 3, interval = 2.5, delay = 4 },
		{ kind = "Orc", count = 1, interval = 0, delay = 5, aura = "Swift" },
		{ kind = "Goblin", count = 4, interval = 1, delay = 9, armor = { "Shield" } },
	},
	{
		{ kind = "Orc", count = 10, interval = 0.8, armor = { "Shield" } },
		{ kind = "Goblin", count = 10, interval = 0.5, delay = 3 },
		{ kind = "Ogre", count = 2, interval = 4, delay = 5, armor = { "Helmet" } },
		{ kind = "GoblinArcher", count = 4, interval = 2, delay = 4 },
		{ kind = "Orc", count = 1, interval = 0, delay = 4, aura = "Jamming" },
		{ kind = "Goblin", count = 2, interval = 3, delay = 7, aura = "Swift" },
	},
	{
		{ kind = "Goblin", count = 14, interval = 0.45, armor = { "Helmet" } },
		{ kind = "Orc", count = 10, interval = 0.8, delay = 2, armor = { "Helmet", "Chestplate" } },
		{ kind = "Ogre", count = 3, interval = 3, delay = 5 },
		{ kind = "GoblinArcher", count = 4, interval = 2, delay = 3 },
		{ kind = "OrcShaman", count = 1, interval = 0, delay = 7 },
		{ kind = "Orc", count = 2, interval = 4, delay = 6, aura = "Jamming" },
		{ kind = "Orc", count = 1, interval = 0, delay = 10, elite = true },
	},
	-- 8: the Mini boss leads.
	{
		{ kind = "Goblin", count = 10, interval = 0.6 },
		{ kind = "Orc", count = 8, interval = 1, delay = 3, armor = { "Shield" } },
		{ kind = "GoblinArcher", count = 3, interval = 2.5, delay = 6 },
		{ kind = "OrcShaman", count = 1, interval = 0, delay = 8 },
		{ kind = "Orc", count = 1, interval = 0, delay = 6, aura = "Mending" },
	},
	{
		{ kind = "Ogre", count = 4, interval = 2.5, armor = { "Shield", "Helmet" } },
		{ kind = "Orc", count = 12, interval = 0.6, delay = 2, armor = { "Shield", "Helmet" } },
		{ kind = "Goblin", count = 14, interval = 0.4, delay = 5 },
		{ kind = "GoblinArcher", count = 5, interval = 1.5, delay = 4, armor = { "Helmet" } },
		{ kind = "OrcShaman", count = 2, interval = 4, delay = 5 },
		{ kind = "Goblin", count = 4, interval = 1.5, delay = 6, aura = "Swift" },
		{ kind = "Orc", count = 1, interval = 0, delay = 8, aura = "Warding" },
		{ kind = "Ogre", count = 1, interval = 0, delay = 10, aura = "Gloom" },
		{ kind = "GoblinArcher", count = 1, interval = 0, delay = 7, elite = true },
	},
	-- 10: the Siege Troll leads.
	{
		{ kind = "Orc", count = 10, interval = 0.8, armor = { "Helmet" } },
		{ kind = "Goblin", count = 10, interval = 0.5, delay = 3, armor = { "Shield" } },
		{ kind = "Ogre", count = 2, interval = 5, delay = 6, armor = { "Helmet" } },
		{ kind = "GoblinArcher", count = 4, interval = 2, delay = 5 },
		{ kind = "OrcShaman", count = 1, interval = 0, delay = 9 },
		{ kind = "Orc", count = 2, interval = 4, delay = 7, aura = "Jamming" },
	},
	-- 11-20
	{
		{ kind = "Orc", count = 14, interval = 0.6, armor = { "Shield", "Helmet" } },
		{ kind = "Goblin", count = 16, interval = 0.35, delay = 3, armor = { "Helmet" } },
		{ kind = "Ogre", count = 4, interval = 3, delay = 5, armor = { "Helmet", "Chestplate" } },
		{ kind = "GoblinArcher", count = 6, interval = 1.5, delay = 4 },
		{ kind = "OrcShaman", count = 2, interval = 4, delay = 6 },
		{ kind = "Orc", count = 2, interval = 5, delay = 5, aura = "Swift" },
		{ kind = "Ogre", count = 1, interval = 0, delay = 9, aura = "Mending" },
		{ kind = "Orc", count = 2, interval = 4, delay = 8, elite = true },
	},
	{
		{ kind = "Goblin", count = 20, interval = 0.3 },
		{ kind = "Orc", count = 12, interval = 0.7, delay = 2, armor = { "Helmet", "Chestplate" } },
		{ kind = "Ogre", count = 4, interval = 3, delay = 6, armor = { "Shield", "Helmet" } },
		{ kind = "GoblinArcher", count = 6, interval = 1.5, delay = 3, armor = { "Helmet" } },
		{ kind = "OrcShaman", count = 2, interval = 4, delay = 5 },
		{ kind = "Goblin", count = 4, interval = 1.5, delay = 8, aura = "Swift" },
		{ kind = "Orc", count = 2, interval = 5, delay = 6, aura = "Jamming" },
		{ kind = "Ogre", count = 1, interval = 0, delay = 12, elite = true },
	},
	{
		{ kind = "Ogre", count = 6, interval = 2.5, armor = { "Helmet", "Chestplate" } },
		{ kind = "Orc", count = 14, interval = 0.6, delay = 2, armor = { "Shield", "Helmet" } },
		{ kind = "Goblin", count = 12, interval = 0.4, delay = 6, armor = { "Shield", "Helmet" } },
		{ kind = "GoblinArcher", count = 6, interval = 1.5, delay = 4 },
		{ kind = "OrcShaman", count = 3, interval = 3, delay = 5 },
		{ kind = "Orc", count = 1, interval = 0, delay = 7, aura = "Warding" },
		{ kind = "Ogre", count = 1, interval = 0, delay = 10, aura = "Swift" },
		{ kind = "GoblinArcher", count = 2, interval = 4, delay = 8, elite = true },
	},
	{
		{ kind = "Goblin", count = 18, interval = 0.3, armor = { "Helmet" } },
		{ kind = "GoblinArcher", count = 10, interval = 1, delay = 2, armor = { "Shield" } },
		{ kind = "Orc", count = 12, interval = 0.7, delay = 4, armor = { "Helmet", "Chestplate" } },
		{ kind = "OrcShaman", count = 4, interval = 3, delay = 3 },
		{ kind = "Ogre", count = 3, interval = 4, delay = 8, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Orc", count = 2, interval = 5, delay = 5, aura = "Gloom" },
		{ kind = "Goblin", count = 6, interval = 1, delay = 10, aura = "Swift" },
		{ kind = "OrcShaman", count = 1, interval = 0, delay = 9, elite = true },
	},
	{
		{ kind = "Orc", count = 18, interval = 0.5, armor = { "Shield", "Helmet" } },
		{ kind = "Ogre", count = 5, interval = 2.5, delay = 3, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Goblin", count = 16, interval = 0.35, delay = 6, armor = { "Helmet", "Chestplate" } },
		{ kind = "GoblinArcher", count = 6, interval = 1.5, delay = 4, armor = { "Helmet" } },
		{ kind = "OrcShaman", count = 3, interval = 4, delay = 5 },
		{ kind = "Orc", count = 3, interval = 4, delay = 6, aura = "Jamming" },
		{ kind = "Ogre", count = 1, interval = 0, delay = 9, aura = "Mending" },
		{ kind = "Orc", count = 2, interval = 4, delay = 8, armor = { "Helmet" }, elite = true },
		{ kind = "Ogre", count = 1, interval = 0, delay = 14, elite = true },
	},
	{
		{ kind = "Goblin", count = 24, interval = 0.25 },
		{ kind = "Orc", count = 14, interval = 0.6, delay = 2, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Ogre", count = 5, interval = 3, delay = 5, armor = { "Helmet", "Chestplate" } },
		{ kind = "GoblinArcher", count = 8, interval = 1.2, delay = 4 },
		{ kind = "OrcShaman", count = 3, interval = 3, delay = 6 },
		{ kind = "Goblin", count = 6, interval = 1, delay = 8, aura = "Swift" },
		{ kind = "Orc", count = 2, interval = 5, delay = 7, aura = "Warding" },
		{ kind = "Ogre", count = 1, interval = 0, delay = 11, aura = "Gloom" },
		{ kind = "GoblinArcher", count = 2, interval = 3, delay = 9, elite = true },
	},
	{
		{ kind = "Ogre", count = 8, interval = 2, armor = { "Shield", "Helmet" } },
		{ kind = "Orc", count = 16, interval = 0.5, delay = 2, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Goblin", count = 14, interval = 0.4, delay = 5, armor = { "Shield", "Helmet" } },
		{ kind = "GoblinArcher", count = 8, interval = 1.2, delay = 4, armor = { "Helmet" } },
		{ kind = "OrcShaman", count = 4, interval = 3, delay = 5 },
		{ kind = "Orc", count = 3, interval = 4, delay = 6, aura = "Swift" },
		{ kind = "Ogre", count = 2, interval = 6, delay = 8, aura = "Jamming" },
		{ kind = "Orc", count = 3, interval = 4, delay = 7, elite = true },
	},
	-- 18: the Mini boss leads.
	{
		{ kind = "Orc", count = 14, interval = 0.6, armor = { "Shield", "Helmet" } },
		{ kind = "Goblin", count = 14, interval = 0.4, delay = 3, armor = { "Helmet" } },
		{ kind = "Ogre", count = 3, interval = 4, delay = 6, armor = { "Helmet", "Chestplate" } },
		{ kind = "GoblinArcher", count = 6, interval = 1.5, delay = 5 },
		{ kind = "OrcShaman", count = 2, interval = 4, delay = 7 },
		{ kind = "Goblin", count = 4, interval = 1.5, delay = 9, aura = "Swift" },
	},
	{
		{ kind = "Goblin", count = 26, interval = 0.25, armor = { "Shield", "Helmet" } },
		{ kind = "Orc", count = 18, interval = 0.5, delay = 2, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Ogre", count = 6, interval = 2.5, delay = 5, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "GoblinArcher", count = 10, interval = 1, delay = 3, armor = { "Shield" } },
		{ kind = "OrcShaman", count = 4, interval = 3, delay = 4 },
		{ kind = "Ogre", count = 2, interval = 6, delay = 7, aura = "Swift" },
		{ kind = "Orc", count = 3, interval = 4, delay = 5, aura = "Jamming" },
		{ kind = "Orc", count = 2, interval = 5, delay = 9, aura = "Gloom" },
		{ kind = "Ogre", count = 1, interval = 0, delay = 11, aura = "Warding" },
		{ kind = "Ogre", count = 2, interval = 6, delay = 10, elite = true },
		{ kind = "OrcShaman", count = 1, interval = 0, delay = 8, elite = true },
	},
	-- 20: the Goblin Warchief leads.
	{
		{ kind = "Orc", count = 14, interval = 0.6, armor = { "Helmet", "Chestplate" } },
		{ kind = "Goblin", count = 16, interval = 0.35, delay = 3, armor = { "Shield" } },
		{ kind = "Ogre", count = 3, interval = 4, delay = 6, armor = { "Shield", "Helmet" } },
		{ kind = "GoblinArcher", count = 6, interval = 1.5, delay = 4, armor = { "Helmet" } },
		{ kind = "OrcShaman", count = 2, interval = 4, delay = 6 },
		{ kind = "Orc", count = 2, interval = 5, delay = 8, aura = "Mending" },
	},
	-- 21-30
	{
		{ kind = "Ogre", count = 8, interval = 2, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Orc", count = 20, interval = 0.45, delay = 2, armor = { "Shield", "Helmet" } },
		{ kind = "Goblin", count = 20, interval = 0.3, delay = 5, armor = { "Helmet", "Chestplate" } },
		{ kind = "GoblinArcher", count = 10, interval = 1, delay = 4, armor = { "Helmet" } },
		{ kind = "OrcShaman", count = 4, interval = 3, delay = 5 },
		{ kind = "Goblin", count = 6, interval = 1, delay = 9, aura = "Swift" },
		{ kind = "Orc", count = 3, interval = 4, delay = 6, aura = "Warding" },
		{ kind = "Ogre", count = 2, interval = 6, delay = 8, aura = "Mending" },
		{ kind = "Orc", count = 3, interval = 4, delay = 7, armor = { "Shield" }, elite = true },
	},
	{
		{ kind = "Goblin", count = 30, interval = 0.2, armor = { "Shield", "Helmet" } },
		{ kind = "GoblinArcher", count = 12, interval = 0.9, delay = 2, armor = { "Shield", "Helmet" } },
		{ kind = "Orc", count = 16, interval = 0.5, delay = 4, armor = { "Helmet", "Chestplate" } },
		{ kind = "OrcShaman", count = 5, interval = 2.5, delay = 3 },
		{ kind = "Ogre", count = 5, interval = 3, delay = 7, armor = { "Helmet", "Chestplate" } },
		{ kind = "Orc", count = 3, interval = 4, delay = 5, aura = "Jamming" },
		{ kind = "Goblin", count = 8, interval = 0.8, delay = 10, aura = "Swift" },
		{ kind = "GoblinArcher", count = 2, interval = 3, delay = 8, elite = true },
		{ kind = "OrcShaman", count = 1, interval = 0, delay = 12, elite = true },
	},
	{
		{ kind = "Ogre", count = 10, interval = 1.8, armor = { "Shield", "Helmet" } },
		{ kind = "Orc", count = 22, interval = 0.4, delay = 2, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Goblin", count = 18, interval = 0.3, delay = 6 },
		{ kind = "GoblinArcher", count = 8, interval = 1.2, delay = 4, armor = { "Helmet" } },
		{ kind = "OrcShaman", count = 4, interval = 3, delay = 5 },
		{ kind = "Ogre", count = 2, interval = 6, delay = 7, aura = "Swift" },
		{ kind = "Orc", count = 2, interval = 5, delay = 6, aura = "Gloom" },
		{ kind = "Orc", count = 2, interval = 5, delay = 9, aura = "Warding" },
		{ kind = "Ogre", count = 2, interval = 6, delay = 10, elite = true },
	},
	{
		{ kind = "Goblin", count = 32, interval = 0.2, armor = { "Helmet", "Chestplate" } },
		{ kind = "Orc", count = 20, interval = 0.45, delay = 2, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Ogre", count = 6, interval = 2.5, delay = 5, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "GoblinArcher", count = 12, interval = 0.9, delay = 3, armor = { "Shield" } },
		{ kind = "OrcShaman", count = 5, interval = 2.5, delay = 4 },
		{ kind = "Goblin", count = 8, interval = 0.8, delay = 8, aura = "Swift" },
		{ kind = "Orc", count = 3, interval = 4, delay = 6, aura = "Jamming" },
		{ kind = "Ogre", count = 1, interval = 0, delay = 11, aura = "Mending" },
		{ kind = "Orc", count = 3, interval = 4, delay = 7, armor = { "Helmet" }, elite = true },
		{ kind = "GoblinArcher", count = 2, interval = 4, delay = 9, elite = true },
	},
	{
		{ kind = "Ogre", count = 12, interval = 1.6, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Orc", count = 22, interval = 0.4, delay = 2, armor = { "Shield", "Helmet" } },
		{ kind = "Goblin", count = 22, interval = 0.25, delay = 5, armor = { "Shield", "Helmet" } },
		{ kind = "GoblinArcher", count = 10, interval = 1, delay = 4, armor = { "Helmet" } },
		{ kind = "OrcShaman", count = 5, interval = 2.5, delay = 5 },
		{ kind = "Orc", count = 3, interval = 4, delay = 6, aura = "Swift" },
		{ kind = "Ogre", count = 2, interval = 6, delay = 8, aura = "Warding" },
		{ kind = "Orc", count = 2, interval = 5, delay = 10, aura = "Gloom" },
		{ kind = "Ogre", count = 2, interval = 6, delay = 9, armor = { "Helmet" }, elite = true },
		{ kind = "Orc", count = 2, interval = 4, delay = 12, aura = "Swift", elite = true },
	},
	{
		{ kind = "Goblin", count = 36, interval = 0.18, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Orc", count = 22, interval = 0.4, delay = 2, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Ogre", count = 8, interval = 2, delay = 5, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "GoblinArcher", count = 12, interval = 0.9, delay = 3, armor = { "Shield", "Helmet" } },
		{ kind = "OrcShaman", count = 6, interval = 2, delay = 4 },
		{ kind = "Goblin", count = 8, interval = 0.8, delay = 9, aura = "Swift" },
		{ kind = "Orc", count = 3, interval = 4, delay = 6, aura = "Jamming" },
		{ kind = "Ogre", count = 2, interval = 6, delay = 8, aura = "Mending" },
		{ kind = "OrcShaman", count = 2, interval = 5, delay = 10, elite = true },
		{ kind = "Orc", count = 3, interval = 4, delay = 7, armor = { "Shield" }, elite = true },
	},
	{
		{ kind = "Ogre", count = 14, interval = 1.5, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Orc", count = 24, interval = 0.35, delay = 2, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Goblin", count = 24, interval = 0.25, delay = 5, armor = { "Helmet", "Chestplate" } },
		{ kind = "GoblinArcher", count = 12, interval = 0.9, delay = 4, armor = { "Shield", "Helmet" } },
		{ kind = "OrcShaman", count = 6, interval = 2, delay = 5 },
		{ kind = "Ogre", count = 2, interval = 6, delay = 7, aura = "Swift" },
		{ kind = "Orc", count = 3, interval = 4, delay = 6, aura = "Warding" },
		{ kind = "Orc", count = 3, interval = 4, delay = 9, aura = "Gloom" },
		{ kind = "Ogre", count = 1, interval = 0, delay = 11, aura = "Jamming" },
		{ kind = "Ogre", count = 3, interval = 5, delay = 8, elite = true },
		{ kind = "GoblinArcher", count = 2, interval = 4, delay = 10, elite = true },
	},
	-- 28: the Mini boss leads.
	{
		{ kind = "Orc", count = 18, interval = 0.5, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Goblin", count = 18, interval = 0.3, delay = 3, armor = { "Shield", "Helmet" } },
		{ kind = "Ogre", count = 4, interval = 3, delay = 6, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "GoblinArcher", count = 8, interval = 1.2, delay = 5, armor = { "Helmet" } },
		{ kind = "OrcShaman", count = 3, interval = 3, delay = 7 },
		{ kind = "Orc", count = 2, interval = 5, delay = 9, aura = "Mending" },
	},
	{
		{ kind = "Goblin", count = 40, interval = 0.16, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Orc", count = 26, interval = 0.35, delay = 2, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Ogre", count = 12, interval = 1.6, delay = 4, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "GoblinArcher", count = 14, interval = 0.8, delay = 3, armor = { "Shield", "Helmet" } },
		{ kind = "OrcShaman", count = 6, interval = 2, delay = 4 },
		{ kind = "Goblin", count = 10, interval = 0.7, delay = 8, aura = "Swift" },
		{ kind = "Orc", count = 4, interval = 3, delay = 5, aura = "Jamming" },
		{ kind = "Ogre", count = 2, interval = 6, delay = 9, aura = "Warding" },
		{ kind = "Orc", count = 2, interval = 5, delay = 10, aura = "Gloom" },
		{ kind = "Ogre", count = 3, interval = 5, delay = 8, armor = { "Helmet" }, elite = true },
		{ kind = "Orc", count = 3, interval = 4, delay = 11, aura = "Swift", elite = true },
		{ kind = "OrcShaman", count = 1, interval = 0, delay = 12, elite = true },
	},
	-- 30: the Ogre Siege Engine leads.
	{
		{ kind = "Orc", count = 18, interval = 0.5, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "Goblin", count = 20, interval = 0.3, delay = 3, armor = { "Helmet", "Chestplate" } },
		{ kind = "Ogre", count = 4, interval = 3, delay = 6, armor = { "Shield", "Helmet", "Chestplate" } },
		{ kind = "GoblinArcher", count = 8, interval = 1.2, delay = 4, armor = { "Shield" } },
		{ kind = "OrcShaman", count = 3, interval = 3, delay = 6 },
		{ kind = "Orc", count = 2, interval = 5, delay = 8, aura = "Warding" },
		{ kind = "Orc", count = 1, interval = 0, delay = 10, elite = true },
	},
}

-- Another map's waves with `factor` times as many in every group (at least 1).
local function scaled(source: { Types.Wave }, factor: number): { Types.Wave }
	local list = {}
	for _, wave in source do
		local copy = {}
		for _, group in wave do
			local more = table.clone(group)
			more.count = math.max(1, math.floor(group.count * factor + 0.5))
			table.insert(copy, more)
		end
		table.insert(list, copy)
	end
	return list
end

-- Cathedral Gardens (0.5.12.0, provisional until its playtest): Castle Keep's waves with a quarter more of every
-- group, as its four spawns share them (taken in turn) over two longer paths.
waves.CathedralGardens = scaled(waves.CastleKeep, 1.25)
-- Night Market (0.5.13.0, provisional until its playtest): Castle Keep's waves with a fifth more, shared by its
-- three spawns.
waves.NightMarket = scaled(waves.CastleKeep, 1.2)

-- Flyers (Config.FLYING, user 2026-11-07): from wave `fromWave` every map's waves get a group of Glider Goblins, a
-- share of the wave's other enemies growing from `shareFrom` to `shareTo` by wave `toWave` (at least `least`),
-- one every 2 seconds from `delay`.
local FLYING = Config.FLYING
for _, list in waves do
	for index, wave in list do
		if index < FLYING.fromWave then
			continue
		end
		local others = 0
		for _, group in wave do
			others += group.count
		end
		local alpha = math.clamp((index - FLYING.fromWave) / (FLYING.toWave - FLYING.fromWave), 0, 1)
		local share = FLYING.shareFrom + (FLYING.shareTo - FLYING.shareFrom) * alpha
		local count = math.max(FLYING.least, math.floor(others * share + 0.5))
		table.insert(wave, { kind = "GliderGoblin", count = count, interval = 2, delay = FLYING.delay })
	end
end

return waves
