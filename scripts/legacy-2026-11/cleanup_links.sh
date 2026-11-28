#!/bin/sh
DRI=/usr/lib/arm-linux-gnueabihf/dri
rm -f $DRI/simpledrm_dri.so $DRI/kmsro_dri.so
echo "removed invalid links"
ls -l $DRI/simpledrm_dri.so $DRI/kmsro_dri.so 2>&1 | head -4
echo "=== current KMS cards ==="
ls -l /sys/class/drm/ | grep -E 'card[0-9]'
echo "=== sun4i-drm driver in kernel? ==="
grep -iE 'sun4i|de2|tcon|mixer' /proc/modules | head -10
echo "=== DONE ==="
