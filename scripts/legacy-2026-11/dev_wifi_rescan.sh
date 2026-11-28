echo "=== PORT ==="
readlink -f /sys/bus/usb/devices/2-1/port
echo "=== bNumInterfaces / bNumConfigurations ==="
cat /sys/bus/usb/devices/2-1/bNumInterfaces /sys/bus/usb/devices/2-1/bNumConfigurations 2>/dev/null
echo "=== configuration value ==="
cat /sys/bus/usb/devices/2-1/bConfigurationValue 2>/dev/null
echo "=== TRIGGER RESCAN ==="
echo "2-1" > /sys/bus/usb/drivers/usb/unbind 2>/dev/null; echo "unbind_dev_rc=$?"
sleep 1
echo "2-1" > /sys/bus/usb/drivers/rtl8xxxu/bind 2>&1; echo "bind_dev_rc=$?"
sleep 2
echo "=== check interface now ==="
ls -d /sys/bus/usb/devices/2-1:1.* 2>/dev/null && echo HAS_IFACE || echo NO_IFACE
echo "=== dmesg ==="
dmesg 2>/dev/null | grep -iE "rtl8xxxu|wlan|0bda|new interface|usb 2-1" | tail -15
echo "=== DONE_RESCAN ==="
