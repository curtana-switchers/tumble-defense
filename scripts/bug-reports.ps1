# Prints the players' bug reports (BugReportRules) from the last -Days UTC days, newest day first, read through
# Open Cloud. The API key comes from $env:ROBLOX_OPEN_CLOUD_KEY or scripts/.opencloud-key (gitignored; never commit
# it). See docs/bug-reports.md.
#   powershell -ExecutionPolicy Bypass -File scripts/bug-reports.ps1 [-Days 7] [-Studio] [-Json]
param(
	[int]$Days = 7,
	# Reads BugReportsStudio (Studio tests with Workspace StudioSaves on).
	[switch]$Studio,
	# Prints the raw reports as JSON instead.
	[switch]$Json
)
$ErrorActionPreference = "Stop"

$key = $env:ROBLOX_OPEN_CLOUD_KEY
$keyFile = Join-Path $PSScriptRoot ".opencloud-key"
if (-not $key -and (Test-Path $keyFile)) {
	$key = (Get-Content $keyFile -Raw).Trim()
}
if (-not $key) {
	Write-Error "No Open Cloud key: set ROBLOX_OPEN_CLOUD_KEY or put it in scripts/.opencloud-key (docs/bug-reports.md)"
}

# The lobby's place id (Config.PLACE_IDS.Lobby) gives the universe.
$config = Get-Content (Join-Path $PSScriptRoot "..\src\shared\Config.luau") -Raw
if ($config -notmatch "PLACE_IDS = table.freeze\(\{ Lobby = (\d+)") {
	Write-Error "Config.PLACE_IDS.Lobby not found"
}
$universe = (Invoke-RestMethod "https://apis.roblox.com/universes/v1/places/$($Matches[1])/universe").universeId
$store = if ($Studio) { "BugReportsStudio" } else { "BugReports" }
$base = "https://apis.roblox.com/datastores/v1/universes/$universe/standard-datastores/datastore/entries/entry"

# Reports are cleaned in game (BugReportRules.clean); this drops anything else again before printing, so a stored
# value can never put a control or escape code in the terminal.
function Plain([object]$value, [int]$max = 500) {
	$text = [string]$value -replace "[^A-Za-z0-9 `n.,!?'`"\-:;()/+%#&@=_\[\]]", ""
	if ($text.Length -gt $max) { $text = $text.Substring(0, $max) }
	return $text
}

$all = @()
for ($i = 0; $i -lt $Days; $i++) {
	$day = [DateTime]::UtcNow.AddDays(-$i).ToString("yyyy-MM-dd")
	try {
		$reports = Invoke-RestMethod -Headers @{ "x-api-key" = $key } `
			"$($base)?datastoreName=$store&entryKey=$day"
	} catch {
		if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 404) { continue }
		throw
	}
	foreach ($report in @($reports)) { $all += $report }
	if (-not $Json) {
		Write-Output "=== $day ($(@($reports).Count) reports)"
		foreach ($r in @($reports) | Sort-Object t -Descending) {
			$when = [DateTimeOffset]::FromUnixTimeSeconds([long]$r.t).UtcDateTime.ToString("HH:mm")
			$where = Plain $r.place 20
			if ($r.map) { $where += " $(Plain $r.map 40)" }
			if ($r.stage) { $where += " stage $([int]$r.stage)" }
			if ($r.wave) { $where += " wave $([int]$r.wave) $(Plain $r.phase 20)" }
			if ($r.cheats) { $where += " CHEATS" }
			Write-Output ("[$when UTC] $(Plain $r.kind 20) | v$(Plain $r.version 20) | $where | $([int]$r.players)p | " +
				"$(Plain $r.input 20) $(Plain $r.screen 20) | user $([long]$r.userId)")
			Write-Output "  $(Plain $r.text)"
			foreach ($e in @($r.clientErrors)) { if ($e) { Write-Output "  client: $(Plain $e 200)" } }
			foreach ($e in @($r.serverErrors)) { if ($e) { Write-Output "  server: $(Plain $e 200)" } }
		}
	}
}
if ($Json) { $all | ConvertTo-Json -Depth 5 }
