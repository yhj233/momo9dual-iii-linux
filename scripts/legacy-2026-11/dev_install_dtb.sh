cp /boot/sun8i-a23-q8-tablet.dtb /boot/dtb.bak960
cp /tmp/ts_new.dtb /boot/sun8i-a23-q8-tablet.dtb
sync
echo "=== NEW ==="; md5sum /boot/sun8i-a23-q8-tablet.dtb /boot/dtb.bak960
