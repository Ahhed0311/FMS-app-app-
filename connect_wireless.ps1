# Connects the USB phone for wireless debugging (adb over Wi-Fi, port 5555)
# and checks that the phone can reach the portal on this PC over Wi-Fi.
# Results go to connect_wireless_results.txt. The phone must be on USB the
# first time; after that the cable can be unplugged.
$adb = 'C:\Android\platform-tools\adb.exe'
$out = Join-Path $PSScriptRoot 'connect_wireless_results.txt'
"Wireless debugging  $(Get-Date)" | Out-File $out -Encoding utf8
function Say($t) { $t | Tee-Object -FilePath $out -Append }

$usb = (& $adb devices | Select-String "`tdevice$" | Where-Object { $_.Line -notmatch ':' } | Select-Object -First 1)
if (-not $usb) {
  $list = (& $adb devices -l 2>&1 | Out-String).Trim()
  if ($list -match 'unauthorized') {
    Say "The phone is connected but has NOT allowed this PC yet. Unlock the phone and tap Allow on 'Allow USB debugging?' (tick 'Always allow'), then run this again."
  } else {
    Say 'No phone on USB. Plug it in, unlock it and allow USB debugging, then run this again.'
  }
  Say "`r`nWhat adb sees:`r`n$list"
  exit 1
}
$serial = $usb.Line -replace "`tdevice$", ''
Say "USB phone: $serial"

$ipInfo = (& $adb -s $serial shell ip -f inet addr show wlan0 2>&1 | Out-String)
$m = [regex]::Match($ipInfo, 'inet (\d+\.\d+\.\d+\.\d+)')
if (-not $m.Success) { Say "The phone has no Wi-Fi address. Turn its Wi-Fi on.`r`n$ipInfo"; exit 1 }
$phoneIp = $m.Groups[1].Value
Say "Phone Wi-Fi address: $phoneIp"
$pcIps = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' } | ForEach-Object { "$($_.IPAddress) ($($_.InterfaceAlias))" }) -join ', '
Say "PC addresses: $pcIps"

$ping = (& $adb -s $serial shell ping -c 2 -W 2 192.168.18.79 2>&1 | Out-String)
if ($ping -match '[12] received') { Say 'Phone -> PC (192.168.18.79) ping: OK' } else { Say 'Phone -> PC (192.168.18.79) ping: no answer (Windows often ignores ping; this alone is not a problem)' }
$back = Test-Connection -ComputerName $phoneIp -Count 2 -Quiet
Say "PC -> phone ($phoneIp) ping: $(if ($back) { 'OK' } else { 'NO ANSWER' })"

& $adb -s $serial tcpip 5555 2>&1 | Out-Null
Start-Sleep -Seconds 3
$conn = (& $adb connect "${phoneIp}:5555" 2>&1 | Out-String).Trim()
Say "adb connect ${phoneIp}:5555 -> $conn"
Start-Sleep -Seconds 2
Say "`r`nDevices now:"
Say ((& $adb devices -l 2>&1 | Out-String).Trim())
if ($conn -match 'connected to') { Say "`r`nWIRELESS OK - you can unplug the cable." } elseif ($conn -match 'authenticate|unauthorized') { Say "`r`nWIRELESS NOT CONNECTED - the phone has not allowed this PC yet. Tap Allow on the phone, then run this again." }
else { Say "`r`nWIRELESS NOT CONNECTED - phone and PC cannot see each other on this Wi-Fi." }
