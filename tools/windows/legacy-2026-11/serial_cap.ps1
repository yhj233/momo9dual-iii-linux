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
    Cmd 'rm -f /tmp/c.b64 /tmp/tscap.out; echo CLEAN_OK' 900
    Raw 'echo -n aW1wb3J0IHN0cnVjdCwgb3MsIHRpbWUsIHNlbGVjdAoKZmQgPSBvcy5vcGVuKCcvZGV2L2lucHV0L2V2ZW50MicsIG9zLk9fUkRPTkxZKQplbmQgPSB0aW1lLnRpbWUoKSArIDEwMAp4ID0geSA9IE5vbmUKbW54ID0gbW55ID0gOTk5OTkKbXh4ID0gbXh5ID0gLTEKcHRzID0gW10KcmF3ID0gYicnCgp3aGlsZSB0aW1lLnRpbWUoKSA8IGVuZDoKICAgIHIsIF8sIF8gPSBzZWxlY3Quc2VsZWN0KFtmZF0sIFtdLCBbXSwgMC41KQogICAgaWYgbm90IHI6CiAgICAgICAgY29udGludWUKICAgIGQgPSBvcy5yZWFkKGZkLCAxNiAqIDY0KQogICAgcmF3ICs9IGQKICAgIHdoaWxlIGxlbihyYXcpID49IDE2OgogICAgICAgIGV2ID0gcmF3WzoxNl0KICAgICAgICByYXcgPSByYXdbMTY6XQogICAgICAgIHMsIHVzLCB0LCBjLCB2ID0gc3RydWN0LnVucGFjaygnSUlISGknLCBldikKICAgICAgICBpZiB0ID09IDMgYW5kIGMgPT0gMHgzNToKICAgICAgICAgICAgeCA9IHYKICAgICAgICBlbGlmIHQgPT0gMyBhbmQgYyA9PSAweDM2Ogog >> /tmp/c.b64' 560
    Raw 'echo -n ICAgICAgICAgICB5ID0gdgogICAgICAgIGVsaWYgdCA9PSAxIGFuZCBjID09IDB4MTRhIGFuZCB2ID09IDE6CiAgICAgICAgICAgIGlmIHggaXMgbm90IE5vbmUgYW5kIHkgaXMgbm90IE5vbmU6CiAgICAgICAgICAgICAgICBwdHMuYXBwZW5kKCh4LCB5KSkKICAgICAgICAgICAgICAgIGlmIHggPCBtbng6IG1ueCA9IHgKICAgICAgICAgICAgICAgIGlmIHggPiBteHg6IG14eCA9IHgKICAgICAgICAgICAgICAgIGlmIHkgPCBtbnk6IG1ueSA9IHkKICAgICAgICAgICAgICAgIGlmIHkgPiBteHk6IG14eSA9IHkKCnRyeToKICAgIGNhbm55ID0gc29ydGVkKHNldChwWzBdIGZvciBwIGluIHB0cykpCiAgICBjYW55b24gPSBzb3J0ZWQoc2V0KHBbMV0gZm9yIHAgaW4gcHRzKSkKZXhjZXB0IEV4Y2VwdGlvbjoKICAgIGNhbm55ID0gY2FueW9uID0gW10KCnByaW50KCc9PT0gVFNDQVAgUkVTVUxUID09PScpCnByaW50KCdQT0lOVFMgJWQnICUgbGVuKHB0cykpCmZvciBwIGluIHB0c1s6NjBdOgogICAgcHJpbnQoJ1QgJWQgJWQn >> /tmp/c.b64' 560
    Raw 'echo -n ICUgcCkKcHJpbnQoJ1hSQU5HRSAlZCAlZCcgJSAobW54LCBteHgpKQpwcmludCgnWVJBTkdFICVkICVkJyAlIChtbnksIG14eSkpCnByaW50KCdYVU5JUSAlZCcgJSBsZW4oY2FubnkpKQpwcmludCgnWVVOSVEgJWQnICUgbGVuKGNhbnlvbikpCmlmIGNhbm55OgogICAgcHJpbnQoJ1hNSU41JywgY2FubnlbOjVdKQogICAgcHJpbnQoJ1hNQVg1JywgY2FubnlbLTU6XSkKaWYgY2FueW9uOgogICAgcHJpbnQoJ1lNSU41JywgY2FueW9uWzo1XSkKICAgIHByaW50KCdZTUFYNScsIGNhbnlvblstNTpdKQpvcy5jbG9zZShmZCkK >> /tmp/c.b64' 560
    Cmd 'base64 -d /tmp/c.b64 > /tmp/tscap.py; wc -l /tmp/tscap.py' 1400
    Cmd 'pkill -f tscap.py 2>/dev/null; nohup python3 /tmp/tscap.py > /tmp/tscap.out 2>&1 & echo LAUNCHED; sleep 2; ps aux | grep tscap | grep -v grep' 2500
    $sp.Close()
} catch {
    [void]$sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
