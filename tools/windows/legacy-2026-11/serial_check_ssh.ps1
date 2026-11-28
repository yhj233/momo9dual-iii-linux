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
        'echo ===SSHD===',
        'ps aux | grep sshd | grep -v grep',
        'systemctl status ssh.service --no-pager 2>&1 | tail -8',
        'echo ===HOSTKEYS===',
        'ls -l /etc/ssh/ssh_host_*key 2>&1 | head',
        'echo ===PORTS===',
        'ss -tlnp 2>/dev/null | grep :22 || netstat -tlnp 2>/dev/null | grep :22',
        'echo ===AUTHKEYS===',
        'wc -l /root/.ssh/authorized_keys 2>&1',
        'echo ===END==='
    )
    foreach ($c in $cmds) {
        $sp.Write($c + "`r"); $out += "[CMD] " + $c; $out += Grab 2
    }
    $sp.Close()
} catch { $out += "ERR=" + $_.Exception.Message; if ($sp.IsOpen) { $sp.Close() } }
$out -join "`n"
