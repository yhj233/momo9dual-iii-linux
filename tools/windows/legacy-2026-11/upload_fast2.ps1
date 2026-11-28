param(
    [Parameter(Mandatory=$true)][string]$LocalFile,
    [string]$RemotePath = '/tmp/upload.bin',
    [string]$OutFile = 'C:\Users\USER\WorkBuddy\2026-11-20-19-12-22\images\serial_upload_out.txt',
    [int]$Chunk = 900,
    [int]$ChunkDelay = 2
)
$ErrorActionPreference = 'Continue'
$port = 'COM62'
$sp = New-Object System.IO.Ports.SerialPort
$sp.PortName = $port
$sp.BaudRate = 115200
$sp.DataBits = 8
$sp.Parity = [System.IO.Ports.Parity]::None
$sp.StopBits = [System.IO.Ports.StopBits]::One
$sp.ReadTimeout = 100
$sp.WriteTimeout = 5000
$global:sb = New-Object System.Text.StringBuilder
$global:pos = 0

function Pump([int]$ms) {
    $deadline = (Get-Date).AddMilliseconds($ms)
    while ((Get-Date) -lt $deadline) {
        try {
            $b = New-Object byte[] 65536
            $c = $sp.Read($b, 0, $b.Length)
            if ($c -gt 0) { [void]$global:sb.Append([System.Text.Encoding]::UTF8.GetString($b, 0, $c)) }
        } catch { }
    }
}
function NewText() {
    if ($global:sb.Length -le $global:pos) { return '' }
    return $global:sb.ToString($global:pos, $global:sb.Length - $global:pos)
}
function SendRaw([string]$c) { $sp.Write($c) }
function SendLine([string]$c) { $sp.Write($c + "`r") }
function TryLogin {
    $global:pos = $global:sb.Length
    $sp.Write("`r"); Pump 700
    $t = NewText
    if ($t -match '#\s*$') { return $true }
    if ($t -match 'Password:') {
        $global:pos = $global:sb.Length
        SendLine "$env:A23_PASS"; Pump 1800
        if ((NewText) -match '#\s*$') { return $true }
    }
    if ($t -match 'login:') {
        $global:pos = $global:sb.Length
        SendLine 'root'; Pump 1200
        if ((NewText) -match 'Password:') {
            $global:pos = $global:sb.Length
            SendLine "$env:A23_PASS"; Pump 2000
            if ((NewText) -match '#\s*$') { return $true }
        }
    }
    return $false
}

$bytes = [System.IO.File]::ReadAllBytes($LocalFile)
$b64 = [Convert]::ToBase64String($bytes)
$localMd5 = (Get-FileHash -Algorithm MD5 -Path $LocalFile).Hash.ToLower()

try {
    $sp.Open()
    $sp.DtrEnable = $true
    Pump 400
    $ok = $false
    for ($i = 0; $i -lt 5; $i++) { if (TryLogin) { $ok = $true; break }; Pump 300 }
    [void]$global:sb.Append("`n[logged in = $ok]`n")
    if ($ok) {
        # disable echo to avoid doubling serial traffic
        $global:pos = $global:sb.Length
        SendLine 'stty -echo'; Pump 400
        SendLine 'rm -f /tmp/u.b64; : > /tmp/u.b64'; Pump 300
        # send base64 via echo >> with echo disabled (no terminal echo traffic)
        $n = [Math]::Ceiling($b64.Length / $Chunk)
        [void]$global:sb.Append("[uploading $($bytes.Length) bytes / $n chunks]`n")
        for ($o = 0; $o -lt $b64.Length; $o += $Chunk) {
            $len = [Math]::Min($Chunk, $b64.Length - $o)
            SendLine ('echo ' + $b64.Substring($o, $len) + ' >> /tmp/u.b64')
            if ($ChunkDelay -gt 0) { Pump $ChunkDelay }
        }
        # restore echo and decode
        $global:pos = $global:sb.Length
        SendLine 'stty echo'; Pump 400
        SendLine ("base64 -d /tmp/u.b64 > $RemotePath && echo DECODED_OK")
        Pump 8000
        $global:pos = $global:sb.Length
        SendLine ("md5sum $RemotePath")
        Pump 3000
    }
    $sp.Close()
} catch {
    [void]$global:sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($OutFile, $global:sb.ToString(), [System.Text.Encoding]::UTF8)
Write-Output ("local md5 = " + $localMd5)
Write-Output ("captured " + $global:sb.Length + " chars")
