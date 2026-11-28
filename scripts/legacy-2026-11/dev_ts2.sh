dtc -I dtb -O dts /boot/sun8i-a23-q8-tablet.dtb 2>/dev/null | sed -n "/touchscreen@0/,/};/p" | head -20
echo "=== XORG CONF ==="
cat /etc/X11/xorg.conf.d/99-fbdev.conf
