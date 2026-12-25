param([switch]$Editor, [switch]$EarthTrial, [switch]$WaterLake, [switch]$FireLake, [switch]$WindChasm, [switch]$Aether, [switch]$LowPower)
$ErrorActionPreference = 'Stop'
$projectRoot = Join-Path $PSScriptRoot 'godot'
$godotCommand = Get-Command godot -ErrorAction SilentlyContinue
$godotPath = if ($env:GODOT_BIN) { $env:GODOT_BIN } elseif ($godotCommand) { $godotCommand.Source } else {
    Get-ChildItem -LiteralPath (Join-Path $env:LOCALAPPDATA 'Programs\Godot') -Filter '*win64.exe' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $godotPath -or -not (Test-Path -LiteralPath $godotPath)) { throw 'Godot not found. Set GODOT_BIN to your Godot executable.' }
$classCache = Join-Path $projectRoot '.godot\global_script_class_cache.cfg'
# An older checkout may already have a class cache but lack the current art.
$prepared = Test-Path -LiteralPath $classCache -PathType Leaf
if ($prepared -and -not $Editor) {
    $importRoot = Join-Path $projectRoot '.godot\imported'
    foreach ($asset in @('witnesses_v1.png', 'magister_of_glass.png', 'saltwatch_v1.png', 'crown_v1.png', 'inga_forge_v1.png')) {
        if (-not (Get-ChildItem -LiteralPath $importRoot -Filter "$asset-*.ctex" -File -ErrorAction SilentlyContinue | Select-Object -First 1)) {
            $prepared = $false
            break
        }
    }
}
if (-not $Editor -and -not $prepared) {
    Write-Host 'Preparing game assets for the first launch...'
    & $godotPath '--headless' '--path' $projectRoot '--import' | Out-Host
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $classCache -PathType Leaf)) {
        throw 'Godot could not prepare the game. Check the import messages above.'
    }
}
$gameArguments = @('--path', $projectRoot)
if ($Editor) { $gameArguments += '--editor' }
$playOptions = @()
if ($Aether) { $playOptions += '--aether-trial' }
elseif ($WindChasm) { $playOptions += '--wind-chasm-trial' }
elseif ($FireLake) { $playOptions += '--fire-lake-trial' }
elseif ($WaterLake) { $playOptions += '--water-lake-trial' }
elseif ($EarthTrial) {
    $trialDirectory = Join-Path $env:APPDATA 'Godot\app_userdata\Gauntlet Souls-FPS'
    $playOptions += '--adventure-save=' + (Join-Path $trialDirectory 'earth_width_trial_v1.json')
}
if ($LowPower) { $playOptions += '--adventure-low-power' }
if ($playOptions.Count) { $gameArguments += @('--') + $playOptions }
& $godotPath @gameArguments
exit $LASTEXITCODE
