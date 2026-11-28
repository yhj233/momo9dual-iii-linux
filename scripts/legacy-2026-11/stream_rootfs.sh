#!/bin/bash
# 在 WSL root 下运行：把 Maemo rootfs 分区镜像流式 dd 到平板 SD 卡 p2
# 源镜像已在 /tmp/maemo_rootfs.img (3608576 blocks * 512 = 1.7G)
ADB=/mnt/d/AndroidSDK/platform-tools/adb.exe
DEV=/dev/block/mmcblk0p2
SRC=/tmp/maemo_rootfs.img

echo "=== 源镜像信息 ==="
ls -lh "$SRC"
BLOCKS=$(stat -c %s "$SRC" | awk '{print int($1/512)}')
echo "扇区数: $BLOCKS"

echo "=== 确认设备在线 ==="
$ADB devices | grep -qi 'device' && ! $ADB devices | grep -q 'offline' || { echo "设备不在线"; exit 1; }

echo "=== 卸载 p2 ==="
$ADB shell "umount /mnt/extroot 2>/dev/null; umount /mnt/sdcard2 2>/dev/null; sync"

echo "=== 开始流式写入 p2 (count=$BLOCKS sectors) ==="
dd if="$SRC" bs=512 count=$BLOCKS status=progress 2>/tmp/dd_stream.log | \
  $ADB shell "dd of=$DEV bs=512 count=$BLOCKS" 2>&1
$ADB shell sync

echo "=== 写入后校验：p2 前 512 字节 md5 ==="
$ADB shell "dd if=$DEV bs=512 count=1 2>/dev/null" | md5sum

echo "=== 源镜像前 512 字节 md5 ==="
dd if="$SRC" bs=512 count=1 2>/dev/null | md5sum

echo "=== 挂载验证 ==="
$ADB shell "mkdir -p /mnt/extroot && mount -t ext4 $DEV /mnt/extroot 2>&1 && echo MOUNT_OK && ls /mnt/extroot | head -25 && umount /mnt/extroot"

echo "DONE_STREAM"
