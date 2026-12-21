# Disconnects the old Samsung A07 from wireless debugging on this PC.
$adb = 'C:\Android\platform-tools\adb.exe'
$out = Join-Path $PSScriptRoot 'forget_old_phone.txt'
& {
  & $adb disconnect 192.168.18.216:5555 2>&1
  'Devices now:'
  & $adb devices -l 2>&1
} | Out-File $out -Encoding utf8
