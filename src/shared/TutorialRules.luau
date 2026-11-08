--!strict
-- The tutorial match (DESIGN: Tutorial; user 2026-11-07): a new player's first game, solo on Tinker's Keep, 5 short
-- rounds that walk through the basics one step at a time (TutorialService checks each step on the server,
-- TutorialGuide shows it). Steps run in order; each belongs to one wave's build, combat or perk phase. A Task step
-- waits until the player does it (checked by its id), an Info step until they tap Next. A Task already done
-- (the player got ahead) passes the moment it comes up, so players who know a thing skip it. Ready only works on
-- a Ready step, so nobody rushes past a lesson; a combat Task with `hold` keeps enemies coming until it's done.
-- `pick` steps only come when the tutorial gave a level pick (a level 1 player); `lost` ones only after the
-- forced rush took the Core, `held` ones only when the player held it anyway. Pure data and logic, no Instances.
local Types = require(script.Parent.Types)

export type Step = {
	id: string,
	wave: number,
	phase: Types.MatchPhase,
	kind: "Task" | "Info",
	-- An Icons kind.
	icon: string,
	title: string,
	text: string,
	-- Said instead of `text` on a touch-only screen.
	touch: string?,
	-- A Task's short instruction, on screen over the loadout bar once its window is closed (`hintTouch` on a
	-- touch-only screen).
	hint: string?,
	hintTouch: string?,
	-- A map tag (CollectionService) the guide points an arrow at.
	marker: string?,
	-- Coins the player is kept topped up to while the step is up, so the lesson is always affordable (spending
	-- them on something else can't leave the player stuck).
	coins: number?,
	-- A Ready step: the only kind where Ready works, so nobody starts a wave before the lesson; passed when the
	-- wave starts.
	ready: boolean?,
	-- A combat Task whose wave doesn't end until it's done (more enemies come).
	hold: boolean?,
	-- Only when the tutorial gave a level pick.
	pick: boolean?,
	-- Only after the rush took the Core (`lost`), or only when the player held it (`held`).
	lost: boolean?,
	held: boolean?,
	-- Never in the order: only brought up when the Core falls again (TutorialService), then back to that wave's
	-- Ready step (`readyOf`).
	retry: boolean?,
}

local TutorialRules = {}

-- The wave whose first attempt is the rush (a wave meant to take the Core, so players see what losing is).
TutorialRules.RUSH_WAVE = 4

-- Player attributes (TutorialService): the current step's id ("" once done), its number and how many steps there
-- are for this player, and the picked form the loadout lesson asks for.
TutorialRules.ATTR = table.freeze({
	Step = "TutorialStep",
	Index = "TutorialIndex",
	Count = "TutorialCount",
	Form = "TutorialForm",
	-- On the end screen of their first real match after the tutorial, lost: true, offering to play it again.
	Offer = "TutorialOffer",
})

-- The match state's attribute: true in the tutorial match.
TutorialRules.MATCH_ATTR = "TutorialMatch"

-- RequestTutorial's actions: Next (an Info step is read), Skip (leave the tutorial for good).
TutorialRules.ACTIONS = table.freeze({ "Next", "Skip", "Pass" })
-- Whether `step` may be passed with the guide's Skip step (RequestTutorial "Pass"), so no lesson can trap a player
-- (playtest 2026-11-07: stuck short of coins; user: a Skip step button). Not Ready steps nor the perk pick, which
-- always work.
function TutorialRules.passable(step: Step): boolean
	return step.kind == "Task" and not step.ready and step.phase ~= "Perk"
end

TutorialRules.STEPS = table.freeze({
	-- Round 1: moving, the Core, a tower, Ready, punching, a perk.
	{
		id = "Move",
		hint = "Walk to the glowing Core (W A S D)",
		hintTouch = "Walk to the glowing Core (stick, bottom left)",
		wave = 1,
		phase = "Build",
		kind = "Task",
		icon = "Player",
		title = "Welcome to Tumble Defense!",
		text = "Walk with W A S D. Head over to the glowing Core.",
		touch = "Walk with the stick at the bottom left. Head over to the glowing Core.",
		marker = "Core",
	},
	{
		id = "Core",
		wave = 1,
		phase = "Build",
		kind = "Info",
		icon = "Core",
		title = "Protect the Core",
		text = "Goblins walk the path to your Core. Each one that reaches it takes some of its HP. If it breaks, you lose.",
		marker = "Core",
	},
	{
		id = "Tower",
		hint = "Press 1, then click beside the path",
		hintTouch = "Tap the Arrow Tower, then tap beside the path",
		wave = 1,
		phase = "Build",
		kind = "Task",
		icon = "Place",
		title = "Build a tower",
		text = "Press 1 (or click the Arrow Tower on your bar), then click a spot beside the path to place it.",
		touch = "Tap the Arrow Tower on your bar, then tap a spot beside the path to place it.",
		coins = 300,
	},
	{
		id = "Ready1",
		hint = "Press F (or click Ready) to start",
		hintTouch = "Tap Ready to start",
		ready = true,
		wave = 1,
		phase = "Build",
		kind = "Task",
		icon = "Clock",
		title = "Ready up",
		text = "Your tower fires by itself. Press F (or click Ready) to start the wave.",
		touch = "Your tower fires by itself. Tap Ready to start the wave.",
	},
	{
		id = "Punch",
		hint = "Click to punch a goblin",
		hintTouch = "Tap Attack to punch a goblin",
		wave = 1,
		phase = "Combat",
		kind = "Task",
		icon = "Knockback",
		title = "Fight!",
		text = "Click to punch a goblin. Hits knock enemies back.",
		touch = "Tap Attack to punch a goblin. Hits knock enemies back.",
		hold = true,
	},
	{
		id = "Perk",
		hint = "Pick a perk card",
		wave = 1,
		phase = "Perk",
		kind = "Task",
		icon = "Boon",
		title = "Round won!",
		text = "Each won round lets you pick a perk card. It lasts the whole match. Pick one!",
	},
	-- Round 2: coins, Barricades, checkpoint gates.
	{
		id = "Coins",
		wave = 2,
		phase = "Build",
		kind = "Info",
		icon = "Coin",
		title = "Coins",
		text = "Kills and won rounds pay coins (top left). Spend them on defenses and upgrades.",
		coins = 300,
	},
	{
		id = "Barricade",
		hint = "Press G, then drag across the path",
		hintTouch = "Tap the Barricade, then drag across the path",
		wave = 2,
		phase = "Build",
		kind = "Task",
		icon = "Barricade",
		title = "Barricades",
		text = "Press G for the Barricade, then drag across the path. Enemies walk around it, the long way past your tower.",
		touch = "Tap the Barricade on your bar, then drag across the path. Enemies walk around it, the long way past your tower.",
		coins = 100,
	},
	{
		id = "Gate",
		wave = 2,
		phase = "Build",
		kind = "Info",
		icon = "Shield",
		title = "Checkpoint gates",
		text = "Enemies stop to break the gnome gates on the path. Every gate still standing when a round ends pays coins.",
		marker = "Checkpoint",
	},
	{
		id = "Ready2",
		hint = "Press F (or click Ready)",
		hintTouch = "Tap Ready",
		ready = true,
		wave = 2,
		phase = "Build",
		kind = "Task",
		icon = "Clock",
		title = "Ready up",
		text = "Press F (or click Ready) when you're done building.",
		touch = "Tap Ready when you're done building.",
	},
	-- Round 3: a level up, its pick, the loadout, a knock into the pit.
	{
		id = "LevelUp",
		wave = 3,
		phase = "Build",
		kind = "Info",
		icon = "Level",
		title = "Level up!",
		text = "Every game you finish raises your level. Up to level 10, each level gives you a new trap or weapon, and levels 2 to 6 open a loadout slot.",
		pick = true,
	},
	{
		id = "Pick",
		hint = "Pick one of the two traps",
		wave = 3,
		phase = "Build",
		kind = "Task",
		icon = "Gift",
		title = "Pick a trap",
		text = "Pick one of the two traps. It's yours to keep. The other can be unlocked later with Cogs.",
		pick = true,
	},
	{
		id = "Loadout",
		wave = 3,
		phase = "Build",
		kind = "Info",
		icon = "Loadout",
		title = "Your loadout",
		text = "Slot 2 just opened. A trap you pick goes into an empty slot by itself, ready to place. Swap traps any time in the shop's Loadout tab.",
		pick = true,
	},
	{
		id = "PlaceNew",
		hint = "Place your new trap by the pit, aimed at it (R turns)",
		hintTouch = "Place your new trap by the pit, aimed at it",
		wave = 3,
		phase = "Build",
		kind = "Task",
		icon = "Pit",
		title = "Knock them into the pit",
		text = "Place your new trap by the pit, aimed at it (R turns it). Anything that falls in is gone.",
		touch = "Place your new trap by the pit, aimed at it (the turn button turns it). Anything that falls in is gone.",
		marker = "TumblePit",
		coins = 250,
		pick = true,
	},
	{
		id = "Ready3",
		hint = "Press F (or click Ready)",
		hintTouch = "Tap Ready",
		ready = true,
		wave = 3,
		phase = "Build",
		kind = "Task",
		icon = "Clock",
		title = "Ready up",
		text = "Press F (or click Ready) when you're done.",
		touch = "Tap Ready when you're done.",
	},
	{
		id = "PitKill",
		hint = "Knock a goblin into the pit",
		wave = 3,
		phase = "Combat",
		kind = "Task",
		icon = "Pit",
		title = "Into the pit!",
		text = "Knock a goblin into the pit, with your trap or your fists.",
		marker = "TumblePit",
		hold = true,
		pick = true,
	},
	-- Round 4: upgrades, the shop, then a rush that takes the Core.
	{
		id = "Upgrade",
		hint = "Point at your Arrow Tower and press T",
		hintTouch = "Tap your Arrow Tower, then Upgrade",
		wave = 4,
		phase = "Build",
		kind = "Task",
		icon = "Upgrade",
		title = "Upgrade",
		text = "Point at your Arrow Tower and press T (or click Upgrade on its card) to make it stronger.",
		touch = "Tap your Arrow Tower, then tap Upgrade on its card to make it stronger.",
		coins = 400,
	},
	{
		id = "Shop",
		hint = "At the shop stall: buy a one-time trap",
		wave = 4,
		phase = "Build",
		kind = "Task",
		icon = "Shop",
		title = "The shop",
		text = "The shop sells one-time traps: each one places once and needs no slot. What you buy waits in your Tray (over the loadout bar) until you place it. Open the shop at the stall and buy one.",
		marker = "ShopStall",
		coins = 400,
	},
	{
		id = "Ready4",
		hint = "Place what you bought, then press F",
		hintTouch = "Place what you bought, then tap Ready",
		ready = true,
		wave = 4,
		phase = "Build",
		kind = "Task",
		icon = "Clock",
		title = "A big rush is coming",
		text = "Place what you bought, then press F (or click Ready). Hold on!",
		touch = "Place what you bought, then tap Ready. Hold on!",
	},
	{
		id = "Oops",
		wave = 4,
		phase = "Build",
		kind = "Info",
		icon = "Core",
		title = "Oops! The Core was destroyed",
		text = "In a real match, that's a loss and the game ends. This time we'll go again, and the rush will be smaller.",
		marker = "Core",
		lost = true,
	},
	{
		id = "Retry",
		hint = "Build up, then press F",
		hintTouch = "Build up, then tap Ready",
		ready = true,
		wave = 4,
		phase = "Build",
		kind = "Task",
		icon = "Clock",
		title = "Try again",
		text = "Build up your defenses, then press F (or click Ready).",
		touch = "Build up your defenses, then tap Ready.",
		coins = 300,
		lost = true,
	},
	{
		-- Any other time the Core falls (wave 0: whichever wave it was): the round is retried from its Ready step.
		id = "Again",
		wave = 0,
		phase = "Build",
		kind = "Info",
		icon = "Core",
		title = "The Core broke!",
		text = "In a real match, that's a loss. Let's try this round again, a little easier: build more, upgrade, and fight alongside your towers.",
		marker = "Core",
		coins = 300,
		retry = true,
	},
	{
		id = "Held",
		wave = 5,
		phase = "Build",
		kind = "Info",
		icon = "Trophy",
		title = "You held them!",
		text = "Wow! Remember: if the Core ever breaks, you lose the match.",
		held = true,
	},
	-- Round 5: a heavy enemy, then the win.
	{
		id = "Ogre",
		wave = 5,
		phase = "Build",
		kind = "Info",
		icon = "Big",
		title = "Ogres",
		text = "An Ogre is coming. Big enemies barely move when knocked, so towers and upgrades matter. Last round!",
	},
	{
		id = "Ready5",
		hint = "Press F (or click Ready)",
		hintTouch = "Tap Ready",
		ready = true,
		wave = 5,
		phase = "Build",
		kind = "Task",
		icon = "Clock",
		title = "Last round",
		text = "Press F (or click Ready) when you're done.",
		touch = "Tap Ready when you're done.",
	},
} :: { Step })

local ORDER: { [string]: number } = {}
for index, step in TutorialRules.STEPS do
	assert(not ORDER[step.id], `TutorialRules: step id {step.id} twice`)
	ORDER[step.id] = index
end

function TutorialRules.get(id: unknown): Step?
	local index = if type(id) == "string" then ORDER[id] else nil
	return if index then TutorialRules.STEPS[index] else nil
end

-- Whether `step` comes for this player: `picked` (the tutorial gave a level pick) and `lost` (the rush took the
-- Core; nil while that's still to come, when the `held` steps still count: the Core's fall jumps to Oops).
function TutorialRules.applies(step: Step, picked: boolean, lost: boolean?): boolean
	if step.retry or (step.pick and not picked) then
		return false
	end
	if step.lost and lost ~= true then
		return false
	end
	if step.held and lost == true then
		return false
	end
	return true
end

-- The steps that come for this player, in order (TutorialRules.applies).
function TutorialRules.steps(picked: boolean, lost: boolean?): { Step }
	local list = {}
	for _, step in TutorialRules.STEPS do
		if TutorialRules.applies(step, picked, lost) then
			table.insert(list, step)
		end
	end
	return list
end

-- The first step after `id` (nil: from the start) that comes for this player, or nil when none is left.
function TutorialRules.after(id: string?, picked: boolean, lost: boolean?): Step?
	local from = if id then (ORDER[id] or #TutorialRules.STEPS) + 1 else 1
	for index = from, #TutorialRules.STEPS do
		local step = TutorialRules.STEPS[index]
		if TutorialRules.applies(step, picked, lost) then
			return step
		end
	end
	return nil
end

-- The last Ready step of wave `wave` that comes for this player (where a retried wave picks up), or nil.
function TutorialRules.readyOf(wave: number, picked: boolean, lost: boolean?): Step?
	local found = nil
	for _, step in TutorialRules.STEPS do
		if step.ready and step.wave == wave and TutorialRules.applies(step, picked, lost) then
			found = step
		end
	end
	return found
end

-- Whether `step` is the one being played right now: its wave (any, for wave 0) and phase are the match's.
function TutorialRules.isNow(step: Step, wave: number, phase: string): boolean
	return (step.wave == wave or step.wave == 0) and step.phase == phase
end

-- Whether `step`'s wave and phase have gone by (e.g. a combat Task when the wave ended some other way): it is passed.
function TutorialRules.isPast(step: Step, wave: number, phase: string): boolean
	if wave ~= step.wave and step.wave ~= 0 then
		return wave > step.wave
	end
	local rank = { Build = 1, Combat = 2, Perk = 3, BuyIn = 3, Ended = 4 }
	return (rank[phase] or 0) > (rank[step.phase] or 0)
end

return TutorialRules
