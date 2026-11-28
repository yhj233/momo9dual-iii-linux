#!/bin/sh
# 彻底禁用所有可能的锁屏/blank 触发
mount -t ext4 /dev/block/mmcblk0p2 /mnt/extroot 2>/dev/null || { echo MOUNT_FAIL; exit 1; }
INI=/mnt/extroot/etc/mce/mce.ini

sed -i 's/^PowerKeyDoubleAction=tklock/PowerKeyDoubleAction=menu/' "$INI"
sed -i 's/^PowerKeyShortDelayApply=menu,tklock;tklock,menu/PowerKeyShortDelayApply=/' "$INI"
# idle activity -> blank 相关超时全部设0
sed -i 's/^DimTimeout=.*/DimTimeout=0/' "$INI"
sed -i 's/^ActivityDimTimeout=.*/ActivityDimTimeout=0/' "$INI"
grep -iE '^Autolock|^DimToBlank|^DimTimeout|^ActivityDim|^PowerKey.*Action|^PowerKeyShortDelayApply' "$INI"

# Xorg init 加 -dpms -s 0（内核不支持 blanking，但 X 层也禁掉）
XINIT=/mnt/extroot/etc/init.d/xorg
if ! grep -q -- '-dpms' "$XINIT" 2>/dev/null; then
  cp "$XINIT" "$XINIT.bak2" 2>/dev/null
  sed -i 's|XORG_OPTIONS="-logfile|XORG_OPTIONS="-dpms -s 0 -logfile|' "$XINIT"
fi
grep XORG_OPTIONS "$XINIT"

sync
umount /mnt/extroot 2>/dev/null
echo DONE
