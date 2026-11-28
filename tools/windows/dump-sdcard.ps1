# 整盘 dump SD 卡（管理员运行）—— 支持断点续读 + 坏块跳过
# 已有 .img 则从文件末尾继续，只补没读到的部分
# 用法: powershell -ExecutionPolicy Bypass -File dump-sdcard.ps1

$ErrorActionPreference = 'Stop'
$base = 'C:\Users\USER\WorkBuddy\2026-11-20-19-12-22'
$log  = Join-Path $base 'backup\dump-sdcard.log'
$badl = Join-Path $base 'backup\dump-sdcard.badsectors.txt'
$img  = Join-Path $base 'backup\momo9-p717-2026-11-28.img'
$dev  = '\\.\PHYSICALDRIVE5'

function W([string]$m) {
    $line = (Get-Date -Format 'HH:mm:ss') + ' ' + $m
    Add-Content -Path $log -Value $line -Encoding utf8
    Write-Host $line
}

$src = $null
$dst = $null
try {
    $disk  = Get-Disk -Number 5
    $total = [int64]$disk.Size
    $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    W ("BEGIN admin=$admin dev=$dev diskTotal=$total")

    $start = 0
    if (Test-Path $img) { $start = (Get-Item $img).Length }
    if ($start -ge $total) {
        W "img already complete ($start >= $total), only hashing"
    } else {
        W "resume from byte $start ($([math]::Round($start/1MB,2)) MiB), remaining $([math]::Round(($total-$start)/1MB,2)) MiB"
        if ($start -eq 0 -and (Test-Path $badl)) { Remove-Item $badl -Force }

        $src = [System.IO.File]::Open($dev, 'Open', 'Read', 'ReadWrite')
        $dst = [System.IO.File]::Open($img, 'OpenOrCreate', 'Write', 'ReadWrite')
        $dst.SetLength($start)
        $src.Position = $start
        $dst.Position = $start

        $buf = New-Object byte[] 4194304   # 4 MB
        $pos = $start
        $badCount = 0
        $lastReport = $start
        $sw = [Diagnostics.Stopwatch]::StartNew()

        while ($pos -lt $total) {
            $want = [int][Math]::Min(4194304, $total - $pos)
            try {
                $n = $src.Read($buf, 0, $want)
                if ($n -le 0) { W "read returned 0 at $pos, stop"; break }
                $dst.Position = $pos
                $dst.Write($buf, 0, $n)
                $pos += $n
            }
            catch {
                W ("block FAIL at {0} : {1}" -f $pos, $_.Exception.Message)
                # 降级：逐 512 字节读，坏扇区记下来并填 0，继续往后
                $nb = [int][Math]::Min($want, $total - $pos)
                for ($o = 0; $o -lt $nb; $o += 512) {
                    try {
                        $src.Position = $pos + $o
                        $k = $src.Read($buf, 0, 512)
                        if ($k -gt 0) {
                            $dst.Position = $pos + $o
                            $dst.Write($buf, 0, $k)
                        }
                    }
                    catch {
                        $badCount++
                        Add-Content -Path $badl -Value ("sector_offset=" + ($pos + $o))
                    }
                }
                $pos += $nb
            }
            if (($pos - $lastReport) -ge 67108864) {
                $lastReport = $pos
                $mbps = [math]::Round((($pos - $start)/1MB) / [math]::Max($sw.Elapsed.TotalSeconds, 0.001), 1)
                W ("progress {0:N2}/{1:N2} MiB ({2:N1}%) {3} MB/s bad={4}" -f ($pos/1MB), ($total/1MB), (100*$pos/$total), $mbps, $badCount)
            }
        }

        $dst.Flush()
        $dst.SetLength($total)
        $dst.Close(); $dst = $null
        $src.Close(); $src = $null
        W ("read done pos=$pos total=$total badSectors=$badCount elapsed=" + [int]$sw.Elapsed.TotalSeconds + "s")
    }

    $fi = Get-Item $img
    W ("file size = " + $fi.Length)
    W "hashing..."
    $h = Get-FileHash -Path $img -Algorithm SHA256
    W ("sha256=" + $h.Hash)
    Set-Content -Path ($img + '.sha256') -Value ($h.Hash + '  ' + (Split-Path $img -Leaf)) -Encoding ascii
    W "DONE"
}
catch {
    W ("ERROR: " + $_.Exception.Message)
    if ($dst) { try { $dst.Flush(); $dst.Close() } catch {} }
    if ($src) { try { $src.Close() } catch {} }
    W "FAILED"
}
