#!/bin/sh
# 修复 Maemo 黑屏：禁用自动锁屏(tklock) + 禁用空闲 dim/blank
mount -t ext4 /dev/block/mmcblk0p2 /mnt/extroot 2>/dev/null || { echo MOUNT_FAIL; exit 1; }
INI=/mnt/extroot/etc/mce/mce.ini
cp "$INI" "$INI.bak" 2>/dev/null

# Autolock: 1 -> 0 （关键：10秒无操作自动锁屏关背光）
sed -i 's/^Autolock=1/Autolock=0/' "$INI"
# 若 AutolockTimout 存在也设大
sed -i 's/^AutolockTimout=10/AutolockTimout=0/' "$INI"
# DimToBlankTimeout: 5 -> 0 (dim 后不再 blank)
sed -i 's/^DimToBlankTimeout=5/DimToBlankTimeout=0/' "$INI"

echo "=== 改后关键项 ==="
grep -iE '^Autolock|^AutolockTimout|^DimToBlankTimeout' "$INI"

# 另外：PowerKeyShortAction 改为 menu 而非 tklock，避免误触电源键锁屏
sed -i 's/^PowerKeyShortAction=tklock/PowerKeyShortAction=menu/' "$INI" 2>/dev/null
grep -iE '^PowerKey' "$INI" | head -10

sync
umount /mnt/extroot 2>/dev/null
echo DONE
