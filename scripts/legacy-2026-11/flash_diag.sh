#!/bin/bash
# 固化桌面版：新 U-Boot SPL (无 init=/bin/bash) + p1 内核文件
# rootfs 已由 stream_rootfs.sh 写入 p2 (Maemo Leste)
set -e

ROOT="C:/Users/USER/WorkBuddy/2026-11-20-19-12-22/images"
KDIR="$ROOT/kernel_out5"
ADB="D:/AndroidSDK/platform-tools/adb.exe"
export MSYS_NO_PATHCONV=1

echo "=== 1. 检测设备 ==="
DEV=$("$ADB" devices | awk '/\tdevice$/{print $1; exit}' | tr -d '\r')
[ -z "$DEV" ] && { echo "无 adb 设备"; exit 1; }
echo "设备: $DEV"

echo "=== 2. 确认产物存在 ==="
for f in u-boot-sunxi-with-spl.bin zImage sun8i-a23-q8-tablet.dtb boot.scr; do
  [ -f "$KDIR/$f" ] || { echo "缺产物: $KDIR/$f"; exit 1; }
done
ls -lh "$KDIR/"

echo "=== 3. 确认 SD 卡 ==="
"$ADB" -s "$DEV" shell "ls -l /dev/block/mmcblk0 /dev/block/mmcblk0p1 /dev/block/mmcblk0p2" || { echo "SD 卡不存在"; exit 1; }

echo "=== 4. 卸载所有 SD 卡挂载 ==="
"$ADB" -s "$DEV" shell "
  for m in /mnt/extsd /mnt/extroot /data/local/tmp/sdcard; do
    mount | grep -q \"\$m \" && umount \"\$m\" 2>/dev/null || true
  done
  echo unmounted
"

echo "=== 5. 固化新 U-Boot SPL 到 mmcblk0 8KB ==="
"$ADB" -s "$DEV" push "$KDIR/u-boot-sunxi-with-spl.bin" /data/local/tmp/a23-uboot.bin
"$ADB" -s "$DEV" shell "
  dd if=/data/local/tmp/a23-uboot.bin of=/dev/block/mmcblk0 bs=1024 seek=8 2>&1
  sync
"

echo "=== 6. 验证 SPL ==="
"$ADB" -s "$DEV" shell "
  echo '--- 板型字符串 (期望 a23, 无 a33) ---'
  dd if=/dev/block/mmcblk0 bs=1024 skip=8 count=200 2>/dev/null | strings | grep -iE 'eGON|a23|a33' | head
  echo '--- bootcmd 关键字 ---'
  echo '期望: root=/dev/mmcblk0p2 + load mmc + bootz'
  echo '禁止出现: init=/bin/bash'
  dd if=/dev/block/mmcblk0 bs=1024 skip=8 count=400 2>/dev/null | strings | grep -oE 'init=/bin/bash|root=/dev/mmcblk0p2|console=ttyS0|load mmc .dev.|bootz' | head
"

echo "=== 7. 挂载 p1 更新内核文件 ==="
"$ADB" -s "$DEV" shell "mkdir -p /data/local/tmp/sdcard; mount -t vfat /dev/block/mmcblk0p1 /data/local/tmp/sdcard 2>/dev/null || true"
for f in zImage sun8i-a23-q8-tablet.dtb boot.scr; do
  "$ADB" -s "$DEV" push "$KDIR/$f" "/data/local/tmp/sdcard/$f"
done
"$ADB" -s "$DEV" shell "sync; echo '--- p1 文件 ---'; ls -l /data/local/tmp/sdcard/"

echo "=== 8. 验证 p2 是 Maemo rootfs ==="
"$ADB" -s "$DEV" shell "
  mkdir -p /mnt/extroot
  mount -t ext4 /dev/block/mmcblk0p2 /mnt/extroot 2>&1 && echo MOUNT_OK
  echo '--- 桌面组件抽查 ---'
  ls /mnt/extroot/usr/bin/hildon-desktop* /mnt/extroot/usr/bin/Xorg /mnt/extroot/usr/bin/matchbox-window-manager 2>&1 | head
  echo '--- 启动链 ---'
  ls /mnt/extroot/etc/rc2.d/ 2>/dev/null | grep -iE 'xorg|xsession|hildon' | head
  umount /mnt/extroot
"

echo "=== 9. 卸载 + 关机 ==="
"$ADB" -s "$DEV" shell "umount /data/local/tmp/sdcard 2>/dev/null || true; sync; reboot -p" 2>&1 || true
echo "完成。保持 SD 卡插着，按 power 开机验证自动进 Maemo 桌面。"
