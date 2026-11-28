$ErrorActionPreference = 'Continue'
$outFile = 'C:\Users\USER\WorkBuddy\2026-11-20-19-12-22\images\serial_probe_out.txt'
$sb = New-Object System.Text.StringBuilder

# find the g_serial port (gadget VID_0525 PID_A4A7)
$portName = $null
for ($i = 1; $i -le 40; $i++) {
    $d = Get-PnpDevice -Class Ports -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -like '*VID_0525*PID_A4A7*' -and $_.Status -eq 'OK' } | Select-Object -First 1
    if ($d) {
        $m = [regex]::Match([string]$d.FriendlyName, 'COM(\d+)')
        if ($m.Success) { $portName = 'COM' + $m.Groups[1].Value }
        break
    }
    Start-Sleep -Seconds 3
}
if (-not $portName) { $portName = 'COM62' }
[void]$sb.Append("PORT=[$portName]`r`n")

$sp = New-Object System.IO.Ports.SerialPort
$sp.PortName = $portName
$sp.BaudRate = 115200
$sp.DataBits = 8
$sp.Parity = [System.IO.Ports.Parity]::None
$sp.StopBits = [System.IO.Ports.StopBits]::One
$sp.ReadTimeout = 500
$sp.WriteTimeout = 3000

function Drain([int]$ms) {
    $deadline = (Get-Date).AddMilliseconds($ms)
    $acc = ''
    while ((Get-Date) -lt $deadline) {
        try {
            $b = New-Object byte[] 16384
            $c = $sp.Read($b, 0, $b.Length)
            if ($c -gt 0) { $acc += [System.Text.Encoding]::UTF8.GetString($b, 0, $c) }
        } catch { }
    }
    return $acc
}
function Cmd([string]$c, [int]$waitMs) {
    [void]$sb.Append("`n### CMD: $c`n")
    $sp.Write($c); $sp.Write([char]13)
    [void]$sb.Append((Drain $waitMs))
}

try {
    $sp.Open()
    # wait for login prompt up to 120s
    $logged = $false
    for ($i = 1; $i -le 40; $i++) {
        $sp.Write([char]13)
        $r = Drain 1500
        if ($r) { [void]$sb.Append($r) }
        if ($r -match 'login:') {
            $sp.Write('root'); $sp.Write([char]13); Start-Sleep -Milliseconds 900
            $r2 = Drain 1500; [void]$sb.Append($r2)
            $sp.Write("$env:A23_PASS"); $sp.Write([char]13); Start-Sleep -Milliseconds 1500
            $r3 = Drain 2500; [void]$sb.Append($r3)
            if ($r3 -match 'root@|#') { $logged = $true; break }
        }
        if ($r -match 'root@') { $logged = $true; break }
    }
    [void]$sb.Append("`nLOGGED=$logged`n")
    if (-not $logged) {
        # maybe already logged in / shell ready, just try commands
        Cmd 'echo PROBE' 1200
    }
    Cmd 'echo ===TOUCH_DEV===; ls -l /dev/input/; echo ---; cat /proc/bus/input/devices | grep -A4 -i "silead\|touch"' 2000
    Cmd 'echo ===DMESG_TOUCH===; dmesg | grep -iE "silead|gsl|touch|i2c" | tail -40' 2200
    Cmd 'echo ===REG===; for r in /sys/class/regulator/regulator.*; do n=$(cat $r/name 2>/dev/null); [ "$n" = "vcc-touchscreen" ] && echo "vcc-touchscreen state=$(cat $r/state)"; done' 1500
    Cmd 'echo ===I2CDEV===; ls /sys/bus/i2c/devices/' 1200
    $sp.Close()
} catch {
    [void]$sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
