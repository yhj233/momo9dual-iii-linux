echo "=== FIRMWARE rtlwifi ==="
ls -la /lib/firmware/rtlwifi/ 2>/dev/null | head -30 || echo NO_RTLWIFI_FW_DIR
find /lib/firmware -iname "*8188*" 2>/dev/null | head -10
echo "=== FIRMWARE top ==="
ls /lib/firmware/ 2>/dev/null | head -20
echo "=== TOOLS ==="
for t in iw iwlist iwconfig wpa_supplicant wpa_cli wlan0 ; do echo -n "$t: "; command -v $t 2>/dev/null || echo MISSING; done
echo "=== /lib/modules ==="
ls -la /lib/modules/ 2>/dev/null | head -10 || echo NO_LIB_MODULES
echo "=== config.gz ==="
zcat /proc/config.gz 2>/dev/null | grep -E "RTL8XXXU|RTL8188EU|CFG80211|MAC80211" | head -10 || echo NO_PROC_CONFIG
echo "=== USB DETAIL ==="
lsusb -d 0bda:0179 -v 2>/dev/null | grep -iE "idVendor|idProduct|bInterfaceClass|bInterfaceProtocol" | head -10 || echo NO_LSUSB_V
echo "=== DONE_WIFI2 ==="
