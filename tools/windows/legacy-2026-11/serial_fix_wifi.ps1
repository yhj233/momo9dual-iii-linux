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
        'echo ===BACKUP===',
        'cp /usr/local/bin/wifi-autostart /usr/local/bin/wifi-autostart.bak-order',
        'echo ===PATCH_INSMOD_ORDER===',
        # 在 CONF 检查之后、等接口之前插入 insmod
        'sed -i "/^\[ -f \"\$CONF\" \]/a [ -d /sys/module/r8188eu ] || insmod /root/r8188eu.ko 2>/dev/null" /usr/local/bin/wifi-autostart',
        'head -15 /usr/local/bin/wifi-autostart',
        'echo ===RESTART_WIFI===',
        'systemctl reset-failed a23-wifi.service 2>&1',
        'systemctl start a23-wifi.service 2>&1; echo RC=$?',
        'echo ===WAIT===',
        'sleep 12; ip -4 addr show | grep inet',
        'echo ===STATUS===',
        'systemctl is-active a23-wifi.service',
        'echo ===END==='
    )
    foreach ($c in $cmds) {
        $sp.Write($c + "`r"); $out += "[CMD] " + $c
        if ($c -match '^sleep') { $out += Grab 15 } else { $out += Grab 3 }
    }
    $sp.Close()
} catch { $out += "ERR=" + $_.Exception.Message; if ($sp.IsOpen) { $sp.Close() } }
$out -join "`n"
