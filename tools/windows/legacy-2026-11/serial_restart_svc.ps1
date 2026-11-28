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
        'echo ===WIFI_START===',
        'systemctl start a23-wifi.service 2>&1; echo RC=$?',
        'echo ===WAIT_WIFI===',
        'sleep 10; ip -4 addr show | grep inet',
        'echo ===LOMIRI_START===',
        'systemctl start lomiri.service 2>&1; echo RC=$?',
        'echo ===WAIT_LOMIRI===',
        'sleep 12; systemctl is-active lomiri.service a23-wifi.service',
        'echo ===PROCS===',
        'ps aux | grep -iE lomiri | grep -v grep | head -5',
        'echo ===END==='
    )
    foreach ($c in $cmds) {
        $sp.Write($c + "`r")
        $out += "[CMD] " + $c
        if ($c -match '^sleep') { $out += Grab 16 } else { $out += Grab 3 }
    }
    $sp.Close()
} catch { $out += "ERR=" + $_.Exception.Message; if ($sp.IsOpen) { $sp.Close() } }
$out -join "`n"
