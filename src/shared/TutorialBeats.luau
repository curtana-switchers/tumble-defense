--!strict
-- The tutorial match's beat script (TutorialRules has the step shape; TutorialService runs it). The Hook, Basics,
-- Shop, Funnel, KillBox, Counters and Boss are the storyboard's (docs/tutorial-storyboard.md; TutorialHook,
-- Config.TUTORIAL_MATCH.hook, .basics, .shop, .funnel, .killBox, .counters and .boss). Pure data.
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
local STUCK_HELD = Config.TUTORIAL_MATCH.stuck.heldEvery

-- A fight step's safety net while the player is held on a spot: enemies standing still out of their reach go
-- (Config.TUTORIAL_MATCH.stuck.held), or out of reach of map spot `spot`, where Brawl's wait.
local function unstickHeld(spot: string?): TutorialRules.Call
	return { kind = "Unstick", spot = spot, studs = Config.TUTORIAL_MATCH.stuck.held }
end
local HOOK = Config.TUTORIAL_MATCH.hook
local FUNNEL = Config.TUTORIAL_MATCH.funnel
local KILL_BOX = Config.TUTORIAL_MATCH.killBox
local COUNTERS = Config.TUTORIAL_MATCH.counters
local BOSS = Config.TUTORIAL_MATCH.boss
-- The counters' icon cards: an Ogre barely moves for a knock; a hit grounds a flyer; hits go into armor first; rust
-- breaks armor.
local OGRE_CARD = TutorialRules.encodeCard({ "Big", "+", "Knockback", "=", "✗" })
local GLIDER_CARD = TutorialRules.encodeCard({ "Flying", "+", "Damage", "=", "Slam" })
local ARMOR_CARD = TutorialRules.encodeCard({ "Damage", "→", "Armor" })
local RUST_CARD = TutorialRules.encodeCard({ "Rusted", "+", "Armor", "=", "Broken" })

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
				setup = { { kind = "Brawl", spot = "Brawl" } },
				-- The punches must land: the wave waits (and more goblins come) until they have.
				lessons = { { kind = "Hits", count = Config.TUTORIAL_MATCH.basics.hits } },
				check = { kind = "Cleared", wave = 1 },
				fallback = unstickHeld("Brawl"),
				after = STUCK_HELD,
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
					{ kind = "Brawl", count = FUNNEL.most, spot = FUNNEL.ring },
					{ kind = "Bend" },
					{ kind = "PitWatch" },
				} :: { TutorialRules.Call },
				-- A goblin knocked over the edge by the player's own Flail.
				lessons = { { kind = "Pitted" } },
				check = { kind = "Cleared", wave = 2 },
				fallback = unstickHeld(FUNNEL.ring),
				after = STUCK_HELD,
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
			{
				-- Back to the ring, past the pad, while wave 3 is set to walk over the pad (user 2026-11-14: the pad
				-- could go unused) and the camera to cut to it as the first enemy gets there.
				id = "Ready3",
				live = { "Ready" },
				hold = FUNNEL.ring,
				setup = { { kind = "OverPad" }, { kind = "PadShot" } } :: { TutorialRules.Call },
				check = { kind = "Ready" },
				cue = { glyph = "Ready", spot = FUNNEL.ring },
			},
			{
				id = "Wave3",
				live = { "Attack" },
				hold = FUNNEL.ring,
				-- The pad's fling, seen: more goblins come over it until it has thrown one off.
				lessons = { { kind = "Pitted", form = "SpringPad" } },
				check = { kind = "Cleared", wave = 3 },
				fallback = unstickHeld(),
				after = STUCK_HELD,
				cleanup = { { kind = "PitStop" }, { kind = "Wide" }, { kind = "ShotStop" } } :: { TutorialRules.Call },
				cue = { glyph = "Attack", spot = FUNNEL.ring },
			},
		},
	},
	{
		-- The Storm Cloud goes on its ceiling tile in the Hall and the Lightning Spire on its wall tile under it (each
		-- handed out as its step comes up, opening its slot); the player stays at the Hall's exit through wave 4,
		-- whose first reaction gets slow motion and its card; the first perk pick's middle card is the Spire's thread,
		-- pointed at (any pick passes; no Dares in the tutorial), then an upgrade.
		id = "KillBox",
		steps = {
			{
				id = "PlaceCloud",
				live = { "Place" },
				form = "RainCloud",
				tile = KILL_BOX.cloud,
				setup = { { kind = "Give", form = "RainCloud" } },
				coins = Config.DEFENSES.RainCloud.cost,
				check = { kind = "Placed", form = "RainCloud" },
				cue = { glyph = "Place", icon = "Wet" },
			},
			{
				id = "PlaceSpire",
				live = { "Place" },
				form = "LightningSpire",
				tile = KILL_BOX.spire,
				setup = { { kind = "Give", form = "LightningSpire" } },
				coins = Config.DEFENSES.LightningSpire.cost,
				check = { kind = "Placed", form = "LightningSpire" },
				cue = { glyph = "Place", icon = "Shocked" },
			},
			{
				-- The mount lesson (user 2026-11-15): G steps the Barricade's tile on to the Stone Wall, then the Canopy,
				-- which goes on its tile over the lane outside the Hall's exit (open sky: a ceiling where the map has
				-- none). The ToBox walk passes under it.
				id = "PlaceCanopy",
				live = { "Place" },
				form = "Canopy",
				tile = KILL_BOX.canopy,
				coins = Config.DEFENSES.Canopy.cost,
				check = { kind = "Placed", form = "Canopy" },
				cue = { glyph = "Barricade", icon = "Swap" },
			},
			{
				id = "ToBox",
				live = {},
				check = { kind = "Near", spot = KILL_BOX.stand, studs = KILL_BOX.near },
				cue = { glyph = "Move", spot = KILL_BOX.stand },
			},
			ready("Ready4", nil, KILL_BOX.stand),
			{
				id = "Wave4",
				live = { "Attack" },
				hold = KILL_BOX.stand,
				-- The thread is featured before the wave ends, as the hand is dealt then.
				setup = { { kind = "ComboWatch" }, { kind = "Feature" } } :: { TutorialRules.Call },
				-- The kill box's reaction, seen: more goblins come through it until one has gone off.
				lessons = { { kind = "Reacted" } },
				check = { kind = "Cleared", wave = 4 },
				fallback = unstickHeld(),
				after = STUCK_HELD,
				cleanup = { { kind = "ComboStop" } },
				cue = { glyph = "Attack", spot = KILL_BOX.stand },
			},
			{
				id = "Perk4",
				live = { "Perk" },
				check = { kind = "Building", wave = 5 },
				cleanup = { { kind = "Unfeature" } },
				-- Touch marks a card first, then Confirm.
				cue = { glyph = "Perk", path = { `PerkMenu/Card{KILL_BOX.card}`, "PerkMenu/Confirm" } },
			},
			{
				id = "Upgrade",
				live = { "Upgrade" },
				coins = 400,
				check = { kind = "Upgraded" },
				cue = { glyph = "Upgrade", icon = "Upgrade", own = true },
			},
		},
	},
	{
		-- Counters (storyboard beat 5): wave 5's Ogre walks over the Spring Pad, barely moved (a shot of it, slow
		-- motion, its card), on through the Hall to hurt the Core. The coins lesson (user 2026-11-14): the Stone
		-- Crusher handed out with too few coins, tried and refused ("sell a trap"), the Arrow Tower sold, the Crusher
		-- placed. A Core Patch at the stall. Wave 6 in the Core yard: the Crusher flattens an Ogre (slow motion), the
		-- player grounds a Glider and hits armored orcs (a card each). Then the Rust Gargoyle on the Hall's exit wall.
		id = "Counters",
		steps = {
			{
				id = "Ready5",
				live = { "Ready" },
				hold = COUNTERS.stand,
				setup = {
					{ kind = "OverPad" },
					{ kind = "PadShot", enemy = "Ogre" },
					{ kind = "Watch", on = "Knock", form = "SpringPad", enemy = "Ogre", card = OGRE_CARD },
				} :: { TutorialRules.Call },
				check = { kind = "Ready" },
				cue = { glyph = "Ready", spot = COUNTERS.stand },
			},
			{
				id = "Wave5",
				live = { "Attack" },
				hold = COUNTERS.stand,
				-- The Ogre over the pad, seen: another comes over it until one has been.
				lessons = {
					{ kind = "Knocked", form = "SpringPad", enemy = "Ogre", spot = FUNNEL.spring },
				} :: { TutorialRules.Call },
				check = { kind = "Cleared", wave = 5 },
				fallback = unstickHeld(COUNTERS.stand),
				after = STUCK_HELD,
				cleanup = { { kind = "Wide" }, { kind = "ShotStop" }, { kind = "Unwatch" } } :: { TutorialRules.Call },
				cue = { glyph = "Attack", spot = COUNTERS.stand },
			},
			{
				-- Too few coins on purpose: the try is refused with "sell a trap to afford it".
				id = "Short",
				live = { "Place" },
				form = "StoneCrusher",
				tile = COUNTERS.crusher,
				short = true,
				setup = {
					{ kind = "Give", form = "StoneCrusher" },
					{ kind = "Purse", coins = COUNTERS.purse },
				} :: { TutorialRules.Call },
				check = { kind = "Tried" },
				cue = { glyph = "Place", icon = "Coin" },
			},
			{
				id = "Sell",
				live = { "Sell" },
				check = { kind = "Sold", form = COUNTERS.sell },
				cue = { glyph = "Sell", icon = "Sell", own = true, ownForm = COUNTERS.sell },
			},
			{
				id = "PlaceCrusher",
				live = { "Place" },
				form = "StoneCrusher",
				tile = COUNTERS.crusher,
				coins = Config.DEFENSES.StoneCrusher.cost,
				check = { kind = "Placed", form = "StoneCrusher" },
				cue = { glyph = "Place", icon = "Slam" },
			},
			{
				-- The Core is hurt, so the stall's first offer is a Core Patch (TutorialService.offers); passes at once
				-- when the Core is whole. The menu's Offer1, not the shop preview panel's (shown, never pressed).
				id = "Patch",
				live = { "Shop" },
				coins = Config.CORE_PATCH.cost,
				check = { kind = "Patched" },
				cue = { arrow = "ShopStall", glyph = "Shop", icon = "Core", path = { "ShopMenu/Offer1" } },
			},
			{
				id = "Ready6",
				live = { "Ready" },
				hold = COUNTERS.yard,
				setup = {
					{ kind = "Watch", on = "Strike", form = "StoneCrusher", enemy = "Ogre" },
					{ kind = "Watch", on = "Strike", form = "Weapon", air = true, card = GLIDER_CARD },
					{ kind = "Watch", on = "Strike", form = "Weapon", armored = true, card = ARMOR_CARD },
				} :: { TutorialRules.Call },
				check = { kind = "Ready" },
				cue = { glyph = "Ready", spot = COUNTERS.yard },
			},
			{
				id = "Wave6",
				live = { "Attack" },
				hold = COUNTERS.yard,
				setup = { { kind = "Brawl", spot = COUNTERS.yard } },
				-- A Glider grounded and armor hit by the player: more come until both have been.
				lessons = {
					{ kind = "Grounded", enemy = "GliderGoblin" },
					-- Past the Crusher (whose Heavy slams break armor), just up the lane from the player.
					{ kind = "Sparked", enemy = "Orc", armor = COUNTERS.armor, studs = COUNTERS.armorBack },
				} :: { TutorialRules.Call },
				check = { kind = "Cleared", wave = 6 },
				fallback = unstickHeld(COUNTERS.yard),
				after = STUCK_HELD,
				cleanup = { { kind = "Calm" }, { kind = "Unwatch" } } :: { TutorialRules.Call },
				cue = { glyph = "Attack", spot = COUNTERS.yard },
			},
			{
				id = "PlaceGargoyle",
				live = { "Place" },
				form = "RustGargoyle",
				tile = COUNTERS.gargoyle,
				setup = { { kind = "Give", form = "RustGargoyle" } },
				coins = Config.DEFENSES.RustGargoyle.cost,
				check = { kind = "Placed", form = "RustGargoyle" },
				cue = { glyph = "Place", icon = "Rusted" },
			},
		},
	},
	{
		-- Boss and win (storyboard beat 6): the boss wave, announced in the build phase. Armored orcs come first (the
		-- first rusted armor gets slow motion and its card), then the Siege Troll, the long way through the kill box:
		-- the Barricade line holds. In the Hall it rolls a log at the player (slow motion as its red lane shows, the
		-- Move glyph): step off the lane; another comes after one that hit, until one misses. It falls, the match is
		-- won, and TutorialWin plays the celebration before the end screen.
		id = "Boss",
		steps = {
			{
				id = "Ready7",
				live = { "Ready" },
				hold = BOSS.stand,
				setup = {
					{ kind = "BossWalks" },
					{ kind = "LogLesson" },
					{ kind = "Watch", on = "Strike", form = "RustGargoyle", armored = true, card = RUST_CARD },
				} :: { TutorialRules.Call },
				check = { kind = "Ready" },
				cue = { glyph = "Ready", spot = BOSS.stand },
			},
			{
				-- Free to move (no hold): the dodge needs it.
				id = "Wave7",
				live = { "Attack" },
				check = { kind = "LogUp" },
				fallback = { kind = "Unstick" },
				after = STUCK,
				cue = { glyph = "Attack", spot = BOSS.stand },
			},
			{
				id = "Dodge",
				live = { "Attack" },
				check = { kind = "Dodged" },
				cue = { glyph = "Move" },
			},
			{
				id = "Win",
				live = { "Attack" },
				check = { kind = "Cleared", wave = BOSS.wave },
				fallback = { kind = "Unstick" },
				after = STUCK,
				cleanup = { { kind = "LogStop" }, { kind = "Unwatch" } } :: { TutorialRules.Call },
				cue = { glyph = "Attack" },
			},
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
