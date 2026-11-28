import os
import base64, os

BASE = os.path.dirname(os.path.abspath(__file__))

def b64_of(path):
    return base64.b64encode(open(path, 'rb').read()).decode()

fw_b64 = b64_of(os.path.join(BASE, 'fw', 'gsl1680-a082-q8-700.fw'))

CHUNK = 700
chunks = [fw_b64[i:i+CHUNK] for i in range(0, len(fw_b64), CHUNK)]

head = r"""$ErrorActionPreference = 'Continue'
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
$sp.DtrEnable = $true
$sp.RtsEnable = $true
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
    $sp.Write($c)
    $sp.Write([char]13)
    Drain $waitMs
}
function Raw([string]$c, [int]$waitMs) {
    $sp.Write($c)
    $sp.Write([char]13)
    Drain $waitMs
}
try {
    $sp.Open()
    Drain 600
    Raw '' 900
    Raw 'root' 800
    Raw os.environ.get("A23_PASS","") 1400
    Raw '' 600
    Cmd 'echo ===PREP===; mkdir -p /lib/firmware/silead; rm -f /tmp/f2.b64; echo CLEAN_OK' 1200
"""

lines = [head]
for ch in chunks:
    lines.append("    Raw 'echo -n %s >> /tmp/f2.b64' 560\n" % ch)
lines.append("    Cmd 'wc -c /tmp/f2.b64' 900\n")

tail = r"""    Cmd 'base64 -d /tmp/f2.b64 > /lib/firmware/silead/gsl1680-a082-q8-700.fw 2>/tmp/f2.err; echo DECODED; md5sum /lib/firmware/silead/gsl1680-a082-q8-700.fw; cat /tmp/f2.err' 2500
    Cmd 'ls -l /sys/bus/i2c/drivers/silead_ts/ 2>/dev/null' 1000
    Cmd 'echo --- UNBIND ---; echo 0-0040 > /sys/bus/i2c/drivers/silead_ts/unbind 2>&1; sleep 1; echo --- BIND ---; echo 0-0040 > /sys/bus/i2c/drivers/silead_ts/bind 2>&1; sleep 2; dmesg | tail -20' 4000
    Cmd 'grep -E "Name=|Handlers=" /proc/bus/input/devices' 1500
    $sp.Close()
} catch {
    [void]$sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
"""
lines.append(tail)

outp = os.path.join(BASE, 'serial_fw082.ps1')
open(outp, 'w', encoding='utf-8', newline='\r\n').write(''.join(lines))
print('chunks', len(chunks), 'b64len', len(fw_b64))
print('script', outp, os.path.getsize(outp))
