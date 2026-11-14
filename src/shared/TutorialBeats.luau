--!strict
-- The tutorial match's beat script (TutorialRules has the step shape; TutorialService runs it). The Hook and Basics
-- are the storyboard's (docs/tutorial-storyboard.md; TutorialHook, Config.TUTORIAL_MATCH.hook and .basics); the
-- rest is provisional: the old tutorial's steps over Config.TUTORIAL_MATCH's 5 waves, without text, until the M7
-- beat tasks rewrite each beat from the storyboard. Pure data.
local Config = require(script.Parent.Config)
local TutorialRules = require(script.Parent.TutorialRules)

type Step = TutorialRules.Step

-- Ready up: live with `extra`, done for the player at the fallback time.
local function ready(id: string, extra: { TutorialRules.Action }?): Step
	local live: { TutorialRules.Action } = { "Ready" }
	if extra then
		for _, action in extra do
			table.insert(live, action)
		end
	end
	return {
		id = id,
		live = live,
		check = { kind = "Ready" },
		fallback = { kind = "Ready" },
		cue = { glyph = "Ready" },
	}
end

local STUCK = Config.TUTORIAL_MATCH.stuck
local HOOK = Config.TUTORIAL_MATCH.hook

-- Wave `wave` fought, weapon only; anything stuck pops (Unstick).
local function fight(id: string, wave: number): Step
	return {
		id = id,
		live = { "Attack" },
		check = { kind = "Cleared", wave = wave },
		fallback = { kind = "Unstick" },
		after = STUCK,
		wait = true,
		cue = { glyph = "Attack" },
	}
end

-- The perk pick after wave `wave`.
local function perk(id: string, wave: number): Step
	return {
		id = id,
		live = { "Perk" },
		check = { kind = "Building", wave = wave + 1 },
		fallback = { kind = "PickPerk" },
		after = STUCK,
		wait = true,
		cue = { glyph = "Perk" },
	}
end

local TutorialBeats = {}

TutorialBeats.BEATS = table.freeze({
	{
		-- A top-tier kill box and a boosted Flail tear through a horde (attack is the only input), then a Siege Troll
		-- smashes the Core: slow motion, grey screen, rewind to an empty island. Also the loss lesson.
		id = "Hook",
		steps = {
			{
				id = "Horde",
				live = { "Attack" },
				still = true,
				setup = { { kind = "Stage" }, { kind = "Arm" }, { kind = "Fight" }, { kind = "Troll" } },
				check = { kind = "HordeDown" },
				fallback = { kind = "ForceTroll" },
				after = HOOK.watchdog,
				wait = true,
				cue = { glyph = "Attack" },
			},
			{
				id = "Troll",
				live = {},
				still = true,
				mayLose = true,
				check = { kind = "CoreFell" },
				fallback = { kind = "FallNow" },
				after = HOOK.fallWatchdog,
				wait = true,
			},
			{
				id = "Rewind",
				live = {},
				still = true,
				setup = { { kind = "Rewind" } },
				check = { kind = "Elapsed", seconds = HOOK.rewind },
				wait = true,
				cleanup = { { kind = "Unstage" } },
			},
		},
	},
	{
		-- Back in the Core yard after the rewind: the Core glows, the Arrow Tower's tile glows a walk away at the
		-- yard's mouth. Walk there, place the tower on it, Ready; wave 1's goblins come down the Short-cut past it
		-- and stop to fight the player (punch), and their coins fly into the purse (TutorialGuide). No perk pick yet.
		id = "Basics",
		steps = {
			{
				id = "Walk",
				live = {},
				tile = "Mouth",
				check = { kind = "Near", spot = "Mouth", studs = Config.TUTORIAL_MATCH.basics.near },
				fallback = { kind = "Walk", spot = "Mouth" },
				cue = { glyph = "Move", glow = "Core" },
			},
			{
				id = "Tower",
				live = { "Place" },
				form = "ArrowTower",
				tile = "Mouth",
				coins = 300,
				check = { kind = "Placed", form = "ArrowTower" },
				fallback = { kind = "PlaceAt", form = "ArrowTower", spot = "Mouth" },
				cue = { glyph = "Place", icon = "Place" },
			},
			ready("Ready1"),
			{
				-- The arrow points into the lane between the tower and the Core, where goblins stop to fight.
				id = "Wave1",
				live = { "Attack" },
				setup = { { kind = "Brawl" } },
				check = { kind = "Cleared", wave = 1 },
				fallback = { kind = "Unstick" },
				after = STUCK,
				wait = true,
				cleanup = { { kind = "Calm" } },
				cue = { glyph = "Attack", spot = "Brawl" },
			},
		},
	},
	{
		id = "Funnel",
		steps = {
			{
				id = "Barricade",
				live = { "Barricade" },
				form = "Barricade",
				coins = 100,
				check = { kind = "Placed", form = "Barricade" },
				cue = { glyph = "Barricade", icon = "Barricade" },
			},
			ready("Ready2"),
			fight("Wave2", 2),
			{
				-- The Spring Pad is handed out into slot 2 (no level pick: user 2026-11-13).
				id = "PlaceSpring",
				live = { "Place" },
				form = "SpringPad",
				coins = 250,
				setup = { { kind = "Give", form = "SpringPad" } },
				check = { kind = "Placed", form = "SpringPad" },
				cue = { arrow = "TumblePit", glyph = "Place", icon = "Pit" },
			},
			ready("Ready3"),
			fight("Wave3", 3),
		},
	},
	{
		id = "Counters",
		steps = {
			{
				id = "Upgrade",
				live = { "Upgrade" },
				coins = 400,
				check = { kind = "Upgraded" },
				cue = { glyph = "Upgrade", icon = "Upgrade" },
			},
			{
				id = "Shop",
				live = { "Shop" },
				coins = 600,
				check = { kind = "Rented" },
				cue = { arrow = "ShopStall", glyph = "Shop", icon = "Shop" },
			},
			ready("Ready4", { "Place" } :: { TutorialRules.Action }),
			fight("Wave4", 4),
			perk("Perk4", 4),
		},
	},
	{
		id = "Boss",
		steps = {
			ready("Ready5", { "Place", "Upgrade" } :: { TutorialRules.Action }),
			fight("Wave5", 5),
		},
	},
} :: { TutorialRules.Beat })

local problem = TutorialRules.problem(TutorialBeats.BEATS)
assert(not problem, `TutorialBeats: {problem}`)

-- Step `id` and its beat, or nil.
function TutorialBeats.step(id: unknown): (TutorialRules.Step?, TutorialRules.Beat?)
	for _, beat in TutorialBeats.BEATS do
		for _, step in beat.steps do
			if step.id == id then
				return step, beat
			end
		end
	end
	return nil, nil
end

return TutorialBeats
