echo "=== XORG LOG PATH ==="
ls -la /var/log/Xorg.0.log /root/.xsession-errors 2>/dev/null | head -4
LOG=$(ls /var/log/Xorg.0.log 2>/dev/null || echo /tmp/Xorg.0.log)
echo "USING $LOG"
grep -iE "Composite|RENDER|DRI|glamor|EXA|ShadowFB|NoAccel|fbdev" $LOG 2>/dev/null | head -14
echo "=== DRI MODULES ==="
ls /usr/lib/arm-linux-gnueabihf/dri/ 2>/dev/null | tr '\n' ' '
echo ""
ls /usr/lib/dri/ 2>/dev/null | tr '\n' ' '
echo ""
echo "=== MESA ==="
dpkg -l 2>/dev/null | grep -iE "mesa|libegl|libgles" | awk '{print $2, $3}' | head -8
echo "=== ZRAM ==="
lsmod 2>/dev/null | grep -iE "zram|zsmalloc" || echo NO_ZRAM_MOD
ls /sys/block/ 2>/dev/null | grep zram || echo NO_ZRAM_BLOCK
grep -c CONFIG_ZRAM /boot/config-* 2>/dev/null | head -2
echo "=== X CONF ==="
cat /etc/X11/xorg.conf.d/*.conf 2>/dev/null | grep -vE "^\s*$" | head -30
echo "=== RUNNING SERVICES ==="
ps -eo pcpu,rss,comm --sort=-rss 2>/dev/null | head -16
echo "=== MEMINFO ==="
cat /proc/meminfo | grep -E "MemTotal|MemFree|Cached|Buffers|SwapTotal"
echo "=== DONE3 ==="
