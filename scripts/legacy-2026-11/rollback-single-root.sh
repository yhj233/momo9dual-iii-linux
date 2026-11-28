#!/system/bin/sh
# rollback-single-root.sh - 单根切换失败时回退到 beowulf 双根
# 在 Android 离线环境执行。把 /.oldroot/* 移回 /，删除上移的 bookworm 目录。
BB=/system/xbin/busybox
[ -x "$BB" ] || BB=/system/bin/busybox
M=/mnt/devuan
OLD=.oldroot
[ -d "$M/$OLD" ] || { echo "no $OLD - cannot rollback"; exit 1; }

$BB mount | $BB grep -q " $M " || $BB mount -t ext4 -o rw /dev/block/mmcblk0p2 "$M"

echo "=== ROLLBACK: restore beowulf from /$OLD ==="
# 1. 删除当前 bookworm 上移的实体目录（保留挂载点）
for d in bin sbin lib usr var etc root home media mnt srv; do
  # 若是符号链接(usrmerge)或目录，都删掉（它们来自 bookworm）
  [ -e "$M/$d" ] || [ -L "$M/$d" ] || continue
  $BB rm -rf "$M/$d" && echo "  removed promote /$d"
done
# bookworm 还往挂载点合并了内容(dev/proc/sys/run/tmp/boot)——这些是空的，无需清理

# 2. 把 .oldroot 里的 beowulf 目录移回 /
for d in "$M/$OLD"/*; do
  [ -e "$d" ] || continue
  b=$($BB basename "$d")
  $BB mv "$d" "$M/$b" && echo "  restored /$b"
done
$BB rmdir "$M/$OLD" 2>/dev/null

echo "=== verify ==="
say_init=$($BB readlink "$M/sbin/init" 2>/dev/null)
echo "  /sbin/init -> $say_init"
[ -f "$M/etc/devuan_version" ] && echo "  devuan_version: $($BB cat "$M/etc/devuan_version")"
sync; $BB sync
echo "=== ROLLBACK DONE — reboot into Devuan ==="
