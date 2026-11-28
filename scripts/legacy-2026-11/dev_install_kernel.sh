echo "=== verify md5 ==="
md5sum /tmp/zImage.new
echo "=== backup + install ==="
cp /boot/zImage /boot/zImage.bakwifi 2>&1; echo "backup_rc=$?"
cp /tmp/zImage.new /boot/zImage 2>&1; echo "install_rc=$?"
ls -la /boot/zImage /boot/zImage.bakwifi
echo "=== sync ==="
sync
echo "=== DONE_INSTALL_KERNEL ==="
