# Runs the FMS Attendance app on the phone in DEBUG mode (wireless first,
# else USB) so you can try it by hand. Keep this window open while testing:
#   r = reload after a code change, R = restart, q = quit.
$App = $PSScriptRoot
$flutter = (Get-Command flutter -ErrorAction SilentlyContinue).Source
if (-not $flutter -and (Test-Path 'D:\flutter\bin\flutter.bat')) { $flutter = 'D:\flutter\bin\flutter.bat' }
$adb = 'C:\Android\platform-tools\adb.exe'
Set-Location $App
$lines = & $adb devices | Select-String "`tdevice$"
$pick = ($lines | Where-Object { $_.Line -match ':' } | Select-Object -First 1)
if (-not $pick) { $pick = ($lines | Select-Object -First 1) }
if (-not $pick) {
  Write-Host 'No phone found. Plug it in by USB (or run "Connect phone wireless") and unlock it.' -ForegroundColor Red
  exit 1
}
$serial = $pick.Line -replace "`tdevice$", ''
Write-Host "Starting the app in debug mode on $serial ..." -ForegroundColor Cyan
& $flutter run -d $serial --debug
