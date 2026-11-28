PID=$(pgrep -u user -f hildon-desktop | head -1)
echo "PID=$PID"
DBUS=$(tr '\0' '\n' < /proc/$PID/environ 2>/dev/null | grep '^DBUS_SESSION_BUS_ADDRESS=' | cut -d= -f2-)
echo "DBUS=$DBUS"
echo "=== KEYS_AS_USER ==="
su user -c "DBUS_SESSION_BUS_ADDRESS='$DBUS' gconftool-2 -R /system/osso/dsm/display" 2>&1 | head -30
echo "=== SET_DIM0 ==="
su user -c "DBUS_SESSION_BUS_ADDRESS='$DBUS' gconftool-2 -s -t int /system/osso/dsm/display/display_dim_timeout 0" 2>&1
su user -c "DBUS_SESSION_BUS_ADDRESS='$DBUS' gconftool-2 -s -t int /system/osso/dsm/display/display_blank_timeout 0" 2>&1
su user -c "DBUS_SESSION_BUS_ADDRESS='$DBUS' gconftool-2 -g /system/osso/dsm/display/display_dim_timeout" 2>&1
echo "=== INSTALL_DTB ==="
cp /boot/sun8i-a23-q8-tablet.dtb /boot/dtb.bak-yinv
cp /tmp/ts_new2.dtb /boot/sun8i-a23-q8-tablet.dtb
sync
md5sum /boot/sun8i-a23-q8-tablet.dtb
