import base64, os

BASE = os.path.dirname(os.path.abspath(__file__))

def b64_of(path):
    return base64.b64encode(open(path, 'rb').read()).decode()

dtb_b64 = b64_of(os.path.join(BASE, 'ts_fixed.dtb'))
CHUNK = 700
chunks = [dtb_b64[i:i+CHUNK] for i in range(0, len(dtb_b64), CHUNK)]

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
    Cmd 'rm -f /tmp/d2.b64; echo CLEAN' 700
"""

lines = [head]
for ch in chunks:
    lines.append("    Raw 'echo -n %s >> /tmp/d2.b64' 620\n" % ch)
lines.append("    Cmd 'wc -c /tmp/d2.b64' 900\n")

tail = r"""    Cmd 'base64 -d /tmp/d2.b64 > /tmp/new.dtb; md5sum /tmp/new.dtb' 1800
    $sp.Close()
} catch {
    [void]$sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
"""
lines.append(tail)

outp = os.path.join(BASE, 'serial_dtb.ps1')
open(outp, 'w', encoding='utf-8', newline='\r\n').write(''.join(lines))
print('chunks', len(chunks), 'b64', len(dtb_b64))
