# Re-enumeration approach: drop the broken usbser-bound device node, let
# Windows re-match by exact hardware ID (our netrndis INF is already staged).
$ErrorActionPreference = 'Continue'
$log = 'C:\Users\USER\WorkBuddy\2026-11-20-19-12-22\images\usb_fix2.log'
"=== $(Get-Date -Format o) ===" | Set-Content -Path $log -Encoding ASCII
function L { param([string]$m) Add-Content -Path $log -Value $m -Encoding ASCII }

# 1. Re-stage the INF (idempotent)
$infPath = Join-Path $env:TEMP 'a23_rndis.inf'
if (-not (Test-Path $infPath)) {
  $infText = @'
[Version]
Signature="$Windows NT$"
Class=Net
ClassGuid={4d36e972-e325-11ce-bfc1-08002be10318}
Provider=%MSFT%
DriverVer=11/21/2026,1.0.0.0

[Manufacturer]
%MSFT%=Microsoft,NTamd64

[Microsoft.NTamd64]
%A23Rndis% = A23RNDIS.ndi, USB\VID_0525&PID_A4A2

[A23RNDIS.ndi]
include = netrndis.inf
needs = usbrndis6.ndi
AddReg = A23RNDIS.AddReg

[A23RNDIS.ndi.Services]
include = netrndis.inf
needs = usbrndis6.ndi.Services

[A23RNDIS.AddReg]
HKR, , RndisDeviceType, 0x00010001, 1

[Strings]
MSFT="Microsoft"
A23Rndis="A23 RNDIS Gadget"
'@
  $infText | Set-Content -Path $infPath -Encoding ASCII
}
$r = & pnputil /add-driver $infPath /install 2>&1
L ("STAGE: " + ($r -join ' | '))

# 2. Find current device instance
$dev = Get-PnpDevice -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like '*VID_0525&PID_A4A2*' } | Select-Object -First 1
if (-not $dev) { L 'NO_DEVICE'; L 'DONE'; exit }
$id = $dev.InstanceId
L "TARGET=$id Class=$($dev.Class)"

# 3. Remove the broken node (software enumeration entry only, safe)
$r = & pnputil /remove-device $id 2>&1
L ("REMOVE: " + ($r -join ' | '))
Start-Sleep -Seconds 2

# 4. Rescan all devices
$r = & pnputil /scan-devices 2>&1
L ("SCAN: " + ($r -join ' | '))
Start-Sleep -Seconds 5

# 5. Check result
$dev2 = Get-PnpDevice -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like '*VID_0525&PID_A4A2*' } | Select-Object -First 1
if ($dev2) {
  L "AFTER Class=$($dev2.Class) Name=$($dev2.FriendlyName) Status=$($dev2.Status) Id=$($dev2.InstanceId)"
  $drv = Get-PnpDeviceProperty -InstanceId $dev2.InstanceId -KeyName 'DEVPKEY_Device_DriverInfPath' -ErrorAction SilentlyContinue
  L "AFTER DriverInf=$($drv.Data)"
} else { L 'AFTER: device not present' }

$ad = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -match 'RNDIS|A23' -or $_.DeviceID -match '0525' } | Select-Object -First 1
if ($ad) {
  L "ADAPTER=$($ad.Name) Desc=$($ad.InterfaceDescription) Status=$($ad.Status) Idx=$($ad.ifIndex)"
  $existing = Get-NetIPAddress -InterfaceIndex $ad.ifIndex -IPAddress 192.168.7.1 -ErrorAction SilentlyContinue
  if (-not $existing) {
    New-NetIPAddress -InterfaceIndex $ad.ifIndex -IPAddress 192.168.7.1 -PrefixLength 24 -ErrorAction SilentlyContinue | Out-Null
    L 'IP=192.168.7.1/24 assigned'
  }
} else { L 'ADAPTER: none found' }

L 'DONE'
