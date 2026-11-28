param([int]$Tries = 18, [int]$IntervalSec = 4)
$ok = $false
for ($i = 1; $i -le $Tries; $i++) {
    $sp = $null
    try {
        $sp = New-Object System.IO.Ports.SerialPort 'COM62', 115200, 'None', 8, 'One'
        $sp.ReadTimeout = 400
        $sp.WriteTimeout = 2000
        $sp.Open()
        $sp.DtrEnable = $true
        $sp.Write([string][char]13)
        Start-Sleep -Milliseconds 800
        $b = New-Object byte[] 8192
        $c = $sp.Read($b, 0, $b.Length)
        if ($c -gt 0) {
            $s = [Text.Encoding]::UTF8.GetString($b, 0, $c)
            $s = $s.Replace([string][char]13, ' ')
            Write-Output ("TRY " + $i + " OK: " + $s)
            $sp.Close()
            $ok = $true
            break
        }
        $sp.Close()
    } catch {
        if ($sp -and $sp.IsOpen) { $sp.Close() }
    }
    Start-Sleep -Seconds $IntervalSec
}
Write-Output ("RESULT ok=" + $ok)
