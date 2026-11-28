echo "=== INITD ==="; ls /etc/init.d/
echo "=== INITTAB ==="; grep -v '^#' /etc/inittab | grep -v '^$'
echo "=== MCEINI ==="; for f in /etc/mce/mce.ini.d/*.ini; do echo "--- $f"; cat "$f"; done 2>&1
echo "=== MCEINI_MAIN ==="; grep -n -i -E "blank|dim|autolock|tklock" /etc/mce/mce.ini 2>/dev/null | head -30
echo "=== BLANK ==="; cat /sys/class/graphics/fb0/blank 2>&1
echo "=== XRUN ==="; ps aux 2>/dev/null | grep -E "Xorg|hildon|matchbox|maemo" | grep -v grep
echo "=== KEEPBL ==="; cat /etc/init.d/keep-backlight 2>&1
