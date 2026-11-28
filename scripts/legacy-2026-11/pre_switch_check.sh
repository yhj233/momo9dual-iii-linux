#!/bin/sh
echo "=== IP ==="
ip -4 addr show | grep 'inet ' | grep -v 127.0.0.1
echo "=== SSHD ==="
ps aux | grep -E '[s]shd' || echo "no sshd running"
echo "=== GLXINFO BEFORE ==="
DISPLAY=:0 glxinfo -B 2>&1 | grep -iE 'vendor|renderer|version|device|accelerated' || echo "glxinfo failed"
echo "=== XORG DRIVERS LOADED ==="
grep -iE 'Loading /.*(fbdev|modesetting|glamor|glx)_drv|LoadModule: "(fbdev|modesetting|glamor|glx)"' /var/log/Xorg.0.log 2>/dev/null | tail -20
echo "=== XORG CONF CURRENT ==="
ls -la /etc/X11/xorg.conf.d/
echo "=== PRE_CHECK_DONE ==="
