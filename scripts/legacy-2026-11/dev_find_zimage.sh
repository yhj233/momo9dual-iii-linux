echo "=== MOUNTS ==="
mount 2>/dev/null | grep -iE "mmcblk|vfat|fat|/boot" | head -10
echo "=== PARTITIONS ==="
cat /proc/partitions
echo "=== ZIMAGE LOCATIONS ==="
ls -la /zImage /boot/zImage /boot.sunxi/zImage /media/*/zImage 2>/dev/null
find / -maxdepth 3 -name "zImage" -o -name "boot.scr" 2>/dev/null | head -10
echo "=== ROOT FS ==="
df -h 2>/dev/null | head -10
echo "=== DONE_LOC ==="
