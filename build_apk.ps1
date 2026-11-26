$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

flutter build apk --release
if ($LASTEXITCODE -ne 0) { Write-Error 'Сборка не удалась'; exit $LASTEXITCODE }

$apk = Join-Path $PSScriptRoot 'build\app\outputs\flutter-apk\app-release.apk'
if (-not (Test-Path $apk)) { Write-Error "APK не найден: $apk"; exit 1 }

$size = [math]::Round((Get-Item $apk).Length / 1MB, 1)
Write-Host ""
Write-Host "APK готов ($size MB):" -ForegroundColor Green
Write-Host $apk
