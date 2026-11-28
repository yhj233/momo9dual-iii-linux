$ErrorActionPreference = 'Continue'

function Say($m) { Write-Host $m }

$admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $admin) {
    Say "!! Need administrator. Right-click mount_sd.bat -> Run as administrator"
    Read-Host "Press Enter to exit"
    exit 1
}

# ---- 1. locate the SD card disk ----
$part = Get-Partition | Where-Object { $_.DriveLetter -eq 'G' } | Select-Object -First 1
if (-not $part) {
    $part = Get-Partition | Where-Object { $_.DriveLetter -eq 'J' } | Select-Object -First 1
}
if (-not $part) {
    $part = Get-Partition | Where-Object { ([math]::Round($_.Size / 1MB)) -eq 16 } | Select-Object -First 1
}
if (-not $part) {
    Say "!! SD card partition not found (looked for G: / J: / 16MB)."
    Get-Disk | Select-Object Number, FriendlyName, Size, BusType | Format-Table -AutoSize
    Read-Host "Press Enter to exit"
    exit 1
}

$disk = $part.DiskNumber
Say "== SD card found: Disk $disk =="
Get-Disk -Number $disk | Select-Object Number, FriendlyName, Size, BusType, IsOffline, IsReadOnly | Format-List

# ---- 2. clean stale attach ----
Say "-- unmount stale attach --"
wsl --unmount "\\.\PHYSICALDRIVE$disk" 2>&1 | Out-String | Write-Host

# ---- 3. release volumes held by Windows ----
Say "-- remove drive letters to release the disk --"
foreach ($p in (Get-Partition -DiskNumber $disk)) {
    if ($p.DriveLetter) {
        Say ("   remove {0}: (partition {1})" -f $p.DriveLetter, $p.PartitionNumber)
        try {
            $ap = ('{0}:\' -f $p.DriveLetter)
            Remove-PartitionAccessPath -DiskNumber $disk -PartitionNumber $p.PartitionNumber -AccessPath $ap -ErrorAction Stop
        } catch {
            Say ("     failed: " + $_.Exception.Message)
        }
    }
}
Start-Sleep -Seconds 2

# ---- 4. attach to WSL2, staged retries ----
$ok = $false

Say "-- attempt 1: wsl --mount --bare --"
wsl --mount "\\.\PHYSICALDRIVE$disk" --bare 2>&1 | Out-String | Write-Host
if ($LASTEXITCODE -eq 0) { $ok = $true }

if (-not $ok) {
    Say "-- attempt 2: set disk offline, then --bare --"
    try { Set-Disk -Number $disk -IsOffline $true -ErrorAction Stop } catch { Say ("     set offline failed: " + $_.Exception.Message) }
    Start-Sleep -Seconds 1
    wsl --mount "\\.\PHYSICALDRIVE$disk" --bare 2>&1 | Out-String | Write-Host
    if ($LASTEXITCODE -eq 0) { $ok = $true }
}

if (-not $ok) {
    Say "-- attempt 3: attach partition 2 as ext4 --"
    try { Set-Disk -Number $disk -IsOffline $false -ErrorAction Stop } catch { }
    Start-Sleep -Seconds 1
    wsl --mount "\\.\PHYSICALDRIVE$disk" --partition 2 --type ext4 2>&1 | Out-String | Write-Host
    if ($LASTEXITCODE -eq 0) { $ok = $true }
}

# ---- 5. verify ----
Say ""
if ($ok) {
    Say "== attach OK. block devices inside WSL2: =="
    wsl -d Ubuntu -u root -e bash -lc "lsblk -o NAME,SIZE,FSTYPE,LABEL | grep -v loop" 2>&1 | Out-String | Write-Host
    Say ""
    Say "DONE_ATTACH_OK"
} else {
    Say "== attach FAILED =="
    Say "-- restoring drive letters so the card stays usable --"
    try { Add-PartitionAccessPath -DiskNumber $disk -PartitionNumber 1 -AccessPath 'G:\' -ErrorAction Stop } catch { Say ("   G: restore failed: " + $_.Exception.Message) }
    try { Add-PartitionAccessPath -DiskNumber $disk -PartitionNumber 2 -AccessPath 'J:\' -ErrorAction Stop } catch { Say ("   J: restore failed: " + $_.Exception.Message) }
    wsl -l -v 2>&1 | Out-String | Write-Host
    Say "DONE_ATTACH_FAIL"
}
Say ""
Say "Keep this window open. Press Enter to close."
Read-Host
