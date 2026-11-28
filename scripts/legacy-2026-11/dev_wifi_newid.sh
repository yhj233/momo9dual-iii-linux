echo "=== driver dir ==="
ls -la /sys/bus/usb/drivers/rtl8xxxu/
echo "=== all id files ==="
find /sys/bus/usb/drivers/rtl8xxxu/ -type f | head -20
echo "=== try new_id ==="
echo -n "0bda 0179" > /sys/bus/usb/drivers/rtl8xxxu/new_id 2>&1; echo "newid_rc=$?"
echo -n "0bda 0179 ff" > /sys/bus/usb/drivers/rtl8xxxu/new_id 2>&1; echo "newid2_rc=$?"
sleep 2
echo "=== iface driver ==="
readlink -f /sys/bus/usb/devices/2-1:1.0/driver 2>/dev/null || echo NONE
echo "=== wlan0 ==="
ip link show wlan0 2>&1 | head -3
echo "=== DONE_NEWID ==="
