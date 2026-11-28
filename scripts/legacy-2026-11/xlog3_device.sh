#!/bin/sh
mount -t ext4 /dev/block/mmcblk0p2 /mnt/extroot 2>/dev/null
echo '=== Xorg.0.log 全部 (7018 bytes) ==='
cat /mnt/extroot/tmp/Xorg.0.log 2>/dev/null
echo ''
echo '=== HOME 里的 Xorg log 备份 ==='
ls -l /mnt/extroot/home/user/Xorg.0.log 2>/dev/null
echo DONE
umount /mnt/extroot 2>/dev/null
