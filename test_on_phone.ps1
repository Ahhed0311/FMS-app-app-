# Runs integration_test/phone_test.dart on the USB phone (debug build) against
# the real portal over Wi-Fi. Results go to phone_test_results.txt.
$App = $PSScriptRoot
$flutter = (Get-Command flutter -ErrorAction SilentlyContinue).Source
if (-not $flutter -and (Test-Path 'D:\flutter\bin\flutter.bat')) { $flutter = 'D:\flutter\bin\flutter.bat' }
$adb = 'C:\Android\platform-tools\adb.exe'
$out = Join-Path $App 'phone_test_results.txt'
Set-Location $App
# A wirelessly connected phone (address:5555) is used first, else the USB one.
$lines = & $adb devices | Select-String "`tdevice$"
$pick = ($lines | Where-Object { $_.Line -match ':' } | Select-Object -First 1)
if (-not $pick) { $pick = ($lines | Select-Object -First 1) }
$serial = if ($pick) { $pick.Line -replace "`tdevice$", '' } else { $null }
if (-not $serial) {
  # Restart adb once; a stale adb server often misses a newly plugged phone.
  & $adb kill-server 2>&1 | Out-Null
  & $adb start-server 2>&1 | Out-Null
  Start-Sleep -Seconds 3
  $serial = (& $adb devices | Select-String "`tdevice$" | Select-Object -First 1).Line -replace "`tdevice$", ''
}
if (-not $serial) {
  $list = (& $adb devices -l 2>&1 | Out-String)
  ("No phone found on USB. Plug it in, unlock it and allow USB debugging.`r`n`r`nWhat adb sees:`r`n" + $list) | Tee-Object -FilePath $out
  exit 1
}
"Phone: $serial" | Tee-Object -FilePath $out
# Can the phone reach the portal over Wi-Fi? If not, tunnel it through the cable.
$ping = (& $adb -s $serial shell ping -c 1 -W 2 192.168.18.79 2>&1 | Out-String)
$defines = @()
if ($ping -notmatch '1 received' -and $serial -notmatch ':') {
  & $adb -s $serial reverse tcp:8002 tcp:8002 2>&1 | Out-Null
  $defines = @('--dart-define=FMS_SERVER=http://127.0.0.1:8002')
  "NOTE: the phone cannot reach the PC over Wi-Fi (192.168.18.79). Testing through the USB cable instead." | Tee-Object -FilePath $out -Append
} else {
  "Phone reaches the PC over Wi-Fi." | Tee-Object -FilePath $out -Append
}
& $flutter pub get 2>&1 | Out-Null
& $flutter test integration_test/phone_test.dart -d $serial --reporter expanded @defines 2>&1 | Tee-Object -FilePath $out -Append
