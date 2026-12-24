param([switch]$Editor, [switch]$WaterLake, [switch]$FireLake, [switch]$WindChasm, [switch]$Aether)
$ErrorActionPreference = 'Stop'
$projectRoot = Join-Path $PSScriptRoot 'godot'
$godotCommand = Get-Command godot -ErrorAction SilentlyContinue
$godotPath = if ($env:GODOT_BIN) { $env:GODOT_BIN } elseif ($godotCommand) { $godotCommand.Source } else {
    Get-ChildItem -LiteralPath (Join-Path $env:LOCALAPPDATA 'Programs\Godot') -Filter '*win64.exe' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $godotPath -or -not (Test-Path -LiteralPath $godotPath)) { throw 'Godot not found. Set GODOT_BIN to your Godot executable.' }
$classCache = Join-Path $projectRoot '.godot\global_script_class_cache.cfg'
if (-not $Editor -and -not (Test-Path -LiteralPath $classCache -PathType Leaf)) {
    Write-Host 'Preparing game assets for the first launch...'
    & $godotPath '--headless' '--path' $projectRoot '--import' | Out-Host
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $classCache -PathType Leaf)) {
        throw 'Godot could not prepare the game. Check the import messages above.'
    }
}
$gameArguments = @('--path', $projectRoot)
if ($Editor) { $gameArguments += '--editor' }
if ($Aether) { $gameArguments += @('--', '--aether-trial') }
elseif ($WindChasm) { $gameArguments += @('--', '--wind-chasm-trial') }
elseif ($FireLake) { $gameArguments += @('--', '--fire-lake-trial') }
elseif ($WaterLake) { $gameArguments += @('--', '--water-lake-trial') }
& $godotPath @gameArguments
