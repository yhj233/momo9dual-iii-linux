$ErrorActionPreference = 'Continue'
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
    Cmd 'echo -n aW1wb3J0IG9zLCBtbWFwLCBzdHJ1Y3QsIGZjbnRsLCBjdHlwZXMsIHRpbWUKClBJTyA9IDB4MDFDMjA4MDAKQkFOSyA9IDB4MjQKIyBQSCBiYW5rIGJhc2UKUEggPSAweEZDCgpmZG0gPSBvcy5vcGVuKCcvZGV2L21lbScsIG9zLk9fUkRXUiB8IG9zLk9fU1lOQykKUEFHRSA9IDB4MTAwMApiYXNlID0gUElPICYgfihQQUdFIC0gMSkKb2ZmID0gUElPIC0gYmFzZQptID0gbW1hcC5tbWFwKGZkbSwgUEFHRSAqIDIsIG1tYXAuTUFQX1NIQVJFRCwgbW1hcC5QUk9UX1JFQUQgfCBtbWFwLlBST1RfV1JJVEUsIG9mZnNldD1iYXNlKQoK >> /tmp/t.b64' 420
    Cmd 'echo -n ZGVmIHJkKGEpOgogICAgcmV0dXJuIHN0cnVjdC51bnBhY2soJzxJJywgbVtvZmYgKyBhOiBvZmYgKyBhICsgNF0pWzBdCgpkZWYgd3IoYSwgdik6CiAgICBtW29mZiArIGE6IG9mZiArIGEgKyA0XSA9IHN0cnVjdC5wYWNrKCc8SScsIHYgJiAweEZGRkZGRkZGKQoKZGVmIGJhbmtjZmcobik6CiAgICByZXR1cm4gbiAqIEJBTksKCmRlZiBncGlvX2NmZyhuLCBwaW4pOgogICAgcmV0dXJuIGJhbmtjZmcobikgKyAocGluIC8vIDgpICogNAoKZGVmIGdwaW9fZGF0YShuKToKICAgIHJldHVybiBiYW5rY2ZnKG4pICsgMHgxMAoKZGVm >> /tmp/t.b64' 420
    Cmd 'echo -n IGdwaW9fcHVsbChuKToKICAgIHJldHVybiBiYW5rY2ZnKG4pICsgMHgxQwoKcHJpbnQoJz09PSBQSU8gc25hcHNob3QgKGJhbmsgY2ZnIHJlZ3MpID09PScpCmZvciBuYW1lLCBuIGluIFsoJ1BBJywgMCksICgnUEInLCAxKSwgKCdQQycsIDIpLCAoJ1BEJywgMyksICgnUEUnLCA0KSwgKCdQRicsIDUpLCAoJ1BHJywgNiksICgnUEgnLCA3KV06CiAgICBwcmludCgnJXMgY2ZnMD0weCUwOHggY2ZnMT0weCUwOHggZGF0YT0weCUwOHggcHVsbDA9MHglMDh4JyAlICgKICAgICAgICBuYW1lLCByZChncGlvX2NmZyhuLCAwKSksIHJk >> /tmp/t.b64' 420
    Cmd 'echo -n KGdwaW9fY2ZnKG4sIDgpKSwgcmQoZ3Bpb19kYXRhKG4pKSwgcmQoZ3Bpb19wdWxsKG4pKSkpCgpkZWYgZ2V0X21vZGUobiwgcGluKToKICAgIHYgPSByZChncGlvX2NmZyhuLCBwaW4pKQogICAgcmV0dXJuICh2ID4+ICgocGluICUgOCkgKiA0KSkgJiAweEYKCmRlZiBzZXRfbW9kZShuLCBwaW4sIG1vZGUpOgogICAgYSA9IGdwaW9fY2ZnKG4sIHBpbikKICAgIHYgPSByZChhKQogICAgc2ggPSAocGluICUgOCkgKiA0CiAgICB2ID0gKHYgJiB+KDB4RiA8PCBzaCkpIHwgKChtb2RlICYgMHhGKSA8PCBzaCkKICAgIHdyKGEsIHYp >> /tmp/t.b64' 420
    Cmd 'echo -n CgpwcmludCgnPT09IGtleSBwaW5zIGN1cnJlbnQgbW9kZSA9PT0nKQpmb3Igbm0sIG4sIHAgaW4gWygnUEEzJywgMCwgMyksICgnUEI1JywgMSwgNSksICgnUEgxJywgNywgMSksICgnUEgyJywgNywgMiksICgnUEgzJywgNywgMyldOgogICAgcHJpbnQoJyVzIG1vZGU9JWQgKDA9aW4sMT1vdXQsMi8zPWFsdCknICUgKG5tLCBnZXRfbW9kZShuLCBwKSkpCgojIC0tLS0gcG93ZXIgb24gdG91Y2g6IFBIMSBhcyBvdXRwdXQsIGRyaXZlIGhpZ2ggLS0tLQpwcmludCgnPT09IGRyaXZlIFBIMSBoaWdoICh0b3VjaCBwb3dlcikgPT09 >> /tmp/t.b64' 420
    Cmd 'echo -n JykKc2V0X21vZGUoNywgMSwgMSkgICAgICAgICAjIFBIMSA9IG91dHB1dAp0aW1lLnNsZWVwKDAuMDUpCmQgPSByZChncGlvX2RhdGEoNykpCndyKGdwaW9fZGF0YSg3KSwgZCB8ICgxIDw8IDEpKQpwcmludCgnUEgxIGNmZzA9MHglMDh4IGRhdGE9MHglMDh4JyAlIChyZChncGlvX2NmZyg3LCAwKSksIHJkKGdwaW9fZGF0YSg3KSkpKQp0aW1lLnNsZWVwKDAuMzApCgojIC0tLS0gaTJjIHNjYW4gLS0tLQpJMkNfU0xBVkUgPSAweDA3MDMKSTJDX1JEV1IgPSAweDA3MDcKCmNsYXNzIGkyY19tc2coY3R5cGVzLlN0cnVjdHVyZSk6 >> /tmp/t.b64' 420
    Cmd 'echo -n CiAgICBfZmllbGRzXyA9IFsoJ2FkZHInLCBjdHlwZXMuY191aW50MTYpLCAoJ2ZsYWdzJywgY3R5cGVzLmNfdWludDE2KSwKICAgICAgICAgICAgICAgICgnbGVuJywgY3R5cGVzLmNfdWludDE2KSwgKCdidWYnLCBjdHlwZXMuY192b2lkX3ApXQoKY2xhc3MgaTJjX3Jkd3JfaW9jdGxfZGF0YShjdHlwZXMuU3RydWN0dXJlKToKICAgIF9maWVsZHNfID0gWygnbXNncycsIGN0eXBlcy5QT0lOVEVSKGkyY19tc2cpKSwgKCdubXNncycsIGN0eXBlcy5jX3VpbnQzMildCgpkZWYgcHJvYmUoZmQsIGFkZHIpOgogICAgIiIiV3JpdGUg >> /tmp/t.b64' 420
    Cmd 'echo -n MCBieXRlcyAoU01CdXMgcXVpY2spIHRoZW4gcmVhZCAxIGJ5dGUgdG8gdGVzdCBBQ0siIiIKICAgIGJ1ZiA9IGN0eXBlcy5jcmVhdGVfc3RyaW5nX2J1ZmZlcigxKQogICAgbXNncyA9IChpMmNfbXNnICogMSkoKQogICAgbXNnc1swXS5hZGRyID0gYWRkcgogICAgbXNnc1swXS5mbGFncyA9IDEgICMgSTJDX01fUkQKICAgIG1zZ3NbMF0ubGVuID0gMQogICAgbXNnc1swXS5idWYgPSBjdHlwZXMuY2FzdChidWYsIGN0eXBlcy5jX3ZvaWRfcCkKICAgIGQgPSBpMmNfcmR3cl9pb2N0bF9kYXRhKGN0eXBlcy5jYXN0KG1zZ3MsIGN0 >> /tmp/t.b64' 420
    Cmd 'echo -n eXBlcy5QT0lOVEVSKGkyY19tc2cpKSwgMSkKICAgIHRyeToKICAgICAgICBmY250bC5pb2N0bChmZCwgSTJDX1JEV1IsIGQpCiAgICAgICAgcmV0dXJuIGJ1Zi5yYXdbMF0KICAgIGV4Y2VwdCBPU0Vycm9yOgogICAgICAgIHJldHVybiBOb25lCgpmb3IgYnVzbmFtZSBpbiBbJy9kZXYvaTJjLTAnLCAnL2Rldi9pMmMtMSddOgogICAgdHJ5OgogICAgICAgIGZkaSA9IG9zLm9wZW4oYnVzbmFtZSwgb3MuT19SRFdSKQogICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgIHByaW50KCclcyBvcGVuIGZhaWwgJXMnICUgKGJ1 >> /tmp/t.b64' 420
    Cmd 'echo -n c25hbWUsIGUpKQogICAgICAgIGNvbnRpbnVlCiAgICBmb3VuZCA9IFtdCiAgICBmb3IgYSBpbiByYW5nZSgweDA4LCAweDc4KToKICAgICAgICB2ID0gcHJvYmUoZmRpLCBhKQogICAgICAgIGlmIHYgaXMgbm90IE5vbmU6CiAgICAgICAgICAgIGZvdW5kLmFwcGVuZCgoYSwgdikpCiAgICBwcmludCgnJXMgZm91bmQ6ICVzJyAlIChidXNuYW1lLCAnLCAnLmpvaW4oJzB4JTAyeD0weCUwMngnICUgKGEsIHYpIGZvciBhLCB2IGluIGZvdW5kKSBvciAnTk9ORScpKQogICAgb3MuY2xvc2UoZmRpKQoKcHJpbnQoJz09PSBkb25lID09 >> /tmp/t.b64' 420
    Cmd 'echo -n PScpCg== >> /tmp/t.b64' 420
    Cmd 'wc -c /tmp/t.b64; base64 -d /tmp/t.b64 > /tmp/tsp.py; echo DECODED; wc -l /tmp/tsp.py' 1500
    Cmd 'python3 /tmp/tsp.py' 30000
    $sp.Close()
} catch {
    [void]$sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
