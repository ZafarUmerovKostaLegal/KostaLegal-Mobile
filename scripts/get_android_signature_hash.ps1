# Генерирует Signature Hash для регистрации Android-платформы в Azure AD.
# Использует debug.keystore (flutter run / debug-сборки).

$keystore = Join-Path $env:USERPROFILE ".android\debug.keystore"
$keytoolCandidates = @(
    "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe",
    "C:\Program Files\Java\jdk-17\bin\keytool.exe"
)

$keytool = $keytoolCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $keytool) {
    Write-Error "keytool не найден. Установите Android Studio или JDK."
    exit 1
}

if (-not (Test-Path $keystore)) {
    Write-Error "Keystore не найден: $keystore. Сначала выполните flutter run."
    exit 1
}

Write-Host "Keystore: $keystore"
Write-Host ""

$output = & $keytool -list -v -alias androiddebugkey -keystore $keystore -storepass android -keypass android 2>&1
$sha1Line = $output | Select-String "SHA1:" | ForEach-Object { $_.Line }

if (-not $sha1Line) {
    Write-Error "Не удалось получить SHA1 из keystore."
    exit 1
}

$sha1 = ($sha1Line -replace ".*SHA1:\s*", "").Trim()
$bytes = $sha1 -split ":" | ForEach-Object { [Convert]::ToByte($_, 16) }
$hash = [Convert]::ToBase64String($bytes)

Write-Host "SHA1:  $sha1"
Write-Host ""
Write-Host "Signature Hash для Azure (Android):"
Write-Host $hash
Write-Host ""
Write-Host "Package name для Azure (Android): com.kostalegal.tickets"
