DEV=2-1
echo "=== UNBIND generic usb ==="
echo -n "$DEV" > /sys/bus/usb/drivers/usb/unbind 2>&1
echo "unbind_rc=$?"
sleep 1
echo "=== BIND rtl8xxxu ==="
echo -n "$DEV" > /sys/bus/usb/drivers/rtl8xxxu/bind 2>&1
echo "bind_rc=$?"
sleep 3
echo "=== WLAN0 ==="
ip link show wlan0 2>&1 | head -4
echo "=== DMESG ==="
dmesg 2>/dev/null | grep -iE "rtl8xxxu|rtl8188|wlan0|firmware" | tail -20
echo "=== SCAN ==="
iwlist wlan0 scan 2>&1 | grep -E "Cell |ESSID|Quality|Channel" | head -40
echo "=== DONE_BIND ==="
