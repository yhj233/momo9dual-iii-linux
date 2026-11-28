#!/system/bin/sh
# 在 Android 下修复 SD 卡 p2 上 bookworm 单根的 service 配置
# 只用绝对路径 busybox，不依赖 p2 上任何命令
BB=/system/xbin/busybox
M=/mnt/devuan

$BB mount -t ext4 -o rw /dev/block/mmcblk0p2 $M 2>/dev/null

# 备份
$BB cp $M/etc/systemd/system/lomiri.service $M/etc/systemd/system/lomiri.service.bak-pre-fix2 2>/dev/null
$BB cp $M/etc/systemd/system/a23-wifi.service $M/etc/systemd/system/a23-wifi.service.bak-pre-fix2 2>/dev/null

# lomiri.service: 去掉 DefaultDependencies=no，改为等 udev + user-sessions
printf '%s\n' \
  '[Unit]' \
  'Description=Lomiri Shell (Mir full-shell, GLES2)' \
  'After=systemd-user-sessions.service systemd-udevd.service' \
  'Wants=systemd-udevd.service' \
  '' \
  '[Service]' \
  'Type=simple' \
  'ExecStart=/usr/local/bin/lomiri-native' \
  'Restart=no' \
  'StandardOutput=journal' \
  'StandardError=journal' \
  '' \
  '[Install]' \
  'WantedBy=multi-user.target' \
  > $M/etc/systemd/system/lomiri.service

# a23-wifi.service: 同样去掉 DefaultDependencies=no
printf '%s\n' \
  '[Unit]' \
  'Description=Auto connect WiFi (r8188eu wext)' \
  'After=systemd-udevd.service network-pre.target' \
  'Wants=network-pre.target' \
  '' \
  '[Service]' \
  'Type=oneshot' \
  'RemainAfterExit=yes' \
  'ExecStart=/usr/local/bin/wifi-autostart' \
  '' \
  '[Install]' \
  'WantedBy=multi-user.target' \
  > $M/etc/systemd/system/a23-wifi.service

echo "===== lomiri.service ====="
$BB cat $M/etc/systemd/system/lomiri.service
echo "===== a23-wifi.service ====="
$BB cat $M/etc/systemd/system/a23-wifi.service
echo "===== getty wants ====="
$BB ls -l $M/etc/systemd/system/getty.target.wants/
echo "===== multi-user wants ====="
$BB ls -l $M/etc/systemd/system/multi-user.target.wants/ | $BB grep -iE "wifi|lomiri|ssh"

/system/bin/sync
$BB umount $M 2>&1 && echo UMOUNT_OK
echo DONE
