echo "=== BOOT ==="
uname -r; uptime
echo "=== IP ==="
ip -4 addr show | grep -o 'inet 192.168.2.[0-9]*' | grep -v 127 || echo NO_IP
echo "=== DRM devices ==="
ls -la /dev/dri/ 2>/dev/null
echo "=== sys class drm ==="
ls -l /sys/class/drm/ 2>/dev/null | head -20
echo "=== dmesg sun4i/drm/lima ==="
dmesg | grep -iE 'sun4i|simpledrm|simple-framebuffer|drm|lima|panel|backlight|pwm_bl' | tail -40
echo "=== binddrm nodes in DT ==="
ls /proc/device-tree/soc@1c00000/ 2>/dev/null | grep -iE 'display|lcd|drc|frontend|backend' || echo "no display dirs via /proc (check /sys)"
echo "=== Xorg renderer ==="
DISPLAY=:0 glxinfo -B 2>/dev/null | grep -iE 'renderer string|OpenGL renderer|Accelerated' || echo NO_GLXINFO
echo "=== Xorg driver in log ==="
grep -iE 'modesetting|fbdev|glamor|Refusing|DRI2|DRI3' /var/log/Xorg.0.log 2>/dev/null | tail -20
echo "=== desktop processes ==="
ps aux | grep -iE 'hildon-desktop' | grep -v grep | head -3
echo "=== DONE_VERIFY_SUN4I ==="
