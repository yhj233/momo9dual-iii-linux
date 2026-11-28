echo "=== ALL USB DEVICES TREE ==="
for d in /sys/bus/usb/devices/*/; do echo "--- $(basename $d) ---"; echo -n "  vendor="; cat $d/idVendor 2>/dev/null; echo -n "  product="; cat $d/idProduct 2>/dev/null; echo -n "  devnum="; cat $d/devnum 2>/dev/null; echo -n "  bNumInterfaces="; cat $d/bNumInterfaces 2>/dev/null; echo -n "  driver="; readlink -f $d/driver 2>/dev/null || echo NONE; done
echo "=== 2-1 children ==="
ls -la /sys/bus/usb/devices/2-1/ | head -30
echo "=== 2-1 uevent ==="
cat /sys/bus/usb/devices/2-1/uevent 2>/dev/null
echo "=== try re-enumerate: remove+rescan ==="
echo -n "1" > /sys/bus/usb/drivers/rtl8xxxu/uevent 2>/dev/null
echo "=== DONE_TREE ==="
