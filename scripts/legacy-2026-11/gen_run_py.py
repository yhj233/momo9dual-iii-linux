import os
import base64, os, sys

BASE = os.path.dirname(os.path.abspath(__file__))
src = sys.argv[1] if len(sys.argv) > 1 else 'ts_absinfo.py'
remote = sys.argv[2] if len(sys.argv) > 2 else '/tmp/x.py'
waitrun = int(sys.argv[3]) if len(sys.argv) > 3 else 12000
outps = sys.argv[4] if len(sys.argv) > 4 else 'serial_runpy.ps1'

b64 = base64.b64encode(open(os.path.join(BASE, src), 'rb').read()).decode()
CHUNK = 700
chunks = [b64[i:i+CHUNK] for i in range(0, len(b64), CHUNK)]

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
    Drain 600
    Raw '' 900
    Raw 'root' 700
    Raw os.environ.get("A23_PASS","") 1300
    Raw '' 600
    Cmd 'rm -f /tmp/x.b64; echo CLEAN_OK' 800
"""

lines = [head]
for ch in chunks:
    lines.append("    Raw 'echo -n %s >> /tmp/x.b64' 560\n" % ch)

tail = """    Cmd 'base64 -d /tmp/x.b64 > %s; wc -l %s' 1500
    Cmd 'python3 %s' %d
    $sp.Close()
} catch {
    [void]$sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
""" % (remote, remote, remote, waitrun)
lines.append(tail)

open(os.path.join(BASE, outps), 'w', encoding='utf-8', newline='\r\n').write(''.join(lines))
print('src', src, 'chunks', len(chunks), 'b64len', len(b64), '->', outps)
