echo "=== UDEV_PROPS ==="
udevadm info -q property -n /dev/input/event2 2>&1 | head -25
echo "=== XLOG_TOUCH ==="
grep -i -E "libinput|silead|touchscreen|pointer" /tmp/Xorg.0.log | head -25
