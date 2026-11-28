param(
    [string]$Cmd = "",
    [string]$CmdFile = "",
    [int]$Port = 64,
    [int]$Timeout = 20000
)

$ErrorActionPreference = 'Continue'
$script:buf = New-Object System.Text.StringBuilder
$p = New-Object System.IO.Ports.SerialPort "COM$Port", 115200, 'None', 8, 'One'
$p.ReadTimeout = 1000
$p.WriteTimeout = 3000

function SafeWrite([string]$s) {
    for ($try = 0; $try -lt 3; $try++) {
        try { $p.Write($s); return $true } catch { Start-Sleep -Milliseconds 400 }
    }
    return $false
}
function Pump([int]$ms = 800) {
    $end = (Get-Date).AddMilliseconds($ms)
    while ((Get-Date) -lt $end) {
        try {
            if ($p.BytesToRead -gt 0) {
                $chunk = ""
                $chunk = $p.ReadExisting()
                [void]$script:buf.Append($chunk)
                Write-Output -NoEnumerate $chunk
            }
        } catch {}
        Start-Sleep -Milliseconds 100
    }
}
function ClearBuf { [void]$script:buf.Clear() }

try { $p.Open() } catch { Write-Output "OPEN_FAIL: $($_.Exception.Message)"; exit 1 }

# Wake the console: send several newlines, pump between each
ClearBuf
for ($i = 0; $i -lt 5; $i++) {
    [void](SafeWrite "`r")
    Pump 700
    if ($script:buf.ToString() -match 'login:|Password:|#\s*$|~#') { break }
}

$b = $script:buf.ToString()
if ($b -match '#\s*$') {
    Write-Output "SHELL_READY"
} elseif ($b -match 'login:') {
    Write-Output "AT_LOGIN"
    [void](SafeWrite "root`r"); Pump 1200
    [void](SafeWrite "$($env:A23_PASS)`r"); Pump 1500
    Write-Output ("AFTER_LOGIN=[" + ($script:buf.ToString() -replace "`r","" -replace "`n"," | ") + "]")
} else {
    Write-Output ("NO_PROMPT BUF=[" + ($b -replace "`r","<CR>" -replace "`n","<LF>") + "]")
}

if ($Cmd -ne "" -or $CmdFile -ne "") {
    $c = $Cmd
    if ($CmdFile -ne "") { $c = (Get-Content -Raw -Path $CmdFile) }
    if ($c -ne "") {
        ClearBuf
        # execute line by line
        foreach ($line in ($c -split "`r?`n")) {
            $line = $line.Trim()
            if ($line -eq "" -or $line.StartsWith("#")) { continue }
            [void](SafeWrite ($line + "`r"))
            Start-Sleep -Milliseconds 250
            Pump 500
        }
        [void](SafeWrite "echo ZZDONEZZ`r")
        Pump ([Math]::Min($Timeout, 12000))
        Write-Output ("CMD_OUT=[" + ($script:buf.ToString() -replace "`r","") + "]")
    }
}
$p.Close()
