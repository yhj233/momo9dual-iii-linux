#!/bin/sh
echo "=== KERNEL ==="
uname -r
echo "=== DRM CLASS ==="
ls -l /sys/class/drm/
echo "=== DEV DRI ==="
ls -l /dev/dri/ 2>/dev/null || echo "no /dev/dri"
echo "=== DMESG GPU/FB ==="
dmesg | grep -iE 'simpledrm|simple-framebuffer|drm_fbdev|lima|drm ' | tail -30
echo "=== XORG LOG GLX/DRIVER ==="
grep -iE 'LoadModule.*(modesetting|fbdev|glamor)|DRI|renderer|simpledrm' /var/log/Xorg.0.log 2>/dev/null | tail -20
echo "=== KMS_CHECK_DONE ==="
