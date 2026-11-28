#!/bin/sh
DRI=/usr/lib/arm-linux-gnueabihf/dri/lima_dri.so
echo "=== kmsro driver names in fat binary ==="
strings $DRI | grep -iE '^simpledrm$|simple-framebuffer|kmsro|lima|sun4i' | sort -u | head -40
echo "=== does it know simpledrm ==="
strings $DRI | grep -c simpledrm
echo "=== EGL on card1 with loader debug ==="
MESA_LOADER_DEBUG=all DISPLAY=:0 eglinfo -B 2>&1 | grep -iE 'simpledrm|lima|swrast|kmsro|failed|DRI' | head -30
echo "=== DONE ==="
