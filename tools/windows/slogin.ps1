param(
    [string]$Cmd = "",
    [string]$CmdFile = "",
    [int]$Port = 64,
    [int]$Timeout = 6000
)

if ($CmdFile -ne "") {
    $Cmd = (Get-Content -Raw -Path $CmdFile) -replace "`r", "" -replace "`n", "`r"
}

$ErrorActionPreference = 'Stop'
$p = New-Object System.IO.Ports.SerialPort ("COM" + $Port), 115200, 'None', 8, 'One'
$p.ReadTimeout = 200
$p.WriteTimeout = 2000
try { $p.Open() } catch { Write-Output ("OPEN_FAIL: " + $_.Exception.Message); exit 1 }
$p.DtrEnable = $true
$p.RtsEnable = $true
Start-Sleep -Milliseconds 400
$p.DiscardInBuffer()

$script:buf = New-Object System.Text.StringBuilder
function Pump {
    $t = $p.ReadExisting()
    if ($t) { [void]$script:buf.Append($t) }
    Start-Sleep -Milliseconds 200
}

function WaitFor([string]$pattern, [int]$ms) {
    $end = (Get-Date).AddMilliseconds($ms)
    while ((Get-Date) -lt $end) {
        Pump
        if ($script:buf.ToString() -match $pattern) { return $true }
    }
    return $false
}

function ClearBuf { $script:buf.Clear() | Out-Null }

# 0a) 如果已经在 shell 里，直接执行
ClearBuf
$p.Write("`r")
Start-Sleep -Milliseconds 600
Pump
if ($script:buf.ToString() -match '#\s*$') {
    $script:already = $true
} else {
    $script:already = $false
}

# 0) 如果停在 Password: 上，先敲个空密码让它失败，回到 login:
if (-not $script:already) {
ClearBuf
$p.Write("`r")
WaitFor 'assword|login:' 2500 | Out-Null
if ($script:buf.ToString() -match 'assword') {
    ClearBuf
    $p.Write("`r")
    WaitFor 'login:' 6000 | Out-Null
}
}

# 1) 敲回车，等 login:
if (-not $script:already) {
ClearBuf
$p.Write("`r")
$ok = WaitFor 'login:' 5000
if (-not $ok) {
    $p.Write("`r")
    $ok = WaitFor 'login:' 5000
}
if (-not $ok) {
    Write-Output "NO_LOGIN_PROMPT"
    Write-Output ("BUF=[" + ($script:buf.ToString() -replace "`r","<CR>") + "]")
    $p.Close()
    exit 2
}

# 2) 输用户名，等 Password:
ClearBuf
$p.Write("root`r")
$ok = WaitFor 'assword' 6000
if (-not $ok) {
    Write-Output "NO_PASSWORD_PROMPT"
    Write-Output ("BUF=[" + ($script:buf.ToString() -replace "`r","<CR>") + "]")
    $p.Close()
    exit 3
}

# 3) 输密码，等 shell 提示符
ClearBuf
$p.Write("$($env:A23_PASS)`r")
$ok = WaitFor '#' 8000
if (-not $ok) {
    Write-Output "LOGIN_FAILED"
    Write-Output ("BUF=[" + ($script:buf.ToString() -replace "`r","<CR>") + "]")
    $p.Close()
    exit 4
}
}

# 4) 执行命令
ClearBuf
if ($Cmd -ne "") {
    $p.Write("$Cmd`r")
    Start-Sleep -Milliseconds 800
    Pump
    $p.Write("echo ZZDONEZZ`r")
    WaitFor 'ZZDONEZZ' 4000 | Out-Null
}
$out = $script:buf.ToString()
$p.Close()
Write-Output ("LOGIN_OK")
Write-Output ($out -replace "`r","")
