$ErrorActionPreference = 'Continue'
$port = 'COM64'
$outFile = 'C:\Users\USER\WorkBuddy\2026-11-20-19-12-22\images\serial_probe_out.txt'
$sp = New-Object System.IO.Ports.SerialPort
$sp.PortName = $port
$sp.BaudRate = 115200
$sp.DataBits = 8
$sp.Parity = [System.IO.Ports.Parity]::None
$sp.StopBits = [System.IO.Ports.StopBits]::One
$sp.ReadTimeout = 600
$sp.WriteTimeout = 3000
$sb = New-Object System.Text.StringBuilder

function Drain([int]$ms) {
    $deadline = (Get-Date).AddMilliseconds($ms)
    while ((Get-Date) -lt $deadline) {
        try {
            $b = New-Object byte[] 16384
            $c = $sp.Read($b, 0, $b.Length)
            if ($c -gt 0) { [void]$sb.Append([System.Text.Encoding]::UTF8.GetString($b, 0, $c)) }
        } catch { }
    }
}
function Cmd([string]$c, [int]$waitMs) {
    [void]$sb.Append("`n### CMD: $c`n")
    $sp.Write($c); $sp.Write([char]13); Drain $waitMs
}

try {
    $sp.Open()
    Drain 400
    Cmd 'echo ===UP===; uname -a; uptime' 1200
    Cmd 'echo ===INDEV===; ls -l /dev/input/ 2>&1' 1000
    Cmd 'echo ===TOOLS===; for t in evtest python3 python busybox od hexdump xinput xset; do printf "%s=%s " "$t" "$(command -v $t || echo NO)"; done; echo' 1500
    Cmd 'echo ===PROCDEV===; grep -A5 -i "silead\|gsl" /proc/bus/input/devices 2>&1 | head -40' 1200
    Cmd 'echo ===DTSIZE===; D=/sys/firmware/devicetree/base/soc@1c00000/i2c@1c2ac00/touchscreen@0; ls $D 2>&1; echo "---"; for f in touchscreen-size-x touchscreen-size-y; do printf "%s: " $f; od -An -d -w4 $D/$f 2>&1; done' 1500
    Cmd 'echo ===XORG===; ls /etc/X11/xorg.conf.d/ 2>&1; echo ---; cat /etc/X11/xorg.conf.d/*.conf 2>&1' 1500
    Cmd 'echo ===SVC===; rc-status default 2>&1 | head -40; echo ---; ls /etc/init.d/ | grep -i -E "keep|silead"' 1500
    $sp.Close()
} catch {
    [void]$sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
Write-Output ("captured " + $sb.Length + " chars")
