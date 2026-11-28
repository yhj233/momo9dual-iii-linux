param(
    [string]$Cmd = "",
    [int]$Wait = 5,
    [switch]$Raw,
    [switch]$NoLogin
)

# 串口控制台会话：COM64 (CDC ACM gadget, ttyGS0)，115200 8N1
# DTR/RTS 必须在 Open() 之后置位，否则设备端不会开始输出
$ErrorActionPreference = 'Continue'

$port = New-Object System.IO.Ports.SerialPort 'COM64', 115200, 'None', 8, 'One'
$port.ReadTimeout = 400
$port.NewLine = "`n"
try {
    $port.Open()
} catch {
    "ERROR open: $($_.Exception.Message)"
    exit 1
}
$port.DtrEnable = $true
$port.RtsEnable = $true
Start-Sleep -Milliseconds 400

$sb = New-Object System.Text.StringBuilder
function Pump([int]$ms) {
    $end = (Get-Date).AddMilliseconds($ms)
    while ((Get-Date) -lt $end) {
        $s = $port.ReadExisting()
        if ($s) { [void]$sb.Append($s) }
        Start-Sleep -Milliseconds 80
    }
}

function Send([string]$s) { $port.Write($s + "`r") }

Pump 700
$port.DiscardInBuffer()
[void]$sb.Clear()

# 唤醒 getty，看看当前状态
Send ""
Pump 900
$state = $sb.ToString()

if (-not $NoLogin) {
    if ($state -match 'login:') {
        Send "root"
        Pump 900
        Send "$($env:A23_PASS)"
        Pump 1600
    } elseif ($state -notmatch '[$#] *$') {
        Send ""
        Pump 700
        if ($sb.ToString() -match 'login:') {
            Send "root"
            Pump 900
            Send "$($env:A23_PASS)"
            Pump 1600
        }
    }
}

if ($Cmd -ne "") {
    [void]$sb.Clear()
    Send "echo __BEGIN__"
    Pump 400
    Send $Cmd
    Pump ($Wait * 1000)
    Send "echo __END__"
    Pump 500
    $text = $sb.ToString()
} else {
    Pump 1000
    $text = $sb.ToString()
}

$port.DtrEnable = $false
$port.Close()

if ($Raw) {
    $text
} else {
    # 去掉回显里的 CR，规整输出
    $text -replace "`r", ""
}
