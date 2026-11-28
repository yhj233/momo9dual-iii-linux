#!/bin/bash
# Switch from dual-root (beowulf / + bookworm /opt/phosh/rootfs) to a single
# real bookworm root. Runnable from the live beowulf system over SSH.
#
# Strategy: rename beowulf system dirs to /.beowulf/*, then move bookworm's
# contents up to /.  /boot stays (kernel + dtb live on the separate vfat part).
# All original files are preserved under /.beowulf -> instant rollback.
#
# Prerequisites (done beforehand):
#   - full beowulf backup pulled to PC (images/beowulf-backup/)
#   - bookworm has sshd/ip/busybox/wpa_supplicant installed
#   - new kernel with firmware baked in (EXTRA_FIRMWARE) flashed to /boot
#   - WiFi autostart + Lomiri launch scripts copied into bookworm
set -euo pipefail

OLD=/.beowulf
R=/opt/phosh/rootfs
LOG=/tmp/switch-root.log
exec > >(tee -a "$LOG") 2>&1

say() { echo "[$(date +%H:%M:%S)] $*"; }

# 0) sanity
[ -d "$R" ] || { say "FATAL: $R missing"; exit 1; }
[ -x "$R/usr/bin/lomiri" ] || { say "FATAL: lomiri missing in bookworm"; exit 1; }
for x in sshd ip busybox; do
  [ -x "$R/usr/sbin/$x" ] || [ -x "$R/usr/bin/$x" ] || { say "FATAL: $x missing"; exit 1; }
done
[ -d "$OLD" ] && { say "FATAL: $OLD already exists (previous switch?)"; exit 1; }

say "=== STEP 1: stage bookworm-side config ==="
# SSH host keys: reuse beowulf's so PC known_hosts stays valid
mkdir -p "$R/etc/ssh"
cp -a /etc/ssh/ssh_host_* "$R/etc/ssh/" 2>/dev/null || true
cp -a /root/.ssh "$R/root/" 2>/dev/null || true
# WiFi credentials + autostart
mkdir -p "$R/root/.wifi" "$R/usr/local/bin"
cp -a /root/.wifi/wpa.conf "$R/root/.wifi/" 2>/dev/null || true
cp -a /usr/local/bin/wifi-autostart "$R/usr/local/bin/" 2>/dev/null || true
cp -a /usr/local/bin/lomiri-pivot-start "$R/usr/local/bin/" 2>/dev/null || true
# firmware fallback copies (kernel has them baked, but keep as safety net)
mkdir -p "$R/lib/firmware/rtlwifi" "$R/lib/firmware/silead"
cp -a /lib/firmware/rtlwifi/rtl8188eufw.bin "$R/lib/firmware/rtlwifi/" 2>/dev/null || true
cp -a /lib/firmware/silead/gsl1680-a082-q8-700.fw "$R/lib/firmware/silead/" 2>/dev/null || true
# out-of-tree .ko files (only needed if new kernel not flashed yet)
mkdir -p "$R/root/modules"
cp -a /root/*.ko "$R/root/modules/" 2>/dev/null || true

say "=== STEP 2: write bookworm fstab / hostname / rc.local ==="
cat > "$R/etc/fstab" <<'FSTAB'
/dev/mmcblk0p1 /boot vfat defaults 0 0
none /sys/kernel/debug debugfs defaults 0 0
FSTAB
echo "devuan-sunxi" > "$R/etc/hostname"
cat > "$R/etc/rc.local" <<'RCLOCAL'
#!/bin/sh
ip link set usb0 up 2>/dev/null
ip addr add 192.168.7.2/24 dev usb0 2>/dev/null
[ -x /usr/local/bin/wifi-autostart ] && /usr/local/bin/wifi-autostart >/tmp/wifi-boot.log 2>&1
# Lomiri, no pivot needed - we ARE bookworm now
if [ -x /usr/local/bin/lomiri-native ]; then
  ( /usr/local/bin/lomiri-native >/tmp/lomiri-boot.log 2>&1 ) &
fi
exit 0
RCLOCAL
chmod +x "$R/etc/rc.local"

say "=== STEP 3: create native (non-pivot) Lomiri launcher ==="
cat > "$R/usr/local/bin/lomiri-native" <<'LOMIRI'
#!/bin/sh
# Native Lomiri on real bookworm root - no chroot, no pivot.
pkill -x lomiri 2>/dev/null || true
sleep 2
export XDG_RUNTIME_DIR=/run/user/0
export XDG_CONFIG_DIRS=/etc/xdg
export XDG_DATA_DIRS=/usr/local/share:/usr/share
export QT_QPA_PLATFORM=ubuntumirclient
export XDG_CURRENT_DESKTOP=Lomiri
export PULSE_SERVER=unix:/run/pulse/native
mkdir -p /run/user/0 /run/dbus /run/udev
chmod 700 /run/user/0
dbus-run-session -- /usr/bin/lomiri --mode=full-shell > /tmp/lomiri-native.log 2>&1
LOMIRI
chmod +x "$R/usr/local/bin/lomiri-native"

say "=== STEP 4: prepare rollback marker ==="
cat > "$R/.switch-marker" <<EOF
switched-at=$(date -Iseconds)
old-root preserved at /.beowulf
rollback: mv /.beowulf/* / ; rm -rf /.beowulf ; restore /etc/fstab from backup
EOF

say "=== STEP 5: MOVE beowulf system dirs aside ==="
mkdir -p "$OLD"
# Only top-level system dirs; leave /boot, /dev, /proc, /sys, /run, /tmp, /opt alone
for d in bin sbin lib usr etc var home root srv media mnt lost+found; do
  [ -e "/$d" ] || continue
  say "  moving /$d -> $OLD/$d"
  mv "/$d" "$OLD/$d"
done

say "=== STEP 6: PROMOTE bookworm contents to / ==="
cd "$R"
for d in *; do
  [ "$d" = "opt" ] && continue  # keep /opt/phosh/rootfs path intact for rollback ref
  [ -e "/$d" ] && { say "  WARN: /$d exists, skipping"; continue; }
  say "  moving $R/$d -> /$d"
  mv "$R/$d" "/$d"
done

say "=== STEP 7: kernel / boot untouched ==="
ls -la /boot/ | head -5

say "=== SWITCH DONE ==="
say "Reboot now. If SSH dies, use serial console (COM64)."
say "Rollback: boot with init=/bin/bash, then mv /.beowulf/* / && restore fstab"
