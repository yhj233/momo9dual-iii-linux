echo "=== setup wpa config (PSK only, no plaintext) ==="
# 凭据不写进脚本：运行前设置 A23_WIFI_SSID 和 A23_WIFI_PASS
: "${A23_WIFI_SSID:?set A23_WIFI_SSID}"
: "${A23_WIFI_PASS:?set A23_WIFI_PASS}"
mkdir -p /root/.wifi
chmod 700 /root/.wifi
wpa_passphrase "$A23_WIFI_SSID" "$A23_WIFI_PASS" | grep -v '#psk=' > /root/.wifi/wpa.conf
# prepend ctrl_interface for wpa_cli status polling
sed -i '1i ctrl_interface=/var/run/wpa_supplicant' /root/.wifi/wpa.conf
chmod 600 /root/.wifi/wpa.conf
echo "config written:"
cat /root/.wifi/wpa.conf
echo "perm: $(ls -l /root/.wifi/wpa.conf | awk '{print $1}')"

echo "=== scrub plaintext password from shell history ==="
for h in /root/.ash_history /root/.bash_history; do
  [ -f "$h" ] && sed -i '/wpa_passphrase/d' "$h"
done
echo "history scrubbed"

echo "=== install auto-connect init script ==="
cat > /etc/init.d/wifi-load <<'EOS'
#!/bin/sh
### BEGIN INIT INFO
# Provides:          wifi-load
# Required-Start:    $local_fs
# Required-Stop:
# Default-Start:     2 3 4 5
# Default-Stop:
# Short-Description: Load r8188eu wifi and auto-connect AP
### END INIT INFO

CONF=/root/.wifi/wpa.conf

find_iface() {
  ls /sys/class/net/ 2>/dev/null | grep '^wl' | head -1
}

case "$1" in
  start)
    IFACE=$(find_iface)
    if [ -z "$IFACE" ]; then
      insmod /root/r8188eu.ko 2>/dev/null
      i=0
      while [ $i -lt 12 ]; do
        sleep 1
        IFACE=$(find_iface)
        [ -n "$IFACE" ] && break
        i=$((i+1))
      done
    fi
    if [ -z "$IFACE" ]; then
      echo "wifi: no interface found"
      exit 1
    fi
    ip link set "$IFACE" up 2>/dev/null

    # (re)start wpa_supplicant with WEXT driver (r8188eu only supports WEXT)
    killall wpa_supplicant 2>/dev/null
    sleep 1
    wpa_supplicant -D wext -B -i "$IFACE" -c "$CONF" 2>/dev/null

    # wait for WPA association (max ~40s)
    st=""
    i=0
    while [ $i -lt 40 ]; do
      st=$(wpa_cli -i "$IFACE" status 2>/dev/null | grep '^wpa_state=' | cut -d= -f2)
      [ "$st" = "COMPLETED" ] && break
      sleep 1
      i=$((i+1))
    done

    # obtain IP via DHCP
    killall dhclient 2>/dev/null
    sleep 1
    if command -v dhclient >/dev/null 2>&1; then
      dhclient -nw "$IFACE" 2>/dev/null || dhclient "$IFACE" >/dev/null 2>&1 &
    elif command -v dhcpcd >/dev/null 2>&1; then
      dhcpcd "$IFACE" >/dev/null 2>&1 &
    fi

    ip=$(ip -4 addr show "$IFACE" 2>/dev/null | grep -o 'inet [0-9.]*' | head -1 | cut -d' ' -f2)
    echo "wifi: iface=$IFACE state=$st ip=${ip:-none}"
    ;;
  stop)
    killall wpa_supplicant 2>/dev/null
    killall dhclient 2>/dev/null
    ;;
  restart)
    "$0" stop
    "$0" start
    ;;
  *)
    echo "Usage: $0 start|stop|restart"
    ;;
esac
EOS
chmod +x /etc/init.d/wifi-load
echo "=== init script installed, test start now ==="
/etc/init.d/wifi-load restart
echo "=== after start ==="
ip -4 addr show 2>/dev/null | grep inet
echo "=== DONE_WIFI_AUTOCONNECT ==="
