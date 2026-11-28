echo "=== FULL DMESG TAIL ==="
dmesg 2>/dev/null | tail -35
echo "=== USB DRIVER BIND ==="
ls /sys/bus/usb/drivers/rtl8xxxu/ 2>/dev/null
echo "--- bind file ---"
cat /sys/bus/usb/drivers/rtl8xxxu/bind 2>/dev/null || echo NO_BIND
echo "=== DEVICE 0bda:0179 ==="
for d in /sys/bus/usb/devices/*/; do v=$(cat $d/idVendor 2>/dev/null); p=$(cat $d/idProduct 2>/dev/null); if [ "$v" = "0bda" ] && [ "$p" = "0179" ]; then echo "FOUND $(basename $d)"; echo -n "driver="; readlink -f $d/driver 2>/dev/null || echo NONE; echo -n "bind_possible="; ls $d/uevent >/dev/null 2>&1 && echo yes; fi; done
echo "=== DONE_DIAG ==="
