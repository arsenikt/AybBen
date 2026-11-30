# Один раз создаёт постоянный ключ подписи Android.
#
#   .\tools\signing\create_key.ps1
#
# Пароль вводите вы. Ключ и пароль ложатся вне репозитория, в AybBenManager\keys.
$ErrorActionPreference = 'Stop'
$root = Split-Path (Split-Path $PSScriptRoot)
$manager = if ($env:AYBBEN_MANAGER) { $env:AYBBEN_MANAGER } else { Join-Path (Split-Path $root) 'AybBenManager' }
if (-not (Test-Path $manager)) { throw "Нет закрытой папки $manager" }
$KeyStore = Join-Path $manager 'keys\aybben-release.jks'
$propsFile = Join-Path $manager 'keys\key.properties'
$certFile = Join-Path $root 'android\signing-cert.sha256'

# Существующий ключ не перезаписывается: без него нельзя выпустить обновление.
foreach ($file in $KeyStore, $propsFile, $certFile) {
    if (Test-Path $file) { throw "Уже есть $file. Ключ создаётся один раз." }
}

$keytool = @(
    $(if ($env:JAVA_HOME) { Join-Path $env:JAVA_HOME 'bin\keytool.exe' }),
    (Get-Command keytool -ErrorAction SilentlyContinue).Source,
    'C:\Program Files\Java\jdk-17\bin\keytool.exe',
    'C:\Program Files\Android\Android Studio1\jbr\bin\keytool.exe'
) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
if (-not $keytool) { throw 'Не найден keytool: установите JDK или задайте JAVA_HOME' }

function Read-Password($prompt) {
    $secure = Read-Host $prompt -AsSecureString
    return (New-Object Net.NetworkCredential('', $secure)).Password
}
$password = Read-Password 'Придумайте пароль ключа (от 8 знаков: латиница, цифры, !@#$%^&*_-)'
if ($password -cnotmatch '^[A-Za-z0-9!@#$%^&*_\-]{8,}$') { throw 'Пароль не подходит под правила' }
if ((Read-Password 'Повторите пароль') -cne $password) { throw 'Пароли не совпали' }

New-Item -ItemType Directory -Force (Split-Path $KeyStore) | Out-Null
$env:AYBBEN_KEY_PASSWORD = $password
try {
    & $keytool -genkeypair -keystore $KeyStore -storetype PKCS12 -alias aybben -keyalg RSA -keysize 4096 `
        -validity 10000 -dname 'CN=AybBen, O=doepic.ai' -storepass:env AYBBEN_KEY_PASSWORD
    if ($LASTEXITCODE -ne 0) { throw 'keytool не создал ключ' }
    $cert = Join-Path ([IO.Path]::GetTempPath()) 'aybben-cert.der'
    & $keytool -exportcert -keystore $KeyStore -alias aybben -file $cert -storepass:env AYBBEN_KEY_PASSWORD
    if ($LASTEXITCODE -ne 0) { throw 'keytool не выгрузил сертификат' }
    # Открытый отпечаток коммитится: выпуск проверяет, что APK подписан именно этим ключом.
    $hash = (Get-FileHash $cert -Algorithm SHA256).Hash.ToLower()
    Remove-Item $cert
} finally { Remove-Item Env:\AYBBEN_KEY_PASSWORD }

$props = "storeFile=$($KeyStore.Replace('\', '/'))`nstorePassword=$password`nkeyAlias=aybben`nkeyPassword=$password`n"
[IO.File]::WriteAllText($propsFile, $props, [Text.Encoding]::GetEncoding(28591))
[IO.File]::WriteAllText($certFile, "$hash`n")

Write-Host ''
Write-Host "Ключ создан: $KeyStore" -ForegroundColor Green
Write-Host 'Сейчас же сохраните копию этого файла и пароль в двух надёжных местах (не в репозитории).'
Write-Host 'Потеряете — пользователи больше не смогут обновить приложение.' -ForegroundColor Yellow
Write-Host 'Затем закоммитьте android\signing-cert.sha256.'
