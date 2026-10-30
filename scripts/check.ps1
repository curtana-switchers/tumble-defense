# Type-check, lint and format-check everything in src/. Exit code 0 = clean.
$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")
$defs = ".luau-lsp/globalTypes.d.luau"
if (-not (Test-Path $defs)) {
	New-Item -ItemType Directory -Force (Split-Path $defs) | Out-Null
	Invoke-WebRequest "https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau" -OutFile $defs
}
$failed = $false
# Each place is type-checked against its own tree, with the code it shares.
foreach ($place in "lobby", "match") {
	rojo sourcemap "$place.project.json" -o sourcemap.json
	luau-lsp analyze --platform=roblox --sourcemap=sourcemap.json --defs=$defs --settings=.vscode/settings.json src/shared src/server "src/$place"
	if ($LASTEXITCODE -ne 0) { $failed = $true }
}
selene src
if ($LASTEXITCODE -ne 0) { $failed = $true }
stylua --check src
if ($LASTEXITCODE -ne 0) { $failed = $true }
if ($failed) { Write-Host "CHECK FAILED"; exit 1 } else { Write-Host "CHECK OK" }
