#!/bin/sh
mount -t ext4 /dev/block/mmcblk0p2 /mnt/extroot 2>/dev/null
echo '=== /var/log 全部文件 ==='
ls -la /mnt/extroot/var/log/ 2>/dev/null
echo ''
echo '=== /var/log/maemo 全部 ==='
ls -la /mnt/extroot/var/log/maemo/ 2>/dev/null
echo ''
echo '=== syslog 中背光/电源/suspend 关键行 ==='
grep -iE 'mce|backlight|brightness|blank|suspend|sleep|dim|lcd|display|dpms|idle|timeout|wake|battery' /mnt/extroot/var/log/syslog 2>/dev/null | tail -100
echo ''
echo '=== syslog 尾部 ==='
tail -40 /mnt/extroot/var/log/syslog 2>/dev/null
echo ''
echo '=== messages 关键行 ==='
grep -iE 'mce|backlight|brightness|blank|suspend|lcd|display|battery' /mnt/extroot/var/log/messages 2>/dev/null | tail -50
echo ''
echo '=== mce 配置文件列表 ==='
ls -la /mnt/extroot/etc/mce/ 2>/dev/null
echo ''
echo '=== mce.ini 背光/idle 设置 ==='
grep -iE 'backlight|brightness|idle|dim|timeout|suspend|battery|prelock|lock' /mnt/extroot/etc/mce/mce.ini 2>/dev/null | head -80
echo ''
echo '=== dsme.log 里 mce 相关 ==='
grep -iE 'mce|backlight|brightness|suspend|display' /mnt/extroot/var/log/maemo/dsme.log 2>/dev/null | tail -30
echo DONE
umount /mnt/extroot 2>/dev/null
