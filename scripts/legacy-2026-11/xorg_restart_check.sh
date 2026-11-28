#!/bin/sh
echo "=== X PROCS ==="
ps aux | grep -E '[X]org|[X]vfb|[h]ildon' | head -20
echo "=== XORG INIT SCRIPT ==="
ls -l /etc/init.d/ | grep -iE 'xorg|x11|hildon|display|leste'
echo "=== RC LINKS ==="
ls -l /etc/rc2.d/ 2>/dev/null | grep -iE 'xorg|x11|hildon'
echo "=== DISPLAY ENV ==="
echo "DISPLAY=$DISPLAY"
echo "=== glxinfo module check ==="
DISPLAY=:0 glxinfo -B 2>&1 | grep -iE 'renderer string|accelerated' | head -5
echo "=== DONE ==="
