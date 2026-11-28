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
    $sp.Open(); Start-Sleep -Milliseconds 300
    $sp.ReadExisting() | Out-Null
    $sp.Write("`r"); Grab 1 | Out-Null
    $cmds = @(
        'echo ===NETIFACES===',
        'ls /sys/class/net/',
        'echo ===MODULE===',
        'ls -d /sys/module/r8188eu 2>&1',
        'echo ===TRY_INSMOD===',
        'insmod /root/r8188eu.ko 2>&1; echo INSMOD_RC=$?',
        'sleep 3; ls /sys/class/net/',
        'echo ===DMESG===',
        'dmesg | tail -15',
        'echo ===END==='
    )
    foreach ($c in $cmds) {
        $sp.Write($c + "`r"); $out += "[CMD] " + $c
        if ($c -match '^sleep') { $out += Grab 6 } else { $out += Grab 3 }
    }
    $sp.Close()
} catch { $out += "ERR=" + $_.Exception.Message; if ($sp.IsOpen) { $sp.Close() } }
$out -join "`n"
