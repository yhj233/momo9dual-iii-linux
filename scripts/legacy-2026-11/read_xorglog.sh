#!/bin/sh
# 读取 Maemo rootfs 中 Xorg / dsme / hildon 的启动日志，定位欢迎向导后黑屏原因
ADB="D:/AndroidSDK/platform-tools/adb.exe"
MSYS_NO_PATHCONV=1 "$ADB" -s 914324d3444ef7e0909 shell "
mount -t ext4 /dev/block/mmcblk0p2 /mnt/extroot 2>/dev/null
echo '=== 1. Xorg 日志 (多个可能位置) ==='
for f in /mnt/extroot/var/log/Xorg.0.log /mnt/extroot/tmp/Xorg.0.log /mnt/extroot/home/user/.local/share/xorg/Xorg.0.log; do
  if [ -f \"\$f\" ]; then
    echo \"--- \$f (\$(stat -c %y \$f 2>/dev/null)) ---\"
    grep -iE 'EE|WW|Fatal|error|failed|no screens|Cannot|modesetting|fbdev|sun4i|Backend|driver|exiting|server terminated' \"\$f\" 2>/dev/null | head -60
    echo '--- tail 30 ---'
    tail -30 \"\$f\" 2>/dev/null
  fi
done
echo ''
echo '=== 2. /tmp 下所有 log 文件按时间 ==='
ls -lht /mnt/extroot/tmp/ 2>/dev/null | grep -iE 'log|Xorg|xsession|hildon|dsme' | head -20
echo ''
echo '=== 3. /var/log 下所有 log 按时间 ==='
ls -lht /mnt/extroot/var/log/ 2>/dev/null | head -25
echo ''
echo '=== 4. dsme / hildon 日志 ==='
for f in /mnt/extroot/var/log/daemons/*.log /mnt/extroot/tmp/dsme* /mnt/extroot/tmp/hildon*; do
  [ -f \"\$f\" ] && { echo \"--- \$f ---\"; tail -25 \"\$f\" 2>/dev/null; }
done
echo ''
echo '=== 5. 启动标记 ==='
cat /mnt/extroot/boot-stage 2>/dev/null || echo '(无)'
echo ''
echo '=== 6. Xorg 配置文件 ==='
ls -la /mnt/extroot/etc/X11/ 2>/dev/null | head -20
cat /mnt/extroot/etc/X11/xorg.conf 2>/dev/null | head -40
umount /mnt/extroot 2>/dev/null
"
