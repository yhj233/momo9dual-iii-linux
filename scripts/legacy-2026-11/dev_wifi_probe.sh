echo "=== DMESG WLAN ==="
dmesg 2>/dev/null | grep -iE "wlan|wifi|rtl|8188|8723|8703|brcm|sdio|mmc1|usb.*ether|cfg80211|mac80211" | head -40
echo "=== USB DEVICES ==="
lsusb 2>/dev/null || (for d in /sys/bus/usb/devices/*/; do echo -n "$(basename $d) "; cat $d/idVendor $d/idProduct 2>/dev/null | tr '\n' ':'; echo -n " "; cat $d/product 2>/dev/null; echo ""; done) | head -25
echo "=== SDIO / MMC ==="
ls -la /sys/bus/sdio/devices/ 2>/dev/null
for d in /sys/bus/sdio/devices/*/; do echo -n "$(basename $d) vendor="; cat $d/vendor 2>/dev/null; echo -n " device="; cat $d/device 2>/dev/null; echo ""; done
echo "=== MMC HOSTS ==="
ls /sys/class/mmc_host/ 2>/dev/null
for m in /sys/class/mmc_host/mmc*/; do echo -n "$(basename $m): "; cat $m/type 2>/dev/null; done
echo "=== NET IFACES ==="
ip link show 2>/dev/null | grep -E "^[0-9]+:|^[0-9]+" | head -15
ls /sys/class/net/ 2>/dev/null | tr '\n' ' '
echo ""
echo "=== /dev/dri and modules ==="
lsmod 2>/dev/null | head -10 || echo NO_MODULES
echo "=== KERNEL VER ==="
uname -a
echo "=== DONE_WIFI1 ==="
