cp /lib/firmware/silead/gsl1680-a082-q8-700.fw /lib/firmware/silead/a082.bak
cp /lib/firmware/silead/gsl1680-inet86dz.fw /lib/firmware/silead/gsl1680-a082-q8-700.fw
sync
ls -l /lib/firmware/silead/
echo "=== RELOAD ==="
echo 0-0040 > /sys/bus/i2c/drivers/silead_ts/unbind 2>/dev/null
sleep 1
echo 0-0040 > /sys/bus/i2c/drivers/silead_ts/bind 2>/dev/null
sleep 2
dmesg 2>/dev/null | tail -6
echo "=== EVENT ==="
for f in /dev/input/event*; do echo -n "$f "; cat /sys/class/input/$(basename $f)/device/name 2>/dev/null || echo "?"; done
