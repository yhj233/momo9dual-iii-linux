echo "=== INTERFACES ==="
ls -d /sys/bus/usb/devices/2-1:1.* 2>/dev/null
for i in /sys/bus/usb/devices/2-1:1.*; do echo -n "$(basename $i) driver="; readlink -f $i/driver 2>/dev/null || echo NONE; done
echo "=== STOP UDEV ==="
rc-service udev stop 2>&1 | tail -2 || /etc/init.d/udev stop 2>&1 | tail -2
pkill -9 udevd 2>/dev/null; sleep 1
echo "udev procs: $(pgrep -c udevd 2>/dev/null || echo 0)"
echo "=== UNBIND iface from usb ==="
echo -n "2-1:1.0" > /sys/bus/usb/drivers/usb/unbind 2>&1; echo "unbind_rc=$?"
sleep 1
echo "=== BIND iface to rtl8xxxu ==="
echo -n "2-1:1.0" > /sys/bus/usb/drivers/rtl8xxxu/bind 2>&1; echo "bind_rc=$?"
sleep 3
echo "=== driver now ==="
readlink -f /sys/bus/usb/devices/2-1:1.0/driver 2>/dev/null || echo NONE
echo "=== WLAN0 ==="
ip link show wlan0 2>&1 | head -3
echo "=== DMESG ==="
dmesg 2>/dev/null | grep -iE "rtl8xxxu|wlan0|firmware.*8188" | tail -15
echo "=== DONE_IFACE ==="
