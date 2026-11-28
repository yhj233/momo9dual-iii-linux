#!/bin/bash
# 从 Android 挂载 SD 卡 p2，读取 Linux 启动日志定位桌面未启动原因
ADB="D:/AndroidSDK/platform-tools/adb.exe"
export MSYS_NO_PATHCONV=1

echo "=== 挂载 p2 ==="
"$ADB" shell "mkdir -p /mnt/extroot; mount -t ext4 /dev/block/mmcblk0p2 /mnt/extroot 2>&1 && echo MOUNT_OK"

echo ""
echo "=== 1. Xorg 日志 (Xorg.0.log) ==="
"$ADB" shell "cat /mnt/extroot/var/log/Xorg.0.log 2>/dev/null | grep -iE 'EE|WW|Fatal|error|failed|no screens|Cannot|modesetting|fbdev|sun4i' | head -40 || echo '(无 Xorg.0.log)'"

echo ""
echo "=== 2. Xorg 日志尾部 ==="
"$ADB" shell "tail -30 /mnt/extroot/var/log/Xorg.0.log 2>/dev/null || echo '(无)'"

echo ""
echo "=== 3. syslog 关键错误 ==="
"$ADB" shell "grep -iE 'xorg|hildon|matchbox|error|fail' /mnt/extroot/var/log/syslog 2>/dev/null | tail -40 || echo '(无 syslog)'"

echo ""
echo "=== 4. /var/log 文件列表 ==="
"$ADB" shell "ls -lht /mnt/extroot/var/log/ 2>/dev/null | head -25"

echo ""
echo "=== 5. dmesg 落地(若有) ==="
"$ADB" shell "cat /mnt/extroot/var/log/dmesg 2>/dev/null | tail -20 || echo '(无 dmesg 文件)'"

echo ""
echo "=== 6. Xorg 配置 ==="
"$ADB" shell "cat /mnt/extroot/etc/X11/xorg.conf 2>/dev/null | head -40 || echo '(无 xorg.conf, 自动探测)'"

echo ""
echo "=== 7. 启动链 rc2.d ==="
"$ADB" shell "ls -l /mnt/extroot/etc/rc2.d/ 2>/dev/null | grep -iE 'xorg|xsession|hildon'"

echo ""
echo "=== 8. inittab / init 类型 ==="
"$ADB" shell "cat /mnt/extroot/etc/inittab 2>/dev/null | grep -v '^#' | grep -v '^$' | head -20; echo '--- systemd? ---'; ls -l /mnt/extroot/sbin/init 2>/dev/null"

echo ""
echo "=== 卸载 ==="
"$ADB" shell "umount /mnt/extroot 2>/dev/null; echo done"
