# Builds the FMS Attendance release APK and copies it to
#   D:\FMS APP\FMS Attendance.apk
# If a phone is connected for debugging (wireless or USB), it is installed too.

$ErrorActionPreference = 'Stop'
$App = $PSScriptRoot
$Out = Join-Path (Split-Path $App -Parent) 'FMS Attendance.apk'

$flutter = (Get-Command flutter -ErrorAction SilentlyContinue).Source
if (-not $flutter -and (Test-Path 'D:\flutter\bin\flutter.bat')) { $flutter = 'D:\flutter\bin\flutter.bat' }
if (-not $flutter) { Write-Host 'Flutter was not found.' -ForegroundColor Red; exit 1 }

Set-Location $App
Write-Host 'Building the release APK (a few minutes)...' -ForegroundColor Cyan
& $flutter pub get
& $flutter build apk --release
if ($LASTEXITCODE -ne 0) { Write-Host 'The build failed. See the messages above.' -ForegroundColor Red; exit 1 }

Copy-Item (Join-Path $App 'build\app\outputs\flutter-apk\app-release.apk') $Out -Force
Write-Host ''
Write-Host "APK ready: $Out" -ForegroundColor Green

$adb = 'C:\Android\platform-tools\adb.exe'
$log = Join-Path $App 'build_apk_results.txt'
"APK built: $Out  ($([math]::Round((Get-Item $Out).Length / 1MB, 1)) MB, $(Get-Date))" | Out-File $log -Encoding utf8
if (Test-Path $adb) {
    # A wirelessly connected phone (address:5555) first, else one on USB.
    $lines = & $adb devices | Select-String -Pattern "`tdevice$"
    $pick = ($lines | Where-Object { $_.Line -match ':' } | Select-Object -First 1)
    if (-not $pick) { $pick = ($lines | Select-Object -First 1) }
    if ($pick) {
        $serial = $pick.Line -replace "`tdevice$", ''
        Write-Host "Phone found ($serial) - installing..." -ForegroundColor Cyan
        $result = (& $adb -s $serial install -r $Out 2>&1 | Out-String)
        if ($result -match 'INSTALL_FAILED_UPDATE_INCOMPATIBLE|signatures do not match') {
            # The test (debug) build is signed differently; replace it.
            Write-Host 'Removing the test build first (you will sign in again)...' -ForegroundColor Yellow
            & $adb -s $serial uninstall pk.formulaone.fms_attendance 2>&1 | Out-Null
            $result = (& $adb -s $serial install $Out 2>&1 | Out-String)
        }
        "Install on ${serial}: $($result.Trim())" | Out-File $log -Append -Encoding utf8
        Write-Host $result
    } else {
        'No phone connected; the APK was not installed.' | Out-File $log -Append -Encoding utf8
        Write-Host 'No phone connected. Send the APK to the phone (WhatsApp, USB copy, etc.) and open it to install.'
    }
}
