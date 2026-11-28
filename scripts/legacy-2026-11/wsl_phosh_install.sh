#!/bin/bash
# 在 WSL 里把 bookworm armhf chroot 配置完，并安装 phosh + squeekboard
R=/root/bw2
LOG=/root/chroot-install.log
exec > >(tee -a "$LOG") 2>&1

echo "=== step0 mounts ==="
mkdir -p "$R/proc" "$R/sys" "$R/dev/pts"
for m in proc sys dev dev/pts; do
  mountpoint -q "$R/$m" || mount --bind "/$m" "$R/$m" || echo "WARN mount $m"
done
cp -f /etc/resolv.conf "$R/etc/resolv.conf"
cp -f /usr/bin/qemu-arm-static "$R/usr/bin/" 2>/dev/null
echo "mounts ok"

echo "=== step1 second-stage ==="
chroot "$R" /bin/bash -c 'export DEBIAN_FRONTEND=noninteractive; /debootstrap/debootstrap --second-stage' || echo "SECOND_STAGE_RC=$?"

echo "=== step2 apt update ==="
chroot "$R" /bin/bash -c 'export DEBIAN_FRONTEND=noninteractive; apt-get update -o Acquire::Languages=none' | tail -5

echo "=== step3 install phosh ==="
chroot "$R" /bin/bash -c 'export DEBIAN_FRONTEND=noninteractive; apt-get install -y --no-install-recommends phosh squeekboard gnome-terminal 2>&1 | tail -40'

echo "=== step4 verify ==="
ls -l "$R/usr/bin/phosh" "$R/usr/bin/phoc" "$R/usr/bin/squeekboard" 2>&1
du -sh "$R"
echo "=== DONE ==="
