# Force Windows to bind the A23 RNDIS gadget (VID_0525&PID_A4A2) to the
# built-in Remote NDIS driver instead of usbser.inf. Must run as admin.
$ErrorActionPreference = 'Continue'
$log = 'C:\Users\USER\WorkBuddy\2026-11-20-19-12-22\images\usb_fix.log'
"=== $(Get-Date -Format o) ===" | Set-Content -Path $log -Encoding ASCII
function L { param([string]$m) Add-Content -Path $log -Value $m -Encoding ASCII }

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
$infPath = Join-Path $env:TEMP 'a23_rndis.inf'
$infText | Set-Content -Path $infPath -Encoding ASCII
L "INF=$infPath"

$r = & pnputil /add-driver $infPath /install 2>&1
L ("pnputil: " + ($r -join ' | '))

Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class DevInstFix {
  [DllImport("setupapi.dll", CharSet=CharSet.Unicode, SetLastError=true)]
  public static extern bool UpdateDriverForPlugAndPlayDevices(
    IntPtr hwnd, string hwid, string infPath, uint flags, out bool reboot);
}
'@ -ErrorAction SilentlyContinue

$hwid = 'USB\VID_0525&PID_A4A2'
$reboot = $false
try {
  $ok = [DevInstFix]::UpdateDriverForPlugAndPlayDevices([IntPtr]::Zero, $hwid, $infPath, 0x5, [ref]$reboot)
  $err = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
  L "UpdateDriver ok=$ok err=$err reboot=$reboot"
} catch { L "UpdateDriver EX: $($_.Exception.Message)" }

Start-Sleep -Seconds 4

$dev = Get-PnpDevice -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like '*VID_0525&PID_A4A2*' } | Select-Object -First 1
if ($dev) {
  L "Device Class=$($dev.Class) Name=$($dev.FriendlyName) Status=$($dev.Status)"
  $drv = Get-PnpDeviceProperty -InstanceId $dev.InstanceId -KeyName 'DEVPKEY_Device_DriverInfPath' -ErrorAction SilentlyContinue
  L "DriverInf=$($drv.Data)"
} else { L 'Device instance not found' }

$ad = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceDescription -match 'RNDIS|A23' -or $_.DeviceID -match '0525' } | Select-Object -First 1
if ($ad) {
  L "Adapter=$($ad.Name) Desc=$($ad.InterfaceDescription) Status=$($ad.Status) Idx=$($ad.ifIndex)"
  $existing = Get-NetIPAddress -InterfaceIndex $ad.ifIndex -IPAddress 192.168.7.1 -ErrorAction SilentlyContinue
  if (-not $existing) {
    New-NetIPAddress -InterfaceIndex $ad.ifIndex -IPAddress 192.168.7.1 -PrefixLength 24 -ErrorAction SilentlyContinue | Out-Null
    L 'IP 192.168.7.1/24 assigned'
  }
} else { L 'No RNDIS adapter found yet' }

L 'DONE'
