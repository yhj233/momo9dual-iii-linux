echo "===== DRM CARDS ALL ====="
for d in /sys/class/drm/card*; do echo "--- $d ---"; ls "$d" 2>/dev/null; done
echo "===== DMESG DISPLAY ====="
dmesg 2>/dev/null | grep -iE 'sun4i|de2|mixer|tcon|hdmi|lvds|panel|framebuffer|drm|fb:' | head -80
echo "===== DT DISPLAY NODES ====="
find /proc/device-tree -maxdepth 4 -type d 2>/dev/null | grep -iE 'display|mixer|tcon|hdmi|lcd|gpu|framebuffer' | head -60
echo "===== FB ====="
cat /proc/fb 2>/dev/null; fbset 2>/dev/null | head -20
echo "===== XORG PROC ====="
ps aux 2>/dev/null | grep -iE 'Xorg|hildon|matchbox|clutter' | grep -v grep
echo "===== XORG INIT SCRIPT ====="
ls -l /etc/init.d/ 2>/dev/null | grep -iE 'xorg|x11|hildon|display'
for f in /etc/init.d/xorg /etc/init.d/S02xorg /etc/init.d/S03xorg; do [ -f "$f" ] && echo "--- $f ---" && cat "$f"; done
echo "===== PROBE3 DONE ====="
