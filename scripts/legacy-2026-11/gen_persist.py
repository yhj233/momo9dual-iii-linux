import os
import base64, os

BASE = os.path.dirname(os.path.abspath(__file__))

FILES = {
    '/usr/local/bin/keep-backlight.sh': """#!/bin/sh
while true; do
  echo 10 > /sys/class/backlight/backlight/brightness 2>/dev/null
  sleep 2
done
""",
    '/etc/init.d/silead-reprobe': """#!/sbin/openrc-run
description="Re-probe silead touchscreen after rootfs is mounted"

depend() {
	after bootmisc
	before xorg
}

start() {
	ebegin "Re-probing silead touchscreen"
	if [ -e /sys/bus/i2c/drivers/silead_ts/bind ]; then
		echo 0-0040 > /sys/bus/i2c/drivers/silead_ts/unbind 2>/dev/null
		sleep 1
		echo 0-0040 > /sys/bus/i2c/drivers/silead_ts/bind 2>/dev/null
	fi
	i=0
	while [ $i -lt 15 ]; do
		if grep -q silead_ts /sys/class/input/input*/name 2>/dev/null; then
			break
		fi
		sleep 1
		i=$((i+1))
	done
	eend 0
}
""",
    '/etc/init.d/keep-backlight': """#!/sbin/openrc-run
description="Keep backlight at maximum brightness"

depend() {
	after mce
}

start() {
	ebegin "Starting backlight keeper"
	start-stop-daemon --start --background --make-pidfile --pidfile /run/keep-backlight.pid --exec /usr/local/bin/keep-backlight.sh
	eend $?
}

stop() {
	ebegin "Stopping backlight keeper"
	start-stop-daemon --stop --pidfile /run/keep-backlight.pid
	eend $?
}
""",
}

head = r"""$ErrorActionPreference = 'Continue'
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
function Raw([string]$c, [int]$waitMs) {
    $sp.Write($c)
    $sp.Write([char]13)
    Drain $waitMs
}
function Cmd([string]$c, [int]$waitMs) {
    [void]$sb.Append("`n### CMD: $c`n")
    Raw $c $waitMs
}
try {
    $sp.Open()
    Drain 600
    Raw '' 900
    Raw 'root' 700
    Raw os.environ.get("A23_PASS","") 1300
    Raw '' 600
    Cmd 'mkdir -p /usr/local/bin; rm -f /tmp/p*.b64; echo PREP_OK' 1000
"""

lines = [head]
CHUNK = 700
for idx, (path, content) in enumerate(FILES.items()):
    b64 = base64.b64encode(content.encode()).decode()
    chunks = [b64[i:i+CHUNK] for i in range(0, len(b64), CHUNK)]
    for ch in chunks:
        lines.append("    Raw 'echo -n %s >> /tmp/p%d.b64' 560\n" % (ch, idx))
    lines.append("    Cmd 'base64 -d /tmp/p%d.b64 > %s; chmod +x %s; echo WROTE_%d' 1400\n" % (idx, path, path, idx))

lines.append("""    Cmd 'head -3 /usr/local/bin/keep-backlight.sh; echo ---; head -3 /etc/init.d/silead-reprobe' 1600
    Cmd 'rc-update add silead-reprobe default 2>&1; rc-update add keep-backlight default 2>&1' 1800
    Cmd 'rc-service keep-backlight start 2>&1; sleep 2; ps aux | grep keep-backlight | grep -v grep' 2200
    Cmd 'cat /sys/class/backlight/backlight/brightness' 1000
    Cmd 'ls -l /etc/runlevels/default/silead-reprobe /etc/runlevels/default/keep-backlight 2>&1' 1200
    $sp.Close()
} catch {
    [void]$sb.Append("`nERR=" + $_.Exception.Message + "`n")
    if ($sp.IsOpen) { $sp.Close() }
}
[System.IO.File]::WriteAllText($outFile, $sb.ToString(), [System.Text.Encoding]::UTF8)
""")

open(os.path.join(BASE, 'serial_persist.ps1'), 'w', encoding='utf-8', newline='\r\n').write(''.join(lines))
print('script written, bytes', os.path.getsize(os.path.join(BASE, 'serial_persist.ps1')))
