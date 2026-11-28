#!/bin/sh
echo "=== DDRIVERS ==="
ls -l /usr/lib/xorg/modules/drivers/ 2>/dev/null | grep -iE 'modesetting|fbdev|glamor|glx'
echo "=== EXTENSIONS ==="
ls -l /usr/lib/xorg/modules/extensions/ 2>/dev/null | grep -iE 'glx|glamor'
echo "=== DRI SWRAST/LIMA ==="
ls -l /usr/lib/arm-linux-gnueabihf/dri/ 2>/dev/null | grep -iE 'swrast|lima|kmsro'
echo "=== XORG VERSION ==="
/usr/bin/Xorg -version 2>&1 | head -3
echo "=== DONE ==="
