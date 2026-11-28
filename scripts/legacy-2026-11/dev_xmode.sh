rc-service mce start 2>&1 | tail -2
echo "=== MODE ==="
grep -i -E "800x480|1024x600|virtual|Using mode|FBDEV" /tmp/Xorg.0.log | head -12
echo "=== XDPY ==="
su user -c "DISPLAY=:0 XAUTHORITY=/home/user/.Xauthority xdpyinfo 2>/dev/null | grep -E 'dimensions|resolution'" 2>&1 | head -4
echo "=== XRANDR ==="
su user -c "DISPLAY=:0 XAUTHORITY=/home/user/.Xauthority xrandr 2>/dev/null | head -6" 2>&1
