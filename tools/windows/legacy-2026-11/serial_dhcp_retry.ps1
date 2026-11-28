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
    Grab 2 | Out-Null
    $sp.Write("echo PROBEOK`r"); Grab 1 | Out-Null
    $cmds = @(
        'echo ===PING_TEST===',
        'ping -c 1 -W 2 223.5.5.5 2>&1 | tail -2',
        'echo ===DHCP===',
        'dhclient wlx007e0e0849e6 2>&1 | tail -3; echo RC=$?',
        'echo ===IP===',
        'ip -4 addr show | grep inet',
        'echo ===DNS===',
        'getent hosts qq.com | head -1',
        'echo ===END==='
    )
    foreach ($c in $cmds) {
        Grab 1 | Out-Null
        $sp.Write($c + "`r")
        $out += "[CMD] $c"
        if ($c -match '^dhclient') { $out += Grab 12 } else { $out += Grab 4 }
    }
    $sp.Close()
} catch { $out += "ERR=" + $_.Exception.Message; if ($sp.IsOpen) { $sp.Close() } }
$out -join "`n"
