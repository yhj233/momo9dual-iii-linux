IFACE=$(ls /sys/class/net/ | grep '^wl' | head -1)
echo "IFACE=$IFACE"
echo "=== up ==="
ip link set $IFACE up 2>&1; echo "up_rc=$?"
sleep 2
echo "=== iwlist scan ==="
iwlist $IFACE scan 2>&1 | grep -E "Cell |ESSID|Quality|Channel|Encryption" | head -50
echo "=== scan cell count ==="
iwlist $IFACE scan 2>&1 | grep -c "Cell "
echo "=== DONE_SCAN ==="
