echo "=== MCE_HEAD ==="; sed -n '1,200p' /etc/mce/mce.ini | grep -v '^#' | grep -v '^$'
echo "=== DMESG_BL ==="; dmesg 2>/dev/null | grep -i -E "backlight|pwm|blank" | tail -10
echo "=== BLVAL ==="; cat /sys/class/backlight/backlight/brightness; echo "/"; cat /sys/class/backlight/backlight/max_brightness
