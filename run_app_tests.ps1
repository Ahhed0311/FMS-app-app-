# Checks the FMS Attendance app's code (flutter analyze), runs its automated
# tests, and saves both to test_results.txt next to this script.
$App = $PSScriptRoot
$flutter = (Get-Command flutter -ErrorAction SilentlyContinue).Source
if (-not $flutter -and (Test-Path 'D:\flutter\bin\flutter.bat')) { $flutter = 'D:\flutter\bin\flutter.bat' }
Set-Location $App
$Out = Join-Path $App 'test_results.txt'
"== flutter analyze ==" | Out-File $Out -Encoding utf8
& $flutter analyze --no-pub 2>&1 | Out-File $Out -Append -Encoding utf8
"`n== flutter test ==" | Out-File $Out -Append -Encoding utf8
& $flutter test --reporter expanded --no-pub 2>&1 | Tee-Object -FilePath $Out -Append
"`nDONE" | Out-File $Out -Append -Encoding utf8
