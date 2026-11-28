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
function Raw([string]$c, [int]$waitMs) {
    $sp.Write($c)
    $sp.Write([char]13)
    Drain $waitMs
}
function Cmd([string]$c, [int]$waitMs) {
    [void]$sb.Append("`n### CMD: $c`n")
    Raw $c $waitMs
}

try {
    $sp.Open()
    Drain 1500
    # wait for login prompt
    for ($i = 0; $i -lt 25; $i++) {
        Raw '' 1000
        Raw 'root' 700
        Raw "$env:A23_PASS" 1300
        Raw '' 800
        [void]$sb.Append("`n--- attempt $i ---`n")
        Raw 'echo LOGIN_PROBE' 1200
        if ($sb.ToString() -match 'LOGIN_PROBE\s') { break }
    }

    Cmd 'uptime; echo ---' 1000
    Cmd 'dmesg | grep -iE "silead|gsl1680" | tail -10' 1500
    Cmd 'grep -E "Name=|Handlers=" /proc/bus/input/devices' 1400
    Cmd 'cat /sys/class/backlight/backlight/brightness' 900
    Cmd 'rc-service silead-reprobe status 2>&1 | head -3; rc-service keep-backlight status 2>&1 | head -3' 1600
    $sp.Close()
} catch {
    [void]$sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
