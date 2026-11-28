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
    Grab 1 | Out-Null
    $sp.Write("`r"); Grab 1 | Out-Null
    # 单条命令+长等待，逐个抓，避免时序错乱
    $checks = @(
        @('ip -4 addr show | grep inet', 3),
        @('systemctl is-active lomiri.service a23-wifi.service ssh.service', 3),
        @('mount | grep " / " | head -1', 3),
        @('pidof lomiri', 2),
        @('getent hosts qq.com | head -1', 3),
        @('ss -tlnp 2>/dev/null | grep :22', 3)
    )
    foreach ($pair in $checks) {
        $cmd = $pair[0]; $wait = $pair[1]
        # drain
        Grab 1 | Out-Null
        $sp.Write($cmd + "`r")
        $r = Grab $wait
        $out += "[CMD] $cmd"
        $out += $r
    }
    $sp.Close()
} catch { $out += "ERR=" + $_.Exception.Message; if ($sp.IsOpen) { $sp.Close() } }
$out -join "`n"
