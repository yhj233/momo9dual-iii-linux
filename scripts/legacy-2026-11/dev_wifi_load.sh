echo "=== BEFORE ==="
ip link show wlan0 2>&1 | head -2
echo "=== INSMOD ==="
insmod /root/rtl8xxxu.ko 2>&1
echo "insmod_rc=$?"
echo "=== AFTER ==="
sleep 2
ip link show wlan0 2>&1 | head -3
echo "=== DMESG ==="
dmesg 2>/dev/null | grep -iE "rtl8xxxu|rtl8188|wlan0|usbcore.*0bda" | tail -20
echo "=== IWLIST SCAN ==="
iwlist wlan0 scan 2>&1 | grep -E "Cell |ESSID|Quality|Channel" | head -30
echo "=== DONE_INSMOD ==="
