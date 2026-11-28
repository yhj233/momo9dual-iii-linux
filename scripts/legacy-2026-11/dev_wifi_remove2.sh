echo "=== BEFORE ==="
ls -d /sys/bus/usb/devices/2-1* 2>/dev/null
echo "=== REMOVE device (correct path) ==="
echo -n "1" > /sys/bus/usb/devices/2-1/remove 2>&1; echo "remove_rc=$?"
sleep 2
echo "GONE? $(ls -d /sys/bus/usb/devices/2-1 2>/dev/null || echo YES_GONE)"
echo "=== RESCAN host controller ==="
echo -n "1" > /sys/devices/platform/soc@1c00000/1c1a000.usb/rescan 2>&1; echo "rescan_rc=$?"
sleep 3
echo "=== AFTER ==="
ls -d /sys/bus/usb/devices/2-1* 2>/dev/null
echo "=== interfaces ==="
ls -d /sys/bus/usb/devices/2-1:1.* 2>/dev/null || echo NO_IFACE
echo "=== driver ==="
readlink -f /sys/bus/usb/devices/2-1/driver 2>/dev/null || echo NONE
echo "=== dmesg ==="
dmesg 2>/dev/null | grep -iE "usb 2-1|rtl8xxxu|0bda|wlan" | tail -20
echo "=== DONE_REMOVE2 ==="
