#!/bin/sh
# 正确修法：用 99-user.ini 覆盖 10-maemo.ini（后者会压制主 mce.ini）
mount -t ext4 /dev/block/mmcblk0p2 /mnt/extroot 2>/dev/null || { echo MOUNT_FAIL; exit 1; }
UDIR=/mnt/extroot/etc/mce/mce.ini.d

cat > "$UDIR/99-user.ini" <<'EOF'
# Override Maemo defaults - disable ALL screen locking / blanking
# (no touchscreen input on this port => never able to unlock)

[Modules]
# remove lock-tklock (causes black lockscreen) and als filter (no ALS sensor)
Modules=rtconf-gconf;lock-devlock;power-dsme;display;x11-ctrl;inactivity;battery-upower;inactivity-inhibit;alarm;callstate;state-dbus;key-dbus

[TKLock]
BlankImmediately=0
DimImmediately=0
DimDelay=0
DisableTSImmediately=0
DisableKPImmediately=0

[LockGeneric]
Autolock=0
AutolockTimout=0

[Battery]
DimToBlankTimeout=0

[DisplayBrightness]
Dim=100
EOF

echo "=== 99-user.ini 写入 ==="
cat "$UDIR/99-user.ini"
echo ""
echo "=== 主 mce.ini 也同步(双保险) ==="
grep -iE '^Autolock|^DimToBlank' /mnt/extroot/etc/mce/mce.ini

sync
umount /mnt/extroot 2>/dev/null
echo DONE
