echo "=== UP ==="; uptime
echo "=== BL ==="; cat /sys/class/backlight/backlight/brightness
echo "=== MCE_PS ==="; ps aux 2>/dev/null | grep "[m]ce" | head -3
echo "=== MCE_LOG ==="; grep -i -E "module|display" /var/log/mce.log 2>/dev/null | tail -8
echo "=== MCE_LOG2 ==="; tail -15 /var/log/mce.log 2>/dev/null || tail -15 /var/log/daemon.log 2>/dev/null
echo "=== XRUN ==="; ps aux 2>/dev/null | grep -c "[X]org"
