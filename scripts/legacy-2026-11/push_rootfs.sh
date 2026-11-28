#!/bin/bash
# 可靠方案：push 压缩包到 /data，设备端 xz -dc | dd 直写 p2
set -e
ADB="D:/AndroidSDK/platform-tools/adb.exe"
export MSYS_NO_PATHCONV=1
XZ_WIN="C:/Users/USER/AppData/Local/Temp/maemo_rootfs.img.xz"

echo "=== 1. 从 WSL 拷压缩包到 Windows 临时区 ==="
MSYS_NO_PATHCONV=1 wsl.exe -d Ubuntu-20.04 --user root -- cp /tmp/maemo_rootfs.img.xz /mnt/c/Users/USER/AppData/Local/Temp/maemo_rootfs.img.xz
ls -lh "$XZ_WIN"

echo "=== 2. 检测设备 ==="
DEV=$("$ADB" devices | awk '/\tdevice$/{print $1; exit}' | tr -d '\r')
[ -z "$DEV" ] && { echo "无设备"; exit 1; }
echo "设备: $DEV"

echo "=== 3. push 压缩包到 /data (480M 可用) ==="
"$ADB" -s "$DEV" push "$XZ_WIN" /data/local/tmp/rootfs.img.xz

echo "=== 4. 设备端校验压缩包 ==="
"$ADB" -s "$DEV" shell "ls -l /data/local/tmp/rootfs.img.xz; xz -t /data/local/tmp/rootfs.img.xz 2>&1 && echo XZ_OK"

echo "=== 5. 卸载 p2 + 解压直写 ==="
"$ADB" -s "$DEV" shell "
  umount /mnt/extroot 2>/dev/null || true
  sync
  echo '开始解压写入 p2...'
  xz -dc /data/local/tmp/rootfs.img.xz | dd of=/dev/block/mmcblk0p2 bs=1M 2>&1
  sync
  echo '写入完成'
"

echo "=== 6. 验证 ext4 magic (偏移1024 期望 53 ef) ==="
"$ADB" -s "$DEV" shell "dd if=/dev/block/mmcblk0p2 bs=1 skip=1024 count=2 2>/dev/null | od -An -tx1"

echo "=== 7. 挂载验证桌面组件 ==="
"$ADB" -s "$DEV" shell "
  mkdir -p /mnt/extroot
  mount -t ext4 /dev/block/mmcblk0p2 /mnt/extroot 2>&1 && echo MOUNT_OK
  echo '--- 桌面组件 ---'
  ls /mnt/extroot/usr/bin/Xorg /mnt/extroot/usr/bin/hildon-desktop /mnt/extroot/usr/bin/matchbox-window-manager 2>&1 | head
  echo '--- 启动链 ---'
  ls /mnt/extroot/etc/rc2.d/ 2>/dev/null | grep -iE 'xorg|xsession|hildon' | head
  umount /mnt/extroot
"
echo "=== 8. 清理压缩包 ==="
"$ADB" -s "$DEV" shell "rm -f /data/local/tmp/rootfs.img.xz"

echo "DONE_PUSH"
