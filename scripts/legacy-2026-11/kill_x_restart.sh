#!/bin/sh
echo "=== killing Xorg for dsmetool respawn ==="
pkill -f '/usr/lib/xorg/Xorg' 2>/dev/null || pkill Xorg 2>/dev/null
echo "killed, waiting respawn"
sleep 8
echo "=== X PROC ==="
ps aux | grep -E '[X]org' | head -2
echo "=== GLXINFO ==="
DISPLAY=:0 glxinfo -B 2>&1 | grep -iE 'Vendor:|Device:|Accelerated:|renderer string' | head -10
echo "=== DONE ==="
