# Opens the FMS Attendance app on the connected phone (wireless first, else
# USB) and reports what it finds. Output: open_app_results.txt
$adb = 'C:\Android\platform-tools\adb.exe'
$out = Join-Path $PSScriptRoot 'open_app_results.txt'
"Open app on phone  $(Get-Date)" | Out-File $out -Encoding utf8
function Say($t) { $t | Out-File $out -Append -Encoding utf8 }
Say ((& $adb devices -l 2>&1 | Out-String).Trim())
$lines = & $adb devices | Select-String "`tdevice$"
$pick = ($lines | Where-Object { $_.Line -match ':' } | Select-Object -First 1)
if (-not $pick) { $pick = ($lines | Select-Object -First 1) }
if (-not $pick) { Say 'NO PHONE CONNECTED'; exit 1 }
$serial = $pick.Line -replace "`tdevice$", ''
Say "Phone: $serial"
$pkg = (& $adb -s $serial shell pm list packages pk.formulaone.fms_attendance 2>&1 | Out-String).Trim()
Say "Installed: $(if ($pkg) { 'yes' } else { 'NO' })"
$flutterRun = Get-CimInstance Win32_Process -Filter "Name='dart.exe' OR Name='dartvm.exe'" -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -match 'run' -and $_.CommandLine -match 'flutter' }
Say "Debug session (flutter run) on the PC: $(if ($flutterRun) { 'running' } else { 'not found' })"
if ($pkg) {
  & $adb -s $serial shell input keyevent KEYCODE_WAKEUP 2>&1 | Out-Null
  $r = (& $adb -s $serial shell monkey -p pk.formulaone.fms_attendance -c android.intent.category.LAUNCHER 1 2>&1 | Out-String).Trim()
  Say "Launch: $r"
  Start-Sleep -Seconds 3
  $top = (& $adb -s $serial shell "dumpsys activity activities | grep -m 1 -E 'topResumedActivity|mResumedActivity'" 2>&1 | Out-String).Trim()
  Say "On screen: $top"
}
Say 'DONE'
