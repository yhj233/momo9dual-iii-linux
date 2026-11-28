#!/bin/sh
# 修复黑屏：Xorg 用 VT2 但屏幕停在 VT1(空)。强制 Xorg 用 vt1 + 禁用多余 getty + 开机 chvt
mount -t ext4 /dev/block/mmcblk0p2 /mnt/testroot 2>/dev/null || { echo MOUNT_FAIL; exit 1; }

echo '=== 1. Xorg init 加 vt1 参数 ==='
XINIT=/mnt/testroot/etc/init.d/xorg
cp "$XINIT" "$XINIT.bak_vt" 2>/dev/null
# 在 XORG_OPTIONS 里加 vt1（覆盖默认 vt2）
sed -i 's|XORG_OPTIONS="-dpms|XORG_OPTIONS="vt1 -dpms|' "$XINIT" 2>/dev/null
grep XORG_OPTIONS "$XINIT" | head -1

echo '=== 2. 禁用 tty2-6 的 getty（避免抢 VT）==='
INITTAB=/mnt/testroot/etc/inittab
cp "$INITTAB" "$INITTAB.bak_vt" 2>/dev/null
sed -i 's|^2:23:respawn|#2:23:respawn|' "$INITTAB"
sed -i 's|^3:23:respawn|#3:23:respawn|' "$INITTAB"
sed -i 's|^4:23:respawn|#4:23:respawn|' "$INITTAB"
sed -i 's|^5:23:respawn|#5:23:respawn|' "$INITTAB"
sed -i 's|^6:23:respawn|#6:23:respawn|' "$INITTAB"
grep -E '^[0-9]:.*getty' "$INITTAB"

echo '=== 3. 创建强制 chvt + 诊断脚本 ==='
F=/mnt/testroot/etc/init.d/force-vt
echo '#!/bin/sh' > $F
echo '### BEGIN INIT INFO' >> $F
echo '# Provides: force-vt' >> $F
echo '# Default-Start: 2 3 4 5' >> $F
echo '# Default-Stop:' >> $F
echo '### END INIT INFO' >> $F
echo 'sleep 12' >> $F
echo '{' >> $F
echo '  echo VT_DIAG_START' >> $F
echo '  echo "=== current VT ==="' >> $F
echo '  cat /sys/class/vtconsole/vtcon*/name 2>&1' >> $F
echo '  echo "=== fgconsole ==="' >> $F
echo '  fgconsole 2>&1 || cat /sys/class/tty/tty0/active 2>&1' >> $F
echo '  echo "=== fb0 ==="' >> $F
echo '  cat /sys/class/graphics/fb0/virtual_size 2>&1' >> $F
echo '  echo "=== backlight ==="' >> $F
echo '  for d in /sys/class/backlight/*; do echo "\$d:"; cat \$d/brightness \$d/max_brightness 2>&1; done' >> $F
echo '  echo "=== Xorg processes ==="' >> $F
echo '  ps aux | grep -iE "Xorg|hildon" | grep -v grep | head' >> $F
echo '  echo "=== force switch to VT1 ==="' >> $F
echo '  chvt 1 2>&1 || echo "chvt failed"' >> $F
echo '  echo VT_DIAG_DONE' >> $F
echo '} > /vt_diag.txt 2>&1' >> $F
echo 'exit 0' >> $F
chmod 755 $F
cd /mnt/testroot/etc/runlevels/default && ln -sf /etc/init.d/force-vt force-vt 2>/dev/null
echo "force-vt registered"

sync
umount /mnt/testroot 2>/dev/null
echo DONE
