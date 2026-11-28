echo "===== UNAME ====="
uname -a
echo "===== DRI DEV ====="
ls -l /dev/dri/ 2>&1
echo "===== SYS DRM ====="
ls -l /sys/class/drm/ 2>&1
echo "===== LSMOD ====="
lsmod 2>/dev/null | grep -iE 'lima|mali|sun8i|drm|de2' 2>&1
echo "===== DMESG GPU ====="
dmesg 2>/dev/null | grep -iE 'lima|mali|gpu|mixer|de2|drm' | tail -40
echo "===== DRI SO DIR ====="
ls -l /usr/lib/arm-linux-gnueabihf/dri/ 2>&1 | head -40
echo "===== LIMA DRI FIND ====="
find /usr/lib -name '*lima*' 2>/dev/null
echo "===== XORG DRIVERS ====="
ls -l /usr/lib/xorg/modules/drivers/ 2>&1
echo "===== XORG CONF ====="
ls -l /etc/X11/xorg.conf.d/ 2>&1
cat /etc/X11/xorg.conf.d/*.conf 2>/dev/null
echo "===== GLX TOOLS ====="
which glxinfo glxgears Xorg 2>&1
echo "===== DT GPU COMPAT ====="
find /proc/device-tree -maxdepth 5 -name compatible 2>/dev/null | while read f; do c=$(tr -d '\0' < "$f"); case "$c" in *[Mm]ali*|*lima*) echo "$f = $c";; esac; done
echo "===== GPU CLAIMS ====="
grep -iE 'gpu|mali' /proc/interrupts 2>&1
echo "===== PROBE DONE ====="
