$ErrorActionPreference = 'Continue'
$portName = 'COM62'
$outFile = 'C:\Users\USER\WorkBuddy\2026-11-20-19-12-22\images\serial_probe_out.txt'
$sb = New-Object System.Text.StringBuilder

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
    [void]$sb.Append("`r`n### CMD: $c`r`n")
    $sp.Write($c); $sp.Write([char]13)
    [void]$sb.Append((Drain $waitMs))
}

try {
    $sp.Open()
    $logged = $false
    for ($i = 1; $i -le 30; $i++) {
        $sp.Write([char]13)
        $r = Drain 1600
        if ($r) { [void]$sb.Append($r) }
        if ($r -match 'login:') {
            $sp.Write('root'); $sp.Write([char]13); Start-Sleep -Milliseconds 900
            [void]$sb.Append((Drain 1500))
            $sp.Write("$env:A23_PASS"); $sp.Write([char]13); Start-Sleep -Milliseconds 1600
            $r3 = Drain 2500
            [void]$sb.Append($r3)
            if ($r3 -match 'root@') { $logged = $true; break }
        }
        if ($r -match 'root@') { $logged = $true; break }
    }
    [void]$sb.Append("`r`nLOGGED=$logged`r`n")
    if (-not $logged) { Cmd 'echo PROBE' 1500 }
    Cmd 'echo ===INPUT===; cat /proc/bus/input/devices | grep -iE -A3 "silead|touch"' 2000
    Cmd 'echo ===DEVINPUT===; ls /dev/input/ 2>&1' 1300
    Cmd 'echo ===DMESG===; dmesg | grep -iE "silead|gsl|touchscreen|i2c-0|Goodix" | tail -30' 2200
    Cmd 'echo ===REG===; for r in /sys/class/regulator/regulator.*; do n=$(cat $r/name 2>/dev/null); if [ "$n" = "vcc-touchscreen" ]; then echo "state=$(cat $r/state)"; fi; done' 1600
    Cmd 'echo ===I2CDEVS===; ls /sys/bus/i2c/devices/' 1400
    $sp.Close()
} catch {
    [void]$sb.Append("`r`nERR=" + $_.Exception.Message + "`r`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
