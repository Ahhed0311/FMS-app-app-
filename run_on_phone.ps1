# Builds the FMS Attendance app and runs it on the Android phone connected
# by USB (USB debugging on). No Android Studio needed.
# Safe to run again: steps that are already done are skipped.
#
#   1. Finds Flutter.
#   2. Installs Java 17 (Microsoft OpenJDK) if missing - Windows may ask
#      "Do you want to allow this app to make changes?": click Yes.
#   3. Installs the Android SDK command-line tools in C:\Android (no Android
#      Studio) with platform-tools, platform and build-tools.
#   4. Waits for your phone (tap "Allow USB debugging" on it).
#   5. Lets the phone reach the portal on this PC (adb reverse 8001).
#   6. Prepares the Flutter project and runs the app on the phone.

$ErrorActionPreference = 'Continue'
$App      = $PSScriptRoot
$Sdk      = 'C:\Android'
$ToolsZip = 'https://dl.google.com/android/repository/commandlinetools-win-13114758_latest.zip'
$Port     = 8001

function Step([string]$t) { Write-Host ''; Write-Host "==> $t" -ForegroundColor Cyan }
function Ok([string]$t)   { Write-Host "    $t" -ForegroundColor Green }
function Info([string]$t) { Write-Host "    $t" }
function Fail([string]$t) { Write-Host ''; Write-Host "STOPPED: $t" -ForegroundColor Red; Write-Host ''; exit 1 }

# ------------------------------------------------------------ Flutter
Step 'Flutter'
$flutter = (Get-Command flutter.bat -ErrorAction SilentlyContinue).Source
if (-not $flutter) { $flutter = (Get-Command flutter -ErrorAction SilentlyContinue).Source }
if (-not $flutter) {
    $guesses = @(
        (Join-Path $env:USERPROFILE 'develop\flutter\bin\flutter.bat'),
        (Join-Path $env:USERPROFILE 'flutter\bin\flutter.bat'),
        'C:\src\flutter\bin\flutter.bat', 'C:\flutter\bin\flutter.bat', 'D:\flutter\bin\flutter.bat'
    )
    $flutter = $guesses | Where-Object { Test-Path $_ } | Select-Object -First 1
}
if (-not $flutter) { Fail 'Flutter was not found. Open a new terminal and check that "flutter doctor" works.' }
Ok $flutter

# ------------------------------------------------------------ Java 17
Step 'Java 17'
function Find-Jdk {
    $roots = @('C:\Program Files\Microsoft', 'C:\Program Files\Java', 'C:\Program Files\Eclipse Adoptium')
    foreach ($r in $roots) {
        if (Test-Path $r) {
            $d = Get-ChildItem $r -Directory -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -match '^jdk-?(17|21)' } | Sort-Object Name -Descending | Select-Object -First 1
            if ($d) { return $d.FullName }
        }
    }
    return $null
}
$jdk = Find-Jdk
if (-not $jdk) {
    Info 'Installing Microsoft OpenJDK 17 (click Yes if Windows asks)...'
    & winget install --id Microsoft.OpenJDK.17 -e --silent --accept-source-agreements --accept-package-agreements
    $jdk = Find-Jdk
}
if (-not $jdk) { Fail 'Java 17 could not be installed. Install "Microsoft Build of OpenJDK 17" and run this again.' }
$env:JAVA_HOME = $jdk
$env:Path = "$jdk\bin;$env:Path"
Ok $jdk

# ------------------------------------------------------------ Android SDK
Step "Android SDK ($Sdk)"
$sdkmanager = Join-Path $Sdk 'cmdline-tools\latest\bin\sdkmanager.bat'
if (-not (Test-Path $sdkmanager)) {
    Info 'Downloading the Android command-line tools (about 150 MB)...'
    $zip = Join-Path $env:TEMP 'android-cmdline-tools.zip'
    $tmp = Join-Path $env:TEMP 'android-cmdline-tools'
    try {
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest -Uri $ToolsZip -OutFile $zip -UseBasicParsing
    } catch {
        Fail "Could not download $ToolsZip. Download 'Command line tools only' for Windows from https://developer.android.com/studio and unzip it so that $Sdk\cmdline-tools\latest\bin\sdkmanager.bat exists, then run this again."
    }
    if (Test-Path $tmp) { Remove-Item $tmp -Recurse -Force }
    Expand-Archive -Path $zip -DestinationPath $tmp -Force
    New-Item -ItemType Directory -Force -Path (Join-Path $Sdk 'cmdline-tools\latest') | Out-Null
    Copy-Item -Path (Join-Path $tmp 'cmdline-tools\*') -Destination (Join-Path $Sdk 'cmdline-tools\latest') -Recurse -Force
    Remove-Item $zip -Force
    Remove-Item $tmp -Recurse -Force
}
if (-not (Test-Path $sdkmanager)) { Fail "sdkmanager was not found at $sdkmanager." }

$env:ANDROID_HOME = $Sdk
$env:ANDROID_SDK_ROOT = $Sdk
[Environment]::SetEnvironmentVariable('ANDROID_HOME', $Sdk, 'User')
[Environment]::SetEnvironmentVariable('JAVA_HOME', $jdk, 'User')

Info 'Accepting the Android SDK licences...'
$yes = ("y`n" * 30)
$yes | & $sdkmanager --sdk_root=$Sdk --licenses | Out-Null
Info 'Installing platform-tools, Android platform and build-tools (first time: a few minutes)...'
& $sdkmanager --sdk_root=$Sdk 'platform-tools' 'platforms;android-36' 'build-tools;36.0.0'
$yes | & $sdkmanager --sdk_root=$Sdk --licenses | Out-Null
& $flutter config --android-sdk $Sdk | Out-Null
$adb = Join-Path $Sdk 'platform-tools\adb.exe'
if (-not (Test-Path $adb)) { Fail 'platform-tools (adb) did not install - see the messages above.' }
Ok 'Android SDK ready'

# ------------------------------------------------------------ Phone
Step 'Your phone'
& $adb start-server | Out-Null
$serial = $null
for ($i = 0; $i -lt 60; $i++) {
    $lines = & $adb devices | Select-Object -Skip 1 | Where-Object { $_ -match '\S' }
    $ready = $lines | Where-Object { $_ -match '\tdevice$' } | Select-Object -First 1
    if ($ready) { $serial = ($ready -split "`t")[0]; break }
    if ($i -eq 0 -or ($i % 10) -eq 0) {
        if ($lines -match 'unauthorized') {
            Write-Host '    On the phone, tap "Allow" on "Allow USB debugging?" (tick "Always allow").' -ForegroundColor Yellow
        } else {
            Write-Host '    Waiting for the phone: USB cable in, Developer options > USB debugging on.' -ForegroundColor Yellow
        }
    }
    Start-Sleep -Seconds 2
}
if (-not $serial) { Fail 'No phone found. Check the USB cable, USB debugging, and tap Allow on the phone.' }
Ok "Phone connected: $serial"

Step "Letting the phone reach the portal (port $Port)"
& $adb -s $serial reverse "tcp:$Port" "tcp:$Port" | Out-Null
try {
    $null = Invoke-WebRequest -Uri "http://127.0.0.1:$Port/api/v1/auth/me" -UseBasicParsing -TimeoutSec 5 -ErrorAction Stop
} catch {
    if ($_.Exception.Response -eq $null) {
        Write-Host "    The portal does not answer on http://127.0.0.1:$Port. Start it (VS Code, FMS-main, Ctrl+Shift+B) - the app needs it." -ForegroundColor Yellow
    }
}
Ok "Phone uses http://127.0.0.1:$Port -> this PC"

# ------------------------------------------------------------ App
Step 'Preparing the app'
Set-Location $App
if (-not (Test-Path (Join-Path $App 'android\app\build.gradle')) -and -not (Test-Path (Join-Path $App 'android\app\build.gradle.kts'))) {
    & $flutter create . --org pk.formulaone --project-name fms_attendance --platforms android,web
    if ($LASTEXITCODE -ne 0) { Fail 'flutter create failed - see above.' }
}
& $flutter pub get
if ($LASTEXITCODE -ne 0) { Fail 'flutter pub get failed - see above.' }

Step 'Building and starting the app on your phone (first build: 5-10 minutes)'
Info 'Keep this window open. Press r to reload after code changes, q to quit.'
& $flutter run -d $serial
