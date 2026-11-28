echo "=== MCE_INI ==="; sed -n '1,200p' /etc/mce/mce.ini
echo "=== MCE_INI2 ==="; sed -n '200,420p' /etc/mce/mce.ini
echo "=== KEEPBL_SH ==="; cat /usr/local/bin/keep-backlight.sh 2>&1
echo "=== STOP_KEEPBL ==="; /etc/init.d/keep-backlight stop 2>&1; rc-update del keep-backlight default 2>&1
echo "=== FBCLASS ==="; ls /sys/class/graphics/; cat /sys/class/graphics/fb0/blank 2>&1
