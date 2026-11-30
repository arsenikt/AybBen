# Проверяет, что APK подписан постоянным ключом из android\signing-cert.sha256.
param([Parameter(Mandatory)][string]$Apk, [switch]$Legacy)
$ErrorActionPreference = 'Stop'
$root = Split-Path (Split-Path $PSScriptRoot)
# Отпечаток отладочного ключа, которым подписаны выпуски до 1.0.3 включительно.
$expected = if ($Legacy) { 'a85d6b9e6f01b19c4ce1d768e8e69f0a600bbd5d6f73797faad9f88b4e498a09' }
else { [IO.File]::ReadAllText((Join-Path $root 'android\signing-cert.sha256')).Trim() }
$line = Get-Content (Join-Path $root 'android\local.properties') | Where-Object { $_ -like 'sdk.dir=*' }
$sdk = $line.Substring(8).Replace('\:', ':').Replace('\', '\')
$apksigner = Get-ChildItem (Join-Path $sdk 'build-tools') | Sort-Object { [version]($_.Name -replace '-.*') } |
    Select-Object -Last 1 | ForEach-Object { Join-Path $_.FullName 'apksigner.bat' }
if (-not $env:JAVA_HOME -and (Test-Path 'C:\Program Files\Java\jdk-17')) { $env:JAVA_HOME = 'C:\Program Files\Java\jdk-17' }
$output = & $apksigner verify --print-certs $Apk
if ($LASTEXITCODE -ne 0) { throw "apksigner не проверил $Apk" }
$actual = [regex]::Matches(($output -join "`n"), 'certificate SHA-256 digest: ([0-9a-f]{64})') | ForEach-Object { $_.Groups[1].Value }
if (@($actual).Count -ne 1 -or $actual -ne $expected) { throw "APK подписан не тем ключом: $actual, ожидался $expected" }
Write-Host 'Подпись APK верна.'
