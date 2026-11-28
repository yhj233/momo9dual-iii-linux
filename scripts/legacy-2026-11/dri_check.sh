#!/bin/sh
echo "=== ALL DRI DRIVERS ==="
ls -li /usr/lib/arm-linux-gnueabihf/dri/ 2>/dev/null
echo "=== GBM BACKENDS ==="
ls -li /usr/lib/arm-linux-gnueabihf/gbm/ 2>/dev/null
echo "=== kmsro symlinks anywhere ==="
find /usr/lib -name '*kmsro*' 2>/dev/null
echo "=== MESA VERSION ==="
dpkg -l 2>/dev/null | grep -iE 'libgl1-mesa|mesa-vulkan|libegl|libgbm|libglapi' | head -20
echo "=== DONE ==="
