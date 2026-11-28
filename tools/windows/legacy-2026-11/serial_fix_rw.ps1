$sp = New-Object System.IO.Ports.SerialPort
$sp.PortName = "COM64"
$sp.BaudRate = 115200
$sp.Parity = [System.IO.Ports.Parity]::None
$sp.DataBits = 8
$sp.StopBits = [System.IO.Ports.StopBits]::One
$sp.ReadTimeout = 300
$sp.WriteTimeout = 1000
function Grab($sec) {
    $buf = ""
    $end = (Get-Date).AddSeconds($sec)
    while ((Get-Date) -lt $end) {
        try { $d = $sp.ReadExisting(); if ($d.Length -gt 0) { $buf += $d } } catch {}
        Start-Sleep -Milliseconds 80
    }
    return $buf
}
$out = @()
try {
    $sp.Open()
    Start-Sleep -Milliseconds 300
    $sp.ReadExisting() | Out-Null
    $sp.Write("`r"); Grab 1 | Out-Null
    $cmds = @(
        'echo ===STEP1_REMOUNT===',
        'mount -o remount,rw / 2>&1 && echo ROOT_RW_OK || echo ROOT_RW_FAIL',
        'mount | grep " / " | head -1',
        'touch /tmp/.rwtest && echo TMP_NOW_WRITABLE && rm -f /tmp/.rwtest',
        'echo ===STEP2_FSTAB_BACKUP===',
        'cp /etc/fstab /etc/fstab.bak-ro',
        'echo ===STEP3_WRITE_FSTAB===',
        'printf "%s\n" "/dev/mmcblk0p2 / ext4 rw,noatime,errors=remount-ro 0 1" "/dev/mmcblk0p1 /boot vfat defaults 0 0" "none /sys/kernel/debug debugfs defaults 0 0" > /etc/fstab',
        'cat /etc/fstab',
        'echo ===STEP4_CHECK===',
        'mount | grep " / " | head -1',
        'echo ===DONE==='
    )
    foreach ($c in $cmds) {
        $sp.Write($c + "`r")
        $out += "[CMD] " + $c
        $out += Grab 2
    }
    $sp.Close()
} catch { $out += "ERR=" + $_.Exception.Message; if ($sp.IsOpen) { $sp.Close() } }
$out -join "`n"
