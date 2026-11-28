#!/bin/bash
# 固化最终版：写死 bootcmd 的 A23 U-Boot SPL + p1 内核文件
set -e

ROOT="C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/images"
KDIR="$ROOT/kernel_out3"
ADB="D:/AndroidSDK/platform-tools/adb.exe"
export MSYS_NO_PATHCONV=1

echo "=== 1. 检测设备 ==="
DEV=$("$ADB" devices | awk '/\tdevice$/{print $1; exit}')
[ -z "$DEV" ] && { echo "无 adb 设备"; exit 1; }
echo "设备: $DEV"

echo "=== 2. 确认 SD 卡 ==="
"$ADB" -s "$DEV" shell "ls -l /dev/block/mmcblk0 /dev/block/mmcblk0p1 /dev/block/mmcblk0p2" || { echo "SD 卡不存在"; exit 1; }

echo "=== 3. 卸载所有 SD 卡挂载 ==="
"$ADB" -s "$DEV" shell "
  for m in /mnt/extsd/* /data/local/tmp/sdcard /storage/*; do
    mount | grep -q \"\$m \" && umount \"\$m\" 2>/dev/null || true
  done
  echo unmounted
"

echo "=== 4. 固化新 U-Boot SPL 到 mmcblk0 8KB ==="
"$ADB" -s "$DEV" push "$KDIR/u-boot-sunxi-with-spl.bin" /data/local/tmp/a23-uboot.bin
"$ADB" -s "$DEV" shell "
  dd if=/data/local/tmp/a23-uboot.bin of=/dev/block/mmcblk0 bs=1024 seek=8 2>&1
  sync
"

echo "=== 5. 验证 SPL (必须是 a23，且 bootcmd 已写死) ==="
"$ADB" -s "$DEV" shell "
  echo '--- 板型字符串 ---'
  dd if=/dev/block/mmcblk0 bs=1024 skip=8 count=200 2>/dev/null | strings | grep -iE 'eGON|a23|a33' | head
  echo '--- bootcmd 关键字 (期望看到 init=/bin/bash 和 load mmc) ---'
  dd if=/dev/block/mmcblk0 bs=1024 skip=8 count=400 2>/dev/null | strings | grep -oE 'init=/bin/bash|load mmc .dev.|bootz' | head
"

echo "=== 6. 挂载 p1 更新内核文件 ==="
"$ADB" -s "$DEV" shell "mkdir -p /data/local/tmp/sdcard; mount -t vfat /dev/block/mmcblk0p1 /data/local/tmp/sdcard 2>/dev/null || true"
for f in zImage sun8i-a23-q8-tablet.dtb boot.scr; do
  "$ADB" -s "$DEV" push "$KDIR/$f" "/data/local/tmp/sdcard/$f"
done
"$ADB" -s "$DEV" shell "sync; echo '--- p1 文件 ---'; ls -l /data/local/tmp/sdcard/"

echo "=== 7. 卸载 + 关机 ==="
"$ADB" -s "$DEV" shell "umount /data/local/tmp/sdcard 2>/dev/null || true; sync; reboot -p" 2>&1 || true
echo "完成。保持 SD 卡插着，按 power 开机验证自动进 root shell。"
