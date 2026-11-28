echo "=== iface driver detail ==="
readlink -f /sys/bus/usb/devices/2-1:1.0/driver 2>/dev/null
echo "=== modalias ==="
cat /sys/bus/usb/devices/2-1:1.0/modalias 2>/dev/null
echo "=== bInterfaceClass ==="
cat /sys/bus/usb/devices/2-1:1.0/bInterfaceClass /sys/bus/usb/devices/2-1:1.0/bInterfaceSubClass /sys/bus/usb/devices/2-1:1.0/bInterfaceProtocol 2>/dev/null
echo "=== rtl8xxxu new_id support check ==="
cat /sys/bus/usb/drivers/rtl8xxxu/new_id 2>/dev/null && echo HAS_NEWID || echo NO_NEWID
echo "=== unbind iface ==="
echo -n "2-1:1.0" > /sys/bus/usb/drivers/usb/unbind 2>&1; echo "unbind_rc=$?"
sleep 1
echo "=== bind to rtl8xxxu ==="
echo -n "2-1:1.0" > /sys/bus/usb/drivers/rtl8xxxu/bind 2>&1; echo "bind_rc=$?"
sleep 3
echo "=== driver now ==="
readlink -f /sys/bus/usb/devices/2-1:1.0/driver 2>/dev/null || echo NONE
echo "=== wlan0 ==="
ip link show wlan0 2>&1 | head -3
echo "=== dmesg ==="
dmesg 2>/dev/null | grep -iE "rtl8xxxu|wlan0|8188|firmware" | tail -20
echo "=== SCAN ==="
iwlist wlan0 scan 2>&1 | grep -E "Cell |ESSID|Quality|Channel" | head -30
echo "=== DONE_BIND4 ==="
