#!/system/bin/sh
# cleanup-single-root.sh - 单根切换验证成功后，删除 /.oldroot 释放空间
# 在 Android 离线环境执行。此操作不可回退，务必先确认 Devuan 单根已正常启动。
BB=/system/xbin/busybox
[ -x "$BB" ] || BB=/system/bin/busybox
M=/mnt/devuan
OLD=.oldroot
[ -d "$M/$OLD" ] || { echo "no $OLD - nothing to clean"; exit 0; }

echo "=== confirm single root is live ==="
echo "  /sbin/init -> $($BB readlink -f "$M/sbin/init" 2>/dev/null)"
echo "  oldroot size: $($BB du -sh "$M/$OLD" 2>/dev/null)"
echo "  p2 usage before: $($BB df -h "$M" | $BB tail -1)"
echo "!!! This permanently deletes /$OLD (beowulf old root)."
echo "!!! Only proceed if you verified Devuan+bookworm boots fine."
echo "AUTO-CONFIRM: deleting in 5s (Ctrl-C to abort)..."
sleep 5

echo "=== deleting /$OLD ==="
$BB rm -rf "$M/$OLD" && echo "  deleted"
sync; $BB sync
echo "  p2 usage after: $($BB df -h "$M" | $BB tail -1)"
echo "=== CLEANUP DONE ==="
