#!/bin/bash
# 固化 A23 U-Boot SPL 到 SD 卡 8KB 偏移，让平板插卡直接启动 Linux
# 前提：平板在 Android，adb 已连上，SD 卡已插入
set -e

ROOT="C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/images"
UBOOT="$ROOT/kernel_out2/u-boot-sunxi-with-spl.bin"
KDIR="$ROOT/kernel_out2"
ADB="D:/AndroidSDK/platform-tools/adb.exe"

export MSYS_NO_PATHCONV=1

echo "=== 1. 检测 adb 设备 ==="
DEV=$("$ADB" devices | awk '/\tdevice$/{print $1; exit}')
if [ -z "$DEV" ]; then echo "没有 adb 设备！请先让平板回 Android 并连上 USB"; exit 1; fi
echo "设备: $DEV"

echo "=== 2. 确认 SD 卡块设备存在 ==="
"$ADB" -s "$DEV" shell "ls -l /dev/block/mmcblk0 /dev/block/mmcblk0p1 /dev/block/mmcblk0p2" || { echo "SD 卡不存在！请插卡"; exit 1; }

echo "=== 3. 推送 U-Boot 到 /data/local/tmp ==="
"$ADB" -s "$DEV" push "$UBOOT" /data/local/tmp/a23-uboot.bin

echo "=== 4. 卸载所有 SD 卡挂载（防止 vold 干扰） ==="
"$ADB" -s "$DEV" shell "
  for m in /mnt/extsd/* /data/local/tmp/sdcard /storage/*; do
    mount | grep -q \"\$m \" && umount \"\$m\" 2>/dev/null
  done
  umount /data/local/tmp/sdcard 2>/dev/null
  echo unmounted
"

echo "=== 5. 固化 SPL 到 SD 卡 8KB 偏移 ==="
"$ADB" -s "$DEV" shell "
  dd if=/data/local/tmp/a23-uboot.bin of=/dev/block/mmcblk0 bs=1024 seek=8 2>&1
  sync
  echo '--- 读回验证(必须同时有 eGON.BT0 和 a23，且无 a33) ---'
  dd if=/dev/block/mmcblk0 bs=1 skip=8192 count=200 2>/dev/null | grep -aoE 'eGON.BT0|sun8i-a23-q8-tablet|sun8i-a33-q8-tablet' | sort -u
"

echo "=== 6. 重新挂载 p1 确认内核文件 ==="
"$ADB" -s "$DEV" shell "
  mkdir -p /data/local/tmp/sdcard
  mount -t vfat /dev/block/mmcblk0p1 /data/local/tmp/sdcard 2>/dev/null
  ls -l /data/local/tmp/sdcard/
"

echo "=== 7. 若内核文件缺失则重新推送 ==="
for f in zImage sun8i-a23-q8-tablet.dtb boot.scr; do
  sz=$("$ADB" -s "$DEV" shell "stat -c %s /data/local/tmp/sdcard/$f 2>/dev/null" | tr -d '\r')
  case "$f" in
    zImage) expect=6077192 ;;
    sun8i-a23-q8-tablet.dtb) expect=24776 ;;
    boot.scr) expect=291 ;;
  esac
  if [ "$sz" != "$expect" ]; then
    echo "  $f 缺失或大小不符 ($sz != $expect)，重新推送..."
    "$ADB" -s "$DEV" push "$KDIR/$f" /data/local/tmp/sdcard/$f
  else
    echo "  $f OK ($sz)"
  fi
done

echo "=== 8. 卸载并关机（reboot -p，避免回 Android 破坏 SPL） ==="
"$ADB" -s "$DEV" shell "umount /data/local/tmp/sdcard 2>/dev/null; sync; reboot -p" 2>&1 || true
echo "平板已关机。现在保持 SD 卡插着，按 power 开机，应该直接从 SD 卡启动 Linux。"
echo "完成。"
