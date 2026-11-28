#!/bin/sh
mount -t ext4 /dev/block/mmcblk0p2 /mnt/extroot 2>/dev/null
echo '=== mce.ini 亮度相关全部 ==='
grep -inE 'brightness|backlight|blank|dim|lpcd|lcd' /mnt/extroot/etc/mce/mce.ini 2>/dev/null | head -60
echo ''
echo '=== mce.ini.d 覆盖 ==='
ls -l /mnt/extroot/etc/mce/mce.ini.d/ 2>/dev/null
grep -rinE 'brightness|backlight|blank|dim|Autolock|timeout' /mnt/extroot/etc/mce/mce.ini.d/ 2>/dev/null | head -40
echo ''
echo '=== 谁在写 backlight (搜脚本) ==='
grep -rinE 'backlight|brightness' /mnt/extroot/etc/osso-af-init/ /mnt/extroot/etc/init.d/ /mnt/extroot/usr/bin/ 2>/dev/null | grep -v 'Binary' | head -30
echo ''
echo '=== dmesg 中 backlight/pwm/lcd 错误 ==='
grep -iE 'backlight|pwm|lcd|panel|display|fb' /mnt/extroot/var/log/dmesg 2>/dev/null | head -30
echo ''
echo '=== syslog 中 tklock / blank / brightness ==='
grep -iE 'tklock|blank|brightness|backlight|dpms|display off|display on' /mnt/extroot/var/log/syslog 2>/dev/null | tail -40
echo DONE
umount /mnt/extroot 2>/dev/null
