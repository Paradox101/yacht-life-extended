# Zet alles in het spel. Sla eerst op: scripts laden direct opnieuw als het spel draait.
param([Alias("Spel")][string]$Game)
# Without -Game: this folder may be two levels below the game folder.
if (-not $Game) { $Game = Split-Path (Split-Path $PSScriptRoot) }
if (-not $Game -or -not (Test-Path (Join-Path $Game "native\scripts"))) { Write-Host 'Game folder not found. Use: install.ps1 -Game "C:\Path\To\Game"'; exit 1 }
$doel = Join-Path $Game "native\scripts"
$stempel = Get-Date -Format yyyyMMdd-HHmmss
$back = Join-Path $PSScriptRoot "backup\$stempel"
New-Item -ItemType Directory -Force "$back\lib", "$doel\lib" | Out-Null
$hoofd = Get-ChildItem "$PSScriptRoot\scripts" -Filter *.luau
$lib = Get-ChildItem "$PSScriptRoot\scripts\lib" -File
function Anders($f, $naar) { -not (Test-Path $naar) -or (Get-FileHash $f).Hash -ne (Get-FileHash $naar).Hash }
$hoofd = @($hoofd | Where-Object { Anders $_.FullName "$doel\$($_.Name)" })
$lib = @($lib | Where-Object { Anders $_.FullName "$doel\lib\$($_.Name)" })
# De plugins laden alleen bij de start van het spel en zijn daarna op slot.
$plug = @(Get-ChildItem "$PSScriptRoot\plugins" -Filter *.asi | Where-Object { Anders $_.FullName "$Game\native\plugins\$($_.Name)" })
$wacht = @()
foreach ($f in $plug) {
    $naar = "$Game\native\plugins\$($f.Name)"
    if (Get-Process tequila -ErrorAction SilentlyContinue) { $wacht += $f.Name; continue }
    New-Item -ItemType Directory -Force "$back\plugins", "$Game\native\plugins" | Out-Null
    try {
        if (Test-Path $naar) { Copy-Item $naar "$back\plugins" -ErrorAction Stop }
        Copy-Item $f.FullName $naar -ErrorAction Stop
        Write-Host "Updated: $($f.Name)"
    } catch { $wacht += $f.Name }
}
if ($wacht.Count) { Write-Host "Not installed because the game is running: $($wacht -join ', '). Close the game and run install.ps1 again." }
if (-not ($hoofd.Count + $lib.Count + $plug.Count)) { Write-Host "Everything is up to date."; exit 0 }
foreach ($f in $hoofd) { if (Test-Path "$doel\$($f.Name)") { Copy-Item "$doel\$($f.Name)" $back } }
foreach ($f in $lib) { if (Test-Path "$doel\lib\$($f.Name)") { Copy-Item "$doel\lib\$($f.Name)" "$back\lib" } }
# Eerst de bibliotheken, dan de scripts, zodat geen script met een oude helft laadt.
foreach ($f in $lib) { Copy-Item $f.FullName "$doel\lib\" }
# Plaatjes ook eerst; die van de meubels maakt tools\meubelplaatjes.py.
foreach ($m in "slaapplek_beelden", "jacht_meubels", "yacht_sounds") { if (Test-Path "$PSScriptRoot\scripts\$m") { Copy-Item "$PSScriptRoot\scripts\$m" $doel -Recurse -Force } }
Start-Sleep 2
foreach ($f in $hoofd) { Copy-Item $f.FullName $doel }
($lib + $hoofd) | ForEach-Object { Write-Host "Updated: $($_.Name)" }
Write-Host "Done. The previous version is in $back."
