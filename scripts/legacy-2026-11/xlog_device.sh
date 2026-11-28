#!/bin/sh
echo '=== mount ==='
mkdir -p /mnt/extroot
mount -t ext4 /dev/block/mmcblk0p2 /mnt/extroot 2>&1
echo "mount_rc=$?"
echo ''
echo '=== all recent files in /tmp ==='
ls -lht /mnt/extroot/tmp/ 2>/dev/null | head -25
echo ''
echo '=== all recent files in /var/log ==='
ls -lht /mnt/extroot/var/log/ 2>/dev/null | head -25
echo ''
echo '=== Xorg logs anywhere ==='
find /mnt/extroot -name 'Xorg*.log' -o -name '*xsession*log' -o -name 'dsme*.log' 2>/dev/null | head -20
echo ''
echo '=== Xorg.0.log full ==='
cat /mnt/extroot/var/log/Xorg.0.log 2>/dev/null | tail -60
echo ''
echo '=== X11 config ==='
ls -la /mnt/extroot/etc/X11/ 2>/dev/null
echo ''
echo '=== boot-stage ==='
cat /mnt/extroot/boot-stage 2>/dev/null
echo ''
echo '=== init process log / dmesg hint ==='
ls -l /mnt/extroot/etc/rc2.d/ 2>/dev/null | grep -iE 'xorg|xsession|hildon'
echo ''
umount /mnt/extroot 2>/dev/null
echo DONE
