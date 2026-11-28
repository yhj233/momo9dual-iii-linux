echo "=== check existing init script ==="
ls -la /etc/init.d/wifi-load 2>/dev/null || echo NO_WIFI_INIT
echo "=== create init script ==="
cat > /etc/init.d/wifi-load <<'EOS'
#!/bin/sh
### BEGIN INIT INFO
# Provides:          wifi-load
# Required-Start:    $local_fs
# Required-Stop:
# Default-Start:     2 3 4 5
# Default-Stop:
# Short-Description: Load r8188eu wifi driver module
### END INIT INFO
case "$1" in
  start)
    IFACE=$(ls /sys/class/net/ 2>/dev/null | grep '^wl' | head -1)
    if [ -z "$IFACE" ]; then
      insmod /root/r8188eu.ko 2>/dev/null
      sleep 2
      IFACE=$(ls /sys/class/net/ 2>/dev/null | grep '^wl' | head -1)
    fi
    [ -n "$IFACE" ] && ip link set "$IFACE" up 2>/dev/null
    echo "wifi interface: $IFACE"
    ;;
  stop)
    ;;
  *)
    echo "Usage: $0 start|stop"
    ;;
esac
EOS
chmod +x /etc/init.d/wifi-load
rc-update add wifi-load default 2>&1 | tail -2 || update-rc.d wifi-load defaults 2>&1 | tail -2
echo "=== zram setup script ==="
cat > /etc/init.d/zram-setup <<'EOS'
#!/bin/sh
### BEGIN INIT INFO
# Provides:          zram-setup
# Required-Start:    $local_fs
# Required-Stop:
# Default-Start:     2 3 4 5
# Default-Stop:
# Short-Description: Setup zram compressed swap (128MB)
### END INIT INFO
case "$1" in
  start)
    [ -e /dev/zram0 ] || exit 0
    echo 128M > /sys/block/zram0/disksize 2>/dev/null
    mkswap /dev/zram0 >/dev/null 2>&1
    swapon /dev/zram0 2>/dev/null
    echo "zram swap: $(grep zram0 /proc/swaps | tail -1)"
    ;;
  stop)
    swapoff /dev/zram0 2>/dev/null
    ;;
  *)
    echo "Usage: $0 start|stop"
    ;;
esac
EOS
chmod +x /etc/init.d/zram-setup
rc-update add zram-setup default 2>&1 | tail -2 || update-rc.d zram-setup defaults 2>&1 | tail -2
echo "=== verify registration ==="
ls -la /etc/init.d/wifi-load /etc/init.d/zram-setup
echo "=== DONE_PERSIST ==="
