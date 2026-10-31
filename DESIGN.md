# Design

An original trap-and-tower defense game. It takes inspiration from the action-trap genre (Orcs Must Die), co-op defense (Dungeon Defenders) and upgrade tiers (Bloons TD), but uses its own characters, maps and names. It is kid-friendly: no gore and no scary themes, and defeated enemies poof into confetti and coins.

## Pitch
Build silly traps and towers, grab a weapon, and knock waves of clumsy goblins, orcs and ogres away from your Core. The fun is in combos: a Sprinkler soaks enemies, a Zapper electrocutes the whole wet group, and a Spring Pad launches whoever survives into a pit.

## Core loop
1. **Build phase** (no timer until someone readies up; then a short countdown, skipped when everyone is ready): place defenses on the grid, upgrade and sell them, shop for new traps and weapons, and change your loadout (see Loadout and shop).
2. **Combat phase**: enemies spawn and walk a fixed path to the Core. Defenses and players fight them. Kills pay currency. Players can still upgrade and sell defenses (2026-10-31 playtest), but not place new ones.
3. The phase ends when the wave is cleared. Repeat with harder waves.
4. When the match ends, every defense and weapon you used banks its XP for permanent leveling.

## Players
- Two places in one game. The **lobby place** has mode pads; a full queue teleports its party to a reserved server of the **match place**, which runs exactly one match and sends everyone back to the lobby when it ends. Up to 12 players per match.
- Started directly (Studio Play, no teleport data), the match place runs a test match with whoever is in the server.
- **Survival**: solo or co-op, 1–6 players, all on one team.
- **Challenge**: two teams in mirrored arenas side by side, with phases synced across both teams. Teams of 1v1 up to 6v6.
  - The queue only starts a balanced match. If the teams would be uneven, the players vote on whether to accept them. The smaller team then gets a handicap bonus (extra starting currency and Core HP, set in Config).
  - In the build phase a team can spend currency to **send** extra enemies into the other team's next wave.
- Each player equips one weapon (see Weapons). Players have HP, enemies attack nearby players, and a downed player respawns after a short delay.
- Target devices: PC first. Mobile and gamepad controls arrive later.

## Win / lose
- **Lose**: the Core's HP reaches 0, or a **surrender** vote passes (any player starts it, more than half must agree, 30 s to vote).
- **Buy-in** (once per match, Survival): when the Core falls, the end screen offers a Robux second chance instead of its countdown. One purchase saves the whole team: the Core goes back to its HP from the start of that wave, the enemies are cleared, and the wave restarts after a fresh build phase (defenses, upgrades and gold stay as they are). If every player declines, a 3 s countdown ends the match. Once someone declines while others are still deciding, a 15 s timer starts. Opening Roblox's purchase prompt (which is the confirmation step) adds 5 s to that timer, once. The offer closes after 60 s at most, so nobody waits on an idle player. A surrender vote skips the offer.
- **Survival win**: clear all N waves (N is set per map in Config).
- **Challenge**: waves never end and keep getting harder. The last team standing wins: the other team's Core falls first or that team surrenders.

## Progression
- **In a match** (resets every game):
  - **Currency**: each player has their own wallet, and every kill pays all teammates an equal share. Spend it to place defenses.
  - **Upgrades**: spend currency to raise a defense through 3 tiers. An upgrade lasts until that defense is sold. Selling refunds part of what you spent. In either phase, pointing at a defense shows a card with its tier and what the next tier changes; U upgrades, X sells. Each defense's tiers (cost and changed stats) are in `Config.DEFENSES[id].upgrades`.
- **Saved between games** (DataStore):
  - Each defense and weapon earns its own **XP** from use (the damage and kills it gets).
  - Spend an item's XP to **level up** its stats (damage, cooldown, range and so on), up to a cap.
  - **Permanent unlocks**: shop-only items can be unlocked for good, which adds them to your starter pool. A lobby shop sells these.

## Loadout and shop
Each run is a little roguelike: you start small and pick up more on the way.
- **Loadout:** one weapon and up to 6 traps. Keys 1-6 place them.
- **Free starter picks:** your weapon and 3 traps, chosen from the **starter pool**. You pick them at a loadout stall in the lobby (carried in teleport data) or in the match before wave 1 starts; until then changes are free.
- **Slots 4-6** fill during the run: from the shop, or from the boss drop (see Enemies).
- **After wave 1** you can still swap your weapon or a starter trap with B (the loadout menu), but it costs gold (`Config`).
- **Pools:** every trap and weapon is either a starter item or shop-only. Proposal, tune in playtest:
  - Starter traps: Spring Pad, Wall Puncher, Bonker, Sprinkler, Flame Vent, Dart Wall. Shop-only traps: Zapper Coil, Magma Dropper, Frost Blower, Goo Spitter, Oil Dripper, Petrify Lantern.
  - Starter weapons: Foam Blaster, Bonk Hammer, Splash Launcher. Shop-only weapons: Zap Gloves, Frost Spear, Ember Bow.
- **The shop** is a stall on the map, fronted by a metal shutter. The shutter lifts when a build phase starts and slams down (with a clang and a bounce) when combat starts. Walk up and press E to open it.
  - Each build phase, every player sees their own **3 random offers**: traps or weapons they don't have, from both pools, priced in gold.
  - One **gold reroll** per build phase, then further rerolls cost Robux.
  - **Drops** (from the boss) show in their own spot in the shop, apart from the 3 offers. They are free: take one like a purchase, or cash it in for gold. A drop waits there until you do.
  - A bought trap goes into an empty slot. With all 6 slots full it replaces one you choose. Defenses already placed from the replaced trap stay on the map (they can still be upgraded and sold). A bought weapon replaces your current one.
- Placing, upgrading and selling defenses work as before; the shop is only where you get items.
- **Menus:** the loadout menu and the shop look alike: the items to choose from over a "Your loadout" bar (weapon, then slots 1-6 numbered as their keys, starter and shop slots marked). Tap an item and it flies into its slot. A refused action shows a toast with the reason.

## Monetization (placeholders)
- Robux products live in `Config.PRODUCTS` (ids, prices and names are placeholders until the user sets them up) behind a `Marketplace` wrapper, like `Teleport`. Studio test purchases are free.
- Robux only buys known things, except the shop reroll.
- The Robux reroll is a **paid random item** under Roblox rules: the shop shows its odds before purchase, and it is hidden for players whose `PolicyService` info says paid random items are restricted.
- Current products: the defeat buy-in and the shop reroll. Ideas for later: restoring Core HP during a run, permanent unlocks in the lobby shop.

## Physics is faked
Nothing important uses replicated Roblox physics.
- Knockback, launches, tumbling and sliding are computed on the server as arcs and curves, and clients interpolate them smoothly.
- Debris such as broken armor and confetti is spawned only on each client, with nothing replicated.

This keeps multiplayer fast and the server authoritative.

## Defenses: traps and towers
- **Trap:** fires when an enemy enters its trigger zone, then waits out a cooldown.
- **Tower:** has a range, picks a target (first, strongest or closest) and attacks it.
- **Placement:** defenses snap to a grid on floors, walls and ceilings. Each defense fits one kind of surface.
- **No path changes:** nothing blocks or reroutes enemies. Physics hits knock enemies off their path, and they walk back onto it afterward.
- **Lanes:** each enemy walks its own lane, up to one tile (`Config.ENEMY_LANE_OFFSET`) to either side of the path, so crowds spread out. While placing, the cells enemies walk over are tinted, and a defense whose reach misses every lane previews yellow with a warning (still placeable). The map stays roomy; defenses near the path pay off.
- **Zones:** each defense has an effect zone, shown while placing and when pointing at a placed one. Floor traps cover the ground around them, ceiling traps the floor below, wall traps a column straight out of the wall; a tower's range is a circle around it. A wall trap mounted above the enemies previews yellow too.
- **Facing:** R turns a defense; its arrow matters for the Spring Pad, which launches along it (aim it at the pit).
- **No defense HP** (2026-10-31 playtest: players like to leave defenses running): defenses are never destroyed. Large enemies and enemies with the Jamming aura smash defenses within reach, which leaves them **Dazed**: switched off for a few seconds, with a visible effect, then working again.

| Defense | Surface | Kind | Element | Notes |
|---|---|---|---|---|
| Spring Pad | floor | trap | Heavy | **Physics:** launches enemies up and along its arrow |
| Flame Vent | floor | trap | Fire | Fire burst that applies Burning |
| Sprinkler | floor | tower | Water | Sprays its target and those beside it (Wet) and leaves Puddles |
| Goo Spitter | floor | tower | Goo | Lobs goo that leaves Goo patches |
| Wall Puncher | wall | trap | Heavy | **Physics:** a boxing glove that knocks enemies sideways |
| Dart Wall | wall | trap | Physical | Volley of foam darts for damage |
| Frost Blower | wall | trap | Ice | Cone of cold that builds Chill |
| Zapper Coil | wall | tower | Shock | Shocks the strongest enemy, chaining on to nearby Wet ones |
| Bonker | ceiling | trap | Heavy | **Physics:** a mallet slam that hits an area and knocks enemies down (Dazed: a short stun) |
| Magma Dropper | ceiling | trap | Fire | Drops lava that leaves Lava spots |
| Oil Dripper | ceiling | trap | Oil | Leaves Oil Slicks |
| Petrify Lantern | ceiling | tower | Earth | Beam that builds Petrify |

**Juggle:** hits from *different* defenses while an enemy is still flying or skidding from a knock build a Juggle count ("Juggle x3!"). Each step adds +25% damage and pays a few shared coins (capped at x5). A trap re-arms at half its cooldown for an enemy another defense is juggling, so enemies can be bounced back and forth between traps.

## Elements, statuses, surfaces and combos
Everything here is a data table in Config, so new entries are easy to add.

**Elements:** Physical, Heavy (physics hits), Water, Fire, Ice, Shock, Earth, Goo, Oil.

**Statuses:**

| Status | Effect |
|---|---|
| Wet | Harmless alone, but sets up combos and puts out Burning (Fire hits dry it off instead of burning) |
| Burning | Damage over time |
| Chilled | Slowed; enough stacks turn it into Frozen (can't move or attack) |
| Shocked | Short stun plus a little damage |
| Stiff | Slowed; enough stacks turn it into Petrified |
| Petrified | Can't move; takes reduced damage, except from Heavy hits |
| Slimed | Slowed |
| Oiled | Knocked back further, and catches fire easily |

When an enemy's last stun ends it is **Steady** for 2s: new stuns (Frozen, Petrified, Electrocuted, Shocked, Dazed) do nothing, so stuns can't chain forever. A stun it already has doesn't restart, and overlapping stuns end 4s after the first began. Combo damage still lands.

**Surfaces** sit on floor grid cells. Any enemy standing on one gets that status every tick, and each surface fades over time.

| Surface | Applies |
|---|---|
| Puddle | Wet |
| Lava | Burning |
| Ice Patch | Chilled, and Slippery (knocks send it further) |
| Goo | Slimed |
| Oil Slick | Oiled |
| Charged Puddle | Shocked |
| Steam | A light burn (Scalded, which Wet doesn't put out) plus Wet |
| Blaze | Blazing (burning oil, from the Blaze combo) |

A new surface replaces the old one on a cell unless they combo. Every element hit on an enemy also hits the cell under it.

**Status combos** (the enemy's status + the element that hits it):

| Combo | Result |
|---|---|
| Wet + Shock | **Electrocuted**: long stun that chains to nearby Wet enemies |
| Wet + Ice | **Flash Freeze**: Frozen instantly |
| Oiled + Fire | **Blazing**: heavy burn that spreads to neighbors |
| Frozen + Heavy | **Shatter**: big burst of damage and knocks off one armor piece |
| Frozen + Fire | **Thaw Burst**: burst of damage, and the enemy becomes Wet |
| Petrified + Heavy | **Crumble**: big burst of damage |

**Surface combos** (the surface + the element that hits it):

| Combo | Result |
|---|---|
| Puddle + Ice | Ice Patch |
| Puddle + Shock | Charged Puddle |
| Puddle + Lava | Steam |
| Ice Patch + Fire (or Lava) | Puddle |
| Oil Slick + Fire | **Blaze**: spreads along connected Oil cells, so a chain reaction |

## Enemies
**Sizes:**

| Size | Enemy | HP | Speed | Knockback | Core damage | Other |
|---|---|---|---|---|---|---|
| Small | Goblin | low | fast | flies far | 1 | |
| Medium | Orc | medium | normal | normal | 2 | |
| Large | Ogre | high | slow | barely moves | 5 | Needs more stacks to Freeze or Petrify; Dazes defenses within reach |

**Armored** (a modifier any size can have):
- The enemy has pieces (a helmet, a shield, a chestplate), each with its own HP. Damage goes to the armor first.
- Heavy hits do double damage to armor.
- Pieces that break off tumble away (client-side effect). Armored kills pay a bit more per piece (`Config.ARMOR_REWARD`).
- While armored, the enemy only takes status effects from Shock (it conducts through the metal) and Ice (it frosts over the metal), so Frozen + Heavy (Shatter) can knock off a piece.

**Enchanted** (a modifier any size can have): the enemy glows and has one aura. Auras are defined in Config, and this is the main way to add difficulty later.
- An aura reaches a radius around the enemy (itself included), marked by a ring on the ground. Overlapping auras don't stack; the strongest wins.
- Show auras off mostly with particles in the aura's color: each aura has its own signature particles (Swift: wind wisps; Jamming: crackling static) on top of shared twinkles, edge motes and a pulsing glow.
- Enemies that attack defenses (Ogres, Jamming carriers) hit them while walking past, like they hit players, and the defense is Dazed.

| Aura | Effect |
|---|---|
| Swift | Nearby enemies move faster |
| Mending | Heals nearby enemies |
| Warding | Nearby enemies resist status effects |
| Jamming | Nearby defenses' cooldowns get longer; these enemies also Daze defenses |
| Gloom | Nearby players move slower and deal less damage |

**Boss:** one boss, designed with the user in M2. When it falls, every player gets a drop: a shop-only trap or weapon. A notification tells them, and the drop waits in their shop (see Loadout and shop); nothing to pick up in the world or deal with mid-combat.

**Map hazard:** a Tumble Pit defeats any enemy that falls in.

## Weapons
- You equip one weapon, as part of your loadout (see Loadout and shop).
- Each weapon has a basic attack and one special on a cooldown, and its element sets your role in combos.
- Balance note (M1 playtest): melee carries more risk than ranged, which fights from a safe distance. Melee should earn that back (e.g. damage taken reduced while holding a melee weapon, or more reward per hit). Revisit with defenses and upgrades.
- To consider (M1 playtest): ranged shots should fly straight forward from the character, not angle toward the cursor.
- To consider (M1 playtest): camera recoil and shake may feel bad on mobile. Maybe drop camera movement, or make it a setting, and keep feedback on the weapon and the screen instead. Decide in the M5 mobile controls pass at the latest.

| Weapon | Type | Element | Basic attack | Special |
|---|---|---|---|---|
| Bonk Hammer | melee | Heavy | Slow swings with big knockback | Ground Pound: launches every enemy around you |
| Zap Gloves | melee | Shock | Fast combos that chain between Wet enemies | Thunderclap: a Shock cone in front of you |
| Frost Spear | melee | Ice | Long reach that hits enemies in a line; builds Chill | Glacier Thrust: dash forward, leaving Chill along the way |
| Foam Blaster | ranged | Physical | Steady automatic fire, good single-target damage | Foam Burst: a grenade that hits an area with knockback |
| Splash Launcher | ranged | Water | Lobbed water balloons that make Puddles | Big Splash: one huge balloon that leaves a wide Puddle |
| Ember Bow | ranged | Fire | Hold to charge for long range; a full charge goes through enemies and applies Burning | Ember Rain: arrows rain over an area and apply Burning |

## Look and feel
- Bright, chunky, cartoony low-poly in a standard Roblox style, kid-friendly classic fantasy. Saturated colors, bouncy animations, confetti hits.
- Third-person camera with an over-the-shoulder aim mode for ranged weapons.
- Playful mood: wobbly enemies, springy traps, cheerful music.
- Theme: a cartoony fantasy keep run by gnome-style tinkerers (which is why the defenses are gadgets), defended against goblins, orcs and ogres. Each size has its own silhouette. One map to start: Tinker's Keep.

## Vertical slice (M1)
Survival on one map, solo or co-op. It has every system but only part of the content:
- **Systems:** the lobby, build and combat phases, waves, the Core, statuses, surfaces and combos, traps and towers, Armored and Enchanted enemies, currency, upgrades, selling, surrender, and the HUD.
- **Defenses:** Spring Pad, Sprinkler, Wall Puncher, Zapper Coil, Bonker, Magma Dropper.
- **Weapons:** Bonk Hammer and Foam Blaster.
- **Enemies:** all 3 sizes.
- **Auras:** Swift and Jamming.

It has no saved data and no Challenge mode.

## Out of scope (for now)
More maps. Defenses that block or redirect enemies. Cosmetics. Real Robux pricing (placeholders until the user sets it up). Leaderboards. Flying enemies. More than one boss.
