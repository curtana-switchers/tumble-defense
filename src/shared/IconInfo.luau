--!strict
-- What every icon (Icons.Kind) means: its name and a short line. One source for the Codex (CodexMenu), the icon
-- tooltips (IconTips) and words for perk rows and forms (PerkRules.sentence, FormWords). Pure data.
export type Info = { name: string, text: string }

local INFO: { [string]: Info } = {
	-- Money.
	Coin = { name = "Coins", text = "Spent this match on traps, upgrades and the shop" },
	Cog = { name = "Cogs", text = "Kept between matches; unlock forms in the lobby" },
	-- Trap families.
	Kinetic = { name = "Kinetic", text = "Moves enemies: launches, swings and knocks" },
	Elemental = { name = "Elemental", text = "Fire, frost and storms that burn, chill or soak" },
	Rune = { name = "Rune", text = "Glyphs on the floor that trigger under enemies" },
	Sentry = { name = "Sentry", text = "Towers that shoot enemies in range" },
	Ricochet = { name = "Ricochet", text = "Towers whose shots fly through enemies and bounce off walls" },
	Barricade = { name = "Barricade", text = "Blocks the way; enemies walk around it" },
	Mechanical = { name = "Mechanical", text = "Contraptions: wheels, crushers and machines" },
	Support = { name = "Support", text = "Auras that heal you or boost the defenses and coins near them" },
	Summoning = { name = "Summoning", text = "Gnomes that fight for you and decoys that draw enemies off" },
	-- Not a family: a tag on forms of several families (DefenseStats.setup).
	Setup = { name = "Setup", text = "Little damage; slows, holds, pulls or weakens enemies for your damage traps" },
	-- Stats.
	Damage = { name = "Damage", text = "Damage per hit, or damage dealt" },
	Clock = { name = "Time", text = "Cooldown between hits (less is faster), time left, or how long" },
	Range = { name = "Range", text = "How far it reaches or shoots" },
	Knockback = { name = "Knockback", text = "How far a hit shoves enemies; knocks dealt" },
	Launch = { name = "Launch", text = "How high a hit throws enemies" },
	Heart = { name = "Health", text = "How much you or a defense can take" },
	Swing = { name = "Swing width", text = "How wide a swing reaches" },
	Pierce = { name = "Pierce", text = "Enemies one shot goes through" },
	Bounces = { name = "Bounces", text = "Times a throw or shot bounces on" },
	Area = { name = "Area", text = "Blast or puddle size" },
	Chain = { name = "Chain", text = "How far lightning or a hit jumps on" },
	Stacks = { name = "Stacks", text = "Status stacks each hit adds" },
	Volley = { name = "Volley", text = "Arrows per volley" },
	-- Perk row conditions.
	Crit = { name = "Crit", text = "A critical hit: extra damage, or the chance of one" },
	Trap = { name = "Trap", text = "One of your traps" },
	Speed = { name = "Speed", text = "How fast you or enemies move" },
	Shield = { name = "Toughness", text = "Less damage taken" },
	AimFirst = { name = "Aim first", text = "Towers shoot these first" },
	Stop = { name = "Stop", text = "Stops attacks, spells and bow shots" },
	-- Shop.
	Place = { name = "Place", text = "What a trap costs each time you place it; traps placed" },
	Swap = { name = "Swap", text = "Change a loadout slot in the build phase" },
	Preview = { name = "Rental", text = "A trap you don't own, rented for this run" },
	Dice = { name = "Reroll", text = "New offers in the shop" },
	Draught = { name = "Healing Draught", text = "A potion for your tray: restores HP" },
	Swiftness = { name = "Swiftness", text = "A potion for your tray: run faster for one wave" },
	Strength = { name = "Strength", text = "A potion for your tray: your weapon hits harder for one wave" },
	IronSkin = { name = "Iron Skin", text = "A potion for your tray: take less damage for one wave" },
	RepairKit = { name = "Repair Kit", text = "A kit for your tray: repairs all your defenses at once, free" },
	BarricadeBundle = { name = "Barricade Bundle", text = "A kit for your tray: your next Barricades are free" },
	GreaterDraught = { name = "Greater Healing Draught", text = "A potion for your tray: restores all your HP" },
	EnduringSwiftness = { name = "Enduring Swiftness", text = "A potion for your tray: run faster for the whole run" },
	EnduringStrength = {
		name = "Enduring Strength",
		text = "A potion for your tray: your weapon hits harder for the whole run",
	},
	EnduringIronSkin = {
		name = "Enduring Iron Skin",
		text = "A potion for your tray: take less damage for the whole run",
	},
	TeamRepairKit = { name = "Team Repair Kit", text = "A kit for your tray: repairs every defense of the team, free" },
	BarricadeCrate = { name = "Barricade Crate", text = "A kit for your tray: your next 12 Barricades are free" },
	AutoRepair = {
		name = "Auto Repair",
		text = "A kit for your tray: your defenses repair as each build phase starts, this run",
	},
	SupplyCrate = { name = "Supply Crate", text = "Potions and kits for your stock, kept between runs" },
	Satchel = { name = "Tray", text = "Your potions and kits for this run: open it to use one" },
	Casual = { name = "Casual", text = "Robux helpers allowed; Casual boards" },
	Competitive = { name = "Competitive", text = "No Robux helpers in the run; Competitive boards" },
	-- Match.
	Core = { name = "Core", text = "Defend it: the run is lost when it breaks" },
	Wave = { name = "Wave", text = "The wave you're on" },
	Trophy = { name = "Score", text = "The team's score" },
	Upgrade = { name = "Upgrade", text = "Raise a defense to its next tier" },
	Repair = { name = "Repair", text = "Fix a damaged or broken defense" },
	Sell = { name = "Sell", text = "Sell a defense for some coins back; traps sold" },
	Tier = { name = "Tier", text = "A defense's upgrade tier" },
	Broken = { name = "Broken", text = "Out of health: does nothing until repaired" },
	Dazed = { name = "Dazed", text = "Knocked out by an enemy for a few seconds" },
	Player = { name = "Player", text = "A player" },
	-- Progress.
	Xp = { name = "XP", text = "Experience: fills your level" },
	Level = { name = "Level", text = "Your account or a form's level" },
	Star = { name = "Mastery star", text = "Earned at a form's top levels" },
	-- Match stats.
	Slam = { name = "Slams", text = "Enemies thrown into the ground" },
	Juggle = { name = "Juggles", text = "Enemies hit again while in the air" },
	Pit = { name = "Pit kills", text = "Enemies knocked into a pit" },
	Combo = { name = "Combos", text = "Two statuses set each other off" },
	Status = { name = "Statuses", text = "Statuses put on enemies" },
	Control = { name = "Crowd control", text = "Enemies held, slowed or stopped" },
	Assist = { name = "Assists", text = "Enemies you hurt that someone else then killed" },
	Down = { name = "Downs", text = "Times you were knocked down" },
	Hurt = { name = "Damage taken", text = "Damage you took" },
	-- Perks.
	Synergy = { name = "Synergy", text = "Stronger against a status; pairs with the traps and weapons shown" },
	Boon = { name = "Boon", text = "For you this run: speed, toughness, damage, healing or coins" },
	Common = { name = "Common", text = "A thread: a plain upgrade for a trap, your weapon or you, no downside" },
	Rare = { name = "Rare", text = "A thread that changes how one trap or weapon plays, no downside" },
	Dare = {
		name = "Dare",
		text = "Harder waves for the whole team, for a reward. On the back of every card; stacks up to 3 times",
	},
	-- Menus.
	Gift = { name = "Reward track", text = "What each account level pays" },
	Chest = { name = "Rewards", text = "What your runs and levels earned, waiting to be claimed" },
	DailyBox = { name = "Daily box", text = "A free box every day at the lobby's chest" },
	Music = { name = "Music", text = "The VIP lounge's DJ booth: VIPs pick the lobby's music for everyone" },
	Piece = { name = "Cosmetic piece", text = "Pieces from daily boxes build box-only cosmetics" },
	Lock = { name = "Unlocks", text = "Unlock weapons and traps for good" },
	Medal = { name = "Awards", text = "Achievements and titles" },
	None = { name = "No enemies", text = "Nothing walks the lane; your traps stay" },
	Palette = { name = "Cosmetics", text = "Confetti, Core skins and skins for your weapons and traps" },
	Shop = { name = "Shop", text = "Theme cosmetics, game passes and supplies, for Robux" },
	Emote = { name = "Emotes", text = "Your emote wheel: wave, cheer, dance and more" },
	Calendar = { name = "Daily", text = "Today's goals and your login streak" },
	Pass = { name = "Pass", text = "The Tumble Pass: tiers of rewards, free and paid, filled by every run" },
	Map = { name = "Maps", text = "The Survival maps: the first is free, buy the others with Cogs at their pads" },
	EmblemBronze = {
		name = "Bronze emblem",
		text = "Stages 1-3 cleared: a shield, then a sword, then two crossed swords",
	},
	EmblemSilver = { name = "Silver emblem", text = "Stages 4-6 cleared: shield, sword, crossed swords" },
	EmblemGold = { name = "Gold emblem", text = "Stages 7-9 cleared: shield, sword, crossed swords" },
	EmblemLaurel = { name = "Laurel emblem", text = "Stage 10 cleared: a laurel wreath and a gem" },
	EmblemCrown = { name = "Emblem crown", text = "Your hardest solo clear, in that stage's metal" },
	Odds = { name = "Odds", text = "Every daily box reward and its chance for you" },
	Chart = { name = "Stats", text = "Your runs and your last match" },
	Loadout = { name = "Loadout", text = "Your weapon and starter traps" },
	Weapon = { name = "Weapon", text = "The weapon you fight with" },
	Menu = { name = "Menu", text = "Perks, stats, the Codex and surrender" },
	Gear = { name = "Settings", text = "Sound, UI size and more" },
	Codex = { name = "Codex", text = "Every icon, status, enemy and form, explained" },
	-- Statuses.
	Frozen = { name = "Frozen", text = "Frozen solid: can't move or attack" },
	Electrocuted = { name = "Electrocuted", text = "Shock on a wet enemy: stunned; spreads to wet ones" },
	Shocked = { name = "Shocked", text = "Stunned for a moment" },
	Rooted = { name = "Rooted", text = "Held in place" },
	Staggered = { name = "Staggered", text = "Its attack is stopped; it keeps walking" },
	Burning = { name = "Burning", text = "Burns, harder with each Fire hit (up to 3); water puts it out" },
	Bruised = { name = "Bruised", text = "Hurts for a while" },
	Scalded = { name = "Scalded", text = "Steam's light burn; water won't put it out" },
	Chilled = { name = "Chilled", text = "Slowed; full stacks freeze it" },
	Slowed = { name = "Slowed", text = "Moves slower" },
	Tarred = { name = "Tarred", text = "Stuck in tar: moves much slower" },
	Rusted = { name = "Rusted", text = "Armor breaks faster; heavy and physical hits hurt more" },
	Exposed = { name = "Exposed", text = "Takes more damage" },
	Weakened = { name = "Weakened", text = "Deals less damage" },
	Hushed = { name = "Hushed", text = "Its aura is off" },
	Wet = { name = "Wet", text = "Puts out burning; shock or ice on it set off combos" },
	Slippery = { name = "Slippery", text = "On ice: knocks send it further" },
	-- Codex combos (CodexRules): surfaces, reactions and Heavy hits.
	Puddle = { name = "Puddle", text = "Water on the floor: soaks enemies (Wet)" },
	Lava = { name = "Lava", text = "Burns enemies standing in it" },
	Goo = { name = "Goo", text = "Tar on the floor: enemies in it are Tarred" },
	IcePatch = { name = "Ice Patch", text = "Chills enemies and makes them Slippery" },
	ChargedPuddle = { name = "Charged Puddle", text = "A shocked puddle: stuns enemies in it" },
	Steam = { name = "Steam", text = "Scalds and soaks enemies in it" },
	FlashFreeze = { name = "Flash Freeze", text = "Ice on a wet enemy: frozen solid" },
	Shatter = { name = "Shatter", text = "A heavy hit on a frozen enemy: big damage, armor off" },
	ThawBurst = { name = "Thaw Burst", text = "Fire on a frozen enemy: big damage, leaves it Wet" },
	FrostCrack = { name = "Frost Crack", text = "Shock on a frozen enemy: big damage" },
	SteamBurst = { name = "Steam Burst", text = "Fire on a wet enemy: steam that Scalds" },
	TarBlaze = { name = "Tar Blaze", text = "Fire on a tarred enemy: full Burning" },
	Heavy = { name = "Heavy hit", text = "Maul, Arbalest and other heavy hits; they shatter ice and armor" },
	-- Enemies.
	Elite = { name = "Elite", text = "Bigger and tougher, with a trait" },
	Boss = { name = "Boss", text = "The wave's boss" },
	Armor = { name = "Armor", text = "Wears armor that takes hits first" },
	Aura = { name = "Aura", text = "Helps the enemies near it" },
	Bounty = { name = "Bounty", text = "Pays bonus coins when killed" },
	Marked = { name = "Marked", text = "Towers shoot it first" },
	Skull = { name = "Enemies", text = "Any enemy, or a kill" },
	Caster = { name = "Caster", text = "Casts spells" },
	Ranged = { name = "Ranged", text = "Shoots from afar" },
	Flying = { name = "Flying", text = "Flies over Barricades and floor traps until a hit grounds it" },
	Big = { name = "Big", text = "Large enemies" },
	Airborne = { name = "Airborne", text = "Flung up or sliding from a knock" },
	LowHp = { name = "Low HP", text = "Low on health" },
}

-- Names an icon goes by in a sentence where its own name reads wrong there.
local WORD_NAME: { [string]: string } = { Clock = "Cooldown" }

local IconInfo = {}

-- Icon `kind`'s meaning, or nil when it has none.
function IconInfo.get(kind: string): Info?
	return INFO[kind]
end

-- Icon `kind`'s name (the kind itself when it has none).
function IconInfo.name(kind: string): string
	local info = INFO[kind]
	return if info then info.name else kind
end

-- Icon `kind`'s name in a sentence ("Cooldown 2s", not "Time 2s").
function IconInfo.word(kind: string): string
	return WORD_NAME[kind] or IconInfo.name(kind)
end

return IconInfo
