# Pending: needs the user

Answer inline or in chat; Claude removes items once settled. Defaults up to 0.4.18.1 approved 2026-11-05; follow-ups are ROADMAP 0.4.18.2-0.4.18.5.

## Decisions
- **Shop fill** (0.4.12.0): a new account owns 1 trap, so offers repeat unlocked forms to fill 3. Bigger roster in M5; decide after some playtesting whether new accounts need more (user 2026-11-05).

## To do on the Creator dashboard (before launch)
- 51 developer products, ids into `Config.PRODUCTS`: 45 theme products (9 themes x Bundle, Confetti, Core, Weapons, Traps; suggested Confetti 49, Core 79, Weapon Skins 99, Trap Skins 199, Bundle 299) into `themeIds`; 6 emotes (Dance, Bow, Flex, Tumble, Shrug, Laugh; 49 each) into `emoteIds`.
- Season pass `Season1` (a new pass each season, old one off sale at its end).
- Set the real release Monday in `Config.SEASON.start` (now the placeholder 2026-11-02).

## Playtests
- Import sound batch `assets/sounds/0.4.19.4/` (UiHover, UiTap) and give Claude the ids.
- Import sound batch `assets/sounds/0.4.19.5/` (BoltHit, HammerHit, PunchHit, SwordHit, WandHit, ArrowHit, BuildOn, BuildOff, BuildTick, PlaceSet) and give Claude the ids.
- 🎮 0.4.19.5(.1, louder): hit goblins with each weapon (each its own hit sound, in the Training yard too; traps still the old tick); pick and put away a trap; sweep the ghost across tiles (a faint tick); place one (the new thunk).
- 🎮 0.4.19.4: softer menu sounds; a faint tick hovering buttons, a soft click pressing them, a duller tap on panels that do nothing; no clicks in combat.
- 🎮 0.4.19.3: the end screen shows your rewards with no Accept; back in the lobby the Rewards panel shows them with Accept, which closes it; the new ambience (no leaves) and bow whoosh.
- 🎮 0.4.19.2: no attacks outside the Training yard or with the click that places a trap; boomerang at close goblins while strafing; sword and bow sounds, softer effects, no late first sound; the Emote button icon; birds on treetops; "Joining match..." when a party starts; tips hidden behind the shop.
- 🎮 0.4.18.9: the trees, birds and leaves around Tinker's Keep, the Testing Range and the lobby (from inside the walls too); a flock flying over now and then; still smooth on a phone.
- 🎮 0.4.18.5: lo-fi in the lobby; breeze and birds in the build phase; the cheerful track fading in at combat and out after; volumes against the effects; the new Music setting; whether any loop's seam or repetition stands out.
- 🎮 0.4.18.4: reach a season tier (toast and its sound), the Season bar on the end screen on a phone, the Season kiosk beside Daily Goals.
- 🎮 Retest the Testing Range with 2+ players (2026-11-05 it seemed glitchy, but a loose ethernet cable may explain it). If it's still glitchy, describe what you saw and Claude checks replication.
- 🎮 0.4.18.1: listen to each new sound: open/close lobby menus, join a party, unlock a form, earn a daily goal, finish a run that levels up; the Storm Cloud's shower and thunder.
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
