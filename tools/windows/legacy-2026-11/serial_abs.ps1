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
    Cmd 'rm -f /tmp/x.b64; echo CLEAN_OK' 800
    Raw 'echo -n aW1wb3J0IGZjbnRsLCBzdHJ1Y3QsIG9zCgpERVYgPSAnL2Rldi9pbnB1dC9ldmVudDInCkVWSU9DR0FCUyA9IGxhbWJkYSBheDogMHg4MDE4NDU0MCArIGF4Ck5BTUVTID0gezA6ICdBQlNfWCcsIDE6ICdBQlNfWScsIDB4MzU6ICdBQlNfTVRfUE9TSVRJT05fWCcsIDB4MzY6ICdBQlNfTVRfUE9TSVRJT05fWScsCiAgICAgICAgIDB4MzA6ICdBQlNfTVRfVE9VQ0hfTUFKT1InLCAweDM3OiAnQUJTX01UX1RSQUNLSU5HX0lEJywgMHgzYTogJ0FCU19NVF9QUkVTU1VSRSd9CgpmZCA9IG9zLm9wZW4oREVWLCBvcy5PX1JET05MWSkKcHJpbnQoJz09PSBhYnNpbmZvID09PScpCmZvciBheCwgbm0gaW4gc29ydGVkKE5BTUVTLml0ZW1zKCkpOgogICAgdHJ5OgogICAgICAgIGJ1ZiA9IGZjbnRsLmlvY3RsKGZkLCBFVklPQ0dBQlMoYXgpLCBiJ1x4MDAnICogMjQpCiAgICAgICAgdiwgbW4sIG14LCBmeiwgZmwsIHJlcyA9IHN0cnVjdC51bnBhY2soJzZpJywgYnVmKQogICAgICAgIGlmIG14IG9yIG1uOgogICAgICAgICAgICBwcmlu >> /tmp/x.b64' 560
    Raw 'echo -n dCgnJS0yMnMgbWluPSVkIG1heD0lZCBmdXp6PSVkIGZsYXQ9JWQgcmVzPSVkJyAlIChubSwgbW4sIG14LCBmeiwgZmwsIHJlcykpCiAgICBleGNlcHQgRXhjZXB0aW9uIGFzIGU6CiAgICAgICAgcGFzcwoKIyBnZXQgZGV2aWNlIG5hbWUKRVZJT0NHTkFNRSA9IDB4ODBmZjQ1MDYKdHJ5OgogICAgbm0gPSBmY250bC5pb2N0bChmZCwgRVZJT0NHTkFNRSwgYidceDAwJyAqIDI1NikKICAgIHByaW50KCduYW1lID0nLCBubS5zcGxpdChiJ1x4MDAnKVswXS5kZWNvZGUoKSkKZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgcHJpbnQoJ25hbWUgZXJyJywgZSkKCiMgcmVhZCBldmVudHMgZm9yIDYgc2Vjb25kcywgcHJpbnQgZGlzdGluY3QgY29vcmRzCmltcG9ydCBzZWxlY3QsIHRpbWUKcHJpbnQoJz09PSBldmVudHMgKDZzKSA9PT0nKQplbmQgPSB0aW1lLnRpbWUoKSArIDYKcmF3ID0gYicnCm4gPSAwCm1heHggPSBtYXh5ID0gMAptaW54ID0gbWlueSA9IDk5OTk5CndoaWxlIHRpbWUudGltZSgpIDwgZW5kIGFuZCBuIDwgNDAw >> /tmp/x.b64' 560
    Raw 'echo -n OgogICAgciwgXywgXyA9IHNlbGVjdC5zZWxlY3QoW2ZkXSwgW10sIFtdLCAwLjUpCiAgICBpZiBub3QgcjoKICAgICAgICBjb250aW51ZQogICAgZCA9IG9zLnJlYWQoZmQsIDE2ICogMzIpCiAgICByYXcgKz0gZAogICAgd2hpbGUgbGVuKHJhdykgPj0gMTY6CiAgICAgICAgZXYgPSByYXdbOjE2XQogICAgICAgIHJhdyA9IHJhd1sxNjpdCiAgICAgICAgcywgdXMsIHQsIGMsIHYgPSBzdHJ1Y3QudW5wYWNrKCdJSUhIaScsIGV2KQogICAgICAgIG4gKz0gMQogICAgICAgIGlmIHQgPT0gMyBhbmQgYyA9PSAweDM1OgogICAgICAgICAgICBtYXh4ID0gbWF4KG1heHgsIHYpOyBtaW54ID0gbWluKG1pbngsIHYpCiAgICAgICAgICAgIHByaW50KCcgIFg9JWQnICUgdikKICAgICAgICBlbGlmIHQgPT0gMyBhbmQgYyA9PSAweDM2OgogICAgICAgICAgICBtYXh5ID0gbWF4KG1heHksIHYpOyBtaW55ID0gbWluKG1pbnksIHYpCiAgICAgICAgICAgIHByaW50KCcgIFk9JWQnICUgdikKcHJpbnQoJ2V2ZW50cz0lZCAgWCByYW5nZT1b >> /tmp/x.b64' 560
    Raw 'echo -n JWQsJWRdICBZIHJhbmdlPVslZCwlZF0nICUgKG4sIG1pbngsIG1heHgsIG1pbnksIG1heHkpKQpvcy5jbG9zZShmZCkK >> /tmp/x.b64' 560
    Cmd 'base64 -d /tmp/x.b64 > /tmp/absx.py; wc -l /tmp/absx.py' 1500
    Cmd 'python3 /tmp/absx.py' 14000
    $sp.Close()
} catch {
    [void]$sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
