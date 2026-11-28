#!/bin/sh
mount -t ext4 /dev/block/mmcblk0p2 /mnt/extroot 2>/dev/null
echo '=== mce.log 全部 ==='
cat /mnt/extroot/var/log/maemo/mce.log 2>/dev/null
echo ''
echo '=== syslog 尾部 90 ==='
tail -90 /mnt/extroot/var/log/syslog 2>/dev/null
echo ''
echo '=== mce.ini.d 覆盖配置 ==='
ls -la /mnt/extroot/etc/mce/mce.ini.d/ 2>/dev/null
for f in /mnt/extroot/etc/mce/mce.ini.d/*; do
  [ -f "$f" ] && { echo "--- $f ---"; cat "$f" 2>/dev/null | head -40; }
done
echo ''
echo '=== 当前 mce.ini 关键项(确认改动还在) ==='
grep -iE '^Autolock|^DimToBlank|^PowerKey.*Action' /mnt/extroot/etc/mce/mce.ini 2>/dev/null
echo ''
echo '=== mce 服务启动脚本 ==='
ls -l /mnt/extroot/etc/init.d/mce /mnt/extroot/etc/rc*.d/*mce* 2>/dev/null
echo DONE
umount /mnt/extroot 2>/dev/null
