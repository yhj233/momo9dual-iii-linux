param(
    [Parameter(Mandatory=$true)][string]$ScriptPath,
    [string]$OutFile = 'C:\Users\USER\WorkBuddy\2026-11-20-19-12-22\images\serial_run_out.txt',
    [int]$TailMs = 2500
)
$ErrorActionPreference = 'Continue'
$port = 'COM64'
$sp = New-Object System.IO.Ports.SerialPort
$sp.PortName = $port
$sp.BaudRate = 115200
$sp.DataBits = 8
$sp.Parity = [System.IO.Ports.Parity]::None
$sp.StopBits = [System.IO.Ports.StopBits]::One
$sp.ReadTimeout = 200
$sp.WriteTimeout = 3000
$global:sb = New-Object System.Text.StringBuilder
$global:pos = 0

function Pump([int]$ms) {
    $deadline = (Get-Date).AddMilliseconds($ms)
    while ((Get-Date) -lt $deadline) {
        try {
            $b = New-Object byte[] 32768
            $c = $sp.Read($b, 0, $b.Length)
            if ($c -gt 0) { [void]$global:sb.Append([System.Text.Encoding]::UTF8.GetString($b, 0, $c)) }
        } catch { }
    }
}
function NewText() {
    if ($global:sb.Length -le $global:pos) { return '' }
    return $global:sb.ToString($global:pos, $global:sb.Length - $global:pos)
}
function SendLine([string]$c) { $sp.Write($c + "`r") }

function TryLogin {
    $global:pos = $global:sb.Length
    $sp.Write("`r"); Pump 1500
    $t = NewText
    if ($t -match '#\s*$') { return $true }
    if ($t -match 'Password:') {
        $global:pos = $global:sb.Length
        SendLine "$env:A23_PASS"; Pump 2200
        if ((NewText) -match '#\s*$') { return $true }
    }
    if ($t -match 'login:') {
        $global:pos = $global:sb.Length
        SendLine 'root'; Pump 1400
        if ((NewText) -match 'Password:') {
            $global:pos = $global:sb.Length
            SendLine "$env:A23_PASS"; Pump 2400
            if ((NewText) -match '#\s*$') { return $true }
        }
    }
    return $false
}

$script = [System.IO.File]::ReadAllText($ScriptPath)
$b64 = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($script))

try {
    $sp.Open()
    $sp.DtrEnable = $true
    Pump 500
    $ok = $false
    for ($i = 0; $i -lt 5; $i++) {
        if (TryLogin) { $ok = $true; break }
        Pump 400
    }
    [void]$global:sb.Append("`n[logged in = $ok]`n")
    if ($ok) {
        $global:pos = $global:sb.Length
        SendLine 'rm -f /tmp/r.b64 /tmp/r.sh; : > /tmp/r.b64'
        Pump 800
        $chunk = 200
        for ($o = 0; $o -lt $b64.Length; $o += $chunk) {
            $len = [Math]::Min($chunk, $b64.Length - $o)
            SendLine ('echo ' + $b64.Substring($o, $len) + ' >> /tmp/r.b64')
            Pump 85
        }
        $global:pos = $global:sb.Length
        SendLine 'base64 -d /tmp/r.b64 > /tmp/r.sh && echo B64OK'
        Pump 2000
        $global:pos = $global:sb.Length
        SendLine 'sh /tmp/r.sh 2>&1'
        Pump $TailMs
        SendLine 'echo __END__'
        Pump 1300
    }
    $sp.Close()
} catch {
    [void]$global:sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($OutFile, $global:sb.ToString(), [System.Text.Encoding]::UTF8)
Write-Output ("captured " + $global:sb.Length + " chars")
