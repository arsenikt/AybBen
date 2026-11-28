# Публикация AybBen: сайт и три субдомена-перенаправления. Выпуски версий: tools\release.ps1.
#
#   powershell -ExecutionPolicy Bypass -File tools\site\publish.ps1 -Site
#   powershell -ExecutionPolicy Bypass -File tools\site\publish.ps1 -Redirects
#
# Всё создаётся ПУБЛИЧНЫМ в аккаунте doepicai (нужен вход gh под ним, активным быть не обязан).
# Исходники игры не выкладываются: только папка site\.
param(
    [switch]$Site,
    [switch]$Redirects
)
$ErrorActionPreference = 'Stop'
$root = Split-Path (Split-Path $PSScriptRoot)
$owner = 'doepicai'
$main = "$owner/aybben-site"
$target = 'aybben.doepic.ai'

function Assert-Ok($what) { if ($LASTEXITCODE -ne 0) { throw "Не вышло: $what" } }

# Репозиторий сайта принадлежит doepicai: берём его вход только на время скрипта, активный вход gh не меняется.
$previousToken = $env:GH_TOKEN
$ownerToken = gh auth token --user $owner
Assert-Ok "получить вход gh для $owner (gh auth login)"
$auth = '-c', 'credential.helper=', '-c', 'credential.helper=!gh auth git-credential'
try {
$env:GH_TOKEN = $ownerToken

# «Нет такого» — обычный ответ: в Windows PowerShell 5.1 перенаправленный stderr при Stop роняет скрипт,
# поэтому проверку выполняет cmd.
function Test-Gh($arguments) { cmd /c "gh $arguments >nul 2>&1"; return $LASTEXITCODE -eq 0 }

function Publish-Pages($repo, $domain, $folder, $about) {
    if (-not (Test-Gh "repo view $repo --json name")) {
        gh repo create $repo --public --description $about; Assert-Ok "создать $repo"
    }
    $work = Join-Path ([IO.Path]::GetTempPath()) ("aybben-pub-" + [guid]::NewGuid().ToString('N'))
    gh repo clone $repo $work -- --quiet; Assert-Ok "клонировать $repo"
    Get-ChildItem $work -Force | Where-Object Name -ne '.git' | Remove-Item -Recurse -Force
    Copy-Item (Join-Path $folder '*') $work -Recurse -Force
    [IO.File]::WriteAllText((Join-Path $work 'CNAME'), "$domain`n")
    New-Item -ItemType File -Force (Join-Path $work '.nojekyll') | Out-Null
    git -C $work add -A; Assert-Ok 'git add'
    git -C $work diff --cached --quiet
    if ($LASTEXITCODE -ne 0) {
        git -C $work commit --quiet -m "Publish $domain"; Assert-Ok 'git commit'
        git @auth -C $work push --quiet origin HEAD:main; Assert-Ok 'git push'
    }
    if (-not (Test-Gh "api repos/$repo/pages")) {
        gh api -X POST "repos/$repo/pages" -f 'source[branch]=main' -f 'source[path]=/' | Out-Null; Assert-Ok 'включить Pages'
    }
    gh api -X PUT "repos/$repo/pages" -f "cname=$domain" | Out-Null; Assert-Ok 'задать домен'
    Remove-Item $work -Recurse -Force
    Write-Host "Готово: https://$domain  ($repo)" -ForegroundColor Green
}

if ($Site) {
    Publish-Pages $main $target (Join-Path $root 'site') 'AybBen: learn Armenian through mini-games. Website and downloads.'
}

if ($Redirects) {
    foreach ($name in 'armenian', 'am', 'arm') {
        $domain = "$name.doepic.ai"
        $folder = Join-Path ([IO.Path]::GetTempPath()) "aybben-redirect-$name"
        New-Item -ItemType Directory -Force $folder | Out-Null
        $html = @"
<!doctype html><html lang="en"><head><meta charset="utf-8"><title>AybBen</title>
<link rel="canonical" href="https://$target/">
<script>location.replace("https://$target/" + location.search + location.hash)</script>
<meta http-equiv="refresh" content="0; url=https://$target/"></head>
<body><a href="https://$target/">$target</a></body></html>
"@
        foreach ($file in 'index.html', '404.html') {
            [IO.File]::WriteAllText((Join-Path $folder $file), $html)
        }
        Publish-Pages "$owner/aybben-$name" $domain $folder "Redirect from $domain to $target"
        Remove-Item $folder -Recurse -Force
    }
}
} finally { $env:GH_TOKEN = $previousToken }
