#!/bin/sh
echo "=== UPTIME ==="
uptime
echo "=== XORG PROC ==="
ps aux | grep -E '[X]org' | head -2
echo "=== XORG LOG DRIVER ==="
grep -iE 'Loading /.*(modesetting|fbdev|glamor)_drv|LoadModule: "(modesetting|fbdev|glamor)"|GLX|DRI2|simpledrm' /tmp/Xorg.0.log 2>/dev/null | tail -25
echo "=== GLXINFO ==="
DISPLAY=:0 glxinfo -B 2>&1 | grep -iE 'Vendor:|Device:|Accelerated:|renderer string' | head -10
echo "=== VERIFY_DONE ==="
