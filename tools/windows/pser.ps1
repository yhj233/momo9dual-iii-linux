param(
    [string]$Cmd = "",
    [int]$Wait = 3000,
    [string]$Port = "COM64",
    [switch]$Login,
    [switch]$Raw
)

$ErrorActionPreference = 'Stop'

$p = New-Object System.IO.Ports.SerialPort $Port, 115200, 'None', 8, 'One'
$p.ReadTimeout = 200
$p.WriteTimeout = 2000
try { $p.Open() } catch { Write-Output ("OPEN_FAIL: " + $_.Exception.Message); exit 1 }

$p.DtrEnable = $true
$p.RtsEnable = $true
Start-Sleep -Milliseconds 400

function RX([int]$ms) {
    $sb = New-Object System.Text.StringBuilder
    $end = (Get-Date).AddMilliseconds($ms)
    while ((Get-Date) -lt $end) {
        $s = $p.ReadExisting()
        if ($s) { [void]$sb.Append($s) }
        Start-Sleep -Milliseconds 60
    }
    return $sb.ToString()
}

# wake console
$p.DiscardInBuffer()
$p.Write("`r")
Start-Sleep -Milliseconds 600
$pre = RX 600

if ($Login) {
    if ($pre -notmatch 'login:') {
        $p.Write("`r")
        Start-Sleep -Milliseconds 500
        $pre = RX 600
    }
    if ($pre -match 'login:') {
        $p.Write("root`r")
        Start-Sleep -Milliseconds 1200
        $mid = RX 900
        if ($mid -match 'assword') {
            $p.Write("$($env:A23_PASS)`r")
            Start-Sleep -Milliseconds 1500
            $post = RX 1200
        }
    }
}

if ($Cmd -ne "") {
    $p.DiscardInBuffer()
    $p.Write("$Cmd`r")
    $out = RX $Wait
} else {
    $out = $pre
}

$p.Close()

if ($Raw) { Write-Output $out }
else {
    $clean = $out -replace "`r", ""
    Write-Output $clean
}
