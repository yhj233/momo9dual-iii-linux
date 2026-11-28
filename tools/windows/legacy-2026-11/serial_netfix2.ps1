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
    $sp.Open(); Start-Sleep -Milliseconds 400
    # drain stale output
    Grab 3 | Out-Null
    # send several CR to flush any pending command, then re-login if needed
    $sp.Write("`r`r"); Grab 2 | Out-Null
    $sp.Write("echo PROBE_$((Get-Random))`r")
    $probe = Grab 2
    $out += "[PROBE] " + ($probe -replace "`r","" -replace "`n"," ")
    if ($probe -notmatch "PROBE_") {
        # need login
        $sp.Write("root`r"); Grab 1 | Out-Null
        $sp.Write("$env:A23_PASS`r"); Grab 2 | Out-Null
        $sp.Write("`r"); Grab 1 | Out-Null
    }
    # clean session now; run checks one at a time
    $checks = @(
        'echo PING_PATH=$(command -v ping)',
        'ls -l /usr/bin/ping /bin/ping 2>&1',
        'ip -4 addr show | grep inet',
        'dhclient -r wlx007e0e0849e6 2>/dev/null; sleep 1; dhclient wlx007e0e0849e6 2>&1 | tail -2',
        'ip -4 addr show | grep inet',
        'getent hosts qq.com | head -1'
    )
    foreach ($cmd in $checks) {
        Grab 1 | Out-Null
        $sp.Write($cmd + "`r")
        $out += "[CMD] $cmd"
        $out += Grab 4
    }
    $sp.Close()
} catch { $out += "ERR=" + $_.Exception.Message; if ($sp.IsOpen) { $sp.Close() } }
$out -join "`n"
