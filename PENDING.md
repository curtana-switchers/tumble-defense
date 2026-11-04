# Pending: needs the user

Queued while the user is away (2026-11-04). Answer inline or in chat; Claude removes items once settled.

## Decisions

### 0.4.12.0 Shop prices (built with these proposals; all are Config numbers, easy to change)
1. **One-time trap price** = (place cost + upgrade costs up to its tier) x **1.2**, rounded to 5. Examples: Spike Tiles base 85, Arrow Tower base 155 / tier I 260 / tier III 655, Ballista tier III 1130. Start coins are 700; a wave clear pays 150 + 25 per wave.
2. **Tier odds** by wave: waves 1-3 base 70% / I 30%; waves 4-6 base 40% / I 35% / II 25%; wave 7+ base 25% / I 30% / II 25% / III 20%.
3. **Selling** a shop trap refunds **50%** of its shop price (placed traps refund 75% of what was spent); upgrades bought on it later refund 75% as usual. Shop traps can be upgraded like any other.
4. **Core Patch**: restores **5** Core HP (of 20), **100** coins, **+75** each buy this run, once a build phase, greyed out at full HP. Shared Core, so any player can buy it.
5. **Rerolls** unchanged: 50, +25 each reroll that build phase. 3 offers.
6. **Repeats** (decided while building): a new account has 1 unlocked trap and at most 1 Preview a roll, so it would see only 2 offers. Offers now repeat unlocked forms (each at its own tier) to fill 3. Alternative: allow more Previews when short.

### 0.4.13.0 Cosmetics (built with these defaults; all Config, easy to change)
1. **Mastery skins**: every weapon and trap with a model gets **Silver** at 3 mastery stars and **Gold** at 5 (trims swapped to silver/gold, the rest tinted toward it). Owned only while you have the stars (not saved).
2. **Core skin**: the shared Core wears the **first player's** (join order) equipped Core skin. Alternative: the party leader's.
3. **Confetti** shows for everyone when your hit defeats an enemy (or knocks it into a pit); it adds to the normal pop, it doesn't replace it.
4. **Looks** of the six track items (Brass and Star Confetti, Copper Crossbow, Runic Hammer, Mossy Spring Pad, Gilded Core) are placeholders to review.
5. The lobby got a 7th tile, **Style** [J], so the tiles are 4 across now instead of 3.

### 0.4.14.0 Lobby hub (built with these defaults)
1. **Spoke order** (clockwise from the spawn's view): Tinker's Keep, New Map, Testing Range, Style, Versus, VIP Lounge, Training, New Map. The maps sit in front of the spawn.
2. **Sign icons**: Core (Tinker's Keep), Lock (new maps), Trap (Testing Range), Palette (Style), Damage (Versus), Hurt (Training); VIP has none yet (no crown icon).
3. **Look** is a basic pass (stone walls, plank floors, brass gear around the spawn); decoration comes in M5.

### 0.4.14.1 Training yard (built with these defaults)
1. **Dummies never fall** and always count as full HP (perks that need low HP don't trigger); statuses show and last their time but deal **no damage over time** there; knocks only wobble them.
2. **Weapon in hand only inside the Training spoke**, with the match's shoulder camera; Roblox's camera elsewhere in the lobby.
3. **Readout words**: "hits" and "DPS" are plain words (no icons for them yet); the damage total uses the Damage icon.

### 0.4.14.2 Training pad (built with these defaults)
1. **Your slots**: only the slots your account level opened (not all 6 like the Sandbox); swaps between your own forms are free and work anywhere ([C]).
2. **Dummies**: the map's own walking lane dummies (Goblins etc.); no picking kinds, armor or bosses (that's the Sandbox pass). Go to and Stats work.
3. **Coins**: the Sandbox's 100,000, hidden as in the range.
4. **Pad** sits just inside the Training archway (orange); the weapon yard starts right behind it, so the yard is a bit shorter.

### 0.4.15.0 Game passes (built with these defaults)
1. **Where to buy**: VIP by bumping the lounge gate; Presets from the loadout menu's Save/number buttons; Double XP from the Shop's Passes tab (0.4.17.0).
2. **VIP Confetti**: gold and glowing; owned while you have the pass.
3. **End screen** says "FORMS x2" with Double XP.

### 0.4.16.0 Tourist products II (your four answers built; these smaller choices are defaults, all Config)
1. **Regen Tonic** is offered once a run, the first time a hit leaves you at 35% HP or less (not while another offer shows; then the next low hit tries again). Pit falls don't trigger it.
2. **Repair All** needs **2+** of your own defenses to fix; it starts with the cheapest when coins run short at the moment of purchase, and also finishes repairs you already paid for.
3. **XP Boost bought on the end screen** also doubles the run that just ended (the XP bars top up). Party XP Boost gives every player in the server their own 30 min.
4. **Keep It** shows at most **2** buttons (the Preview forms you placed most). Its Cog path is the normal Unlocks menu.
5. **Lobby**: under the version, a line with the boost's minutes left / "next run x2", and the ad button (only when Roblox has an ad for you).

### 0.4.17.0 Cosmetics shop (your answers built; these smaller choices are defaults, all Config)
1. **Products to make** on the Creator dashboard: 15 developer products (Frost/Ember/Storm x Bundle, Confetti, Core, Weapons, Traps), ids into `themeIds` in Config.PRODUCTS. Suggested starting prices: Confetti 49, Core 79, Weapon Skins 99, Trap Skins 199, Bundle 299 (Managed Pricing adjusts them). A Bundle costs the same even if you own part of it (its detail shows "x of y owned").
2. **Looks** of the three themes, their particles (Snow, Embers, Sparks) and the Champion skins (gold glowing trims, sparkle) are placeholders to review. Particles are low-rate; a phone with many skinned traps is worth a look.
3. **Champion**: 1,000 lifetime kills with that form; Champion Confetti from Endless Tumbles (10,000 kills), Champion Core from Unbreakable Keep (50 wins).
4. **Style menu** shows Shop items only once owned ("more in the Shop"); Champion items show locked with "1k" or "Award".
5. **Shop** is its own [B] tile (8 tiles, 2 rows of 4) and a green-awning kiosk beside the Style one. Tap a picture to see everything in it.
6. **Passes tab** sells VIP, Double XP, Loadout Presets and the Testing Range from anywhere (the Testing Range was pad-only before).

### 0.4.17.2 More themes (built with these defaults)
1. **Products**: 30 more developer products to make (Thorn/Tide/Tar/Rust/Shock/Scald x Bundle, Confetti, Core, Weapons, Traps), same suggested prices as 0.4.17.0.
2. **Looks** (placeholders): Thorn green bark and leaves, Tide blue glass and bubbles, Tar black asphalt with amber and drips, Rust corroded metal and flakes, Shock cyan neon and quick static (Storm stays purple/yellow), Scald copper and steam.
3. **Names**: a skin on a form already named after the theme reads "Rust Gargoyle (Rust)" (fixes "Frost Frost Gargoyle").

### 0.4.17.3 Emotes (your answers built; these smaller choices are defaults)
1. **Products to make**: 6 developer products (Dance, Bow, Flex, Tumble, Shrug, Laugh Emote), ids into `emoteIds` in Config.PRODUCTS. Suggested starting price: 49 each.
2. **Looks** of all 8 poses are placeholders to review (EmoteMoves numbers). Dance loops until you move; the rest play once (about 2 s).
3. **Key [H]** and a round Emote touch button above the Attack/Place button. Keyboard players only learn [H] from the Style and Shop text; say if it should show somewhere on screen.
4. **Stops** when you move, jump, attack, go down or get hit; your weapon is hidden while you emote.
5. **Roblox's own emotes menu** is turned off so catalog emotes don't fight ours.
6. **Wheel** shows all 8; ones you don't own are dimmed and locked, and tapping one in the lobby opens the Shop's Emotes tab.

### 0.4.18.0 Season pass (your four answers built; these smaller choices are defaults, all Config)
1. **Timing**: 8-week seasons from `Config.SEASON.start`, now a placeholder (Monday 2026-11-02) so test builds have Season 1 live. **Set the real release Monday before launch.** Weeks run Monday 00:00 UTC.
2. **Tiers**: 30, 1,500 season XP each (45,000 total). Season XP = every account XP point banked (runs, daily goals, streak) at its full value, plus weekly goals. Past tier 30 every 1,500 XP pays 50 Cogs (free).
3. **Season 1 "Hush"** (after Hushed; dusk purple with pale glowing trims, Wisps particles). Free: 50 Cogs a tier, Hush Confetti at 10, title "Quiet Keeper" at 20, 300 Cogs at 30. Paid: 25 Cogs a tier, Hush Core at 1, the new **Salute** emote at 15, title "Hushbringer" and 250 Cogs at 30, the 25 Hush weapon and trap skins spread over tiers 2-29.
4. **Weekly goals**: 5 a week from a pool of 10 (kills, waves, wins, elites, bosses, a flawless win, plus knock/juggle/reaction goals dealt only if your forms can do them), 600-800 season XP each, about 2 tiers a week in all.
5. **Paying**: rewards pay automatically as tiers are reached (no claim button); buying the pass mid-season pays every paid tier reached at once. Pass key `Season1` (id 0): make a new pass each season and take the old one off sale when it ends.
6. **Lobby**: a 9th tile "Season" ([M]); the tile grid is now 5 across. No Season kiosk in the hub yet, and no tier-up toast or end-screen line yet (say if you want them).

### 0.4.18.1 Progress and lobby sounds (defaults)
1. **Import needed** (Studio only): bulk-import `assets/sounds/0.4.18.1/` (9 files) and `assets/sounds/0.4.0.7/` (2, still waiting) in Asset Manager, drag them into Workspace and tell me, and I'll read the ids into `Config.SOUNDS` (STUDIO_STATE.md has the steps). Until then they play stand-ins from older sounds.
2. **What plays**: a brass fanfare on an account level-up, a bell run when any form levels up (once per end screen), a lock click and chord on unlocking a form, a short fanfare on each achievement toast, a two-note ding on daily goal, streak and helper toasts, a soft swish opening and closing lobby menus, a bloop when you join a party or someone joins yours, a tick on tutorial hint buttons.
3. **Not added**: no lobby music/ambience and no season tier-up sound (there's no tier-up moment yet). Say if you want either.

## Playtests
- 🎮 0.4.18.1 (after the import): listen to each new sound: open/close lobby menus, join a party, unlock a form, earn a daily goal, finish a run that levels up.
- 🎮 0.4.18.0: the Season menu on a phone (both tabs, buying the pass), the Hush skins/Core/confetti, the Salute emote, weekly goals filling over a few runs.
- 🎮 0.4.17.3: the emote wheel on a phone and on PC, each of the 8 emotes in the lobby and with a weapon in a match, buying one in the Shop's Emotes tab.
- 🎮 0.4.17.2: scroll the Shop's 9 themes on a phone; the six new looks on traps, in hand, as confetti and on the Core.
- 🎮 0.4.17.0: the Shop on a phone (cards, detail view, Passes tab), the themes on placed traps and in hand, confetti and the Core in a run.
- 🎮 0.4.16.0: end screen on a phone (Keep It and XP Boost rows), the Regen Tonic and Repair All cards in a real run, the lobby boost line.
- 🎮 0.4.15.0: buy each pass in Studio-published test (VIP gate, presets row on a phone, chat tag, VIP line), then a run for the +100 coins and x2 XP.
- 🎮 0.4.14.2: the Training pad on a published build: start a party, land in Training, place and swap your own traps, Go to, walk out by Surrender.
- 🎮 0.4.14.1: the training yard on PC and phone: walk in, swing and shoot every weapon you own at the dummies, the TRAINING panel and Reset, walk out.
- 🎮 0.4.14.0: walk the lobby hub (spokes, signs, kiosks, pads) on PC and phone.
- 🎮 0.4.13.0: the Style menu on a phone, confetti on kills, skins in hand and on placed traps, the gold Core.
