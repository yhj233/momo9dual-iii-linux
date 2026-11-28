echo "=== UNLOAD old rtl8xxxu ==="
rmmod rtl8xxxu 2>&1; echo "rmmod_rc=$?"
echo "=== LOAD r8188eu ==="
insmod /root/r8188eu.ko 2>&1; echo "insmod_rc=$?"
sleep 2
echo "=== driver registered? ==="
ls /sys/bus/usb/drivers/ | grep -iE "r8188|rtl" || echo NO_DRIVER_DIR
echo "=== DMESG ==="
dmesg 2>/dev/null | grep -iE "r8188|8188e|wlan" | tail -15
echo "=== device/iface state ==="
readlink -f /sys/bus/usb/devices/2-1:1.0/driver 2>/dev/null || echo NO_IFACE
echo "=== DONE_LOAD8188 ==="
