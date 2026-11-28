echo "=== CALIB BINS ==="
ls /usr/bin /usr/sbin /usr/lib/hildon-control-panel 2>/dev/null | grep -i -E "calib|touch" | head -10
echo "=== PKGS ==="
dpkg -l 2>/dev/null | grep -i -E "calib|tslib" | head -10
echo "=== CPANEL ==="
ls /usr/share/applications 2>/dev/null | head -20
echo "=== FW_LIST ==="
ls -l /lib/firmware/silead/
