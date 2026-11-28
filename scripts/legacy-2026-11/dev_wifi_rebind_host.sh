echo "=== EHCI driver bind path ==="
ls -l /sys/bus/platform/drivers/ehci-platform/ 2>/dev/null | head
echo "=== rebind ehci controller ==="
echo -n "1c1a000.usb" > /sys/bus/platform/drivers/ehci-platform/unbind 2>&1; echo "unbind_rc=$?"
sleep 2
echo -n "1c1a000.usb" > /sys/bus/platform/drivers/ehci-platform/bind 2>&1; echo "bind_rc=$?"
sleep 4
echo "=== device tree now ==="
ls -d /sys/bus/usb/devices/2-1* 2>/dev/null || echo NO_DEV
for d in /sys/bus/usb/devices/2-1 /sys/bus/usb/devices/2-1:1.0; do [ -d "$d" ] && { echo "$(basename $d): driver=$(readlink -f $d/driver 2>/dev/null || echo NONE)"; }; done
echo "=== wlan0 ==="
ip link show wlan0 2>&1 | head -3
echo "=== dmesg ==="
dmesg 2>/dev/null | grep -iE "usb 2-1|rtl8xxxu|0bda|wlan|new high-speed" | tail -20
echo "=== DONE_REBIND ==="
