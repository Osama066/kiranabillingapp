[CmdletBinding()]
param(
    [string]$AvdName = 'scanbill_phone',
    [int]$BootTimeoutSeconds = 180
)

$ErrorActionPreference = 'Continue'

# Always run from the Flutter project root containing this script
Set-Location -Path $PSScriptRoot

# 1. Ensure session uses the existing H: drive installations (works even in pre-existing shells)
$env:ANDROID_HOME      = if ([Environment]::GetEnvironmentVariable('ANDROID_HOME', 'User'))      { [Environment]::GetEnvironmentVariable('ANDROID_HOME', 'User') }      else { 'H:\dev\android-sdk' }
$env:ANDROID_SDK_ROOT  = if ([Environment]::GetEnvironmentVariable('ANDROID_SDK_ROOT', 'User'))  { [Environment]::GetEnvironmentVariable('ANDROID_SDK_ROOT', 'User') }  else { $env:ANDROID_HOME }
$env:ANDROID_USER_HOME = if ([Environment]::GetEnvironmentVariable('ANDROID_USER_HOME', 'User')) { [Environment]::GetEnvironmentVariable('ANDROID_USER_HOME', 'User') } else { 'H:\dev\.android' }
$env:ANDROID_AVD_HOME  = if ([Environment]::GetEnvironmentVariable('ANDROID_AVD_HOME', 'User'))  { [Environment]::GetEnvironmentVariable('ANDROID_AVD_HOME', 'User') }  else { 'H:\dev\.android\avd' }
$env:PUB_CACHE         = if ([Environment]::GetEnvironmentVariable('PUB_CACHE', 'User'))         { [Environment]::GetEnvironmentVariable('PUB_CACHE', 'User') }         else { 'H:\dev\.pub-cache' }
$env:GRADLE_USER_HOME  = if ([Environment]::GetEnvironmentVariable('GRADLE_USER_HOME', 'User'))  { [Environment]::GetEnvironmentVariable('GRADLE_USER_HOME', 'User') }  else { 'H:\dev\.gradle' }

if (-not $env:JAVA_HOME) {
    $env:JAVA_HOME = [Environment]::GetEnvironmentVariable('JAVA_HOME', 'Machine')
}

# Keep temporary build/emulator files on H: so C: drive space is preserved
$hTemp = 'H:\dev\tmp'
if (Test-Path $hTemp) {
    $env:TEMP = $hTemp
    $env:TMP  = $hTemp
}

$prependPaths = @(
    $(if ($env:JAVA_HOME) { Join-Path $env:JAVA_HOME 'bin' }),
    'H:\dev\flutter\bin',
    (Join-Path $env:PUB_CACHE 'bin'),
    (Join-Path $env:ANDROID_HOME 'platform-tools'),
    (Join-Path $env:ANDROID_HOME 'emulator'),
    (Join-Path $env:ANDROID_HOME 'cmdline-tools\latest\bin')
) | Where-Object { $_ -and (Test-Path $_) }

$currentParts = ($env:PATH -split ';') | Where-Object { $_ }
$normPrepend  = $prependPaths | ForEach-Object { $_.TrimEnd('\').ToLowerInvariant() }
$filtered     = $currentParts | Where-Object { $_.TrimEnd('\').ToLowerInvariant() -notin $normPrepend }
$env:PATH     = ($prependPaths + $filtered) -join ';'

$adbExe      = Join-Path $env:ANDROID_HOME 'platform-tools\adb.exe'
$emulatorExe = Join-Path $env:ANDROID_HOME 'emulator\emulator.exe'
$flutterBat  = 'H:\dev\flutter\bin\flutter.bat'

foreach ($tool in @($adbExe, $emulatorExe, $flutterBat)) {
    if (-not (Test-Path $tool)) {
        throw "Required tool not found at '$tool'. Please verify your H:\dev installation."
    }
}

function Get-RunningEmulators {
    $lines = & $adbExe devices 2>$null
    $results = @()
    foreach ($line in $lines) {
        if ($line -match '^(emulator-\d+)\s+(\S+)') {
            $results += [PSCustomObject]@{
                Serial = $Matches[1]
                State  = $Matches[2]
            }
        }
    }
    return $results
}

function Find-TargetEmulator {
    param([string]$TargetAvd)
    $emus = Get-RunningEmulators
    if ($emus.Count -eq 0) { return $null }

    # Prefer the running emulator matching our target AVD name
    foreach ($e in $emus) {
        if ($e.State -eq 'device') {
            $nameOut = (& $adbExe -s $e.Serial emu avd name 2>$null | Select-Object -First 1)
            if ($nameOut -and $nameOut.Trim() -eq $TargetAvd) {
                return $e
            }
        }
    }
    # Otherwise reuse an existing/booting emulator instance rather than spawning a duplicate
    return $emus[0]
}

# 2. Ensure adb server is running and check if emulator is already active
& $adbExe start-server 2>&1 | Out-Null
$runningEmu = Find-TargetEmulator -TargetAvd $AvdName
$startedNew = $false

# Also detect if the emulator process is already starting up before adb sees it
$bootingProc = Get-CimInstance Win32_Process -Filter "Name='qemu-system-x86_64.exe'" -ErrorAction SilentlyContinue |
    Where-Object { $_.CommandLine -match [regex]::Escape($AvdName) } |
    Select-Object -First 1

if ($runningEmu) {
    Write-Host "Emulator already running ($($runningEmu.Serial) - $($runningEmu.State)). Reusing existing instance." -ForegroundColor Green
} elseif ($bootingProc) {
    Write-Host "Emulator '$AvdName' is already starting (PID $($bootingProc.ProcessId)). Waiting for it to finish booting..." -ForegroundColor Yellow
} else {
    $availableAvds = (& $emulatorExe -list-avds 2>$null) | ForEach-Object { $_.Trim() } | Where-Object { $_ }
    if ($availableAvds -notcontains $AvdName) {
        throw "AVD '$AvdName' not found in '$env:ANDROID_AVD_HOME'. Available AVDs: $($availableAvds -join ', ')"
    }

    Write-Host "Starting emulator '$AvdName' with a visible window (preserving existing data)..." -ForegroundColor Cyan
    Start-Process -FilePath $emulatorExe -ArgumentList @(
        '-avd', $AvdName,
        '-gpu', 'auto'
    ) -WindowStyle Normal
    $startedNew = $true
}

# 3. Wait for emulator to appear online and finish booting completely
$deadline = (Get-Date).AddSeconds($BootTimeoutSeconds)
$deviceSerial = $null

Write-Host "Waiting for Android emulator to be ready..." -ForegroundColor Yellow
while ((Get-Date) -lt $deadline) {
    $emu = Find-TargetEmulator -TargetAvd $AvdName
    if ($emu -and $emu.State -eq 'device') {
        $deviceSerial = $emu.Serial
        break
    }
    Start-Sleep -Seconds 2
}

if (-not $deviceSerial) {
    throw "Timed out after $BootTimeoutSeconds seconds waiting for emulator '$AvdName' to come online."
}

while ((Get-Date) -lt $deadline) {
    $bootCompleted = (& $adbExe -s $deviceSerial shell getprop sys.boot_completed 2>$null | Out-String).Trim()
    if ($bootCompleted -eq '1') {
        $pmCheck = (& $adbExe -s $deviceSerial shell pm path android 2>$null | Out-String).Trim()
        if ($pmCheck -match '^package:') {
            break
        }
    }
    Start-Sleep -Seconds 2
}

$finalBoot = (& $adbExe -s $deviceSerial shell getprop sys.boot_completed 2>$null | Out-String).Trim()
if ($finalBoot -ne '1') {
    throw "Timed out waiting for Android OS on '$deviceSerial' to finish booting."
}

if ($startedNew) {
    Write-Host "Emulator '$AvdName' ($deviceSerial) is fully booted!" -ForegroundColor Green
} else {
    Write-Host "Emulator '$deviceSerial' is ready!" -ForegroundColor Green
}

# 4. Avoid unnecessary pub downloads when dependencies are already resolved locally
$flutterArgs = @('run', '-d', $deviceSerial)

$pkgConfig = Join-Path $PSScriptRoot '.dart_tool\package_config.json'
$pubspec   = Join-Path $PSScriptRoot 'pubspec.yaml'
$pubLock   = Join-Path $PSScriptRoot 'pubspec.lock'

$depsUpToDate = $false
if ((Test-Path $pkgConfig) -and (Test-Path $pubspec)) {
    $cfgTime = (Get-Item $pkgConfig).LastWriteTimeUtc
    $specTime = (Get-Item $pubspec).LastWriteTimeUtc
    $lockOk = (-not (Test-Path $pubLock)) -or ((Get-Item $pubLock).LastWriteTimeUtc -le $cfgTime)
    if (($specTime -le $cfgTime) -and $lockOk) {
        $depsUpToDate = $true
    }
}

if ($depsUpToDate) {
    Write-Host "Dependencies are already up to date — skipping pub get (--no-pub) and clean builds." -ForegroundColor DarkCyan
    $flutterArgs += '--no-pub'
} else {
    Write-Host "pubspec changed or package_config missing — allowing Flutter to resolve packages once." -ForegroundColor Yellow
}

# 5. Launch Flutter interactively with hot reload support (press 'r' to hot reload, 'R' to hot restart, 'q' to quit)
Write-Host "Launching ScanBill on $deviceSerial with Hot Reload enabled..." -ForegroundColor Cyan
Write-Host "Tip: Press 'r' for Hot Reload, 'R' for Hot Restart, 'q' to quit." -ForegroundColor DarkGray
& $flutterBat @flutterArgs
