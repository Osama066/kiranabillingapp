# Launch the ScanBill Android Emulator (on H:\dev) and run Flutter
$env:TEMP = 'H:\dev\tmp'
$env:TMP = 'H:\dev\tmp'
$env:ANDROID_HOME = 'H:\dev\android-sdk'
$env:ANDROID_SDK_ROOT = 'H:\dev\android-sdk'
$env:ANDROID_USER_HOME = 'H:\dev\.android'
$env:ANDROID_AVD_HOME = 'H:\dev\.android\avd'
$env:GRADLE_USER_HOME = 'H:\dev\.gradle'
$env:PUB_CACHE = 'H:\dev\.pub-cache'
$env:JAVA_HOME = 'C:\Users\ankit\Downloads\OpenJDK17U-jdk_x64_windows_hotspot_17.0.18_8\jdk-17.0.18+8'
$env:PATH = "$env:JAVA_HOME\bin;H:\dev\flutter\bin;H:\dev\android-sdk\cmdline-tools\latest\bin;H:\dev\android-sdk\platform-tools;H:\dev\android-sdk\emulator;$env:PATH"

$running = & adb devices | Select-String -Pattern '^emulator-\d+\s+device'
if (-not $running) {
  Write-Host "Starting emulator 'scanbill_phone'..." -ForegroundColor Cyan
  Start-Process -FilePath "H:\dev\android-sdk\emulator\emulator.exe" -ArgumentList @("-avd", "scanbill_phone", "-gpu", "auto")
  Write-Host "Waiting for Android emulator to boot..." -ForegroundColor Yellow
  & adb wait-for-device
  while ((& adb shell getprop sys.boot_completed).Trim() -ne "1") {
    Start-Sleep -Seconds 2
  }
  Write-Host "Emulator booted!" -ForegroundColor Green
}

Write-Host "Launching ScanBill with Flutter..." -ForegroundColor Cyan
& flutter run
