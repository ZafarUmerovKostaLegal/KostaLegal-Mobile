$packages = @(
    "com.kostalegal.tickets",
    "com.example.kosta_legal"
)

Write-Host "=== Очистка данных Android-приложения ===" -ForegroundColor Cyan

$adb = Get-Command adb -ErrorAction SilentlyContinue
if (-not $adb) {
    Write-Warning "adb не найден в PATH. Установите Android SDK platform-tools."
} else {
    $devices = & adb devices | Select-String "device$"
    if (-not $devices) {
        Write-Warning "Нет подключённых Android-устройств/эмуляторов."
    } else {
        foreach ($package in $packages) {
            Write-Host "Очистка: $package"
            & adb shell pm clear $package 2>&1
        }

        Write-Host ""
        Write-Host "Совет: также очистите кэш Chrome на эмуляторе:" -ForegroundColor Yellow
        Write-Host "Настройки -> Приложения -> Chrome -> Хранилище -> Очистить кэш"
    }
}

Write-Host ""
Write-Host "=== Flutter clean ===" -ForegroundColor Cyan
Push-Location (Split-Path $PSScriptRoot -Parent)
flutter clean
Pop-Location

Write-Host ""
Write-Host "Готово. Запустите снова: flutter pub get && flutter run" -ForegroundColor Green
