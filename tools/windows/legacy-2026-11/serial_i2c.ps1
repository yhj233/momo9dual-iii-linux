$ErrorActionPreference='Continue'
$sp = New-Object System.IO.Ports.SerialPort
$sp.PortName='COM62'; $sp.BaudRate=115200; $sp.DataBits=8
$sp.Parity=[System.IO.Ports.Parity]::None; $sp.StopBits=[System.IO.Ports.StopBits]::One
$sp.ReadTimeout=500
function Drain($ms){
  $sb=New-Object System.Text.StringBuilder
  $d=(Get-Date).AddMilliseconds($ms)
  while((Get-Date) -lt $d){
    try{ $b=New-Object byte[] 16384; $c=$sp.Read($b,0,$b.Length); if($c -gt 0){ [void]$sb.Append([System.Text.Encoding]::UTF8.GetString($b,0,$c)) } }catch{}
  }
  return $sb.ToString()
}
$b64 = 'aW1wb3J0IGN0eXBlcywgZmNudGwsIG9zLCB0aW1lLCBzdHJ1Y3QsIG1tYXAKCkdQSU9fQkFTRSA9IDB4MDFDMjA4MDAKUE9SVF9PRkYgPSB7J0EnOjB4MDAsJ0InOjB4MjQsJ0MnOjB4NDgsJ0QnOjB4NmMsJ0UnOjB4OTAsJ0YnOjB4YjQsJ0cnOjB4ZDgsJ0gnOjB4ZmMsJ0knOjB4MTIwfQpkZWYgZ3Bpb19vcChiYW5rLCBwaW4sIGFjdGlvbik6CiAgICB0cnk6CiAgICAgICAgZmQ9b3Mub3BlbignL2Rldi9tZW0nLG9zLk9fUkRXUikKICAgICAgICBiYXNlPUdQSU9fQkFTRSAmIH4weGZmZgogICAgICAgIHZvZmY9KEdQSU9fQkFTRS1iYXNlKStQT1JUX09GRltiYW5rXQogICAgICAgIGRvZmY9dm9mZisweDEwCiAgICAgICAgbT1tbWFwLm1tYXAoZmQsMHgyMDAwLG9mZnNldD1iYXNlKQogICAgICAgIGNmZz1zdHJ1Y3QudW5wYWNrX2Zyb20oJzxJJyxtLHZvZmYpWzBdCiAgICAgICAgaWYgYWN0aW9uPT0nb3V0JzoKICAgICAgICAgICAgY2ZnICY9IH4oMHhmPDwocGluKjQpKTsgY2ZnIHw9ICgxPDwocGluKjQpKQogICAgICAgICAgICBzdHJ1Y3QucGFja19pbnRvKCc8SScsbSx2b2ZmLGNmZykKICAgICAgICBjdXI9c3RydWN0LnVucGFja19mcm9tKCc8SScsbSxkb2ZmKVswXQogICAgICAgIGlmIGFjdGlvbj09J2xvdyc6IHN0cnVjdC5wYWNrX2ludG8oJzxJJyxtLGRvZmYsY3VyICYgfigxPDxwaW4pKQogICAgICAgIGVsaWYgYWN0aW9uPT0naGlnaCc6IHN0cnVjdC5wYWNrX2ludG8oJzxJJyxtLGRvZmYsY3VyIHwgKDE8PHBpbikpCiAgICAgICAgZWxpZiBhY3Rpb249PSdpbic6CiAgICAgICAgICAgIGNmZyAmPSB+KDB4Zjw8KHBpbio0KSk7IHN0cnVjdC5wYWNrX2ludG8oJzxJJyxtLHZvZmYsY2ZnKQogICAgICAgIG0uY2xvc2UoKTsgb3MuY2xvc2UoZmQpOyByZXR1cm4gVHJ1ZQogICAgZXhjZXB0IEV4Y2VwdGlvbiBhcyBlOgogICAgICAgIHJldHVybiBGYWxzZQoKY2xhc3MgRChjdHlwZXMuVW5pb24pOgogICAgX2ZpZWxkc189WygnYicsY3R5cGVzLmNfdWludDgpLCgndycsY3R5cGVzLmNfdWludDE2KSwoJ2JsaycsY3R5cGVzLmNfdWludDgqNjQpXQpjbGFzcyBJKGN0eXBlcy5TdHJ1Y3R1cmUpOgogICAgX2ZpZWxkc189WygncncnLGN0eXBlcy5jX3VpbnQ4KSwoJ2NtZCcsY3R5cGVzLmNfdWludDgpLCgnc3onLGN0eXBlcy5jX2ludCksKCdkYXQnLGN0eXBlcy5jX3ZvaWRfcCldCmRlZiByZGJ5dGUoZmQscmVnKToKICAgIGQ9RCgpOyBpbz1JKDEscmVnLDEsY3R5cGVzLmFkZHJlc3NvZihkKSkKICAgIHRyeTogZmNudGwuaW9jdGwoZmQsMHg3MjAsaW8pOyByZXR1cm4gZC5iCiAgICBleGNlcHQ6IHJldHVybiBOb25lCmRlZiBzY2FuKCk6CiAgICByPVtdCiAgICBmb3IgYWRkciBpbiByYW5nZSgweDA4LDB4NzgpOgogICAgICAgIGZkPW9zLm9wZW4oJy9kZXYvaTJjLTEnLG9zLk9fUkRXUikKICAgICAgICB0cnk6CiAgICAgICAgICAgIGZjbnRsLmlvY3RsKGZkLDB4NzAzLGFkZHIpCiAgICAgICAgICAgIGQ9RCgpOyBpbz1JKDEsMCwxLGN0eXBlcy5hZGRyZXNzb2YoZCkpOyBmY250bC5pb2N0bChmZCwweDcyMCxpbykKICAgICAgICAgICAgdmFscz1bcmRieXRlKGZkLHgpIGZvciB4IGluIHJhbmdlKDAsNCldCiAgICAgICAgICAgIGlmIGFueSh2IG5vdCBpbiAoMCxOb25lKSBmb3IgdiBpbiB2YWxzKSBvciBhZGRyIGluIFsweDQwLDB4NWQsMHgxNF06CiAgICAgICAgICAgICAgICByLmFwcGVuZCgoYWRkcix2YWxzKSkKICAgICAgICBleGNlcHQ6IHBhc3MKICAgICAgICBmaW5hbGx5OiBvcy5jbG9zZShmZCkKICAgIHJldHVybiByCgpwcmludCgnYmVmb3JlIHJlc2V0OicsIFsoaGV4KGEpLFtoZXgodikgaWYgdiBpcyBub3QgTm9uZSBlbHNlICdFJyBmb3IgdiBpbiB2c10pIGZvciBhLHZzIGluIHNjYW4oKV0pCiMg5bCd6K+V5LiN5ZCMIFJFU0VUIOW8leiEmu+8jOmVv+WkjeS9jSAyMDBtcwpmb3IgYmFuayxwaW4gaW4gWygnQScsNiksKCdBJywzKSwoJ0EnLDcpLCgnSCcsNyksKCdBJywyKV06CiAgICBncGlvX29wKGJhbmsscGluLCdvdXQnKTsgZ3Bpb19vcChiYW5rLHBpbiwnbG93Jyk7IHRpbWUuc2xlZXAoMC4yNSkKICAgIGdwaW9fb3AoYmFuayxwaW4sJ2hpZ2gnKTsgdGltZS5zbGVlcCgwLjMpCiAgICByPXNjYW4oKQogICAgcHJpbnQoJyVzJWQgbG9uZy1yZXNldDonJShiYW5rLHBpbiksIFsoaGV4KGEpLFtoZXgodikgaWYgdiBpcyBub3QgTm9uZSBlbHNlICdFJyBmb3IgdiBpbiB2c10pIGZvciBhLHZzIGluIHJdKQo='
$log='C:\Users\USER\WorkBuddy\2026-11-20-19-12-22\images\serial_probe_out.txt'
"=== i2c scan2 $(Get-Date -Format o) ===" | Set-Content $log
try {
  $sp.Open()
  Drain 1200 | Out-Null
  $chunk = 200
  $first = $true
  for($i=0; $i -lt $b64.Length; $i += $chunk){
    $len = [Math]::Min($chunk, $b64.Length - $i)
    $part = $b64.Substring($i, $len)
    if($first){ $cmd = "printf '%s' '$part' > /tmp/iscan.b64"; $first = $false }
    else { $cmd = "printf '%s' '$part' >> /tmp/iscan.b64" }
    $sp.Write($cmd); $sp.Write([char]13)
    Start-Sleep -Milliseconds 400
    $null = Drain 600
  }
  $sp.Write('base64 -d /tmp/iscan.b64 > /tmp/gslrst.py'); $sp.Write([char]13); Start-Sleep -Milliseconds 500
  $null = Drain 800
  $sp.Write('python3 /tmp/gslrst.py'); $sp.Write([char]13); Start-Sleep -Milliseconds 800
  Add-Content $log (Drain 40000)
} catch {
  Add-Content $log ('ERR=' + $_.Exception.Message)
} finally {
  if($sp.IsOpen){$sp.Close()}
}
Add-Content $log 'DONE'
