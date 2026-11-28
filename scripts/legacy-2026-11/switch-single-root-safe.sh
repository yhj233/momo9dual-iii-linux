#!/system/bin/sh
# switch-single-root-safe.sh - 安全的单根切换（在 Android 离线环境执行）
#
# 设计原则（吸取 switch-root-v2.sh 翻车教训）：
#   1. 全程用 Android 的 busybox 绝对路径 /system/xbin/busybox，不依赖 p2 上任何命令
#   2. 同文件系统内目录 rename（瞬间），不逐文件拷贝（除挂载点合并）
#   3. beowulf 只移到 /.oldroot 保留，不删除 —— 随时可回退
#   4. 校验通过才 sync；不主动重启，交给用户验证后再 cleanup
#   5. 挂载点目录 dev/proc/sys/run/tmp/boot 保留，bookworm 空目录合并进去
#
# 前置：bookworm 侧已配置好（ssh keys/wifi/固件/systemd services/DNS），见工作日志。
# 回退：重启进 Android，mount p2，把 /.oldroot/* 移回 / ，删除上移的 bookworm 目录。
BB=/system/xbin/busybox
[ -x "$BB" ] || BB=/system/bin/busybox
M=/mnt/devuan
OLD=.oldroot
R=opt/phosh/rootfs   # 相对 $M
LOG=$M/switch-single-root.log

say() { echo "[switch] $*"; }
die() { echo "[switch] FATAL: $*"; exit 1; }

# ---- 0. 环境检查 ----
say "=== SANITY ==="
[ -x "$BB" ] || die "busybox not found"
$BB mount | $BB grep -q " $M " || {
  say "mounting p2..."
  $BB mkdir -p "$M"
  $BB mount -t ext4 -o rw /dev/block/mmcblk0p2 "$M" || die "mount p2 failed"
}
[ -d "$M/$R" ] || die "bookworm rootfs missing: $M/$R"
{ [ -e "$M/$R/sbin/init" ] || [ -L "$M/$R/sbin/init" ]; } || die "bookworm /sbin/init missing"
[ -e "$M/$OLD" ] && die "$OLD exists - already switched or leftover"
say "rootfs device: $($BB mount | $BB grep " $M " | $BB head -1)"

# ---- 1. 确认 bookworm /sbin/init 是 systemd ----
say "=== verify bookworm init ==="
INITLINK=$($BB readlink "$M/$R/sbin/init" 2>/dev/null)
say "  sbin/init -> $INITLINK"
case "$INITLINK" in
  *systemd*) say "  OK: systemd" ;;
  *) die "bookworm init is not systemd: $INITLINK" ;;
esac

# ---- 2. 备份关键配置索引（便于回退核对）----
say "=== snapshot ==="
$BB mkdir -p "$M/$R/root/pre-switch-info"
$BB cp "$M/etc/fstab" "$M/$R/root/pre-switch-info/fstab.beowulf" 2>/dev/null || true
$BB cp "$M/etc/rc.local" "$M/$R/root/pre-switch-info/rc.local.beowulf" 2>/dev/null || true

# ---- 3. 移动 beowulf 实体目录到 .oldroot ----
# 保留（不移动）：dev proc sys run tmp boot opt pulse lost+found
# 说明：boot 是挂载点(p1)；opt 含 bookworm 源；其余是内核/运行时挂载位
say "=== STEP 1: move beowulf entity dirs to /$OLD ==="
$BB mkdir -p "$M/$OLD"
for d in bin sbin lib usr var etc root home media mnt srv; do
  if [ -e "$M/$d" ] && [ ! -L "$M/$d" ]; then
    $BB mv "$M/$d" "$M/$OLD/$d" && say "  moved /$d -> /$OLD/$d"
  fi
done

# ---- 4. 把 bookworm 内容上移到 / ----
say "=== STEP 2: promote bookworm -> / ==="
SRC="$M/$R"
for d in "$SRC"/* "$SRC"/.[!.]*; do
  { [ -e "$d" ] || [ -L "$d" ]; } || continue
  b=$($BB basename "$d")
  [ "$b" = "opt" ] && { say "  skip /opt (keep bookworm source path)"; continue; }
  if [ -d "$M/$b" ] && [ ! -L "$M/$b" ]; then
    # 目标是已存在的真实目录（挂载点 boot/dev/proc/sys/run/tmp）：合并空内容
    $BB cp -a "$d"/. "$M/$b"/ 2>/dev/null
    $BB rm -rf "$d" && say "  merged /$b"
  else
    # 目标不存在（STEP1 已移走 beowulf 实体目录）：直接 move（含 usrmerge 符号链接）
    $BB mv "$d" "$M/$b" && say "  moved /$b"
  fi
done

# ---- 5. 校验新根 ----
say "=== STEP 3: verify new root ==="
[ -L "$M/sbin/init" ] || [ -e "$M/sbin/init" ] || die "no /sbin/init after promote"
NEWINIT=$($BB readlink "$M/sbin/init" 2>/dev/null)
say "  /sbin/init -> $NEWINIT"
case "$NEWINIT" in
  *systemd*) say "  OK" ;;
  *) die "new /sbin/init not systemd: $NEWINIT" ;;
esac
for f in etc/systemd/system/multi-user.target.wants/ssh.service \
         etc/systemd/system/multi-user.target.wants/a23-wifi.service \
         etc/systemd/system/multi-user.target.wants/lomiri.service \
         usr/local/bin/lomiri-native \
         root/r8188eu.ko \
         lib/firmware/rtlwifi/rtl8188eufw.bin; do
  [ -e "$M/$f" ] && say "  OK $f" || say "  WARN missing $f"
done
say "  /etc/resolv.conf:"; $BB cat "$M/etc/resolv.conf" 2>/dev/null

# ---- 6. 落盘 ----
say "=== SYNC ==="
sync
$BB sync
say "=== SWITCH DONE ==="
say "Now: 1) umount p2  2) reboot into Devuan (SD boot)"
say "Verify SSH / Lomiri / WiFi. If OK -> run cleanup-single-root.sh to delete /$OLD"
say "If FAIL -> reboot Android, mount p2, mv /$OLD/* back to /"
