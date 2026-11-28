echo === IFACE ===
ip link show 2>/dev/null | grep -E '^[0-9]|state'
echo === ADDR ===
ip -4 addr show 2>/dev/null | grep inet
echo === IWCONFIG ===
iwconfig 2>/dev/null | head -20
echo === WPA_PROC ===
ps | grep -i wpa | grep -v grep
echo === WPA_FILES ===
find /etc /root /dev/shm /tmp -maxdepth 3 \( -iname '*wpa*' -o -iname '*wifi*' \) -type f 2>/dev/null | head -30
echo === HISTORY ===
grep -hE 'wpa_passphrase|wpa_supplicant|iwconfig' /root/.ash_history /root/.bash_history /home/*/.*history 2>/dev/null | tail -20
echo === INTERFACES ===
cat /etc/network/interfaces 2>/dev/null
echo === ROUTE ===
route -n 2>/dev/null | head
echo === WIFI_INIT ===
cat /etc/init.d/wifi-load 2>/dev/null
echo === DONE_WIFI_STATE ===
