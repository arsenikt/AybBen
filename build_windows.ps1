$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

$pubspecVersion = (Select-String -Path 'pubspec.yaml' -Pattern '^version:\s*([^\s+]+)').Matches[0].Groups[1].Value
flutter build windows --release --dart-define=APP_VERSION=$pubspecVersion
if ($LASTEXITCODE -ne 0) { Write-Error 'Сборка не удалась'; exit $LASTEXITCODE }

$release = Join-Path $PSScriptRoot 'build\windows\x64\runner\Release'
$dist = Join-Path $PSScriptRoot 'dist'
$stage = Join-Path $dist 'AybBen'
$zip = Join-Path $dist 'AybBen-windows-x64.zip'

if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force $stage | Out-Null
Copy-Item "$release\*" $stage -Recurse

# Библиотеки Visual C++ кладём рядом, чтобы игра запускалась на чистой Windows.
foreach ($dll in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
    Copy-Item (Join-Path $env:SystemRoot "System32\$dll") $stage
}

if (Test-Path $zip) { Remove-Item $zip -Force }
Compress-Archive -Path $stage -DestinationPath $zip -CompressionLevel Optimal

$size = [math]::Round((Get-Item $zip).Length / 1MB, 1)
Write-Host ""
Write-Host "Windows-сборка готова ($size MB):" -ForegroundColor Green
Write-Host $zip
