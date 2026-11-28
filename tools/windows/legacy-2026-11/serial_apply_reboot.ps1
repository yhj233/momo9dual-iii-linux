$ErrorActionPreference = 'Continue'
$port = 'COM64'
$outFile = 'C:\Users\USER\WorkBuddy\2026-11-20-19-12-22\images\serial_probe_out.txt'
$sp = New-Object System.IO.Ports.SerialPort
$sp.PortName = $port
$sp.BaudRate = 115200
$sp.DataBits = 8
$sp.Parity = [System.IO.Ports.Parity]::None
$sp.StopBits = [System.IO.Ports.StopBits]::One
$sp.ReadTimeout = 500
$sp.WriteTimeout = 3000
$sb = New-Object System.Text.StringBuilder

function Drain([int]$ms) {
    $deadline = (Get-Date).AddMilliseconds($ms)
    while ((Get-Date) -lt $deadline) {
        try {
            $b = New-Object byte[] 16384
            $c = $sp.Read($b, 0, $b.Length)
            if ($c -gt 0) { [void]$sb.Append([System.Text.Encoding]::UTF8.GetString($b, 0, $c)) }
        } catch { }
    }
}
function Cmd([string]$c, [int]$waitMs) {
    [void]$sb.Append("`n### CMD: $c`n")
    $sp.Write($c); $sp.Write([char]13); Drain $waitMs
}

try {
    $sp.Open()
    Drain 500
    Cmd 'cp -f /tmp/new.dtb /boot/sun8i-a23-q8-tablet.dtb && echo DTB_REPLACED; ls -l /boot/sun8i-a23-q8-tablet.dtb /boot/dtb.bak; md5sum /boot/sun8i-a23-q8-tablet.dtb' 1600
    Cmd 'cd /lib/firmware/silead && ln -sf gsl1680-inet86dz.fw gsl1680.fw && ls -l' 1200
    Cmd 'sync; echo SYNCED' 1500
    Cmd 'echo ===REBOOTING===; sync; sleep 1; reboot' 2500
    $sp.Close()
} catch {
    [void]$sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
