echo "=== enable zram now ==="
rc-service zram-setup start 2>&1 | tail -3
echo "=== swaps ==="
cat /proc/swaps
echo "=== zram size ==="
cat /sys/block/zram0/disksize 2>/dev/null
echo "=== wifi iface ==="
IFACE=$(ls /sys/class/net/ | grep '^wl' | head -1)
echo "IFACE=$IFACE"
ip -br link show $IFACE 2>/dev/null
echo "=== tools available for user ==="
for t in iwlist iwconfig wpa_supplicant wpa_cli dhcpcd dhclient udhcpc; do echo -n "$t: "; command -v $t 2>/dev/null || echo MISSING; done
echo "=== DONE_FINAL ==="
