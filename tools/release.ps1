# Выпуск новой версии AybBen одной командой: сборки, тег, релизы и сайт.
#
#   .\tools\release.ps1 -Version 1.0.1 -Notes "Что нового"
#
# Повторный запуск с той же версией продолжает прерванный выпуск.
param(
    [Parameter(Mandatory)][ValidatePattern('^\d+\.\d+\.\d+$')][string]$Version,
    [Parameter(Mandatory)][string]$Notes,
    # Только для переходной 1.0.3: старая подпись, чтобы встать поверх 1.0.2.
    [switch]$LegacySignature
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
Set-Location $root
$source = 'arsenikt/AybBen'
$public = 'doepicai/aybben-site'
$tag = "v$Version"

function Assert-Ok($what) { if ($LASTEXITCODE -ne 0) { throw "Не вышло: $what" } }
function Test-Cmd($command) { cmd /c "$command >nul 2>&1"; return $LASTEXITCODE -eq 0 }
function Save-Text($path, $text) { [IO.File]::WriteAllText((Join-Path $root $path), $text) }
function Read-Text($path) { [IO.File]::ReadAllText((Join-Path $root $path)) }

# Проверки до любых изменений.
if ((git branch --show-current) -ne 'main') { throw 'Выпуск делается из ветки main' }
if (git status --porcelain --untracked-files=no) { throw 'Сначала закоммитьте изменения' }
$manager = if ($env:AYBBEN_MANAGER) { $env:AYBBEN_MANAGER } else { Join-Path (Split-Path $root) 'AybBenManager' }
if ($LegacySignature -and $Version -ne '1.0.3') { throw 'Старая подпись разрешена только для 1.0.3' }
if (-not $LegacySignature -and (-not (Test-Path (Join-Path $manager 'keys\key.properties')) -or -not (Test-Path 'android\signing-cert.sha256'))) {
    throw 'Нет ключа подписи: запустите tools\signing\create_key.ps1 (или восстановите его из копии)'
}
$publicToken = gh auth token --user doepicai
Assert-Ok 'получить вход gh для doepicai (gh auth login)'

$pubspec = Read-Text 'pubspec.yaml'
$match = [regex]::Match($pubspec, '(?m)^version:\s*(\d+\.\d+\.\d+)\+(\d+)')
if (-not $match.Success) { throw 'В pubspec.yaml нет строки version: x.y.z+n' }
$current = [version]$match.Groups[1].Value
$resume = Test-Cmd "git rev-parse -q --verify refs/tags/$tag"
if ($resume) {
    if ((git rev-parse "refs/tags/$tag") -ne (git rev-parse HEAD)) { throw "Тег $tag уже стоит на другом коммите: возьмите следующую версию" }
} elseif ([version]$Version -lt $current) {
    throw "Версия не может быть меньше $current"
}

# При сбое до коммита номер версии возвращается, чтобы запуск можно было просто повторить.
try {
    # 1. Номер версии (build-номер растёт всегда: без этого Android не обновит приложение).
    $bump = -not $resume -and [version]$Version -gt $current
    if ($bump) {
        $build = [int]$match.Groups[2].Value + 1
        Save-Text 'pubspec.yaml' ([regex]::Replace($pubspec, '(?m)^version:[ \t]*[^\s]+', "version: $Version+$build"))
        $updater = 'lib\core\update\app_update.dart'
        Save-Text $updater ([regex]::Replace((Read-Text $updater), "(?<='APP_VERSION', defaultValue: ')[^']+", $Version))
    }

    # 2. Тесты и локальные сборки. Android подписывается ключом этой машины, поэтому собирается здесь.
    flutter test; Assert-Ok 'тесты'
    if ($LegacySignature) { $env:AYBBEN_LEGACY_SIGNING = '1' }
    try { & (Join-Path $root 'build_apk.ps1') }
    finally { Remove-Item Env:\AYBBEN_LEGACY_SIGNING -ErrorAction SilentlyContinue }
    & (Join-Path $root 'build_windows.ps1')
    $dist = Join-Path $root 'dist'
    New-Item -ItemType Directory -Force $dist | Out-Null
    $apk = Join-Path $dist 'AybBen-android.apk'
    $zip = Join-Path $dist 'AybBen-windows-x64.zip'
    $ipa = Join-Path $dist 'AybBen-ios-unsigned.ipa'
    Copy-Item (Join-Path $root 'build\app\outputs\flutter-apk\app-release.apk') $apk -Force
    & (Join-Path $PSScriptRoot 'signing\check_apk.ps1') -Apk $apk -Legacy:$LegacySignature
} catch {
    git checkout --quiet -- pubspec.yaml lib/core/update/app_update.dart
    throw
}

# 3. Коммит и тег. Тег запускает сборку iOS.
if (-not $resume) {
    if (git status --porcelain --untracked-files=no) {
        git commit --quiet -a -m "Release $Version"; Assert-Ok 'git commit'
    }
    git tag $tag; Assert-Ok 'git tag'
}
git push --quiet origin main "refs/tags/$tag"; Assert-Ok 'git push'

# 4. IPA из GitHub Actions.
Write-Host 'Жду сборку iOS...'
$run = $null
foreach ($attempt in 1..30) {
    $run = gh run list --repo $source --workflow ios.yml --branch $tag --limit 1 --json databaseId --jq '.[0].databaseId'
    if ($run) { break }
    Start-Sleep -Seconds 5
}
if (-not $run) { throw "Сборка iOS по тегу $tag не появилась" }
gh run watch $run --repo $source --exit-status; Assert-Ok 'сборка iOS'
if (Test-Path $ipa) { Remove-Item $ipa -Force }
gh run download $run --repo $source --name AybBen-ios --dir $dist; Assert-Ok 'скачать IPA'

# 5. Выпуски: в репозитории исходников и в публичном (его читают сайт и приложение).
function Publish-Release($repo) {
    if (Test-Cmd "gh release view $tag --repo $repo") {
        gh release upload $tag $apk $zip $ipa --repo $repo --clobber; Assert-Ok "загрузить файлы в $repo"
        gh release edit $tag --repo $repo --draft=false --latest --notes $Notes | Out-Null; Assert-Ok "опубликовать выпуск в $repo"
    } else {
        gh release create $tag $apk $zip $ipa --repo $repo --title "AybBen $Version" --notes $Notes --latest
        Assert-Ok "создать выпуск в $repo"
    }
}
Publish-Release $source
$previousToken = $env:GH_TOKEN
try {
    $env:GH_TOKEN = $publicToken
    Publish-Release $public
} finally { $env:GH_TOKEN = $previousToken }

# 6. Сайт (если в site\ ничего не менялось, публиковать нечего).
& (Join-Path $PSScriptRoot 'site\publish.ps1') -Site

# 7. Проверка глазами игрока: без входа в GitHub.
$latest = Invoke-RestMethod "https://api.github.com/repos/$public/releases/latest" -Headers @{ 'User-Agent' = 'AybBen-release' }
if ($latest.tag_name -ne $tag -or @($latest.assets).Count -lt 3) { throw "Публичный последний выпуск: $($latest.tag_name), ожидался $tag с тремя файлами" }
Write-Host "Готово: $tag доступен на https://aybben.doepic.ai" -ForegroundColor Green
