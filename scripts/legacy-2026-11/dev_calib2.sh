echo "=== CPANEL_PLUGINS ==="
ls -1 /usr/lib/hildon-control-panel/ 2>/dev/null | head -20
echo "=== LIBCAL ==="
dpkg -L libcal1 2>/dev/null | head -20
echo "=== CAL_APPS ==="
ls -1 /usr/lib/hildon-control-panel/*/ 2>/dev/null | head -20
echo "=== GREP_CAL ==="
grep -r -l -i "calibrat" /usr/share/applications /usr/lib/hildon-control-panel 2>/dev/null | head -8
