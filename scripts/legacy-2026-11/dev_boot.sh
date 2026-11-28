echo "=== MOUNT ==="; mount | grep -E "mmcblk0p1|/boot"
echo "=== BOOTLS ==="; ls -l /boot 2>&1
echo "=== FSTAB ==="; cat /etc/fstab 2>&1
