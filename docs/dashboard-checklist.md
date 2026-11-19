# Launch dashboard checklist

The last M10 step. Everything here happens at **create.roblox.com/dashboard/creations** → the Tumble Defense experience. Paste each id into the blank as you go (or send them in chat) and Claude wires them into `Config.PASSES` / `Config.PRODUCTS`.

Prices are the suggested starting prices. With Managed Pricing turned on, Roblox adjusts them later; the game only reads whatever price Roblox has.

## 1. Server size and devices (5 min)
1. Left menu: **Places** → click **Match** → **Access** (or **Settings**) → **Server size** = **6** → Save.
2. Left menu: **Configure** / **Experience** → **Questionnaire / Basic settings** → **Devices** (or **Places → Lobby → Access**): tick **Computer**, **Phone**, **Tablet**; untick **Console** and **VR** → Save.

## 2. Private servers (2 min)
Left menu: **Monetization** → **Private Servers** → turn on, price **50-100 R$ a month** (it can go free later, never back) → Save.

## 3. Game passes (6, about 15 min)
Left menu: **Monetization** → **Passes** → **Create a pass**. For each: name, a short description, an icon (optional; anything square, 512x512), **Create**. Then open the pass → **Sales** → **Item for sale** on → price → Save. Its id is the number in the page's address (or the "⋯ → Copy asset ID" menu).

| Key | Name | Price | Id |
|---|---|---|---|
| Vip | VIP | 399 | |
| TumblePass | Tumble Pass | 399 | |
| LoadoutPresets | Loadout Presets | 99 | |
| AllWeapons | All Weapons | 999 | |
| AllTraps | All Traps | 1,499 | |
| AllMaps | All Maps | 1,499 | |

## 4. Developer products (52, about an hour by hand; `scripts/create-products.ps1` makes passes and products in one go)
Left menu: **Monetization** → **Developer Products** → **Create a developer product**: name, description, price, icon optional → **Create**. The id shows in the product list (or "⋯ → Copy product ID").

If the page offers **Price Optimization** or **Regional Pricing** (under Monetization, or as a toggle on each product), turn them on: that's the Managed Pricing the roadmap means.

Shortcut: Claude can create all 43 with a script instead, through Open Cloud. That needs one API key from you (Creator Hub → Open Cloud → API Keys, with developer product write access for this experience); ask in chat.

**Unlocks and packs**
| Key | Name | Price | Id |
|---|---|---|---|
| EverythingFull | Unlock Everything | 4,500 | |
| EverythingMid | Unlock Everything (Mid) | 3,000 | |
| EverythingLow | Unlock Everything (Low) | 1,500 | |
| StarterPack | Starter Pack | 99 | |
| UnlockSmall | Unlock (Small) | 75 | |
| UnlockMedium | Unlock (Medium) | 100 | |
| UnlockLarge | Unlock (Large) | 150 | |
| SupplySmall | Small Supply Crate | 49 | |
| SupplyMedium | Supply Crate | 99 | |
| SupplyLarge | Large Supply Crate | 199 | |

Roblox wants distinct names, hence the brackets; players see the game's own names in the shop.

**In-run helpers**
| Key | Name | Price | Id |
|---|---|---|---|
| BuyIn | Second Chance | 49 | |
| CoinPouch | Coin Pouch | 25 | |
| TeamPouch | Team Pouch | 75 | |
| Overclock | Overclock | 35 | |
| SpeedBoots | Speed Boots | 25 | |
| RegenTonic | Regen Tonic | 25 | |
| AutoRepair | Auto Repair | 25 | |
| XpBoost | XP Boost | 49 | |
| PartyXpBoost | Party XP Boost | 149 | |

**Title effects**
| Key | Name | Price | Id |
|---|---|---|---|
| TitleSunset | Sunset Title Effect | 79 | |
| TitleLagoon | Lagoon Title Effect | 79 | |
| TitleRoyal | Royal Title Effect | 99 | |
| TitleLantern | Lantern Glow Title Effect | 99 | |
| TitleShimmer | Shimmer Title Effect | 99 | |
| TitleRainbow | Rainbow Title Effect | 149 | |

**Themes** (3 each: Bundle 299, Confetti 49, Weapon Skins 99)
| Theme | Bundle id (`<Theme>Bundle`) | Confetti id (`<Theme>Confetti`) | Weapon Skins id (`<Theme>Weapons`) |
|---|---|---|---|
| Frost | | | |
| Ember | | | |
| Storm | | | |
| Thorn | | | |
| Tide | | | |
| Tar | | | |
| Rust | | | |
| Shock | | | |
| Scald | | | |

Names: "Frost Bundle", "Frost Confetti", "Frost Weapon Skins", and so on.

Not created: `AdXpRun`, `AdDailyBox` (ad rewards, never sold) and emotes (held back).

## 5. CogPrices config (2 min)
Left menu: **Configs** (may sit under **Engagement** or **Develop**) → **Create config** / add key **CogPrices**, type **JSON**, value `{}` → **Publish**. This stops the "Config value not found" line in every server log; Cog prices can be tuned live here later.

## 6. Then Claude
Puts the ids in, checks every shop shows the prices it reads, test-buys each in Studio, checks nothing held back shows, updates STUDIO_STATE, and tags the release. Re-publish both places afterwards.
