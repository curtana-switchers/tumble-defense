# Creates the launch game passes and developer products (PENDING's launch manifest) through Open Cloud, with managed
# and regional pricing on, and writes key -> id to scripts/product-ids.json. Safe to re-run: it lists what the
# experience already has first and reuses an item of the same name, so nothing is made twice (products can't be
# deleted). The API key comes from $env:ROBLOX_OPEN_CLOUD_KEY or scripts/.opencloud-key (gitignored), with scopes
# game-pass:read/write and developer-product:read/write for this experience (docs/dashboard-checklist.md).
#   powershell -ExecutionPolicy Bypass -File scripts/create-products.ps1 [-DryRun]
param([switch]$DryRun)
$ErrorActionPreference = "Stop"

$passes = @(
	@("Vip", "VIP", 399, "More coins each run, +25% Cogs, +50% XP, the VIP lounge, VIP Confetti and extra daily deals."),
	@("TumblePass", "Tumble Pass", 399, "Unlocks the Tumble Pass's paid reward track for good."),
	@("LoadoutPresets", "Loadout Presets", 99, "Save up to 5 loadouts and switch between them in the lobby."),
	@("AllWeapons", "All Weapons", 999, "Owns every weapon, including ones added later."),
	@("AllTraps", "All Traps", 1499, "Owns every trap, including ones added later."),
	@("AllMaps", "All Maps", 1499, "Owns every map, including ones added later.")
)
$products = @(
	@("EverythingFull", "Unlock Everything", 4500, "Every weapon, trap, map, pass, launch theme and title effect."),
	@("EverythingMid", "Unlock Everything (Mid)", 3000, "Every weapon, trap, map, pass, launch theme and title effect."),
	@("EverythingLow", "Unlock Everything (Low)", 1500, "Every weapon, trap, map, pass, launch theme and title effect."),
	@("StarterPack", "Starter Pack", 99, "A one-time starter bundle."),
	@("UnlockSmall", "Unlock (Small)", 75, "Unlocks a weapon or trap for good."),
	@("UnlockMedium", "Unlock (Medium)", 100, "Unlocks a weapon or trap for good."),
	@("UnlockLarge", "Unlock (Large)", 150, "Unlocks a weapon or trap for good."),
	@("SupplySmall", "Small Supply Crate", 49, "Potions and kits for your stock."),
	@("SupplyMedium", "Supply Crate", 99, "Potions and kits for your stock."),
	@("SupplyLarge", "Large Supply Crate", 199, "Potions and kits for your stock."),
	@("BuyIn", "Second Chance", 49, "Rebuild the Core and keep fighting."),
	@("CoinPouch", "Coin Pouch", 25, "Extra coins for this run."),
	@("TeamPouch", "Team Pouch", 75, "Extra coins for everyone in this run."),
	@("Overclock", "Overclock", 35, "Your team's defenses fire faster for a while."),
	@("SpeedBoots", "Speed Boots", 25, "Move faster for the rest of the run."),
	@("RegenTonic", "Regen Tonic", 25, "Regenerate health for the rest of the run."),
	@("AutoRepair", "Auto Repair", 25, "Repairs your defenses at each build phase this run."),
	@("XpBoost", "XP Boost", 49, "More XP for a while."),
	@("PartyXpBoost", "Party XP Boost", 149, "More XP for everyone in the server for a while."),
	@("TitleSunset", "Sunset Title Effect", 79, "A Sunset effect for your title."),
	@("TitleLagoon", "Lagoon Title Effect", 79, "A Lagoon effect for your title."),
	@("TitleRoyal", "Royal Title Effect", 99, "A Royal effect for your title."),
	@("TitleLantern", "Lantern Glow Title Effect", 99, "A Lantern Glow effect for your title."),
	@("TitleShimmer", "Shimmer Title Effect", 99, "A Shimmer effect for your title."),
	@("TitleRainbow", "Rainbow Title Effect", 149, "A Rainbow effect for your title.")
)
foreach ($theme in "Frost", "Ember", "Storm", "Thorn", "Tide", "Tar", "Rust", "Shock", "Scald") {
	$products += , @("${theme}Bundle", "$theme Bundle", 299, "Every $theme cosmetic: confetti, Core, weapon and trap skins.")
	$products += , @("${theme}Confetti", "$theme Confetti", 49, "$theme confetti for your wins.")
	$products += , @("${theme}Weapons", "$theme Weapon Skins", 99, "$theme skins for every weapon.")
}

$key = $env:ROBLOX_OPEN_CLOUD_KEY
$keyFile = Join-Path $PSScriptRoot ".opencloud-key"
if (-not $key -and (Test-Path $keyFile)) {
	$key = (Get-Content $keyFile -Raw).Trim()
}
if (-not $key -and -not $DryRun) {
	Write-Error "No Open Cloud key: set ROBLOX_OPEN_CLOUD_KEY or put it in scripts/.opencloud-key"
}

$config = Get-Content (Join-Path $PSScriptRoot "..\src\shared\Config.luau") -Raw
if ($config -notmatch "PLACE_IDS = table.freeze\(\{ Lobby = (\d+)") {
	Write-Error "Config.PLACE_IDS.Lobby not found"
}
$universe = (Invoke-RestMethod "https://apis.roblox.com/universes/v1/places/$($Matches[1])/universe").universeId
Write-Host "Universe ${universe}:$($passes.Count) passes, $($products.Count) products"
if ($DryRun) {
	foreach ($item in $passes + $products) { Write-Host ("  {0,-16} {1,-28} {2,5}" -f $item[0], $item[1], $item[2]) }
	exit 0
}

$headers = @{ "x-api-key" = $key }
function ListAll([string]$url, [string]$listField, [string]$idField) {
	$found = @{}
	$token = ""
	do {
		$page = Invoke-RestMethod -Headers $headers "$url`?pageSize=50&pageToken=$token"
		foreach ($item in $page.$listField) { $found[$item.name] = [int64]$item.$idField }
		$token = $page.nextPageToken
	} while ($token)
	return $found
}

# curl.exe sends the multipart form; --form-string keeps every value literal.
function Create([string]$url, $item, [string]$idField) {
	$out = & curl.exe -s -w "`n%{http_code}" -X POST $url -H "x-api-key: $key" `
		--form-string "name=$($item[1])" --form-string "description=$($item[3])" `
		--form-string "price=$($item[2])" --form-string "isForSale=true" `
		--form-string "isRegionalPricingEnabled=true" --form-string "isManagedPricingEnabled=true"
	$lines = $out -split "`n"
	$status = $lines[-1]
	$body = ($lines[0..($lines.Count - 2)] -join "`n")
	if ($status -ne "200") {
		Write-Error "Creating $($item[0]) failed: HTTP $status $body"
	}
	$id = [int64](($body | ConvertFrom-Json).$idField)
	if ($id -le 0) { Write-Error "Creating $($item[0]) returned no $idField`: $body" }
	return $id
}

$outFile = Join-Path $PSScriptRoot "product-ids.json"
$ids = [ordered]@{}
$sets = @(
	@{ items = $passes; url = "https://apis.roblox.com/game-passes/v1/universes/$universe/game-passes"; list = "gamePasses"; id = "gamePassId"; kind = "passes" },
	@{ items = $products; url = "https://apis.roblox.com/developer-products/v2/universes/$universe/developer-products"; list = "developerProducts"; id = "productId"; kind = "products" }
)
foreach ($set in $sets) {
	$existing = ListAll "$($set.url)/creator" $set.list $set.id
	$ids[$set.kind] = [ordered]@{}
	foreach ($item in $set.items) {
		if ($existing.ContainsKey($item[1])) {
			$id = $existing[$item[1]]
			Write-Host "  had     $($item[0]) $id"
		} else {
			$id = Create $set.url $item $set.id
			Write-Host "  created $($item[0]) $id"
			Start-Sleep -Milliseconds 300
		}
		$ids[$set.kind][$item[0]] = $id
		$ids | ConvertTo-Json -Depth 3 | Set-Content -Encoding utf8 $outFile
	}
	# Writes can report success without applying (a missing scope): read the list back.
	$after = ListAll "$($set.url)/creator" $set.list $set.id
	foreach ($item in $set.items) {
		if (-not $after.ContainsKey($item[1])) { Write-Error "$($item[0]) ($($item[1])) is missing after creating" }
	}
}
Write-Host "Done: ids in scripts/product-ids.json"
