$ErrorActionPreference = 'Continue'
$port = 'COM64'
$outFile = 'C:\Users\USER\WorkBuddy\2026-11-20-19-12-22\images\serial_probe_out.txt'

$sp = New-Object System.IO.Ports.SerialPort
$sp.PortName = $port
$sp.BaudRate = 115200
$sp.DataBits = 8
$sp.Parity = [System.IO.Ports.Parity]::None
$sp.StopBits = [System.IO.Ports.StopBits]::One
$sp.ReadTimeout = 500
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

function Send([string]$s, [int]$waitMs) {
    $sp.Write($s)
    $sp.Write([char]13)
    Drain $waitMs
}

function Cmd([string]$c, [int]$waitMs) {
    [void]$sb.Append("`n### CMD: $c`n")
    Send $c $waitMs
}

try {
    $sp.Open()
    Drain 500
    Send '' 1200

    # try login
    Send 'root' 900
    Send "$env:A23_PASS" 1400
    Send '' 600
    Cmd 'echo === MARK_START ===; id; uptime' 1000

    Cmd 'cat /sys/class/backlight/backlight/brightness; cat /sys/class/backlight/backlight/actual_brightness' 900
    Cmd 'echo 10 > /sys/class/backlight/backlight/brightness; cat /sys/class/backlight/backlight/brightness' 900

    Cmd 'dmesg | grep -iE "silead|gsl|touch|gsl1680" | tail -30' 1500
    Cmd 'ls -l /sys/bus/i2c/devices/ 2>/dev/null' 1000
    Cmd 'cat /sys/bus/i2c/devices/i2c-0/name 2>/dev/null; ls -l /lib/firmware/silead/ 2>/dev/null' 1000
    Cmd 'grep -E "Name=|Handlers=" /proc/bus/input/devices' 1200

    $sp.Close()
} catch {
    [void]$sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}

[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
