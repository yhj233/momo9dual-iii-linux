$ErrorActionPreference='SilentlyContinue'
$sp = New-Object System.IO.Ports.SerialPort
$sp.PortName='COM64'; $sp.BaudRate=115200; $sp.DataBits=8
$sp.Parity=[System.IO.Ports.Parity]::None; $sp.StopBits=[System.IO.Ports.StopBits]::One
$sp.ReadTimeout=500
function Drain($ms){
  $sb=New-Object System.Text.StringBuilder
  $d=(Get-Date).AddMilliseconds($ms)
  while((Get-Date) -lt $d){
    try{ $b=New-Object byte[] 16384; $c=$sp.Read($b,0,$b.Length); if($c -gt 0){ [void]$sb.Append([System.Text.Encoding]::UTF8.GetString($b,0,$c)) } }catch{}
  }
  return $sb.ToString()
}
$log='C:\Users\USER\WorkBuddy\2026-11-20-19-12-22\images\serial_probe_out.txt'
"=== wait login $(Get-Date -Format o) ===" | Set-Content $log
$sp.Open()
Add-Content $log ('BOOT_LOG=' + (Drain 3000))
$sp.Write([char]13); Start-Sleep -Milliseconds 600
Add-Content $log ('AFTER_ENTER=' + (Drain 2500))
$sp.Write('root'); $sp.Write([char]13); Start-Sleep -Milliseconds 800
Add-Content $log ('AFTER_USER=' + (Drain 2000))
$sp.Write("$env:A23_PASS"); $sp.Write([char]13); Start-Sleep -Milliseconds 1500
Add-Content $log ('AFTER_PASS=' + (Drain 3000))
$sp.Close()
Add-Content $log 'DONE'
