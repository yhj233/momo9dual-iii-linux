#!/bin/bash
# 固化串口 gadget 内核：新 U-Boot (bootargs 含 ttyGS0) + p1 内核文件
# 前提：平板当前在 Android、adb 可用、SD 卡插着
set -e

ROOT="C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/images"
KDIR="$ROOT/kernel_out7"
ADB="D:/AndroidSDK/platform-tools/adb.exe"
export MSYS_NO_PATHCONV=1

echo "=== 1. 检测设备 ==="
DEV=$("$ADB" devices | awk '/\tdevice$/{print $1; exit}' | tr -d '\r')
[ -z "$DEV" ] && { echo "无 adb 设备（需先进 Android）"; exit 1; }
echo "设备: $DEV"

echo "=== 2. 确认产物 ==="
for f in u-boot-sunxi-with-spl.bin zImage sun8i-a23-q8-tablet.dtb; do
  [ -f "$KDIR/$f" ] || { echo "缺产物: $KDIR/$f"; exit 1; }
done
ls -lh "$KDIR/"

echo "=== 3. 确认 SD 卡 ==="
"$ADB" -s "$DEV" shell "ls -l /dev/block/mmcblk0 /dev/block/mmcblk0p1 /dev/block/mmcblk0p2" || { echo "SD 卡不存在"; exit 1; }

echo "=== 4. 卸载 SD 卡所有挂载点（含 vold 自动挂载 /mnt/extsd/179_1）==="
"$ADB" -s "$DEV" shell "
  for m in \$(mount | grep -oE '/mnt/extsd/[^ ]*|/mnt/extroot|/data/local/tmp/sdcard' | sort -ru); do
    umount \"\$m\" 2>/dev/null || true
  done
  echo '--- 卸载后剩余 mmcblk0p1 挂载 ---'
  mount | grep -E 'mmcblk0p1|179:1' || echo none
"

echo "=== 5. 固化新 U-Boot SPL (bootargs 含 console=ttyGS0) ==="
"$ADB" -s "$DEV" push "$KDIR/u-boot-sunxi-with-spl.bin" /data/local/tmp/a23-uboot.bin
"$ADB" -s "$DEV" shell "
  dd if=/data/local/tmp/a23-uboot.bin of=/dev/block/mmcblk0 bs=1024 seek=8 2>&1
  sync
"

echo "=== 6. 验证 SPL bootargs ==="
"$ADB" -s "$DEV" shell "
  dd if=/dev/block/mmcblk0 bs=1024 skip=8 count=400 2>/dev/null | strings | grep -oE 'console=ttyGS0|console=ttyS0|root=/dev/mmcblk0p2|init=/bin/bash' | sort -u
"

echo "=== 7. 挂载 p1 更新内核文件 ==="
"$ADB" -s "$DEV" shell "mkdir -p /data/local/tmp/sdcard; mount -t vfat /dev/block/mmcblk0p1 /data/local/tmp/sdcard 2>/dev/null || true"
for f in zImage sun8i-a23-q8-tablet.dtb boot.scr; do
  [ -f "$KDIR/$f" ] && "$ADB" -s "$DEV" push "$KDIR/$f" "/data/local/tmp/sdcard/$f"
done
"$ADB" -s "$DEV" shell "sync; echo '--- p1 文件 ---'; ls -l /data/local/tmp/sdcard/"

echo "=== 8. 在 p2 启用串口登录 getty ==="
"$ADB" -s "$DEV" shell "
  mkdir -p /mnt/extroot
  mount -t ext4 /dev/block/mmcblk0p2 /mnt/extroot 2>/dev/null || { echo P2_MOUNT_FAIL; exit 0; }
  # inittab: 追加 ttyGS0 串口 getty（幂等）
  if ! grep -q 'ttyGS0' /mnt/extroot/etc/inittab 2>/dev/null; then
    echo 'GS0:2345:respawn:/sbin/getty -L ttyGS0 115200 vt100' >> /mnt/extroot/etc/inittab
    echo INITTAB_ADDED
  else
    echo INITTAB_EXISTS
  fi
  # securetty: 允许 root 从串口登录（幂等）
  if ! grep -q '^ttyGS0' /mnt/extroot/etc/securetty 2>/dev/null; then
    echo 'ttyGS0' >> /mnt/extroot/etc/securetty
    echo SECURETTY_ADDED
  else
    echo SECURETTY_EXISTS
  fi
  echo '--- inittab ttyGS0 ---'; grep ttyGS0 /mnt/extroot/etc/inittab 2>/dev/null
  echo '--- getty 是否存在 ---'; ls -l /mnt/extroot/sbin/getty 2>/dev/null || echo NO_GETTY
  umount /mnt/extroot
"

echo "=== 9. 卸载 + 关机 ==="
"$ADB" -s "$DEV" shell "umount /data/local/tmp/sdcard 2>/dev/null || true; sync; reboot -p" 2>&1 || true
echo "完成。保持 SD 卡插着，按 power 开机。Windows 应枚举出新的 COM 口（真串口）。"
