echo "=== CARD0 DRIVER ==="
readlink -f /sys/class/drm/card0/device/driver 2>/dev/null
cat /sys/class/drm/card0/device/uevent 2>/dev/null | head -6
echo "=== DMESG DRM ==="
dmesg 2>/dev/null | grep -iE "drm|lima|mali|sun4i|disp|fb0:|simple-framebuffer" | head -20
echo "=== DMESG CPUFREQ ==="
dmesg 2>/dev/null | grep -iE "cpufreq|opp|cpu clk|hz" | head -10
echo "=== BOGOMIPS ==="
grep -i bogomips /proc/cpuinfo | head -2
echo "=== CPU DIR ==="
ls /sys/devices/system/cpu/ | tr '\n' ' '
echo ""
ls /sys/devices/system/cpu/cpu0/ | tr '\n' ' '
echo ""
echo "=== CPU CLK ==="
cat /sys/kernel/debug/clk/clk_summary 2>/dev/null | grep -iE "cpu|pll_cpu" | head -8
echo "=== LIMA ==="
dmesg 2>/dev/null | grep -i lima | head -5 || echo NO_LIMA_LOG
ls /sys/class/misc/ 2>/dev/null | grep -i -E "mali|lima" || echo NO_MALI_MISC
echo "=== XDPI ==="
DISPLAY=:0 xdpyinfo 2>/dev/null | grep -iE "^name of display|dimensions|number of extensions|Composite|RENDER|DRI2|GLX" | head -12
echo "=== XORG COMPOSITE ==="
grep -iE "Composite|RENDER" /tmp/Xorg.0.log 2>/dev/null | head -6
echo "=== FB WRITE TEST ==="
S=$(date +%s%N 2>/dev/null || echo 0)
dd if=/dev/zero of=/dev/fb0 bs=3200 count=480 2>&1 | tail -1
E=$(date +%s%N 2>/dev/null || echo 0)
echo "dd_done"
echo "=== DONE2 ==="
