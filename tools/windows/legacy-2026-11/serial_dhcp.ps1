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
        'echo ===DHCP===',
        'dhclient wlx007e0e0849e6 2>&1 | tail -3; echo DHCP_RC=$?',
        'echo ===IP===',
        'sleep 3; ip -4 addr show | grep inet',
        'echo ===DNS===',
        'getent hosts qq.com | head -2',
        'echo ===END==='
    )
    foreach ($c in $cmds) {
        $sp.Write($c + "`r"); $out += "[CMD] " + $c
        if ($c -match '^sleep') { $out += Grab 6 } else { $out += Grab 4 }
    }
    $sp.Close()
} catch { $out += "ERR=" + $_.Exception.Message; if ($sp.IsOpen) { $sp.Close() } }
$out -join "`n"
