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
        'echo ===FIND_PING_IN_OLDROOT===',
        'ls -l /.oldroot/bin/ping /.oldroot/usr/bin/ping /.oldroot/bin/busybox 2>&1',
        'echo ===COPY_PING===',
        'cp /.oldroot/bin/ping /usr/bin/ping 2>&1 && chmod 755 /usr/bin/ping && echo COPIED',
        'echo ===VERIFY_PING===',
        'command -v ping; ls -l /usr/bin/ping 2>&1',
        'echo ===END==='
    )
    foreach ($c in $cmds) {
        Grab 1 | Out-Null
        $sp.Write($c + "`r")
        $out += "[CMD] $c"
        $out += Grab 3
    }
    $sp.Close()
} catch { $out += "ERR=" + $_.Exception.Message; if ($sp.IsOpen) { $sp.Close() } }
$out -join "`n"
