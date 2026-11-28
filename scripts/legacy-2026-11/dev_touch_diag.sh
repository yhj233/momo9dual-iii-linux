echo "=== UNAME ==="; uname -a
echo "=== INPUT ==="; ls -l /dev/input/ 2>&1
echo "=== TOOLS ==="; for t in evtest python3 python busybox od hexdump xinput xset; do printf "%s=" "$t"; command -v $t 2>/dev/null || echo NO; done
echo "=== DEVS ==="; cat /proc/bus/input/devices 2>&1
echo "=== DTS ==="; D="/sys/firmware/devicetree/base/soc@1c00000/i2c@1c2ac00/touchscreen@0"; ls "$D" 2>&1
for f in touchscreen-size-x touchscreen-size-y name compatible status; do printf "%s=" "$f"; cat "$D/$f" 2>/dev/null | tr -d '\000'; echo; done
echo "=== SVC ==="; ls /etc/init.d/ | grep -E "silead|keep"
echo "=== XORGCONF ==="; cat /etc/X11/xorg.conf.d/*.conf 2>&1
echo "=== DMESG ==="; dmesg 2>/dev/null | grep -i -E "silead|gsl|input:" | tail -25
echo "=== XVAR ==="; ls /var/log/ 2>&1 | head
