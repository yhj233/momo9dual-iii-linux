# serial-console.ps1 — 通过 USB CDC ACM 串口(COM64)登录平板并执行命令
# 用法: powershell -ExecutionPolicy Bypass -File serial-console.ps1
param(
    [string]$PortName = "COM64",
    [int]$Baud = 115200
)

$ErrorActionPreference = "Continue"
$log = Join-Path $PSScriptRoot "serial-console.log"
if (Test-Path $log) { Remove-Item $log -Force }

function Write-Log([string]$s) {
    Add-Content -Path $log -Value $s -Encoding utf8
    Write-Output $s
}

$port = New-Object System.IO.Ports.SerialPort($PortName, $Baud, [System.IO.Ports.Parity]::None, 8, [System.IO.Ports.StopBits]::One)
$port.Handshake = [System.IO.Ports.Handshake]::None
$port.DtrEnable = $true
$port.RtsEnable = $true
$port.ReadTimeout = 400
$port.WriteTimeout = 400
$port.Open()

function Read-For([int]$ms) {
    $s = ""
    $end = (Get-Date).AddMilliseconds($ms)
    while ((Get-Date) -lt $end) {
        try { $c = $port.ReadExisting(); if ($c) { $s += $c } } catch {}
        Start-Sleep -Milliseconds 80
    }
    return $s
}

function Send-Line([string]$t) {
    $port.Write($t + "`r")
    Start-Sleep -Milliseconds 250
}

# ---------- 1. 探测当前状态 ----------
$port.Write("`r")
$probe = Read-For 2500
Write-Log "=== [1] 探测 ==="
Write-Log $probe

# ---------- 2. 登录 ----------
if ($probe -match "(?i)login:") {
    Send-Line "root"
    $p = Read-For 1200
    Write-Log "=== 收到密码提示 ==="
    Write-Log $p
    Send-Line "$($env:A23_PASS)"
    $after = Read-For 3000
    Write-Log "=== 登录后 ==="
    Write-Log $after
}

# ---------- 3. 确认拿到 shell ----------
Send-Line "echo A23_SHELL_OK_`$(id -un)"
$r = Read-For 1500
Write-Log "=== [3] shell 检查 ==="
Write-Log $r

# ---------- 4. 改密码 ----------
Send-Line "echo root:$($env:A23_PASS) | chpasswd && echo A23_PASSWD_OK || echo A23_PASSWD_FAIL"
$r = Read-For 2500
Write-Log "=== [4] 改密码 ==="
Write-Log $r

# ---------- 5. 恢复 SSH 公钥 ----------
Send-Line "mkdir -p /root/.ssh && chmod 700 /root/.ssh"
Send-Line "printf '%s\n' 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMB5dtwi057WK8pt0hfFzCCK0L84U+mcDyF8AIVAtJVS wsl' 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICKQNFP7LPKCcEuL+EEtNUQAtzM13fnbvzDgwcBZIx9q a23-tablet' > /root/.ssh/authorized_keys"
Send-Line "chmod 600 /root/.ssh/authorized_keys"
Send-Line "echo A23_KEY_LINES=`$(wc -l < /root/.ssh/authorized_keys)"
$r = Read-For 3000
Write-Log "=== [5] 公钥 ==="
Write-Log $r

# ---------- 6. 状态回读 ----------
Send-Line "echo A23_HOST=`$(hostname) A23_UPTIME=`$(cut -d. -f1 /proc/uptime)"
Send-Line "echo A23_END"
$r = Read-For 2500
Write-Log "=== [6] 回读 ==="
Write-Log $r

$port.Close()
Write-Log "=== 串口已关闭，日志: $log ==="
