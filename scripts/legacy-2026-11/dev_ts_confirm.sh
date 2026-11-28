echo "=== BOOT DTB ==="
ls -la /boot/*.dtb 2>/dev/null | head -8
echo "=== TS NODE ==="
dtc -I dtb -O dts /boot/dtb 2>/dev/null | grep -A 16 "touchscreen@0" | head -20
echo "=== FW ==="
ls -la /lib/firmware/silead/ 2>/dev/null
md5sum /lib/firmware/silead/*.fw 2>/dev/null
echo "=== TS DRIVER ==="
dmesg 2>/dev/null | grep -i silead | tail -4
echo "=== INITD ==="
ls /etc/init.d/ | grep -iE "silead|backlight" 
echo "=== DONE4 ==="
