cat > /tmp/touch.py <<'PYEOF'
import struct, time, select, fcntl

DEV = '/dev/input/event2'
FMT = '<llHHi'
SZ = struct.calcsize(FMT)
DUR = 55
ABS_MT_POSITION_X = 0x35
ABS_MT_POSITION_Y = 0x36


def get_abs(fd, code):
    # EVIOCGABS(code) = _IOR('E', 0x40 + code, struct input_absinfo)
    req = 0x80184540 + code
    buf = fcntl.ioctl(fd, req, b'\x00' * 24)
    val, mn, mx, fuzz, flat, res = struct.unpack('<iiiiii', buf)
    return val, mn, mx


fd = open(DEV, 'rb')
print("ABSX val/min/max =", get_abs(fd, ABS_MT_POSITION_X), flush=True)
print("ABSY val/min/max =", get_abs(fd, ABS_MT_POSITION_Y), flush=True)

x = y = 0
segs = []
cur = None
buf = b''
t0 = time.time()
print("READY: (1) swipe L->R  (2) swipe T->B  (3) tap TL  (4) tap BR  (55s)", flush=True)
while time.time() - t0 < DUR:
    r, _, _ = select.select([fd], [], [], 0.2)
    if not r:
        continue
    chunk = fd.read(SZ * 64)
    if not chunk:
        continue
    buf += chunk
    while len(buf) >= SZ:
        ev = buf[:SZ]
        buf = buf[SZ:]
        s, us, typ, code, val = struct.unpack(FMT, ev)
        if typ == 3:
            if code == 53:
                x = val
            elif code == 54:
                y = val
        elif typ == 1 and code == 330:
            if val == 1:
                cur = [x, y, x, y, time.time() - t0, 1]
            else:
                if cur:
                    cur[2] = x
                    cur[3] = y
                    cur[4] = time.time() - t0
                    segs.append(cur)
                cur = None

print("SEGS=%d" % len(segs), flush=True)
for i, s in enumerate(segs[:16]):
    print("  S%d T=%.1f start=(%d,%d) end=(%d,%d) d=(%+d,%+d)" %
          (i, s[4], s[0], s[1], s[2], s[3], s[2] - s[0], s[3] - s[1]), flush=True)
print("DONE", flush=True)
PYEOF
python3 /tmp/touch.py > /tmp/touch.log 2>&1
echo ===LOG===
cat /tmp/touch.log
