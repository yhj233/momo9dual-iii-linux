#!/bin/sh
# 探测 X(depth-1 pixmap) 支持情况，结束后恢复 phosh
exec >/tmp/xpix-probe.log 2>&1
echo "=== $(date) xpix probe ==="

pkill -x java 2>/dev/null
pkill -x phosh 2>/dev/null
pkill -x phoc 2>/dev/null
sleep 6
chvt 2 2>/dev/null

Xorg :0 -noreset -nolisten tcp -novtswitch -config /opt/mc/xorg-mc.conf -logfile /tmp/xorg-probe.log &
XPID=$!
sleep 10

echo "--- sockets ---"
ls -l /tmp/.X11-unix/ 2>&1
echo "--- xpid alive? ---"
kill -0 $XPID 2>/dev/null && echo YES || echo NO

echo "--- pixmap test ---"
DISPLAY=:0 python3 /tmp/xpixmap-test.py 2>&1

kill $XPID 2>/dev/null
sleep 3
pkill -x Xorg 2>/dev/null
sleep 1

setsid env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin HOME=/root /usr/local/bin/phosh-start \
    >/tmp/phosh-relaunch.log 2>&1 </dev/null &
echo "=== done ==="
