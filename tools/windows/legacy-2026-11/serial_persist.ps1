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
    Drain 600
    Raw '' 900
    Raw 'root' 700
    Raw "$env:A23_PASS" 1300
    Raw '' 600
    Cmd 'mkdir -p /usr/local/bin; rm -f /tmp/p*.b64; echo PREP_OK' 1000
    Raw 'echo -n IyEvYmluL3NoCndoaWxlIHRydWU7IGRvCiAgZWNobyAxMCA+IC9zeXMvY2xhc3MvYmFja2xpZ2h0L2JhY2tsaWdodC9icmlnaHRuZXNzIDI+L2Rldi9udWxsCiAgc2xlZXAgMgpkb25lCg== >> /tmp/p0.b64' 560
    Cmd 'base64 -d /tmp/p0.b64 > /usr/local/bin/keep-backlight.sh; chmod +x /usr/local/bin/keep-backlight.sh; echo WROTE_0' 1400
    Raw 'echo -n IyEvc2Jpbi9vcGVucmMtcnVuCmRlc2NyaXB0aW9uPSJSZS1wcm9iZSBzaWxlYWQgdG91Y2hzY3JlZW4gYWZ0ZXIgcm9vdGZzIGlzIG1vdW50ZWQiCgpkZXBlbmQoKSB7CglhZnRlciBib290bWlzYwoJYmVmb3JlIHhvcmcKfQoKc3RhcnQoKSB7CgllYmVnaW4gIlJlLXByb2Jpbmcgc2lsZWFkIHRvdWNoc2NyZWVuIgoJaWYgWyAtZSAvc3lzL2J1cy9pMmMvZHJpdmVycy9zaWxlYWRfdHMvYmluZCBdOyB0aGVuCgkJZWNobyAwLTAwNDAgPiAvc3lzL2J1cy9pMmMvZHJpdmVycy9zaWxlYWRfdHMvdW5iaW5kIDI+L2Rldi9udWxsCgkJc2xlZXAgMQoJCWVjaG8gMC0wMDQwID4gL3N5cy9idXMvaTJjL2RyaXZlcnMvc2lsZWFkX3RzL2JpbmQgMj4vZGV2L251bGwKCWZpCglpPTAKCXdoaWxlIFsgJGkgLWx0IDE1IF07IGRvCgkJaWYgZ3JlcCAtcSBzaWxlYWRfdHMgL3N5cy9jbGFzcy9pbnB1dC9pbnB1dCovbmFtZSAyPi9kZXYvbnVsbDsgdGhlbgoJCQlicmVhawoJCWZpCgkJc2xlZXAgMQoJCWk9JCgoaSsxKSkKCWRvbmUKCWVlbmQg >> /tmp/p1.b64' 560
    Raw 'echo -n MAp9Cg== >> /tmp/p1.b64' 560
    Cmd 'base64 -d /tmp/p1.b64 > /etc/init.d/silead-reprobe; chmod +x /etc/init.d/silead-reprobe; echo WROTE_1' 1400
    Raw 'echo -n IyEvc2Jpbi9vcGVucmMtcnVuCmRlc2NyaXB0aW9uPSJLZWVwIGJhY2tsaWdodCBhdCBtYXhpbXVtIGJyaWdodG5lc3MiCgpkZXBlbmQoKSB7CglhZnRlciBtY2UKfQoKc3RhcnQoKSB7CgllYmVnaW4gIlN0YXJ0aW5nIGJhY2tsaWdodCBrZWVwZXIiCglzdGFydC1zdG9wLWRhZW1vbiAtLXN0YXJ0IC0tYmFja2dyb3VuZCAtLW1ha2UtcGlkZmlsZSAtLXBpZGZpbGUgL3J1bi9rZWVwLWJhY2tsaWdodC5waWQgLS1leGVjIC91c3IvbG9jYWwvYmluL2tlZXAtYmFja2xpZ2h0LnNoCgllZW5kICQ/Cn0KCnN0b3AoKSB7CgllYmVnaW4gIlN0b3BwaW5nIGJhY2tsaWdodCBrZWVwZXIiCglzdGFydC1zdG9wLWRhZW1vbiAtLXN0b3AgLS1waWRmaWxlIC9ydW4va2VlcC1iYWNrbGlnaHQucGlkCgllZW5kICQ/Cn0K >> /tmp/p2.b64' 560
    Cmd 'base64 -d /tmp/p2.b64 > /etc/init.d/keep-backlight; chmod +x /etc/init.d/keep-backlight; echo WROTE_2' 1400
    Cmd 'head -3 /usr/local/bin/keep-backlight.sh; echo ---; head -3 /etc/init.d/silead-reprobe' 1600
    Cmd 'rc-update add silead-reprobe default 2>&1; rc-update add keep-backlight default 2>&1' 1800
    Cmd 'rc-service keep-backlight start 2>&1; sleep 2; ps aux | grep keep-backlight | grep -v grep' 2200
    Cmd 'cat /sys/class/backlight/backlight/brightness' 1000
    Cmd 'ls -l /etc/runlevels/default/silead-reprobe /etc/runlevels/default/keep-backlight 2>&1' 1200
    $sp.Close()
} catch {
    [void]$sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
