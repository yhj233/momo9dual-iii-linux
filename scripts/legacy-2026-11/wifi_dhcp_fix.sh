IFACE=$(ls /sys/class/net/ | grep '^wl' | head -1)
echo "IFACE=$IFACE"
echo "=== dhcp tools ==="
for t in dhclient dhcpcd udhcpc busybox; do
  p=$(command -v $t 2>/dev/null) && echo "$t -> $p" || echo "$t -> MISSING"
done
echo "=== current state ==="
ip -4 addr show "$IFACE" 2>/dev/null | grep inet || echo NO_IP_YET
ps | grep -iE 'dhclient|dhcpcd|udhcpc' | grep -v grep
echo "=== wpa state ==="
wpa_cli -i "$IFACE" status 2>/dev/null | grep -E 'wpa_state|ssid|ip_address'
echo "=== try dhclient -1 (foreground, one shot) ==="
killall dhclient 2>/dev/null; sleep 1
timeout 25 dhclient -1 -v "$IFACE" 2>&1 | tail -12
echo "=== after dhclient ==="
ip -4 addr show "$IFACE" 2>/dev/null | grep inet || echo STILL_NO_IP
echo "=== DONE_DHCP_FIX ==="
