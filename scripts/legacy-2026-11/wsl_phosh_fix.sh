#!/bin/bash
R=/root/bw2
LOG=/root/chroot-fix.log
exec > >(tee -a "$LOG") 2>&1
export DEBIAN_FRONTEND=noninteractive

echo "=== stop any stale apt ==="
pkill -f "$R" 2>/dev/null

echo "=== mounts ==="
mkdir -p "$R/proc" "$R/sys" "$R/dev/pts" "$R/run"
for m in proc sys dev dev/pts; do mountpoint -q "$R/$m" || mount --bind "/$m" "$R/$m"; done

echo "=== install dbus session bus ==="
chroot "$R" /bin/bash -c 'export DEBIAN_FRONTEND=noninteractive; apt-get install -y --no-install-recommends dbus dbus-user-session 2>&1 | tail -12'

echo "=== fix broken ==="
chroot "$R" /bin/bash -c 'export DEBIAN_FRONTEND=noninteractive; apt-get install -y --no-install-recommends --fix-broken 2>&1 | tail -20'

echo "=== ensure phosh configured ==="
chroot "$R" /bin/bash -c 'export DEBIAN_FRONTEND=noninteractive; apt-get install -y --no-install-recommends phosh squeekboard foot 2>&1 | tail -15'

echo "=== state ==="
chroot "$R" dpkg -l 2>/dev/null | grep -E "^i[^i]" | head -8
chroot "$R" dpkg -l phosh phoc squeekboard 2>/dev/null | grep -E "^i"
echo "=== bins ==="
ls -l "$R/usr/bin/phosh" "$R/usr/libexec/phosh" "$R/usr/bin/phoc" "$R/usr/bin/foot" 2>&1 | head
echo "=== DONE ==="
