#!/bin/bash
# 收尾：补字体、machine-id，验证 gsettings，卸载 bind，打包
set -u
R=/root/bw2
LOG=/root/chroot-final.log
exec > >(tee -a "$LOG") 2>&1
export DEBIAN_FRONTEND=noninteractive

echo "=== fonts ==="
chroot "$R" /bin/bash -c 'export DEBIAN_FRONTEND=noninteractive; apt-get install -y --no-install-recommends fonts-dejavu-core fonts-cantarell 2>&1 | tail -6'

echo "=== machine-id ==="
if [ ! -s "$R/etc/machine-id" ]; then
  cat /proc/sys/kernel/random/uuid | tr -d '-' > "$R/etc/machine-id"
fi
cat "$R/etc/machine-id"

echo "=== schemas ==="
ls -l "$R/usr/share/glib-2.0/schemas/gschemas.compiled" 2>&1
chroot "$R" /bin/bash -c 'command -v glib-compile-schemas && glib-compile-schemas /usr/share/glib-2.0/schemas 2>&1 | tail -3; echo SCHEMA_RC=$?'

echo "=== phosh files ==="
ls "$R/usr/libexec/" | head -10
du -sh "$R"

echo "=== unmount ==="
for m in dev/pts dev sys proc; do umount "$R/$m" 2>/dev/null && echo "umount $m"; done
grep -c "$R" /proc/mounts || true

echo "=== tar ==="
rm -f /root/phosh-rootfs.tar.gz
tar --numeric-owner -czf /root/phosh-rootfs.tar.gz -C "$R" . 2>/dev/null
ls -lh /root/phosh-rootfs.tar.gz
echo "=== DONE ==="
