$ErrorActionPreference = 'Stop'
Write-Host 'Earth corridor trial uses its own save. Your adventure progress is preserved.'
& (Join-Path $PSScriptRoot 'PlayAdventure.ps1') -EarthTrial
exit $LASTEXITCODE
