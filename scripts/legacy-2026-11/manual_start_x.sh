#!/bin/sh
echo "=== manual start Xorg ==="
/usr/bin/Xorg -dpms -s 0 -logfile /tmp/Xorg.0.log -logverbose 1 -nolisten tcp -noreset -s 0 -core >/tmp/Xstart.out 2>&1 &
echo "started pid=$!"
sleep 12
echo "=== X PROC ==="
ps aux | grep -E '[X]org' | head -2
echo "=== X LOG GLAMOR/DRI ==="
grep -iE 'glamor|DRI3|DRI2|Refusing|kmsro|simpledrm|modeset.*using drv|glxinfo' /tmp/Xorg.0.log | tail -20
echo "=== GLXINFO ==="
DISPLAY=:0 glxinfo -B 2>&1 | grep -iE 'Vendor:|Device:|Accelerated:|renderer string' | head -10
echo "=== DONE ==="
