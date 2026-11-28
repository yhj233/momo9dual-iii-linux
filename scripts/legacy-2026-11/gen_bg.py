import os
import base64, os, sys

BASE = os.path.dirname(os.path.abspath(__file__))
src = sys.argv[1]
remote = sys.argv[2]
outps = sys.argv[3]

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
    Cmd 'rm -f /tmp/c.b64 /tmp/tscap.out; echo CLEAN_OK' 900
"""

lines = [head]
for ch in chunks:
    lines.append("    Raw 'echo -n %s >> /tmp/c.b64' 560\n" % ch)

tail = """    Cmd 'base64 -d /tmp/c.b64 > {remote}; wc -l {remote}' 1400
    Cmd 'pkill -f tscap.py 2>/dev/null; nohup python3 {remote} > /tmp/tscap.out 2>&1 & echo LAUNCHED; sleep 2; ps aux | grep tscap | grep -v grep' 2500
    $sp.Close()
}} catch {{
    [void]$sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) {{ $sp.Close() }}
}}
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
""".format(remote=remote)
lines.append(tail)

open(os.path.join(BASE, outps), 'w', encoding='utf-8', newline='\r\n').write(''.join(lines))
print('src', src, 'chunks', len(chunks), '->', outps)
