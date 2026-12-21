# Marks today's attendance from the phone (debug build) as the Station Master.
# Output goes to mark_today_results.txt.
$App = $PSScriptRoot
$flutter = (Get-Command flutter -ErrorAction SilentlyContinue).Source
if (-not $flutter -and (Test-Path 'D:\flutter\bin\flutter.bat')) { $flutter = 'D:\flutter\bin\flutter.bat' }
$adb = 'C:\Android\platform-tools\adb.exe'
$out = Join-Path $App 'mark_today_results.txt'
Set-Location $App
$serial = (& $adb devices | Select-String "`tdevice$" | Select-Object -First 1).Line -replace "`tdevice$", ''
if (-not $serial) { 'No phone found on USB.' | Tee-Object -FilePath $out; exit 1 }
"Phone: $serial" | Tee-Object -FilePath $out
& $flutter test integration_test/mark_today_test.dart -d $serial --reporter expanded 2>&1 | Tee-Object -FilePath $out -Append
