--!strict
-- The tutorial match's beat script (TutorialRules has the step shape; TutorialService runs it). The Hook and Basics
-- and Funnel are the storyboard's (docs/tutorial-storyboard.md; TutorialHook, Config.TUTORIAL_MATCH.hook, .basics
-- and .funnel); the rest is provisional: the old tutorial's steps over Config.TUTORIAL_MATCH's 5 waves, without text, until the M7
-- beat tasks rewrite each beat from the storyboard. Pure data.
local Config = require(script.Parent.Config)
local TutorialRules = require(script.Parent.TutorialRules)

type Step = TutorialRules.Step

-- Ready up: live with `extra`; waits for the player to press Ready, held on map spot `hold` if given.
local function ready(id: string, extra: { TutorialRules.Action }?, hold: string?): Step
	local live: { TutorialRules.Action } = { "Ready" }
	if extra then
		for _, action in extra do
			table.insert(live, action)
		end
	end
	return {
		id = id,
		live = live,
		hold = hold,
		check = { kind = "Ready" },
		cue = { glyph = "Ready" },
	}
end

local STUCK = Config.TUTORIAL_MATCH.stuck.every
local HOOK = Config.TUTORIAL_MATCH.hook
local FUNNEL = Config.TUTORIAL_MATCH.funnel

-- Wave `wave` fought, weapon only; anything stuck pops (Unstick).
local function fight(id: string, wave: number): Step
	return {
		id = id,
		live = { "Attack" },
		check = { kind = "Cleared", wave = wave },
		fallback = { kind = "Unstick" },
		after = STUCK,
		cue = { glyph = "Attack" },
	}
end

-- The perk pick after wave `wave`.
local function perk(id: string, wave: number): Step
	return {
		id = id,
		live = { "Perk" },
		check = { kind = "Building", wave = wave + 1 },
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
				after = HOOK.netEvery,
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
			},
			{
				id = "Rewind",
				live = {},
				still = true,
				setup = { { kind = "Rewind" } },
				check = { kind = "Elapsed", seconds = HOOK.rewind },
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
				-- The shop lesson's forms locked from here (the hook lent the Flail); Unarmed until it's bought.
				setup = { { kind = "Lock" } },
				tile = "Mouth",
				check = { kind = "Near", spot = "Mouth", studs = Config.TUTORIAL_MATCH.basics.near },
				cue = { glyph = "Move", glow = "Core" },
			},
			{
				id = "Tower",
				live = { "Place" },
				form = "ArrowTower",
				tile = "Mouth",
				coins = 300,
				check = { kind = "Placed", form = "ArrowTower" },
				cue = { glyph = "Place", icon = "Place" },
			},
			ready("Ready1"),
			{
				-- The arrow points into the lane between the tower and the Core, where goblins stop to fight.
				id = "Wave1",
				live = { "Attack" },
				hold = "Brawl",
				setup = { { kind = "Brawl" } },
				check = { kind = "Cleared", wave = 1, count = Config.TUTORIAL_MATCH.basics.attacks },
				fallback = { kind = "Unstick" },
				after = STUCK,
				cleanup = { { kind = "Calm" } },
				cue = { glyph = "Attack", spot = "Brawl" },
			},
		},
	},
	{
		-- The shop lesson (user 2026-11-14): with Cogs the tutorial hands out, the player unlocks the Flail and then
		-- the Spring Pad (the next beat's trap) at the stall, every tap pointed at: the stall (walk there, E), the
		-- Loadout tab, the Weapons (Traps) subtab, the form, the confirm's Unlock. Staged: the save is untouched.
		id = "Shop",
		steps = {
			{
				id = "BuyFlail",
				live = { "Shop", "Loadout" },
				check = { kind = "Bought", form = "Flail" },
				cue = {
					arrow = "ShopStall",
					glyph = "Shop",
					icon = "Cog",
					path = { "LoadoutTab", "WeaponsKind", "Flail", "ConfirmBox/Action" },
				},
			},
			{
				id = "BuySpring",
				live = { "Shop", "Loadout" },
				check = { kind = "Bought", form = "SpringPad" },
				cue = {
					arrow = "ShopStall",
					glyph = "Shop",
					icon = "Cog",
					path = { "LoadoutTab", "TrapsKind", "SpringPad", "ConfirmBox/Action" },
				},
			},
		},
	},
	{
		-- The ghost Barricade line across the Short-cut sends the lane the long way; the player walks into the Hall,
		-- along it and hops the Ledge gate to the ring on the Ledge. Wave 2's goblins come down the Ledge and stop
		-- to fight them, and the Flail's knocks send them over the edge (slow motion and the pit card on the first
		-- fall, before the lesson asks); then the Spring Pad, bought in the shop, goes on its tile facing the drop and flings
		-- wave 3 over it.
		id = "Funnel",
		steps = {
			{
				id = "Line",
				live = { "Barricade" },
				form = "Barricade",
				line = FUNNEL.line,
				coins = 100,
				check = { kind = "Lined", form = "Barricade", spots = FUNNEL.line },
				cue = { glyph = "Barricade", icon = "Barricade" },
			},
			{
				id = "HallDoor",
				live = {},
				check = { kind = "Near", spot = FUNNEL.door, spots = { FUNNEL.hall, FUNNEL.ring }, studs = FUNNEL.near },
				cue = { glyph = "Move", spot = FUNNEL.door },
			},
			{
				id = "HallWest",
				live = {},
				check = { kind = "Near", spot = FUNNEL.hall, spots = { FUNNEL.ring }, studs = FUNNEL.near },
				cue = { glyph = "Move", spot = FUNNEL.hall },
			},
			{
				-- The Ledge gate is in the way: hop it.
				id = "Hop",
				live = {},
				check = { kind = "Near", spot = FUNNEL.ring, studs = FUNNEL.near },
				cue = { glyph = "Jump", spot = FUNNEL.ring },
			},
			ready("Ready2", nil, FUNNEL.ring),
			{
				id = "Wave2",
				live = { "Attack" },
				hold = FUNNEL.ring,
				setup = {
					{ kind = "Brawl", count = FUNNEL.most },
					{ kind = "Bend" },
					{ kind = "PitWatch" },
				} :: { TutorialRules.Call },
				check = { kind = "Cleared", wave = 2 },
				fallback = { kind = "Unstick" },
				after = STUCK,
				cleanup = { { kind = "Calm" }, { kind = "Unbend" } },
				cue = { glyph = "Attack", spot = FUNNEL.ring },
			},
			{
				-- The Spring Pad, bought in the shop lesson (slot 2), on its tile by the drop.
				id = "PlaceSpring",
				live = { "Place" },
				form = "SpringPad",
				tile = FUNNEL.spring,
				face = FUNNEL.face,
				coins = 250,
				check = { kind = "Placed", form = "SpringPad" },
				cue = { glyph = "Place", icon = "Pit" },
			},
			ready("Ready3"),
			{
				id = "Wave3",
				live = { "Attack" },
				check = { kind = "Cleared", wave = 3 },
				fallback = { kind = "Unstick" },
				after = STUCK,
				cleanup = { { kind = "PitStop" } },
				cue = { glyph = "Attack" },
			},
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
				cue = { glyph = "Upgrade", icon = "Upgrade", own = true },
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
