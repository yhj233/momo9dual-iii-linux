#!/bin/sh
echo "=== X PROC ==="
ps aux | grep -E '[X]org' | head -2
echo "=== HILDON DESKTOP ==="
ps aux | grep -E '[h]ildon-desktop' | head -2
echo "=== XORG DRIVER IN USE ==="
grep -iE 'modeset\(0\): using drv|Loading .*(modesetting|fbdev)_drv' /tmp/Xorg.0.log | tail -5
echo "=== CURRENT RENDERER ==="
DISPLAY=:0 glxinfo -B 2>&1 | grep -iE 'renderer string|Accelerated' | head -3
echo "=== DONE ==="
