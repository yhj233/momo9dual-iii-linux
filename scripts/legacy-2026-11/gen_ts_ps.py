import io

b = open('/tmp/ts_b64.txt').read().strip()
chunks = [b[i:i + 400] for i in range(0, len(b), 400)]

head = r"""$ErrorActionPreference = 'Continue'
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
    $sp.Write($c)
    $sp.Write([char]13)
    Drain $waitMs
}
try {
    $sp.Open()
    Drain 600
    Cmd 'rm -f /tmp/t.b64; echo STAGE1' 700
"""

lines = [head]
for ch in chunks:
    lines.append("    Cmd 'echo -n %s >> /tmp/t.b64' 420\n" % ch)

tail = r"""    Cmd 'wc -c /tmp/t.b64; base64 -d /tmp/t.b64 > /tmp/tsp.py; echo DECODED; wc -l /tmp/tsp.py' 1500
    Cmd 'python3 /tmp/tsp.py' 30000
    $sp.Close()
} catch {
    [void]$sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
"""
lines.append(tail)

open('C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/images/serial_ts.ps1', 'w', encoding='utf-8', newline='\r\n').write(''.join(lines))
print('chunks', len(chunks), 'total_b64', len(b))
