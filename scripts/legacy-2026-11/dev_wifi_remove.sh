PORT=/sys/devices/platform/soc@1c00000/1c1a000.usb/usb2/2-0:1.0/usb2-port1
echo "=== port power/connect ==="
cat $PORT/port.connected $PORT/port.enabled 2>/dev/null
echo "=== REMOVE device ==="
echo -n "2-1" > /sys/bus/usb/devices/usb2/remove 2>&1; echo "remove_rc=$?"
sleep 2
echo "=== device still there? ==="
ls -d /sys/bus/usb/devices/2-1 2>/dev/null && echo STILL_THERE || echo GONE
echo "=== RESCAN ==="
echo -n "1" > /sys/bus/pci/rescan 2>/dev/null
echo -n "1" > /sys/bus/usb/rescan 2>/dev/null
# ehci platform: trigger via device remove/rescan
echo -n "1" > /sys/devices/platform/soc@1c00000/1c1a000.usb/uevent 2>/dev/null
sleep 3
echo "=== after rescan ==="
ls -d /sys/bus/usb/devices/2-1* 2>/dev/null | head
echo "=== dmesg ==="
dmesg 2>/dev/null | grep -iE "usb 2-1|rtl8xxxu|0bda|wlan" | tail -20
echo "=== DONE_REMOVE ==="
