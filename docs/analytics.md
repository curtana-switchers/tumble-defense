# Analytics

Every event goes through `Common.Analytics` (server only; Studio sends nothing, `Config.ANALYTICS_STUDIO_LOG` prints them). Read them in the Creator dashboard: Analytics > Economy, Funnels, Custom events (Explore). Data shows up to a day late.

## Roblox limits (checked 2026-11-18)
- 100 custom event names (about 50 used), 10 funnels (4 used), 100 steps a funnel, 3 fields an event.
- 8,000 field values across all fields, then "Other": never put ids, names or free text in a field.
- 120 + 20 x CCU calls a minute, game-wide: log per run or per pick, never per kill or per hit.
- Data rolls off 90 days after the last event. Nothing personal (names, chat).
- Free without code (dashboard): retention, session length, device, country, revenue, frame rate, memory, crashes.

Fields below are listed in order (CustomField01-03). "Run" is `Stage<n>`, `Challenge`, `Practice`, `Range` or `TutorialMatch`; "Result" is `Won`, `Lost` or `Abandoned`.

## Funnels
| Funnel | Steps | Question |
|---|---|---|
| Onboarding | FirstJoin, TutorialStarted, TutorialEnded, BackInLobby, FirstRunStarted, FirstRunEnded, CameBack | Where do new players drop off in their first session? |
| Tutorial | each beat, then Done | Which tutorial beat loses players? |
| Run | Joined, then each wave cleared | How far do runs get; which wave stops them? |
| Shop (field: shop) | Opened, Prompted, Bought | Which shop converts; is the price or the offer the problem? |

## Economy
Coins (match) and Cogs (saved), Source and Sink, by sku (`Place:<form>`, `Level:<n>`, `Perk:<id>` ...). Question: where does currency come from and go; is anything never bought?

## Runs (match)
| Event | Value | Fields | Question |
|---|---|---|---|
| RunEnded | wave | Result, Run, map | Win rate and wave reached by map and stage |
| RunParty | players | Result, Run, `Party<n>` | Do parties win more; how many play solo? (once a run) |
| RunWeapon | wave | Result, Run, weapon | Win rate per weapon (real runs, each player) |
| RunForm | wave | Result, Run, form | Win rate per placed trap form; what's never placed |
| RunThread | wave | Result, Run, thread or Boon | Win rate per thread held at the end |
| CoreDamage | damage | enemy kind, Run, map | Which enemies hurt the Core most (once a run, by kind) |
| CoreFell | wave | enemy kind, Run, map | Which enemy breaks the Core; which wave |
| Quit | wave | phase, map, Run | When and where players leave mid-run |
| Rejoined | wave | | Do disconnects come back? |
| PerkPicked | round | perk, kind (Common, Rare, Dare) | Which cards and Dares get taken (compare with RunThread) |
| SecondChanceOffered / Declined / Used | wave | (Used: from) | Is the buy-in worth showing? |

Win rate = count with Result Won / count of all, filtered by the third field. Real runs only (no Practice, Range, tutorial) for RunParty, RunWeapon, RunForm, RunThread, CoreDamage and CoreFell.

## Tutorial
| Event | Value | Fields | Question |
|---|---|---|---|
| TutorialFinished | 1 | | |
| TutorialSkipped | beat | beat, step | Where do players give up on it? |
| TutorialFallback | beat | step | Which step needed the fallback (players stuck)? |
| TutorialCoreFell | wave | step | Is the scripted loss landing where planned? |

## Progression (both places)
| Event | Value | Fields | Question |
|---|---|---|---|
| Session | visits | onboarding step reached | How often players return, and how far they got |
| AccountLevel | level | | Level curve over time |
| PassTier | tier | track | Tumble Pass progress, free vs paid |
| Achievement | count | id | Which achievements are reached |
| Codex | count | key | How much of the Codex players find |
| Emblem\<kind\> | level | map | Map mastery |
| Unlock | count | form | Which forms are bought with Cogs first |
| Granted / RobuxUnlock / StarterPack | count | form | Forms given without Cogs |
| MapBought | maps owned | map | Which maps players buy |
| DailyGoal / DailyHelper | day | goal | Which daily goals get done, and helped |
| LoginStreak | streak | | Return streaks |
| DailyBoxOpened | 1 | box, reward kind | Daily box use |
| DailyBoxTheme | 1 | cosmetic | |

## Money
| Event | Value | Fields | Question |
|---|---|---|---|
| ProductPrompted / ProductGranted | 1 | product (Granted: + source) | Prompt-to-buy rate per product |
| PassPrompted / PassBought | 1 | pass | Same, per pass |
| EverythingBought | 1 | | |
| OfferShown / OfferTaken | 1 | offer | Which contextual offers work |
| AdStarted / AdWatched | 1 | ad | Rewarded ads finished |
| ShopBuy | 1 | shop, currency | Buys per shop and currency |

## Health
ProfileLoadFailed (saves failing). Nothing is sent for a player on a throwaway copy (testers' cheat mode, or a match a tester cheated in: Profiles), so the dashboards count real play only.

## Adding an event
Log it through `Common.Analytics`, keep fields to short fixed labels, and add a row here with the question it answers.
