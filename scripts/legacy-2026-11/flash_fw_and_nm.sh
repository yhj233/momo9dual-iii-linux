#!/bin/bash
# Integrate CI kernel (firmware built in) + hand WiFi over to NetworkManager/Lomiri.
# Run on device as root. Keeps current DTB and boot.scr (cma=48M, ttyS0 console).
set -u
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
log() { echo "[flash] $*"; }

log "===== PRE-STATE ====="
uname -a
ls -l /boot/zImage /boot/sun8i-a23-q8-tablet.dtb /boot/boot.scr
cat /boot/boot.scr | tr -d '\000' | tail -4

log "===== BACKUP ====="
[ -f /boot/zImage.bak-pre-fw ] || cp -a /boot/zImage /boot/zImage.bak-pre-fw
[ -f /boot/boot.scr.bak-pre-fw ] || cp -a /boot/boot.scr /boot/boot.scr.bak-pre-fw
[ -f /boot/sun8i-a23-q8-tablet.dtb.bak-pre-fw ] || cp -a /boot/sun8i-a23-q8-tablet.dtb /boot/sun8i-a23-q8-tablet.dtb.bak-pre-fw
ls -lh /boot/*.bak-pre-fw

log "===== INSTALL KERNEL (zImage only) ====="
md5sum /tmp/zImage.fw /boot/zImage.bak-pre-fw
cp -f /tmp/zImage.fw /boot/zImage.new && sync
mv -f /boot/zImage.new /boot/zImage && sync
ls -l /boot/zImage
log "zImage installed; DTB and boot.scr untouched"

log "===== INSTALL WIFI MODULE ====="
MODDIR=/lib/modules/6.1.0/kernel/drivers/net/wireless/realtek/r8188eu
mkdir -p "$MODDIR"
cp -f /tmp/r8188eu.fw.ko "$MODDIR/r8188eu.ko"
depmod -a 6.1.0 2>&1 | head -10
printf 'r8188eu\n' > /etc/modules-load.d/r8188eu.conf
ls -l "$MODDIR/r8188eu.ko" /etc/modules-load.d/r8188eu.conf

log "===== NETWORKMANAGER TAKEOVER ====="
# unmask NM (previous setup masked it for the hand-rolled wpa_supplicant)
rm -f /etc/systemd/system/NetworkManager.service
systemctl enable NetworkManager.service 2>&1 | tail -2
# stale D-Bus activation alias pointed at the masked wpa_supplicant.service
rm -f /etc/systemd/system/dbus-fi.w1.wpa_supplicant1.service
systemctl disable a23-wifi.service 2>&1 | tail -2
# 连接名由运行环境给出，不再写死家庭 WiFi 名
CONN="${A23_WIFI_CONN:-my-wifi}"
chmod 600 "/etc/NetworkManager/system-connections/$CONN.nmconnection"
cat "/etc/NetworkManager/system-connections/$CONN.nmconnection"

log "===== LOMIRI NETWORK INDICATOR ====="
[ -f /usr/local/bin/lomiri-native.bak-pre-nm ] || cp -a /usr/local/bin/lomiri-native /usr/local/bin/lomiri-native.bak-pre-nm
cat > /usr/local/bin/lomiri-session <<'EOF'
#!/bin/sh
# Session started by dbus-run-session: bring up the Lomiri network indicator,
# then exec the shell. Indicator talks to NetworkManager over the session bus.
/usr/libexec/lomiri-indicator-network/lomiri-indicator-network-service >/tmp/lomiri-indicator-network.log 2>&1 &
exec /usr/bin/lomiri --mode=full-shell
EOF
chmod +x /usr/local/bin/lomiri-session
sed -i 's#exec /usr/bin/dbus-run-session -- /usr/bin/lomiri --mode=full-shell#exec /usr/bin/dbus-run-session -- /usr/local/bin/lomiri-session#' /usr/local/bin/lomiri-native
tail -3 /usr/local/bin/lomiri-native

log "===== SSH SAFETY NET (legacy wext fallback) ====="
cat > /usr/local/bin/wifi-fallback-check <<'EOF'
#!/bin/sh
# If NetworkManager has not associated within 50s, fall back to the old
# wext wpa_supplicant + dhclient path so SSH stays reachable.
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
sleep 50
IF=$(ls /sys/class/net/ 2>/dev/null | grep '^wl' | head -1)
[ -n "$IF" ] || exit 0
ip -4 addr show "$IF" 2>/dev/null | grep -q 'inet ' && exit 0
echo "wifi fallback: NM did not connect, using wext" >&2
pkill -x wpa_supplicant 2>/dev/null
ip link set "$IF" up 2>/dev/null
wpa_supplicant -B -i "$IF" -c /root/.wifi/wpa.conf -D wext
sleep 8
ip -4 addr show "$IF" 2>/dev/null | grep -q 'inet ' || dhclient -1 "$IF" 2>/dev/null
ip -4 addr show "$IF" 2>/dev/null | grep 'inet '
EOF
chmod +x /usr/local/bin/wifi-fallback-check
cat > /etc/systemd/system/wifi-fallback.service <<'EOF'
[Unit]
Description=Legacy WiFi fallback if NetworkManager fails (SSH safety net)
After=network.target

[Service]
Type=oneshot
ExecStart=/usr/local/bin/wifi-fallback-check

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable wifi-fallback.service 2>&1 | tail -2

sync
log "===== DONE_INSTALL (reboot separately) ====="
