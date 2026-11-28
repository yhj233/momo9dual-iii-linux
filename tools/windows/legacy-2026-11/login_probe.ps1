$ErrorActionPreference = 'Continue'
$port = 'COM64'
$outFile = 'C:\Users\USER\WorkBuddy\2026-11-20-19-12-22\images\serial_probe_out.txt'
$sp = New-Object System.IO.Ports.SerialPort
$sp.PortName = $port
$sp.BaudRate = 115200
$sp.DataBits = 8
$sp.Parity = [System.IO.Ports.Parity]::None
$sp.StopBits = [System.IO.Ports.StopBits]::One
$sp.ReadTimeout = 250
$sp.WriteTimeout = 3000
$global:sb = New-Object System.Text.StringBuilder
$global:pos = 0

function Pump([int]$ms) {
    $deadline = (Get-Date).AddMilliseconds($ms)
    while ((Get-Date) -lt $deadline) {
        try {
            $b = New-Object byte[] 16384
            $c = $sp.Read($b, 0, $b.Length)
            if ($c -gt 0) { [void]$global:sb.Append([System.Text.Encoding]::UTF8.GetString($b, 0, $c)) }
        } catch { }
    }
}
function NewText() {
    if ($global:sb.Length -le $global:pos) { return '' }
    $t = $global:sb.ToString($global:pos, $global:sb.Length - $global:pos)
    return $t
}
function WaitNew([string]$pat, [int]$timeoutMs) {
    $deadline = (Get-Date).AddMilliseconds($timeoutMs)
    while ((Get-Date) -lt $deadline) {
        Pump 250
        if ((NewText) -match $pat) { return $true }
    }
    return $false
}
function SendLine([string]$c) {
    [void]$global:sb.Append("`n>>> [$c]`n")
    $sp.Write($c + "`r")
}

try {
    $sp.Open()
    Pump 400
    # sync
    for ($i=0; $i -lt 3; $i++) { $sp.Write("`r"); Pump 300 }
    $global:pos = $global:sb.Length
    $gotLogin = WaitNew 'login:' 2500
    if (-not $gotLogin) {
        # maybe already at a shell prompt
        if ((NewText) -match '#\s*$') { [void]$global:sb.Append("`n[already root shell]`n") }
    }
    [void]$global:sb.Append("`n[login seen=$gotLogin]`n")
    $global:pos = $global:sb.Length
    SendLine 'root'
    $gotPw = WaitNew 'Password:' 4000
    [void]$global:sb.Append("`n[pw seen=$gotPw]`n")
    $global:pos = $global:sb.Length
    SendLine "$env:A23_PASS"
    $gotShell = WaitNew '#\s*$' 5000
    [void]$global:sb.Append("`n[shell seen=$gotShell]`n")
    $global:pos = $global:sb.Length
    SendLine 'echo READY_$(id -u)'
    Pump 1200
    $sp.Close()
} catch {
    [void]$global:sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($outFile, $global:sb.ToString(), [System.Text.Encoding]::UTF8)
Write-Output ("captured " + $global:sb.Length + " chars")
