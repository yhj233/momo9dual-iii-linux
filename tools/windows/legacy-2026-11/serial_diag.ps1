$ErrorActionPreference = "Continue"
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
    Start-Sleep -Milliseconds 400
    $sp.ReadExisting() | Out-Null

    # 唤醒 shell（若会话还在）
    $sp.Write("`r")
    $out += "[WAKE] " + (Grab 1)

    # 一系列诊断命令，全部单引号避免 PowerShell 展开 $
    $cmds = @(
        'echo ===MARK_START===',
        'echo PID1=$(cat /proc/1/comm)',
        'cat /etc/debian_version; hostname; uname -r',
        'echo ---SERVICES---',
        'systemctl is-active lomiri.service a23-wifi.service ssh.service 2>&1',
        'echo ---LOMIRI_PROC---',
        'ps aux | grep -iE lomiri | grep -v grep | head -5',
        'echo ---NET---',
        'ip -4 addr show | grep inet',
        'echo ---DRI---',
        'ls -l /dev/dri/ 2>&1',
        'echo ---LOMIRI_STATUS---',
        'systemctl status lomiri.service --no-pager 2>&1 | head -20',
        'echo ===MARK_END==='
    )
    foreach ($c in $cmds) {
        $sp.Write($c + "`r")
        $out += "[CMD] " + $c
        $out += Grab 2
    }
    $sp.Close()
} catch {
    $out += "ERR=" + $_.Exception.Message
    if ($sp.IsOpen) { $sp.Close() }
}
$out -join "`n"
