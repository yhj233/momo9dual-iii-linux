#!/bin/sh
mount -t ext4 /dev/block/mmcblk0p2 /mnt/extroot 2>/dev/null
echo '=== Xorg.0.log 大小/时间 ==='
ls -l /mnt/extroot/tmp/Xorg.0.log 2>/dev/null
echo '=== Xorg.0.log 原始内容(hex head) ==='
od -c /mnt/extroot/tmp/Xorg.0.log 2>/dev/null | head -20
echo ''
echo '=== dsme.log 大小/时间 ==='
ls -l /mnt/extroot/var/log/maemo/dsme.log 2>/dev/null
echo '=== dsme.log tail 80 ==='
tail -80 /mnt/extroot/var/log/maemo/dsme.log 2>/dev/null
echo ''
echo '=== /var/log/maemo/ 全部文件 ==='
ls -lh /mnt/extroot/var/log/maemo/ 2>/dev/null
echo ''
echo '=== /var/log 全部文件(含大小) ==='
find /mnt/extroot/var/log -type f -printf '%s %TY-%Tm-%Td %TH:%TM %p\n' 2>/dev/null | sort -rn | head -30
echo ''
echo '=== /tmp 全部文件(含大小) ==='
find /mnt/extroot/tmp -maxdepth 2 -type f -printf '%s %p\n' 2>/dev/null | sort -rn | head -30
echo ''
echo '=== boot-stage 完整 ==='
cat /mnt/extroot/boot-stage 2>/dev/null
echo ''
echo '=== xorg init script ==='
cat /mnt/extroot/etc/init.d/xorg 2>/dev/null | head -60
echo DONE
umount /mnt/extroot 2>/dev/null
