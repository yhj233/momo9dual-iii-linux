#!/bin/bash
# switch-root-v2.sh — 从双根 (beowulf / + bookworm /opt/phosh/rootfs)
# 切换到真正的单根 bookworm。
#
# 改进点（相对 switch-to-bookworm-root.sh）:
#   - 不直接删 beowulf，先移到 /.beowulf 保留，验证 OK 再单独删（见 cleanup-old-root.sh）
#   - 用 systemd service 拉起 Lomiri/WiFi（已备好 a23-wifi.service / lomiri.service）
#   - lomiri-native 用正确的 wayland-egl 环境（不是废弃的 ubuntumirclient）
#   - WiFi 模块/固件/SSH keys 已预先复制进 bookworm
#   - boot.scr 保持 root=/dev/mmcblk0p2 不变（根设备没变，只是内容换了）
#
# 回退：串口/ADB 挂载 p2，把 /.beowulf/* 移回 / ，或直接用 beowulf-backup.tar.gz 恢复。
set -euo pipefail

OLD=/.beowulf
R=/opt/phosh/rootfs
LOG=/tmp/switch-root-v2.log
exec > >(tee -a "$LOG") 2>&1
say() { echo "[$(date +%H:%M:%S)] $*"; }

# 0) sanity checks
say "=== SANITY ==="
[ -d "$R" ] || { say "FATAL: $R missing"; exit 1; }
[ -x "$R/usr/bin/lomiri" ] || { say "FATAL: lomiri missing"; exit 1; }
[ -x "$R/usr/local/bin/lomiri-native" ] || { say "FATAL: lomiri-native missing"; exit 1; }
[ -f "$R/etc/systemd/system/lomiri.service" ] || { say "FATAL: lomiri.service missing"; exit 1; }
[ -f "$R/root/r8188eu.ko" ] || { say "WARN: r8188eu.ko not in bookworm"; }
[ -d "$OLD" ] && { say "FATAL: $OLD exists — previous switch or already switched"; exit 1; }
echo "current root: $(cat /etc/debian_version 2>/dev/null) kernel $(uname -r)"

# 1) snapshot current config for rollback reference
say "=== STEP 1: snapshot ==="
mkdir -p "$R/root/pre-switch-info"
cp -a /etc/fstab /etc/rc.local /usr/local/bin/lomiri-pivot-start "$R/root/pre-switch-info/" 2>/dev/null || true
cp -a /boot/boot.scr "$R/root/pre-switch-info/" 2>/dev/null || true

# 2) move beowulf system dirs aside -> /.beowulf (recoverable)
say "=== STEP 2: move beowulf dirs to $OLD ==="
mkdir -p "$OLD"
# Leave: /boot /dev /proc /sys /run /tmp /opt /pulse (mount points / runtime)
for d in bin sbin lib lib32 lib64 usr var etc root home srv media mnt lost+found; do
  [ -e "/$d" ] || continue
  [ -L "/$d" ] && continue
  say "  /$d -> $OLD/$d"
  mv "/$d" "$OLD/$d"
done

# 3) promote bookworm contents up to /
say "=== STEP 3: promote bookworm -> / ==="
cd "$R"
for d in *; do
  [ "$d" = "opt" ] && continue   # keep /opt/phosh/rootfs path for rollback ref
  [ -e "/$d" ] && { say "  WARN: /$d exists, skip"; continue; }
  say "  $R/$d -> /$d"
  mv "$R/$d" "/$d"
done

# 4) verify new root essentials
say "=== STEP 4: verify ==="
[ -x /usr/bin/lomiri ] && say "  lomiri OK" || say "  FATAL: no lomiri at /usr/bin"
[ -x /usr/local/bin/lomiri-native ] && say "  lomiri-native OK" || say "  FATAL"
[ -f /etc/systemd/system/multi-user.target.wants/lomiri.service ] && say "  lomiri.service enabled" || say "  WARN: service not enabled"
echo "new root debian: $(cat /etc/debian_version 2>/dev/null)"

# 5) boot.scr untouched (root device unchanged)
say "=== STEP 5: boot ==="
strings /boot/boot.scr 2>/dev/null | grep -i root || true

say "=== SWITCH DONE — REBOOT NOW ==="
say "After reboot: SSH root@192.168.2.126 should work (bookworm systemd)."
say "If it fails: serial console, or ADB->mount mmcblk0p2, mv /.beowulf/* back to /"
say "Once verified OK, run cleanup-old-root.sh to free ~1.6G."
