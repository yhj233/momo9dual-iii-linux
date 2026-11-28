echo "=== INPUT ==="; ls -l /dev/input/
echo "=== NAMES ==="; for f in /dev/input/event*; do printf "%s " "$f"; cat /sys/class/input/$(basename $f)/device/name 2>/dev/null || echo "?"; done
echo "=== HANDLERS ==="; grep -E "^N:|^H:" /proc/bus/input/devices
