echo "=== UP ==="; uptime; uname -r
echo "=== SILEAD ==="; dmesg 2>/dev/null | grep -i silead | tail -6
echo "=== DEV ==="; ls /dev/input/event*
echo "=== XRUN ==="; ps aux 2>/dev/null | grep -c "[X]org"
