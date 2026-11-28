#!/bin/bash
# 快速版：用 bs=1M 流式 dd Maemo rootfs 到 SD 卡 p2
ADB=/mnt/d/AndroidSDK/platform-tools/adb.exe
DEV=/dev/block/mmcblk0p2
SRC=/tmp/maemo_rootfs.img

echo "=== 设备检查 ==="
$ADB devices | grep -qi 'device' && ! $ADB devices | grep -q 'offline' || { echo "设备不在线"; exit 1; }

echo "=== 卸载 p2 ==="
$ADB shell "umount /mnt/extroot 2>/dev/null; sync"

echo "=== 快速流式写入 bs=1M (约 1762 块) ==="
date +%T
dd if="$SRC" bs=1M status=none | $ADB shell "dd of=$DEV bs=1M 2>&1"
date +%T
$ADB shell sync

echo "=== 验证 ext4 superblock magic (偏移1024, 期望 53ef) ==="
$ADB shell "dd if=$DEV bs=1 skip=1024 count=2 2>/dev/null | od -An -tx1"

echo "=== 挂载验证 ==="
$ADB shell "
  mkdir -p /mnt/extroot
  mount -t ext4 $DEV /mnt/extroot 2>&1 && echo MOUNT_OK
  echo '--- rootfs 顶层 ---'
  ls /mnt/extroot | tr '\n' ' '
  echo ''
  echo '--- 桌面组件 ---'
  ls /mnt/extroot/usr/bin/Xorg /mnt/extroot/usr/bin/hildon-desktop /mnt/extroot/usr/bin/matchbox-window-manager 2>&1 | head
  umount /mnt/extroot
"
echo "DONE_FAST"
