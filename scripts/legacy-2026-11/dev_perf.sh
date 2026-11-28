echo "=== UPTIME ==="
uptime
echo "=== CPUINFO ==="
grep -E "Hardware|Revision|model name" /proc/cpuinfo | head -3
echo "=== CPUFREQ ==="
ls /sys/devices/system/cpu/cpu0/cpufreq/ 2>/dev/null | tr '\n' ' '
echo ""
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq 2>/dev/null
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_available_frequencies 2>/dev/null
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_available_governors 2>/dev/null
echo "=== MEM ==="
free -m 2>/dev/null || cat /proc/meminfo | head -5
echo "=== SWAP ==="
cat /proc/swaps
echo "=== LOAD ==="
cat /proc/loadavg
echo "=== TOP10 ==="
ps -eo pcpu,rss,comm --sort=-pcpu 2>/dev/null | head -11
echo "=== DRM ==="
ls /dev/dri/ 2>/dev/null || echo NO_DRI
lsmod 2>/dev/null | grep -iE "lima|mali|drm" | head -5
echo "=== XORG EXT ==="
grep -iE "Loading extension|Composite|DRI2|GLX|EXA|ShadowFB|NoAccel" /tmp/Xorg.0.log 2>/dev/null | head -20
echo "=== XORG DRIVER ==="
grep -iE "Using (fbdev|modesetting)|Framebuffer|depth 16|depth 24" /tmp/Xorg.0.log 2>/dev/null | head -10
echo "=== FBINFO ==="
cat /sys/class/graphics/fb0/virtual_size /sys/class/graphics/fb0/bits_per_pixel /sys/class/graphics/fb0/stride 2>/dev/null
echo "=== BACKLIGHT ==="
cat /sys/class/backlight/backlight/brightness 2>/dev/null
echo "=== DONE ==="
