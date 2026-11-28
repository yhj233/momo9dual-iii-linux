echo "=== DEVICE STATE ==="
for d in /sys/bus/usb/devices/2-1; do
  echo -n "driver="; readlink -f $d/driver 2>/dev/null || echo NONE
  echo -n "bDeviceClass="; cat $d/bDeviceClass 2>/dev/null
  ls $d/ | grep -E "2-1:" | head
done
echo "=== rtl8xxxu bind again with error ==="
echo -n "2-1" > /sys/bus/usb/drivers/rtl8xxxu/bind 2>&1; echo "bind2_rc=$?"
sleep 2
echo "=== new driver? ==="
readlink -f /sys/bus/usb/devices/2-1/driver 2>/dev/null || echo NONE
echo "=== dmesg last 12 ==="
dmesg 2>/dev/null | tail -12
echo "=== DONE ==="
