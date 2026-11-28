param([string[]]$Commands)
$sp = New-Object System.IO.Ports.SerialPort
$sp.PortName='COM64'; $sp.BaudRate=115200; $sp.DataBits=8
$sp.Parity=[System.IO.Ports.Parity]::None; $sp.StopBits=[System.IO.Ports.StopBits]::One
$sp.ReadTimeout=500
function Drain($sec){
  $sb=New-Object System.Text.StringBuilder
  $d=(Get-Date).AddMilliseconds($sec*1000)
  while((Get-Date) -lt $d){
    try{ $b=New-Object byte[] 16384; $c=$sp.Read($b,0,$b.Length); if($c -gt 0){ [void]$sb.Append([System.Text.Encoding]::UTF8.GetString($b,0,$c)) } }catch{}
  }
  return $sb.ToString()
}
try{
  $sp.Open()
  Drain 800 | Out-Null
  foreach($c in $Commands){
    Write-Output "### CMD: $c"
    $sp.Write($c); $sp.Write([char]13)
    Start-Sleep -Milliseconds 600
    Write-Output (Drain 2500)
  }
}catch{ Write-Output ('ERR=' + $_.Exception.Message) }
finally{ if($sp.IsOpen){$sp.Close()} }
