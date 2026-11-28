# 串口全程记录：重启期间持续抓取，断线自动重连
$log = 'C:\Users\USER\WorkBuddy\2026-11-20-19-12-22\serial_boot.log'
Set-Content -Path $log -Value '' -Encoding UTF8
$end = (Get-Date).AddSeconds(200)
while ((Get-Date) -lt $end) {
    $p = $null
    try {
        $p = New-Object System.IO.Ports.SerialPort 'COM64', 115200, 'None', 8, 'One'
        $p.ReadTimeout = 200
        $p.Open()
        $p.DtrEnable = $true
        $p.RtsEnable = $true
        while ((Get-Date) -lt $end) {
            $s = $p.ReadExisting()
            if ($s) { [System.IO.File]::AppendAllText($log, $s) }
            Start-Sleep -Milliseconds 80
        }
    } catch {
        Start-Sleep -Milliseconds 400
    } finally {
        if ($p) { try { $p.Close() } catch {} }
    }
}
