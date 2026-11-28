echo "=== UP ==="; uptime
echo "=== SILEAD ==="; dmesg 2>/dev/null | grep -i silead | tail -5
echo "=== ABS ==="
python3 - <<'PY'
import fcntl, struct
fd = open('/dev/input/event2', 'rb')
for code, name in ((0x35, 'X'), (0x36, 'Y')):
    b = fcntl.ioctl(fd, 0x80184540 + code, b'\x00' * 24)
    v = struct.unpack('<iiiiii', b)
    print(name, 'min=%d max=%d' % (v[1], v[2]))
PY
echo "=== XRUN ==="; ps aux 2>/dev/null | grep -c "[X]org"
echo "=== DIMCFG ==="; gconftool-2 -g /system/osso/dsm/display/display_dim_timeout 2>&1
